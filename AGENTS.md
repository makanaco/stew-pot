# AGENTS.md — Stew Pot Engineering & Release Guide

## 1. Project Overview & Core Constraints
- **App:** **Stew Pot** (`com.stewpot.stew_pot`) — a privacy-first cross-platform Flutter app for recipes, visual pantry & equipment inventory, smart ingredient substitutions, 2-week meal planning, and Health Connect nutrition tracking.
- **Live Platforms:** Android (Google Play Store, targeting Android 16 / API 36) + Web & iOS Safari PWA (Cloudflare Pages). *(Native iOS + Apple HealthKit code in `ios/Runner/` is parked for an optional Phase 2 if ever revisited.)*
- **Zero Ongoing Cost ($0/year):** No paid servers or domains yet. Uses GitHub Actions + Cloudflare Free Tier (`*.pages.dev`, `*.workers.dev`, R2, D1).
- **Zero User Data on Servers:** No user accounts, login, ads, or analytics. Pantry, Equipment, Saved, 2-Week Plan, Meal History, Dietary Preferences, and Targets remain strictly on-device with local JSON backup export/import in Settings.

---

## 2. Branching & Release Workflow (Always Follow)

| Branch / Tag | Environment | Auto-Deployed By GitHub Actions |
| :--- | :--- | :--- |
| **`develop`** *(default working branch)* | Test / Staging | Web Preview (`https://develop.stewpot.pages.dev`), Staging Worker (`stewpot-edge-staging`), Debug Test APK (`stewpot-test-apk`) |
| **`main`** | Production | Production Web & iOS PWA (`https://stewpot.pages.dev`), Production Worker (`stewpot-edge`) |
| **`vX.Y.Z` tag on `main`** | Google Play Release | Signed `app-release.aab` + `app-release.apk` (`stewpot-playstore-aab` artifact) |

### Standard Update Loop
1. **Develop & test on `develop` first** (never push untested changes straight to `main`).
2. Before pushing `develop`, run:
   ```bash
   flutter analyze
   flutter test
   ```
3. Push `develop` → let the user verify on `https://develop.stewpot.pages.dev` and/or the CI Test APK.
4. **Promote to Production only when the user asks to ship:**
   - For app releases: bump `version:` in `pubspec.yaml` (e.g., `1.0.0+1` → `1.0.1+2`; Play Store requires a strictly higher `+buildNumber` every upload).
   - Fast-forward merge `develop` into `main` and push `main`.
   - If shipping an Android Play Store build, push an annotated tag on `main` (e.g., `git tag -a v1.0.1 main -m "..." && git push origin v1.0.1`).
   - Switch local branch back to `develop` when done.

---

## 3. Infrastructure, Workflows & Config Map

- **Live URLs ($0/year):**
  - Production Web / iOS PWA: `https://stewpot.pages.dev`
  - Test Preview (`develop`): `https://develop.stewpot.pages.dev`
  - Production Edge Worker: `https://stewpot-edge.smkcasey.workers.dev` (`/privacy`, `/support`, `/catalog/*`, `/api/recipes/*`, `/api/share`, `/api/report`, `/r/:id`, `/.well-known/*`)
  - Staging Edge Worker: `https://stewpot-edge-staging.smkcasey.workers.dev`
- **Cloudflare Resources (`infra/cloudflare-worker/wrangler.toml`):**
  - Pages project: `stewpot`
  - R2 bucket: `stewpot-catalog` (served via Worker `/catalog/*` proxy; rebuilt daily by `.github/workflows/sync-catalog.yml`)
  - D1 production DB: `stewpot-recipes` (`91b2ac5b-0d6c-4d1a-bfcd-b2e781bbdf1d`)
  - D1 staging DB: `stewpot-recipes-staging` (`396c162a-5ba6-48a5-8ddb-1f169bfbfc2b`)
- **GitHub Repository (`makanaco/stew-pot`, public):**
  - **Variables:** `STEWPOT_WEB_ORIGIN`, `STEWPOT_STAGING_WEB_ORIGIN`, `STEWPOT_CATALOG_BASE_URL`, `STEWPOT_CATALOG_MANIFEST_URL`, `STEWPOT_PAGES_PROJECT`
  - **Secrets (never print or commit):** `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_API_TOKEN`, `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`
- **Workflows:**
  - `.github/workflows/deploy-web.yml` — runs `flutter analyze`, `flutter test`, builds Web/PWA, deploys Pages + Worker.
  - `.github/workflows/build-android-release.yml` — builds Test APK on `develop`, and signed `.aab` + `.apk` on `v*` tags or manual `build_release_bundle=true`.
  - `.github/workflows/sync-catalog.yml` — daily (`06:00 UTC`) catalog build (`tools/catalog_pipeline/build_catalog.py`), R2 upload, and D1 sync (prod + staging).
- **Play Store Assets & Pending App Links Step:**
  - Store graphics live in `store_assets/` (`play_store_icon_512.png`, `play_store_feature_graphic_1024x500.png`).
  - Once the user provides their Google Play App Signing SHA-256 fingerprint, update `ANDROID_SHA256_FINGERPRINT` in `infra/cloudflare-worker/wrangler.toml` and `web/.well-known/assetlinks.json`.
  - *(Note: If the local VM hits Maven 429 rate-limits during local Android Gradle builds, rely on `flutter analyze` + `flutter test` locally and GitHub Actions `Build Android App` for APK/AAB builds.)*

---

## 4. Product, UX & Terminology Rules (Preserve Across Updates)
- **Navigation Tabs (exact order):** `Recipes` → `Pantry` → `Plan` (calendar icon, 2-week planner) → `Saved` (Saved list + Meal History).
- **Terminology:** Always use **"substitution"** (and **"replaces"** when indicating an active substitution). **Never** use **"swap"** in user-facing text.
- **Uncluttered, Non-Technical Copy:** Keep subtext minimal and avoid developer/coding jargon everywhere. Keep "Health Connect" mentions inside Settings (not repeated on nutrition headers or History). Small recipe cards show only **name, total time, and calories** (full nutrition and source stay inside Recipe Details). Pantry category headers have no extra subtitles.
- **Pantry & Ingredients:** Presence-only pantry (no duplicate ingredients, no unit tracking in Pantry), multi-select add, long-press anywhere opens Ingredient Details with endless-scroll matching recipes, clicking **Use Soon** / **Expired** filters the pantry list.
- **Recipes, Nutrition & Health Connect:**
  - Pull recipe-provided nutrition first; auto-calculate from ingredients when missing or when substitutions are applied; allow full editing of any recipe and toggling between **Recipe** and **From Ingredients** nutrition.
  - Meal slot & portion prompt appears only when logging a meal (at the end); servings adjuster on Recipe Details scales ingredient quantities.
  - History meal timestamps are editable and sync updates/deletions with Android Health Connect (`READ_NUTRITION` & `WRITE_NUTRITION`).
  - Cooking Mode steps do not show inline substitutions (keep them in the Ingredients modal). History lists each substitution pair on its own row.
- **Sharing & Onboarding:**
  - Text sharing outputs clean plain text (name, optional link, ingredients, basic steps — no raw JSON), alongside shareable web links (`<origin>/r/<id>`).
  - Fresh installs start with an empty Pantry, empty Saved list, and the 4-step interactive onboarding tour.
- **Tests:** Keep all unit tests and narrow-phone (`360dp`) overflow widget tests in `test/` green (`flutter test`).
