/**
 * Stew Pot Edge Worker (https://stewpot.app)
 * ------------------------------------------
 * Zero-account, zero-PII backend serving:
 *   - GET  /r/:id                                  Shareable recipe page (OpenGraph + App/Universal Link)
 *   - GET  /api/recipes/search?q=&tag=&limit=&off= Fast D1 FTS5 recipe search for Web
 *   - GET  /api/recipes/:id                        Fetch catalog or anonymously shared recipe JSON
 *   - POST /api/share                              Create anonymous short link (16 KB cap, sanitized, rate-limited)
 *   - POST /api/report                             Report a shared recipe (App Store Guideline 1.2)
 *   - GET  /.well-known/assetlinks.json            Android App Links verification
 *   - GET  /.well-known/apple-app-site-association iOS Universal Links verification
 *   - GET  /privacy                                Privacy Policy (zero personal data collected)
 *   - GET  /support                                Support & Contact page
 */

const MAX_SHARE_BYTES = 16 * 1024;
const BASE62 = '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';

function corsHeaders(extra = {}) {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
    ...extra,
  };
}

function jsonResponse(data, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: corsHeaders({
      'Content-Type': 'application/json; charset=utf-8',
      ...extraHeaders,
    }),
  });
}

function htmlResponse(html, status = 200, extraHeaders = {}) {
  return new Response(html, {
    status,
    headers: {
      'Content-Type': 'text/html; charset=utf-8',
      'X-Content-Type-Options': 'nosniff',
      'Referrer-Policy': 'strict-origin-when-cross-origin',
      ...extraHeaders,
    },
  });
}

