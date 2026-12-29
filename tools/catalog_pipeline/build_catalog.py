#!/usr/bin/env python3
"""
Stew Pot Shared Catalog Pipeline
================================
Builds the legally clean, deduplicated shared recipe catalog for Android, iOS,
and Web (stewpot.app) and outputs:
  - manifest.json                  (catalog version, checksum, delta index)
  - catalog_base.json.gz           (full gzipped snapshot for fast initial sync)
  - deltas/<YYYY-MM-DD>.json.gz    (tiny incremental delta since prior build)
  - d1_seed.sql                    (Cloudflare D1 + FTS5 upsert batch SQL)

Sourcing policy (copyright-safe for public distribution):
  1. Stew Pot's 200 curated in-house recipes (assets/recipes/standard_catalog.json)
  2. Open-licensed databases (TheMealDB open meal database)
  3. Optional factual index entries (title, ingredient list, factual nutrition,
     tags, concise cooking summary, and prominent link back to sourceUrl)
"""

from __future__ import annotations

import argparse
import concurrent.futures
import datetime as dt
import gzip
import hashlib
import json
import os
import re
import string
import sys
import urllib.request
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_CURATED_PATH = REPO_ROOT / "assets" / "recipes" / "standard_catalog.json"

UNIT_PATTERNS = [
    ("tbsp", r"\b(tablespoons?|tbsps?|tbs)\b"),
    ("tsp", r"\b(teaspoons?|tsps?)\b"),
    ("cup", r"\b(cups?)\b"),
    ("oz", r"\b(ounces?|oz)\b"),
    ("lb", r"\b(pounds?|lbs?)\b"),
    ("g", r"\b(grams?|g)\b"),
    ("kg", r"\b(kilograms?|kg)\b"),
    ("ml", r"\b(milliliters?|ml)\b"),
    ("l", r"\b(liters?|litres?)\b"),
    ("cloves", r"\b(cloves?)\b"),
    ("slices", r"\b(slices?)\b"),
    ("cans", r"\b(cans?)\b"),
    ("pinch", r"\b(pinch|pinches)\b"),
]

FRACTION_MAP = {
    "¼": 0.25,
    "½": 0.5,
    "¾": 0.75,
    "⅓": 0.333,
    "⅔": 0.667,
    "⅛": 0.125,
}


def slug_key(name: str) -> str:
    cleaned = re.sub(r"\([^)]*\)", " ", name.lower())
    cleaned = re.sub(r"[^a-z0-9]+", "_", cleaned).strip("_")
    return cleaned or "ingredient"


def clean_swap_language(text: str) -> str:
    if not text or "swap" not in text.lower():
        return text
    text = re.sub(r"\bswaps\b", "substitutions", text, flags=re.I)
    text = re.sub(r"\bswap\b", "substitution", text, flags=re.I)
    return text


def parse_measure(raw: str) -> tuple[float, str]:
    s = (raw or "").strip()
    if not s:
        return 1.0, "unit"
    for sym, val in FRACTION_MAP.items():
        if sym in s:
            s = s.replace(sym, f" {val} ")
    qty = 1.0
    m = re.match(r"^\s*(\d+)\s+(\d+)/(\d+)", s)
    if m:
        qty = float(m.group(1)) + float(m.group(2)) / max(1.0, float(m.group(3)))
        rest = s[m.end() :].strip()
    else:
        m = re.match(r"^\s*(\d+)/(\d+)", s)
        if m:
            qty = float(m.group(1)) / max(1.0, float(m.group(2)))
            rest = s[m.end() :].strip()
        else:
            m = re.match(r"^\s*(\d+(?:\.\d+)?)", s)
            if m:
                qty = float(m.group(1))
                rest = s[m.end() :].strip()
            else:
                rest = s

    unit = ""
    for canonical, pat in UNIT_PATTERNS:
        if re.search(pat, rest, flags=re.I):
            unit = canonical
            break
    if not unit:
        unit = rest[:18].strip() or "unit"
    return round(max(0.1, qty), 2), unit


