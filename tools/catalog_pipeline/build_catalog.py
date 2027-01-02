#!/usr/bin/env python3
"""
Stew Pot Shared Catalog Pipeline v2
===================================
Builds the legally clean, strictly pantry-normalized, aggressively deduplicated
shared recipe catalog for Android, Web, and iOS PWA at $0/year:

  - manifest.json                      (v2 manifest: shard list, deltas, totals, tags)
  - shards/chunk_XXX_<hash>.json.gz    (immutable ~2,500-recipe shards for Android Full Offline mode)
  - catalog_base.json.gz               (lightweight core snapshot for backwards-compat)
  - deltas/<YYYY-MM-DD>.json.gz        (tiny daily incremental delta)
  - d1_delta_prod.sql                  (quota-safe incremental D1 SQL <= 3,500 recipes/run)
  - d1_delta_staging.sql               (capped 1,000-recipe staging sample delta SQL)
  - _pipeline/crawl_state.json.gz      (resumable crawl queues + D1 sync cursors + missing-ing stats)
  - _pipeline/catalog_store.json.gz    (full accumulated deduplicated catalog store)
  - unmatched_ingredients_report.json  (ranked top missing ingredients for future Pantry additions)
  - unmatched_ingredients_report.md    (human-readable Markdown report)
"""

from __future__ import annotations

import argparse
import datetime as dt
import gzip
import hashlib
import json
import re
import sys
from collections import Counter
from pathlib import Path
from typing import Any

PIPELINE_DIR = Path(__file__).resolve().parent
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

from crawler import (
    crawl_web_sources_incremental,
    fetch_themealdb_strict,
    fetch_wikibooks_batch,
    infer_meal_slots,
    normalize_tags,
)
from deduplicator import deduplicate_recipes, quality_score
from export_pantry_taxonomy import export_taxonomy
from ingredient_normalizer import (
    DEFAULT_TAXONOMY_PATH,
    StrictPantryNormalizer,
    UnmatchedIngredientTracker,
)
from step_reworder import clean_swap_language

REPO_ROOT = PIPELINE_DIR.parents[1]
DEFAULT_CURATED_PATH = REPO_ROOT / "assets" / "recipes" / "standard_catalog.json"
DEFAULT_SOURCES_PATH = PIPELINE_DIR / "sources.json"