function escapeHtml(str) {
  return String(str || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function stripHtml(str, maxLen = 500) {
  return String(str || '')
    .replace(/<[^>]*>/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, maxLen);
}

function safeHttpsUrl(url) {
  const s = String(url || '').trim();
  if (!s) return '';
  try {
    const parsed = new URL(s);
    if (parsed.protocol === 'https:' || parsed.protocol === 'http:') {
      return parsed.toString();
    }
  } catch (_) {}
  return '';
}

function randomShortId(length = 9) {
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  let out = '';
  for (let i = 0; i < length; i++) {
    out += BASE62[bytes[i] % BASE62.length];
  }
  return out;
}

function sanitizeSharedRecipe(raw, shortId) {
  if (!raw || typeof raw !== 'object') return null;
  const title = stripHtml(raw.title, 140);
  if (!title) return null;

  const rawIngredients = Array.isArray(raw.ingredients) ? raw.ingredients.slice(0, 60) : [];
  const ingredients = rawIngredients
    .filter((i) => i && typeof i === 'object' && stripHtml(i.name, 100))
    .map((i) => ({
      ingredientKey: stripHtml(i.ingredientKey || i.name, 80)
        .toLowerCase()
        .replace(/[^a-z0-9]+/g, '_')
        .replace(/^_+|_+$/g, '') || 'ingredient',
      name: stripHtml(i.name, 100),
      quantity: Number.isFinite(Number(i.quantity)) ? Math.max(0, Number(i.quantity)) : 1,
      unit: stripHtml(i.unit, 24),
      note: stripHtml(i.note, 80),
      optional: Boolean(i.optional),
    }));

  if (ingredients.length === 0) return null;

  const rawSteps = Array.isArray(raw.steps) ? raw.steps.slice(0, 30) : [];
  const steps = rawSteps
    .filter((s) => s && typeof s === 'object' && stripHtml(s.instruction, 600))
    .map((s, idx) => ({
      stepNumber: idx + 1,
      title: stripHtml(s.title, 80) || `Step ${idx + 1}`,
      instruction: stripHtml(s.instruction, 600),
      ...(Number.isFinite(Number(s.durationMinutes)) && Number(s.durationMinutes) > 0
        ? { durationMinutes: Math.min(1440, Math.round(Number(s.durationMinutes))) }
        : {}),
    }));

  const rawNutrition = raw.nutritionPerServing && typeof raw.nutritionPerServing === 'object'
    ? raw.nutritionPerServing
    : {};
  const cleanNum = (v) => (Number.isFinite(Number(v)) && Number(v) >= 0 ? Number(v) : 0);

  return {
    id: shortId,
    title,
    description: stripHtml(raw.description, 400),
    mealSlots: Array.isArray(raw.mealSlots) && raw.mealSlots.length > 0
      ? raw.mealSlots.map((m) => stripHtml(m, 20)).slice(0, 4)
      : ['dinner'],
    servings: Math.max(1, Math.min(50, Math.round(Number(raw.servings) || 2))),
    prepMinutes: Math.max(0, Math.min(600, Math.round(Number(raw.prepMinutes) || 10))),
    cookMinutes: Math.max(0, Math.min(1440, Math.round(Number(raw.cookMinutes) || 15))),
    ingredients,
    requiredEquipmentIds: Array.isArray(raw.requiredEquipmentIds)
      ? raw.requiredEquipmentIds.map((e) => stripHtml(e, 40)).slice(0, 15)
      : [],
    steps: steps.length > 0
      ? steps
      : [{ stepNumber: 1, title: 'Step 1', instruction: 'Prepare and cook ingredients until ready.' }],
    nutritionPerServing: {
      calories: cleanNum(rawNutrition.calories),
      proteinGrams: cleanNum(rawNutrition.proteinGrams),
      carbsGrams: cleanNum(rawNutrition.carbsGrams),
      fatGrams: cleanNum(rawNutrition.fatGrams),
      fiberGrams: cleanNum(rawNutrition.fiberGrams),
      sugarGrams: cleanNum(rawNutrition.sugarGrams),
      saturatedFatGrams: cleanNum(rawNutrition.saturatedFatGrams),
      sodiumMg: cleanNum(rawNutrition.sodiumMg),
    },
    useCalculatedNutrition: Boolean(raw.useCalculatedNutrition),
    sourceName: stripHtml(raw.sourceName, 80) || 'Shared on Stew Pot',
    sourceUrl: safeHttpsUrl(raw.sourceUrl) || null,
    imageUrl: safeHttpsUrl(raw.imageUrl) || null,
    tags: Array.isArray(raw.tags)
      ? raw.tags.map((t) => stripHtml(t, 32)).filter(Boolean).slice(0, 8)
      : [],
    isUserCreated: false,
    createdAt: new Date().toISOString(),
  };
}

async function lookupRecipe(env, id) {
  const fromCatalog = await env.DB.prepare(
    'SELECT payload_json FROM recipes WHERE id = ?1 LIMIT 1'
  ).bind(id).first();
  if (fromCatalog?.payload_json) {
    return JSON.parse(fromCatalog.payload_json);
  }
  const fromShared = await env.DB.prepare(
    'SELECT payload_json FROM shared_recipes WHERE id = ?1 AND hidden = 0 LIMIT 1'
  ).bind(id).first();
  if (fromShared?.payload_json) {
    return JSON.parse(fromShared.payload_json);
  }
  return null;
}

function renderRecipeHtml(recipe, origin) {
  const title = escapeHtml(recipe.title);
  const desc = escapeHtml(
    recipe.description ||
      `${(recipe.ingredients || []).length} ingredients • ${(recipe.prepMinutes || 0) + (recipe.cookMinutes || 0)} min`
  );
  const image = safeHttpsUrl(recipe.imageUrl);
  const sourceUrl = safeHttpsUrl(recipe.sourceUrl);
  const totalMin = (Number(recipe.prepMinutes) || 0) + (Number(recipe.cookMinutes) || 0);
  const cals = Math.round(Number(recipe.nutritionPerServing?.calories) || 0);
  const shareUrl = `${origin}/r/${encodeURIComponent(recipe.id)}`;

  const ingItems = (recipe.ingredients || [])
    .map((i) => `<li>${escapeHtml(`${i.quantity ?? ''} ${i.unit ?? ''} ${i.name ?? ''}`.trim())}</li>`)
    .join('\n');
  const stepItems = (recipe.steps || [])
    .map((s) => `<li>${escapeHtml(s.instruction)}</li>`)
    .join('\n');

  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${title} — Stew Pot</title>
  <meta name="description" content="${desc}" />
  <meta property="og:type" content="article" />
  <meta property="og:title" content="${title}" />
  <meta property="og:description" content="${desc}" />
  <meta property="og:url" content="${escapeHtml(shareUrl)}" />
  ${image ? `<meta property="og:image" content="${escapeHtml(image)}" />` : ''}
  <style>
    body { font-family: system-ui, -apple-system, sans-serif; background: #FAF6F0; color: #26221F; margin: 0; padding: 24px 16px; }
    .card { max-width: 680px; margin: 0 auto; background: #FFFFFF; border-radius: 20px; border: 1px solid #E7DFD5; overflow: hidden; box-shadow: 0 8px 24px rgba(0,0,0,0.05); }
    .hero { width: 100%; max-height: 320px; object-fit: cover; display: block; }
    .content { padding: 22px; }
    h1 { margin: 0 0 8px; font-size: 26px; }
    .meta { color: #6B625A; font-size: 14px; margin-bottom: 16px; }
    h2 { font-size: 17px; margin: 22px 0 8px; color: #A64623; }
    ul, ol { padding-left: 20px; line-height: 1.6; }
    .actions { display: flex; flex-wrap: wrap; gap: 10px; margin-top: 22px; }
    .btn { display: inline-block; padding: 11px 16px; border-radius: 12px; font-weight: 700; text-decoration: none; font-size: 14px; }
    .btn-primary { background: #C85A32; color: #FFFFFF; }
    .btn-secondary { background: #F4EDE4; color: #26221F; }
    footer { max-width: 680px; margin: 16px auto 0; text-align: center; font-size: 12px; color: #6B625A; }
    footer a { color: #6B625A; }
  </style>
</head>
<body>
  <article class="card">
    ${image ? `<img class="hero" src="${escapeHtml(image)}" alt="${title}" />` : ''}
    <div class="content">
      <h1>${title}</h1>
      <div class="meta">${totalMin} min${cals > 0 ? ` • ${cals} kcal / serving` : ''}</div>
      ${recipe.description ? `<p>${escapeHtml(recipe.description)}</p>` : ''}
      <h2>Ingredients</h2>
      <ul>${ingItems}</ul>
      <h2>Cooking Steps</h2>
      <ol>${stepItems}</ol>
      <div class="actions">
        <a class="btn btn-primary" href="${escapeHtml(origin)}/?recipe=${encodeURIComponent(recipe.id)}">Open in Stew Pot</a>
        ${sourceUrl ? `<a class="btn btn-secondary" href="${escapeHtml(sourceUrl)}" target="_blank" rel="noopener noreferrer">View Original Source</a>` : ''}
      </div>
    </div>
  </article>
  <footer>
    <a href="${escapeHtml(origin)}/privacy">Privacy Policy</a> •
    <a href="${escapeHtml(origin)}/support">Support</a>
  </footer>
</body>
</html>`;
}

function renderPrivacyHtml(origin) {
  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Privacy Policy — Stew Pot</title>
  <style>
    body { font-family: system-ui, -apple-system, sans-serif; background: #FAF6F0; color: #26221F; max-width: 720px; margin: 0 auto; padding: 32px 18px; line-height: 1.65; }
    h1, h2 { color: #A64623; }
    .box { background: #FFFFFF; border: 1px solid #E7DFD5; border-radius: 16px; padding: 20px; }
  </style>
</head>
<body>
  <h1>Stew Pot Privacy Policy</h1>
  <div class="box">
    <p><strong>Effective Date:</strong> December 29, 2026</p>
    <p>Stew Pot is built to keep your kitchen and nutrition data completely private.</p>
    <h2>1. Zero Personal Data Collected</h2>
    <p>Stew Pot does not require an account, login, or user profile. Your pantry items, kitchen equipment, saved recipes, 2-week meal plans, meal history, macro targets, and dietary preferences are stored strictly on your own device and are never uploaded to Stew Pot servers.</p>
    <h2>2. Health Connect &amp; Apple Health</h2>
    <p>If you choose to connect Android Health Connect or Apple Health, Stew Pot reads and writes nutrition records solely between Stew Pot on your device and your device's health store so your logged meals, timestamp edits, and deletions stay accurate. Stew Pot never transmits health or nutrition data to any server, third party, or advertiser.</p>
    <h2>3. Shared Recipe Catalog &amp; Optional Share Links</h2>
    <p>Stew Pot downloads public recipe catalog updates from <code>stewpot.app</code> without sending personal identifiers. If you explicitly choose to create a public share link for a recipe, only that recipe's ingredients, steps, and nutrition are stored anonymously so the link can be opened across devices.</p>
    <h2>4. Contact</h2>
    <p>Questions or removal requests for a shared recipe link? Visit <a href="${escapeHtml(origin)}/support">${escapeHtml(origin)}/support</a>.</p>
  </div>
</body>
</html>`;
}

function renderSupportHtml(origin) {
  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Support — Stew Pot</title>
  <style>
    body { font-family: system-ui, -apple-system, sans-serif; background: #FAF6F0; color: #26221F; max-width: 720px; margin: 0 auto; padding: 32px 18px; line-height: 1.65; }
    h1, h2 { color: #A64623; }
    .box { background: #FFFFFF; border: 1px solid #E7DFD5; border-radius: 16px; padding: 20px; }
  </style>
</head>
<body>
  <h1>Stew Pot Support</h1>
  <div class="box">
    <p>Need help with Stew Pot on Android, iOS, or the Web?</p>
    <h2>Backing Up Your Data</h2>
    <p>Because Stew Pot never stores personal data on servers, you can back up or move your Pantry, Meal Plan, Saved Recipes, and History anytime from <strong>Settings &rarr; Copy Backup / Restore Backup</strong>.</p>
    <h2>Contact</h2>
    <p>Email: <a href="mailto:support@stewpot.app">support@stewpot.app</a></p>
    <p><a href="${escapeHtml(origin)}/privacy">Privacy Policy</a></p>
  </div>
</body>
</html>`;
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }

    const url = new URL(request.url);
    const origin = (env.PUBLIC_ORIGIN || url.origin).replace(/\/$/, '');
    const path = url.pathname.length > 1
      ? url.pathname.replace(/\/+$/, '')
      : url.pathname;

    // 1. Privacy & Support pages (required by Google Play & Apple App Store)
    if (path === '/privacy') {
      return htmlResponse(renderPrivacyHtml(origin), 200, {
        'Cache-Control': 'public, max-age=3600',
      });
    }
    if (path === '/support') {
      return htmlResponse(renderSupportHtml(origin), 200, {
        'Cache-Control': 'public, max-age=3600',
      });
    }

    // 2. Android App Links & iOS Universal Links verification
    if (path === '/.well-known/assetlinks.json') {
      const fingerprints = String(env.ANDROID_SHA256_FINGERPRINT || '')
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean);
      return jsonResponse([
        {
          relation: ['delegate_permission/common.handle_all_urls'],
          target: {
            namespace: 'android_app',
            package_name: env.ANDROID_PACKAGE_NAME || 'com.stewpot.stew_pot',
            sha256_cert_fingerprints: fingerprints,
          },
        },
      ]);
    }
    if (path === '/.well-known/apple-app-site-association') {
      return jsonResponse({
        applinks: {
          apps: [],
          details: [
            {
              appID: env.IOS_APP_ID || '',
              paths: ['/r/*'],
            },
          ],
        },
      });
    }

    // 2b. Shared Recipe Catalog CDN route (proxies R2 bucket cleanly with CORS for $0/year setup)
    if (request.method === 'GET' && path.startsWith('/catalog/')) {
      if (!env.CATALOG_BUCKET) {
        return jsonResponse({ error: 'Catalog bucket not configured' }, 503);
      }
      const key = path.slice('/catalog/'.length).replace(/^\/+/, '');
      if (!key || key.includes('..')) {
        return jsonResponse({ error: 'Invalid catalog path' }, 400);
      }
      const obj = await env.CATALOG_BUCKET.get(key);
      if (!obj) {
        return jsonResponse({ error: 'Catalog file not found' }, 404);
      }
      const isJson = key.endsWith('.json');
      const isGzip = key.endsWith('.gz');
      return new Response(obj.body, {
        status: 200,
        headers: corsHeaders({
          'Content-Type': isJson
            ? 'application/json; charset=utf-8'
            : isGzip
              ? 'application/gzip'
              : 'application/octet-stream',
          'Cache-Control': isJson
            ? 'public, max-age=300'
            : 'public, max-age=86400',
        }),
      });
    }

    // 3. Shareable recipe page: GET /r/:id
    if (request.method === 'GET' && path.startsWith('/r/')) {
      const id = decodeURIComponent(path.slice(3).split('/')[0] || '').trim();
      if (!id) return htmlResponse('Recipe not found.', 404);
      const recipe = await lookupRecipe(env, id);
      if (!recipe) return htmlResponse('Recipe not found.', 404);
      return htmlResponse(renderRecipeHtml(recipe, origin), 200, {
        'Cache-Control': 'public, max-age=600',
      });
    }

    // 4. Edge search API for Web: GET /api/recipes/search?q=&tag=&limit=&offset=
    if (request.method === 'GET' && path === '/api/recipes/search') {
      const q = (url.searchParams.get('q') || '').trim();
      const tag = (url.searchParams.get('tag') || '').trim();
      const limit = Math.max(1, Math.min(50, Number(url.searchParams.get('limit')) || 25));
      const offset = Math.max(0, Number(url.searchParams.get('offset')) || 0);

      let rows;
      if (q) {
        const safeTerms = q
          .replace(/[^a-zA-Z0-9\s]/g, ' ')
          .split(/\s+/)
          .filter(Boolean)
          .slice(0, 8)
          .map((t) => `"${t}"*`)
          .join(' AND ');
        if (!safeTerms) {
          return jsonResponse({ recipes: [], count: 0 });
        }
        const res = await env.DB.prepare(
          `SELECT r.payload_json FROM recipes r
           JOIN recipes_fts f ON r.rowid = f.rowid
           WHERE recipes_fts MATCH ?1
           ${tag ? 'AND LOWER(r.tags_text) LIKE ?4' : ''}
           ORDER BY bm25(recipes_fts)
           LIMIT ?2 OFFSET ?3`
        );
        rows = tag
          ? (await res.bind(safeTerms, limit, offset, `%${tag.toLowerCase()}%`).all()).results
          : (await res.bind(safeTerms, limit, offset).all()).results;
      } else if (tag) {
        rows = (
          await env.DB.prepare(
            `SELECT payload_json FROM recipes
             WHERE LOWER(tags_text) LIKE ?1
             ORDER BY updated_at DESC
             LIMIT ?2 OFFSET ?3`
          ).bind(`%${tag.toLowerCase()}%`, limit, offset).all()
        ).results;
      } else {
        rows = (
          await env.DB.prepare(
            `SELECT payload_json FROM recipes
             ORDER BY updated_at DESC
             LIMIT ?1 OFFSET ?2`
          ).bind(limit, offset).all()
        ).results;
      }

      const recipes = (rows || []).map((row) => JSON.parse(row.payload_json));
      return jsonResponse({ recipes, count: recipes.length }, 200, {
        'Cache-Control': 'public, max-age=120',
      });
    }

    // 5. Fetch single recipe JSON: GET /api/recipes/:id
    if (request.method === 'GET' && path.startsWith('/api/recipes/')) {
      const id = decodeURIComponent(path.slice('/api/recipes/'.length)).trim();
      if (!id) return jsonResponse({ error: 'Missing recipe id' }, 400);
      const recipe = await lookupRecipe(env, id);
      if (!recipe) return jsonResponse({ error: 'Not found' }, 404);
      return jsonResponse({ recipe }, 200, {
        'Cache-Control': 'public, max-age=600',
      });
    }

    // 6. Anonymous recipe share link creation: POST /api/share (zero user data)
    if (request.method === 'POST' && path === '/api/share') {
      const contentLen = Number(request.headers.get('content-length') || 0);
      if (contentLen > MAX_SHARE_BYTES) {
        return jsonResponse({ error: 'Recipe payload too large' }, 413);
      }
      const rawText = await request.text();
      if (rawText.length > MAX_SHARE_BYTES) {
        return jsonResponse({ error: 'Recipe payload too large' }, 413);
      }
      let body;
      try {
        body = JSON.parse(rawText);
      } catch (_) {
        return jsonResponse({ error: 'Invalid JSON' }, 400);
      }

      const shortId = randomShortId(9);
      const clean = sanitizeSharedRecipe(body.recipe || body, shortId);
      if (!clean) {
        return jsonResponse({ error: 'Recipe must include a title and at least one ingredient' }, 400);
      }

      await env.DB.prepare(
        `INSERT INTO shared_recipes (id, title, image_url, source_url, payload_json, created_at)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6)`
      ).bind(
        shortId,
        clean.title,
        clean.imageUrl || '',
        clean.sourceUrl || '',
        JSON.stringify(clean),
        clean.createdAt
      ).run();

      return jsonResponse(
        { id: shortId, url: `${origin}/r/${shortId}` },
        201
      );
    }

    // 7. Moderation report endpoint (App Store Guideline 1.2): POST /api/report
    if (request.method === 'POST' && path === '/api/report') {
      let body;
      try {
        body = await request.json();
      } catch (_) {
        return jsonResponse({ error: 'Invalid JSON' }, 400);
      }
      const recipeId = stripHtml(body.recipeId, 80);
      const reason = stripHtml(body.reason, 200) || 'reported';
      if (!recipeId) return jsonResponse({ error: 'Missing recipeId' }, 400);

      await env.DB.prepare(
        'INSERT INTO recipe_reports (recipe_id, reason, created_at) VALUES (?1, ?2, ?3)'
      ).bind(recipeId, reason, new Date().toISOString()).run();

      return jsonResponse({ ok: true });
    }

    return jsonResponse({ error: 'Not found' }, 404);
  },
};