def infer_meal_slots(title: str, category: str, tags: list[str]) -> list[str]:
    blob = f"{title} {category} {' '.join(tags)}".lower()
    slots: list[str] = []
    if any(w in blob for w in ["breakfast", "pancake", "omelet", "oat", "granola", "toast", "waffle", "porridge", "egg"]):
        slots.append("breakfast")
    if any(w in blob for w in ["salad", "sandwich", "wrap", "soup", "bowl", "lunch", "taco", "burger", "quesadilla"]):
        slots.append("lunch")
    if any(w in blob for w in ["snack", "dip", "hummus", "guacamole", "smoothie", "dessert", "cake", "cookie", "muffin", "starter", "side"]):
        slots.append("snack")
    if any(w in blob for w in ["dinner", "stew", "curry", "roast", "pasta", "chicken", "beef", "pork", "salmon", "fish", "seafood", "lamb", "chili", "stir"]):
        slots.append("dinner")
    if not slots:
        slots.append("dinner")
    return slots


def summarize_steps(raw_instructions: str) -> list[dict[str, Any]]:
    """Build concise, structured basic cooking steps."""
    lines = [
        re.sub(r"^\s*(?:step\s*)?\d+[\.\):\-]\s*", "", ln.strip(), flags=re.I)
        for ln in re.split(r"[\r\n]+", raw_instructions or "")
        if len(ln.strip()) > 12
    ]
    if len(lines) <= 1 and raw_instructions:
        sentences = [
            s.strip()
            for s in re.split(r"(?<=[.!?])\s+", raw_instructions.strip())
            if len(s.strip()) > 12
        ]
        lines = sentences

    steps: list[dict[str, Any]] = []
    # Group into up to 6 concise cooking steps for in-app step-by-step mode
    if len(lines) > 6:
        chunk_size = max(1, (len(lines) + 5) // 6)
        grouped = [
            " ".join(lines[i : i + chunk_size])
            for i in range(0, len(lines), chunk_size)
        ][:6]
    else:
        grouped = lines[:6]

    for idx, text in enumerate(grouped, 1):
        clean_text = clean_swap_language(text).strip()
        if len(clean_text) > 280:
            clean_text = clean_text[:277].rsplit(" ", 1)[0] + "..."
        steps.append(
            {
                "stepNumber": idx,
                "title": f"Step {idx}",
                "instruction": clean_text,
            }
        )

    if not steps:
        steps.append(
            {
                "stepNumber": 1,
                "title": "Prepare & Cook",
                "instruction": "Prepare ingredients and cook according to the linked source recipe.",
            }
        )
    return steps


def fetch_themealdb_recipes(timeout: int = 12) -> list[dict[str, Any]]:
    """Fetch open-licensed recipes from TheMealDB public API."""

    def fetch_letter(ch: str) -> list[dict[str, Any]]:
        url = f"https://www.themealdb.com/api/json/v1/1/search.php?f={ch}"
        try:
            req = urllib.request.Request(
                url, headers={"User-Agent": "StewPotCatalogPipeline/1.0 (+https://stewpot.app)"}
            )
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            return data.get("meals") or []
        except Exception:
            return []

    raw_meals: list[dict[str, Any]] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
        for batch in ex.map(fetch_letter, string.ascii_lowercase):
            raw_meals.extend(batch)

    recipes: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    now_iso = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    for m in raw_meals:
        mid = str(m.get("idMeal") or "").strip()
        title = (m.get("strMeal") or "").strip()
        if not mid or not title or mid in seen_ids:
            continue
        seen_ids.add(mid)

        ingredients: list[dict[str, Any]] = []
        for idx in range(1, 21):
            ing_name = (m.get(f"strIngredient{idx}") or "").strip()
            measure = (m.get(f"strMeasure{idx}") or "").strip()
            if not ing_name:
                continue
            qty, unit = parse_measure(measure)
            ingredients.append(
                {
                    "ingredientKey": slug_key(ing_name),
                    "name": ing_name,
                    "quantity": qty,
                    "unit": unit,
                    "note": "",
                    "optional": False,
                }
            )
        if not ingredients:
            continue

        category = (m.get("strCategory") or "").strip()
        area = (m.get("strArea") or "").strip()
        raw_tags = [
            t.strip()
            for t in (m.get("strTags") or "").split(",")
            if t.strip()
        ]
        tags = []
        for candidate in [area, category, *raw_tags]:
            if candidate and candidate not in tags and "swap" not in candidate.lower():
                tags.append(candidate)
        tags = tags[:5]

        source_url = (m.get("strSource") or "").strip()
        if not source_url.startswith("http"):
            source_url = f"https://www.themealdb.com/meal/{mid}"
        image_url = (m.get("strMealThumb") or "").strip()

        recipes.append(
            {
                "id": f"tmdb_{mid}",
                "title": clean_swap_language(title),
                "description": clean_swap_language(
                    f"{area} {category} recipe." if area and category else f"{category or 'Home-cooked'} recipe."
                ).strip(),
                "mealSlots": infer_meal_slots(title, category, tags),
                "servings": 4,
                "prepMinutes": 15,
                "cookMinutes": 30,
                "ingredients": ingredients,
                "requiredEquipmentIds": ["skillet", "knife_board"],
                "steps": summarize_steps(m.get("strInstructions") or ""),
                # App calculates accurate 42-nutrient totals from ingredients when zero
                "nutritionPerServing": {
                    "calories": 0,
                    "proteinGrams": 0,
                    "carbsGrams": 0,
                    "fatGrams": 0,
                },
                "useCalculatedNutrition": True,
                "sourceName": "TheMealDB",
                "sourceUrl": source_url,
                "imageUrl": image_url if image_url.startswith("http") else None,
                "tags": tags,
                "isUserCreated": False,
                "createdAt": now_iso,
            }
        )
    return recipes


def normalize_recipe(r: dict[str, Any]) -> dict[str, Any]:
    out = dict(r)
    out["title"] = clean_swap_language(str(out.get("title") or "").strip())
    out["description"] = clean_swap_language(str(out.get("description") or "").strip())
    if not out.get("mealSlots"):
        out["mealSlots"] = infer_meal_slots(
            out["title"], "", [str(t) for t in out.get("tags") or []]
        )
    out["tags"] = [
        t for t in (out.get("tags") or []) if isinstance(t, str) and "swap" not in t.lower()
    ]
    return out


def recipe_fingerprint(r: dict[str, Any]) -> str:
    canonical = json.dumps(r, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()[:16]


def sql_escape(val: str) -> str:
    return val.replace("'", "''")


def write_d1_seed_sql(recipes: list[dict[str, Any]], out_path: Path) -> None:
    lines = [
        "-- Auto-generated Stew Pot shared catalog seed for Cloudflare D1",
        f"-- Recipes: {len(recipes)}",
        "",
    ]
    for r in recipes:
        rid = sql_escape(str(r["id"]))
        title = sql_escape(str(r["title"]))
        desc = sql_escape(str(r.get("description") or ""))
        source_name = sql_escape(str(r.get("sourceName") or "Stew Pot"))
        source_url = sql_escape(str(r.get("sourceUrl") or ""))
        image_url = sql_escape(str(r.get("imageUrl") or ""))
        tags_text = sql_escape(" ".join(r.get("tags") or []))
        ing_text = sql_escape(
            " ".join(i.get("name", "") for i in (r.get("ingredients") or []))
        )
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
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def build_catalog(
    out_dir: Path,
    curated_path: Path,
    include_themealdb: bool,
    previous_base_path: Path | None,
    base_url: str,
) -> dict[str, Any]:
    out_dir.mkdir(parents=True, exist_ok=True)
    deltas_dir = out_dir / "deltas"
    deltas_dir.mkdir(parents=True, exist_ok=True)

    # 1. Load Stew Pot curated catalog
    curated_data = json.loads(curated_path.read_text(encoding="utf-8"))
    curated_recipes = [normalize_recipe(r) for r in curated_data.get("recipes", [])]

    # 2. Load open-licensed TheMealDB recipes
    open_recipes = fetch_themealdb_recipes() if include_themealdb else []

    # 3. Merge & deduplicate (curated recipes always take priority)
    merged: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    seen_titles: set[str] = set()

    for r in [*curated_recipes, *open_recipes]:
        rid = str(r.get("id") or "").strip()
        norm_title = re.sub(r"[^a-z0-9]+", " ", r["title"].lower()).strip()
        if not rid or not norm_title or rid in seen_ids or norm_title in seen_titles:
            continue
        seen_ids.add(rid)
        seen_titles.add(norm_title)
        merged.append(r)

    today_str = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d")
    generated_at = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    version = f"catalog_{today_str}_{len(merged)}"

    # 4. Write compressed base snapshot
    base_payload = json.dumps(
        {
            "version": version,
            "generatedAt": generated_at,
            "count": len(merged),
            "recipes": merged,
        },
        separators=(",", ":"),
    ).encode("utf-8")
    base_gz_bytes = gzip.compress(base_payload, compresslevel=9)
    base_file = out_dir / "catalog_base.json.gz"
    base_file.write_bytes(base_gz_bytes)
    base_sha256 = hashlib.sha256(base_gz_bytes).hexdigest()

    # 5. Compute incremental delta against previous snapshot (if provided)
    prev_fingerprints: dict[str, str] = {}
    if previous_base_path and previous_base_path.exists():
        raw_prev = previous_base_path.read_bytes()
        if previous_base_path.suffix == ".gz":
            raw_prev = gzip.decompress(raw_prev)
        prev_json = json.loads(raw_prev.decode("utf-8"))
        for pr in prev_json.get("recipes", []):
            prev_fingerprints[str(pr["id"])] = recipe_fingerprint(pr)

    delta_recipes = [
        r for r in merged if prev_fingerprints.get(str(r["id"])) != recipe_fingerprint(r)
    ]

    deltas_meta: list[dict[str, Any]] = []
    if prev_fingerprints and delta_recipes:
        delta_id = f"delta_{today_str}"
        delta_rel = f"deltas/{today_str}.json.gz"
        delta_payload = json.dumps(
            {
                "id": delta_id,
                "generatedAt": generated_at,
                "count": len(delta_recipes),
                "recipes": delta_recipes,
            },
            separators=(",", ":"),
        ).encode("utf-8")
        delta_gz = gzip.compress(delta_payload, compresslevel=9)
        (out_dir / delta_rel).write_bytes(delta_gz)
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

    # 6. Write manifest.json
    manifest = {
        "schemaVersion": 1,
        "version": version,
        "generatedAt": generated_at,
        "totalRecipes": len(merged),
        "base": {
            "url": f"{base_url.rstrip('/')}/catalog_base.json.gz",
            "count": len(merged),
            "sizeBytes": len(base_gz_bytes),
            "sha256": base_sha256,
        },
        "deltas": deltas_meta,
    }
    (out_dir / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )

    # 7. Write Cloudflare D1 seed SQL
    write_d1_seed_sql(merged, out_dir / "d1_seed.sql")

    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Stew Pot shared recipe catalog")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=REPO_ROOT / "dist" / "catalog",
        help="Output directory for manifest, gzipped snapshot, deltas & D1 SQL",
    )
    parser.add_argument(
        "--curated",
        type=Path,
        default=DEFAULT_CURATED_PATH,
        help="Path to bundled curated recipes JSON",
    )
    parser.add_argument(
        "--previous-base",
        type=Path,
        default=None,
        help="Optional previous catalog_base.json.gz to generate an incremental delta",
    )
    parser.add_argument(
        "--base-url",
        default="https://catalog.stewpot.app",
        help="Public CDN base URL for manifest links",
    )
    parser.add_argument(
        "--offline-curated-only",
        action="store_true",
        help="Skip online TheMealDB fetch (for offline tests)",
    )
    args = parser.parse_args()

    manifest = build_catalog(
        out_dir=args.out_dir,
        curated_path=args.curated,
        include_themealdb=not args.offline_curated_only,
        previous_base_path=args.previous_base,
        base_url=args.base_url,
    )
    print(
        f"Built shared catalog {manifest['version']}: "
        f"{manifest['totalRecipes']} recipes "
        f"({manifest['base']['sizeBytes'] / 1024:.1f} KB gzipped)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