def recipe_fingerprint(r: dict[str, Any]) -> str:
    # Exclude volatile createdAt so unchanged recipes keep stable fingerprints
    stable = {k: v for k, v in r.items() if k != "createdAt"}
    canonical = json.dumps(stable, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()[:16]


def sql_escape(val: str) -> str:
    return val.replace("'", "''")


def normalize_curated_recipe(
    r: dict[str, Any],
    normalizer: StrictPantryNormalizer,
) -> dict[str, Any]:
    """Ensures bundled curated recipes also use 100% canonical Pantry keys & clean wording."""
    out = dict(r)
    out["title"] = clean_swap_language(str(out.get("title") or "").strip())
    out["description"] = clean_swap_language(str(out.get("description") or "").strip())
    reclassified = infer_meal_slots(
        out["title"], "", [str(t) for t in out.get("tags") or []]
    )
    if not out.get("mealSlots") or reclassified == ["dessert"]:
        out["mealSlots"] = reclassified
    out["tags"] = normalize_tags(
        [str(t) for t in (out.get("tags") or [])],
        title=out["title"],
        total_minutes=int(out.get("prepMinutes") or 0) + int(out.get("cookMinutes") or 0),
    )

    # Align curated ingredient keys to canonical pantry keys while preserving curated entries
    fixed_ings: list[dict[str, Any]] = []
    seen_keys: set[str] = set()
    for ing in out.get("ingredients") or []:
        key = str(ing.get("ingredientKey") or "").strip()
        if key not in normalizer.profiles:
            matched = normalizer.match_key(str(ing.get("name") or key))
            if matched:
                key = matched
        if key in normalizer.profiles and key not in seen_keys:
            seen_keys.add(key)
            fixed_ings.append(
                {
                    "ingredientKey": key,
                    "name": str(ing.get("name") or normalizer.profiles[key]["name"]),
                    "quantity": round(max(0.1, float(ing.get("quantity") or 1.0)), 2),
                    "unit": str(ing.get("unit") or "unit")[:18],
                    "note": clean_swap_language(str(ing.get("note") or "")),
                    "optional": bool(ing.get("optional", False)),
                }
            )
    if fixed_ings:
        out["ingredients"] = fixed_ings
    return out


def _write_d1_delta_sql(
    recipes_to_upsert: list[dict[str, Any]],
    ids_to_delete: list[str],
    out_path: Path,
    *,
    label: str,
) -> None:
    lines = [
        f"-- Auto-generated Stew Pot D1 incremental delta SQL ({label})",
        f"-- Upserts: {len(recipes_to_upsert)} | Deletes: {len(ids_to_delete)}",
        "",
    ]
    for rid in ids_to_delete:
        esc = sql_escape(rid)
        lines.append(f"DELETE FROM recipe_ingredients WHERE recipe_id = '{esc}';")
        lines.append(f"DELETE FROM recipe_slots WHERE recipe_id = '{esc}';")
        lines.append(f"DELETE FROM recipe_tags WHERE recipe_id = '{esc}';")
        lines.append(f"DELETE FROM recipes WHERE id = '{esc}';")

    for r in recipes_to_upsert:
        rid = sql_escape(str(r["id"]))
        title = sql_escape(str(r["title"]))
        desc = sql_escape(str(r.get("description") or ""))
        source_name = sql_escape(str(r.get("sourceName") or "Stew Pot"))
        source_url = sql_escape(str(r.get("sourceUrl") or ""))
        image_url = sql_escape(str(r.get("imageUrl") or ""))
        tags = [str(t) for t in (r.get("tags") or []) if str(t).strip()]
        tags_text = sql_escape(" ".join(tags))
        ings = r.get("ingredients") or []
        ing_text = sql_escape(" ".join(str(i.get("name") or "") for i in ings))
        nut = r.get("nutritionPerServing") or {}
        calories = float(nut.get("calories") or 0)
        total_min = int(r.get("prepMinutes") or 0) + int(r.get("cookMinutes") or 0)
        payload = sql_escape(json.dumps(r, separators=(",", ":")))
        updated_at = sql_escape(
            str(r.get("createdAt") or dt.datetime.now(dt.timezone.utc).isoformat())
        )
        lines.append(
            "INSERT OR REPLACE INTO recipes "
            "(id, title, description, source_name, source_url, image_url, tags_text, ingredients_text, calories, total_minutes, payload_json, updated_at) "
            f"VALUES ('{rid}', '{title}', '{desc}', '{source_name}', '{source_url}', '{image_url}', '{tags_text}', '{ing_text}', {calories:.1f}, {total_min}, '{payload}', '{updated_at}');"
        )
        lines.append(f"DELETE FROM recipe_ingredients WHERE recipe_id = '{rid}';")
        for ing in ings:
            ikey = sql_escape(str(ing.get("ingredientKey") or ""))
            if not ikey:
                continue
            opt = 1 if ing.get("optional") else 0
            lines.append(
                "INSERT OR IGNORE INTO recipe_ingredients (recipe_id, ingredient_key, optional) "
                f"VALUES ('{rid}', '{ikey}', {opt});"
            )
        lines.append(f"DELETE FROM recipe_slots WHERE recipe_id = '{rid}';")
        for slot in (r.get("mealSlots") or ["dinner"]):
            s_esc = sql_escape(str(slot).lower())
            lines.append(
                "INSERT OR IGNORE INTO recipe_slots (recipe_id, slot) "
                f"VALUES ('{rid}', '{s_esc}');"
            )
        lines.append(f"DELETE FROM recipe_tags WHERE recipe_id = '{rid}';")
        for tag in tags:
            t_esc = sql_escape(tag)
            lines.append(
                "INSERT OR IGNORE INTO recipe_tags (recipe_id, tag) "
                f"VALUES ('{rid}', '{t_esc}');"
            )

    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def _load_gzip_json(path: Path | None, default: Any) -> Any:
    if not path or not path.exists():
        return default
    try:
        raw = path.read_bytes()
        if path.suffix == ".gz":
            raw = gzip.decompress(raw)
        return json.loads(raw.decode("utf-8"))
    except Exception:
        return default


def _write_gzip_json(path: Path, data: Any) -> bytes:
    payload = json.dumps(data, separators=(",", ":")).encode("utf-8")
    gz = gzip.compress(payload, compresslevel=9)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(gz)
    return gz


def _merge_missing_stats(
    state: dict[str, Any],
    tracker: UnmatchedIngredientTracker,
) -> dict[str, Any]:
    """Merges run-level missing-ingredient counts into cumulative state counts."""
    cum_req: Counter[str] = Counter(state.get("cumulativeMissingRequired") or {})
    cum_minor: Counter[str] = Counter(state.get("cumulativeDroppedMinor") or {})
    cum_samples: dict[str, list[str]] = {
        k: list(v) for k, v in (state.get("cumulativeMissingSamples") or {}).items()
    }

    cum_req.update(tracker.required_counts)
    cum_minor.update(tracker.minor_counts)
    for ing, titles in tracker.sample_recipes.items():
        bucket = cum_samples.setdefault(ing, [])
        for t in titles:
            if t not in bucket and len(bucket) < 3:
                bucket.append(t)

    # Bound stored dictionaries to top 500 to keep crawl state compact
    top_req = dict(cum_req.most_common(500))
    top_minor = dict(cum_minor.most_common(300))
    trimmed_samples = {k: cum_samples.get(k, []) for k in top_req}

    state["cumulativeMissingRequired"] = top_req
    state["cumulativeDroppedMinor"] = top_minor
    state["cumulativeMissingSamples"] = trimmed_samples
    state["cumulativeEvaluated"] = int(state.get("cumulativeEvaluated") or 0) + tracker.recipes_evaluated
    state["cumulativeAccepted"] = int(state.get("cumulativeAccepted") or 0) + tracker.recipes_accepted
    state["cumulativeRejected"] = int(state.get("cumulativeRejected") or 0) + tracker.recipes_rejected
    state["cumulativeMinorDropped"] = int(state.get("cumulativeMinorDropped") or 0) + tracker.minor_lines_dropped

    # Build a combined tracker view for reporting
    combined = UnmatchedIngredientTracker(
        required_counts=Counter(top_req),
        minor_counts=Counter(top_minor),
        recipes_evaluated=state["cumulativeEvaluated"],
        recipes_accepted=state["cumulativeAccepted"],
        recipes_rejected=state["cumulativeRejected"],
        minor_lines_dropped=state["cumulativeMinorDropped"],
    )
    for k, v in trimmed_samples.items():
        combined.sample_recipes[k] = v
    return {
        "runReport": tracker.build_report(top_n=80),
        "cumulativeReport": combined.build_report(top_n=120),
        "markdown": combined.build_markdown_summary(top_n=50),
    }


def build_catalog(
    *,
    out_dir: Path,
    curated_path: Path,
    sources_path: Path,
    taxonomy_path: Path,
    previous_store_path: Path | None,
    previous_state_path: Path | None,
    base_url: str,
    offline_curated_only: bool = False,
    max_web_urls: int = 2500,
    wikibooks_pages: int = 250,
    shard_size: int = 2500,
    d1_prod_max_recipes: int = 3500,
    d1_staging_max_total: int = 1000,
) -> dict[str, Any]:
    out_dir.mkdir(parents=True, exist_ok=True)
    shards_dir = out_dir / "shards"
    deltas_dir = out_dir / "deltas"
    pipeline_dir = out_dir / "_pipeline"
    for d in (shards_dir, deltas_dir, pipeline_dir):
        d.mkdir(parents=True, exist_ok=True)

    # Refresh taxonomy from Dart catalog if present in repo
    if (REPO_ROOT / "lib" / "data" / "ingredient_catalog.dart").exists():
        export_taxonomy(taxonomy_path)

    normalizer = StrictPantryNormalizer(taxonomy_path)
    tracker = UnmatchedIngredientTracker()

    # Load resumable state & previous accumulated store
    state: dict[str, Any] = _load_gzip_json(previous_state_path, {})
    prev_store_json = _load_gzip_json(previous_store_path, {"recipes": []})
    prev_recipes: list[dict[str, Any]] = list(prev_store_json.get("recipes") or [])
    prev_fingerprints = {
        str(r["id"]): recipe_fingerprint(r) for r in prev_recipes if r.get("id")
    }

    # 1. Load Stew Pot curated recipes (always tier-1 priority)
    curated_data = json.loads(curated_path.read_text(encoding="utf-8"))
    curated_recipes = [
        normalize_curated_recipe(r, normalizer)
        for r in curated_data.get("recipes", [])
    ]

    # 2. Fetch open-licensed datasets & resumable web batch (unless offline test)
    fresh_recipes: list[dict[str, Any]] = []
    if not offline_curated_only:
        sources_doc = json.loads(sources_path.read_text(encoding="utf-8"))
        sources = sources_doc.get("sources") or []

        # TheMealDB (only refresh weekly so daily runs stay fast)
        today_str_check = dt.datetime.now(dt.timezone.utc).date().isoformat()
        last_tmdb = state.get("lastThemealdbSync")
        need_tmdb = True
        if last_tmdb:
            try:
                need_tmdb = (
                    dt.date.fromisoformat(today_str_check)
                    - dt.date.fromisoformat(last_tmdb)
                ).days >= 7
            except Exception:
                need_tmdb = True
        if need_tmdb:
            fresh_recipes.extend(fetch_themealdb_strict(normalizer, tracker))
            state["lastThemealdbSync"] = today_str_check

        # Wikibooks Cookbook CC BY-SA 4.0 incremental batch
        fresh_recipes.extend(
            fetch_wikibooks_batch(
                normalizer, tracker, state, max_pages=wikibooks_pages
            )
        )

        # Resumable polite sitemap/RSS crawl across all 85+ sources + USDA MyPlate
        fresh_recipes.extend(
            crawl_web_sources_incremental(
                sources,
                state,
                normalizer,
                tracker,
                max_urls=max_web_urls,
            )
        )

    # 3. Re-validate previous store entries against current Pantry taxonomy & meal-slot rules
    valid_prev: list[dict[str, Any]] = []
    for r in prev_recipes:
        ings = r.get("ingredients") or []
        if ings and all(i.get("ingredientKey") in normalizer.profiles for i in ings):
            updated = dict(r)
            reclassified = infer_meal_slots(
                str(updated.get("title") or ""),
                "",
                [str(t) for t in (updated.get("tags") or [])],
            )
            if not updated.get("mealSlots") or reclassified == ["dessert"]:
                updated["mealSlots"] = reclassified
            valid_prev.append(updated)

    # 4. Aggressive multi-stage deduplication across full merged catalog
    merged, dedup_stats = deduplicate_recipes(
        [*curated_recipes, *valid_prev, *fresh_recipes]
    )

    # Hard safety invariant: 100% of ingredients on every recipe exist in Pantry taxonomy
    for r in merged:
        for ing in r.get("ingredients") or []:
            assert (
                ing.get("ingredientKey") in normalizer.profiles
            ), f"Non-pantry ingredient key slipped through: {ing.get('ingredientKey')}"

    # Stable deterministic ordering by quality + id for consistent sharding
    merged.sort(key=lambda r: (-quality_score(r), str(r["id"])))

    today_str = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d")
    generated_at = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    version = f"catalog_{today_str}_{len(merged)}"

    # 5. Write immutable content-hashed shards (for Android optional Full Offline mode)
    shards_meta: list[dict[str, Any]] = []
    total_shard_bytes = 0
    for idx in range(0, len(merged), shard_size):
        chunk = merged[idx : idx + shard_size]
        chunk_idx = idx // shard_size
        chunk_payload = json.dumps(
            {
                "schemaVersion": 2,
                "shardIndex": chunk_idx,
                "count": len(chunk),
                "recipes": chunk,
            },
            separators=(",", ":"),
        ).encode("utf-8")
        chunk_hash = hashlib.sha256(chunk_payload).hexdigest()
        short_hash = chunk_hash[:10]
        shard_id = f"chunk_{chunk_idx:03d}_{short_hash}"
        shard_rel = f"shards/{shard_id}.json.gz"
        gz_bytes = gzip.compress(chunk_payload, compresslevel=9)
        (out_dir / shard_rel).write_bytes(gz_bytes)
        total_shard_bytes += len(gz_bytes)
        shards_meta.append(
            {
                "id": shard_id,
                "index": chunk_idx,
                "url": f"{base_url.rstrip('/')}/{shard_rel}",
                "count": len(chunk),
                "sizeBytes": len(gz_bytes),
                "sha256": hashlib.sha256(gz_bytes).hexdigest(),
            }
        )

    # 6. Write lightweight core snapshot (`catalog_base.json.gz`, capped at 1,000 top recipes)
    #    for backwards compatibility with older app builds & fast lightweight warmup
    core_subset = merged[: min(len(merged), 1000)]
    base_gz = _write_gzip_json(
        out_dir / "catalog_base.json.gz",
        {
            "version": version,
            "generatedAt": generated_at,
            "count": len(core_subset),
            "recipes": core_subset,
        },
    )
    base_sha256 = hashlib.sha256(base_gz).hexdigest()

    # 7. Daily incremental delta against previous store
    delta_recipes = [
        r for r in merged if prev_fingerprints.get(str(r["id"])) != recipe_fingerprint(r)
    ]
    deltas_meta: list[dict[str, Any]] = []
    if prev_fingerprints and delta_recipes:
        delta_id = f"delta_{today_str}_{len(delta_recipes)}"
        delta_rel = f"deltas/{today_str}.json.gz"
        delta_gz = _write_gzip_json(
            out_dir / delta_rel,
            {
                "id": delta_id,
                "generatedAt": generated_at,
                "count": len(delta_recipes),
                "recipes": delta_recipes,
            },
        )
        deltas_meta.append(
            {
                "id": delta_id,
                "url": f"{base_url.rstrip('/')}/{delta_rel}",
                "count": len(delta_recipes),
                "sizeBytes": len(delta_gz),
                "sha256": hashlib.sha256(delta_gz).hexdigest(),
                "publishedAt": generated_at,
            }
        )

    # 8. Quota-safe D1 incremental delta SQL (Prod <= 3,500 recipes/run; Staging capped at 1,000 total)
    merged_by_id = {str(r["id"]): r for r in merged}
    merged_fp = {rid: recipe_fingerprint(r) for rid, r in merged_by_id.items()}

    # --- Prod D1 ---
    prod_synced: dict[str, str] = dict(state.get("d1ProdSyncedHashes") or {})
    prod_deletes = [rid for rid in prod_synced if rid not in merged_by_id][:500]
    prod_pending_upserts = [
        r for rid, r in merged_by_id.items() if prod_synced.get(rid) != merged_fp[rid]
    ][:d1_prod_max_recipes]
    _write_d1_delta_sql(
        prod_pending_upserts,
        prod_deletes,
        out_dir / "d1_delta_prod.sql",
        label="production",
    )
    for rid in prod_deletes:
        prod_synced.pop(rid, None)
    for r in prod_pending_upserts:
        rid = str(r["id"])
        prod_synced[rid] = merged_fp[rid]
    state["d1ProdSyncedHashes"] = prod_synced

    # --- Staging D1 (capped sample so prod gets almost all daily D1 write quota) ---
    staging_target = merged[: min(len(merged), d1_staging_max_total)]
    staging_by_id = {str(r["id"]): r for r in staging_target}
    staging_synced: dict[str, str] = dict(state.get("d1StagingSyncedHashes") or {})
    staging_deletes = [rid for rid in staging_synced if rid not in staging_by_id][:250]
    staging_upserts = [
        r
        for rid, r in staging_by_id.items()
        if staging_synced.get(rid) != merged_fp[rid]
    ][:400]
    _write_d1_delta_sql(
        staging_upserts,
        staging_deletes,
        out_dir / "d1_delta_staging.sql",
        label=f"staging sample cap={d1_staging_max_total}",
    )
    for rid in staging_deletes:
        staging_synced.pop(rid, None)
    for r in staging_upserts:
        rid = str(r["id"])
        staging_synced[rid] = merged_fp[rid]
    state["d1StagingSyncedHashes"] = staging_synced

    # 9. Missing ingredients report (JSON + Markdown)
    missing_bundle = _merge_missing_stats(state, tracker)
    (out_dir / "unmatched_ingredients_report.json").write_text(
        json.dumps(
            {
                "generatedAt": generated_at,
                "thisRun": missing_bundle["runReport"],
                "cumulative": missing_bundle["cumulativeReport"],
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    (out_dir / "unmatched_ingredients_report.md").write_text(
        missing_bundle["markdown"], encoding="utf-8"
    )

    # 10. Persist pipeline state & accumulated store for next resumable run
    _write_gzip_json(pipeline_dir / "crawl_state.json.gz", state)
    _write_gzip_json(
        pipeline_dir / "catalog_store.json.gz",
        {"version": version, "count": len(merged), "recipes": merged},
    )

    # 11. Popular tags summary + Manifest v2
    tag_counts: Counter[str] = Counter()
    source_counts: Counter[str] = Counter()
    for r in merged:
        source_counts[str(r.get("sourceName") or "Other")] += 1
        for t in r.get("tags") or []:
            tag_counts[str(t)] += 1

    manifest = {
        "schemaVersion": 2,
        "version": version,
        "generatedAt": generated_at,
        "totalRecipes": len(merged),
        "totalShardSizeBytes": total_shard_bytes,
        "shardCount": len(shards_meta),
        "shards": shards_meta,
        "base": {
            "url": f"{base_url.rstrip('/')}/catalog_base.json.gz",
            "count": len(core_subset),
            "sizeBytes": len(base_gz),
            "sha256": base_sha256,
        },
        "deltas": deltas_meta,
        "topTags": [
            {"tag": tag, "count": cnt} for tag, cnt in tag_counts.most_common(40)
        ],
        "stats": {
            "deduplication": dedup_stats.to_dict(),
            "d1ProdSyncedTotal": len(prod_synced),
            "d1ProdBatchUpserts": len(prod_pending_upserts),
            "d1StagingSyncedTotal": len(staging_synced),
            "activeSources": len(source_counts),
            "pantryIngredientCount": len(normalizer.profiles),
        },
    }
    (out_dir / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Stew Pot shared recipe catalog v2")
    parser.add_argument("--out-dir", type=Path, default=REPO_ROOT / "dist" / "catalog")
    parser.add_argument("--curated", type=Path, default=DEFAULT_CURATED_PATH)
    parser.add_argument("--sources", type=Path, default=DEFAULT_SOURCES_PATH)
    parser.add_argument("--taxonomy", type=Path, default=DEFAULT_TAXONOMY_PATH)
    parser.add_argument("--previous-store", type=Path, default=None)
    parser.add_argument("--previous-state", type=Path, default=None)
    parser.add_argument("--previous-base", type=Path, default=None, help="Deprecated alias for --previous-store")
    parser.add_argument("--base-url", default="https://stewpot.pages.dev/catalog")
    parser.add_argument("--offline-curated-only", action="store_true")
    parser.add_argument("--max-web-urls", type=int, default=2500)
    parser.add_argument("--wikibooks-pages", type=int, default=250)
    parser.add_argument("--shard-size", type=int, default=2500)
    parser.add_argument("--d1-prod-max-recipes", type=int, default=3500)
    parser.add_argument("--d1-staging-max-total", type=int, default=1000)
    args = parser.parse_args()

    prev_store = args.previous_store or args.previous_base
    manifest = build_catalog(
        out_dir=args.out_dir,
        curated_path=args.curated,
        sources_path=args.sources,
        taxonomy_path=args.taxonomy,
        previous_store_path=prev_store,
        previous_state_path=args.previous_state,
        base_url=args.base_url,
        offline_curated_only=args.offline_curated_only,
        max_web_urls=args.max_web_urls,
        wikibooks_pages=args.wikibooks_pages,
        shard_size=args.shard_size,
        d1_prod_max_recipes=args.d1_prod_max_recipes,
        d1_staging_max_total=args.d1_staging_max_total,
    )
    print(
        f"Built catalog {manifest['version']}: {manifest['totalRecipes']} recipes "
        f"across {manifest['shardCount']} shards ({manifest['totalShardSizeBytes'] / 1024:.1f} KB gzipped) | "
        f"D1 prod batch: +{manifest['stats']['d1ProdBatchUpserts']} "
        f"(total synced: {manifest['stats']['d1ProdSyncedTotal']})"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
