#!/usr/bin/env python3
"""
Aggressive Multi-Stage Recipe Deduplicator & Quality Scorer
===========================================================
Eliminates duplicates across tens of thousands of recipes from 84+ sites
without O(N^2) blowup, using:
  1. Canonical URL normalization
  2. Normalized title signature (strips buzzwords, times, punctuation, plurals)
  3. Core-ingredient inverted index + Jaccard similarity clustering
  4. Deterministic priority & completeness quality tie-breaker
"""

from __future__ import annotations

import re
from collections import defaultdict
from dataclasses import dataclass
from typing import Any
from urllib.parse import urlparse

TITLE_FILLER_WORDS = {
    "the", "best", "ever", "easy", "easiest", "simple", "simplest", "quick",
    "fast", "homemade", "ultimate", "classic", "perfect", "delicious",
    "amazing", "awesome", "favorite", "favourite", "healthy", "skinny",
    "light", "creamy", "crispy", "crunchy", "tender", "juicy", "flavorful",
    "flavourful", "authentic", "traditional", "restaurant", "style", "copycat",
    "recipe", "recipes", "dish", "meal", "weeknight", "everyday", "family",
    "friendly", "crowd", "pleasing", "super", "really", "very", "truly",
    "incredible", "mouthwatering", "scrumptious", "yummy", "tasty", "fresh",
    "minute", "minutes", "min", "mins", "hour", "hours", "one", "pot", "pan",
    "sheet", "skillet", "bowl", "instant", "slow", "cooker", "crockpot",
    "air", "fryer", "oven", "baked", "roasted", "from", "scratch", "with",
    "and", "in", "of", "for", "to", "a", "an", "my", "our", "grandma",
    "grandmas", "mom", "moms", "world", "famous", "award", "winning",
}

UNIVERSAL_STAPLES = {
    "kosher_salt", "sea_salt", "black_pepper", "olive_oil", "vegetable_oil",
    "butter", "water", "garlic", "onion", "all_purpose_flour", "sugar",
}


def canonicalize_url(raw_url: str | None) -> str:
    if not raw_url:
        return ""
    s = raw_url.strip()
    if not s:
        return ""
    try:
        parsed = urlparse(s)
        host = (parsed.netloc or "").lower()
        if host.startswith("www."):
            host = host[4:]
        path = re.sub(r"/amp/?$", "", (parsed.path or "").rstrip("/"))
        return f"{host}{path}".lower()
    except Exception:
        return s.lower().rstrip("/")


def _singularize(tok: str) -> str:
    if len(tok) <= 3:
        return tok
    if tok.endswith("ies") and len(tok) > 4:
        return tok[:-3] + "y"
    if tok.endswith("oes") and len(tok) > 4:
        return tok[:-2]
    if tok.endswith("s") and not tok.endswith(("ss", "us", "is")):
        return tok[:-1]
    return tok


def normalize_title_tokens(title: str) -> list[str]:
    lower = (title or "").lower()
    # Remove numbers/durations like "20-minute", "5 ingredient"
    lower = re.sub(r"\b\d+\s*(?:-|\s)?(?:minute|min|ingredient|step|way)s?\b", " ", lower)
    lower = re.sub(r"[^a-z\s]", " ", lower)
    tokens = [
        _singularize(t)
        for t in lower.split()
        if len(t) >= 2 and t not in TITLE_FILLER_WORDS
    ]
    return tokens


def title_signature(title: str) -> str:
    tokens = sorted(set(normalize_title_tokens(title)))
    return " ".join(tokens)


def core_ingredient_keys(recipe: dict[str, Any]) -> set[str]:
    all_keys = {
        str(i.get("ingredientKey") or "").strip()
        for i in (recipe.get("ingredients") or [])
        if i.get("ingredientKey")
    }
    core = all_keys - UNIVERSAL_STAPLES
    return core if len(core) >= 2 else all_keys


def jaccard(a: set[str], b: set[str]) -> float:
    if not a or not b:
        return 0.0
    inter = len(a & b)
    if inter == 0:
        return 0.0
    return inter / len(a | b)


def source_tier(recipe: dict[str, Any]) -> int:
    """
    3 = Stew Pot Curated in-house
    2 = Open-licensed / public-domain (USDA, Wikibooks, TheMealDB)
    1 = Crawled web factual index
    """
    rid = str(recipe.get("id") or "")
    src = str(recipe.get("sourceName") or "").lower()
    if (
        rid.startswith(("rec_", "staple_", "std_", "curated_", "r_"))
        or src == "stew pot"
    ):
        return 3
    if (
        rid.startswith(("tmdb_", "usda_", "wikibooks_"))
        or "themealdb" in src
        or "usda" in src
        or "myplate" in src
        or "wikibooks" in src
    ):
        return 2
    return 1


def quality_score(recipe: dict[str, Any]) -> float:
    """Higher score wins tie-breaks during deduplication."""
    score = float(source_tier(recipe)) * 1000.0
    img = str(recipe.get("imageUrl") or "")
    if img.startswith("http"):
        score += 25.0
    nut = recipe.get("nutritionPerServing") or {}
    if float(nut.get("calories") or 0) > 0 and not recipe.get("useCalculatedNutrition"):
        score += 20.0
    total_min = int(recipe.get("prepMinutes") or 0) + int(recipe.get("cookMinutes") or 0)
    if 3 <= total_min <= 480:
        score += 15.0
    ings = recipe.get("ingredients") or []
    if 3 <= len(ings) <= 22:
        score += 15.0
    steps = recipe.get("steps") or []
    if len(steps) >= 2:
        score += 10.0
    tags = recipe.get("tags") or []
    score += min(10.0, len(tags) * 2.0)
    return score


@dataclass
class DedupStats:
    input_count: int = 0
    output_count: int = 0
    dropped_by_url: int = 0
    dropped_by_title: int = 0
    dropped_by_ingredient_cluster: int = 0

    def to_dict(self) -> dict[str, int]:
        return {
            "inputCount": self.input_count,
            "outputCount": self.output_count,
            "droppedByUrl": self.dropped_by_url,
            "droppedByTitle": self.dropped_by_title,
            "droppedByIngredientCluster": self.dropped_by_ingredient_cluster,
            "totalDropped": self.input_count - self.output_count,
        }


def deduplicate_recipes(recipes: list[dict[str, Any]]) -> tuple[list[dict[str, Any]], DedupStats]:
    """
    Aggressively deduplicates a recipe collection while preserving the
    highest-quality version of every distinct dish.
    """
    stats = DedupStats(input_count=len(recipes))

    # Sort descending by quality so winners enter the index first
    ranked = sorted(recipes, key=quality_score, reverse=True)

    kept: list[dict[str, Any]] = []
    kept_core_ings: list[set[str]] = []
    kept_title_toks: list[set[str]] = []

    seen_ids: set[str] = set()
    seen_urls: set[str] = set()
    title_sig_to_indices: dict[str, list[int]] = defaultdict(list)
    ing_to_indices: dict[str, list[int]] = defaultdict(list)

    for r in ranked:
        rid = str(r.get("id") or "").strip()
        if not rid or rid in seen_ids:
            stats.dropped_by_url += 1
            continue

        # Stage 1: Canonical URL dedup
        canon_url = canonicalize_url(r.get("sourceUrl"))
        if canon_url and canon_url in seen_urls:
            stats.dropped_by_url += 1
            continue

        t_tokens = set(normalize_title_tokens(str(r.get("title") or "")))
        t_sig = " ".join(sorted(t_tokens))
        if not t_sig:
            stats.dropped_by_title += 1
            continue

        c_ings = core_ingredient_keys(r)

        # Stage 2: Exact normalized title signature dedup
        # Collapse if same title signature AND ingredient Jaccard >= 0.45
        # (protects distinct variants like "Vegan Chili" vs "Beef Chili")
        dup_by_title = False
        for idx in title_sig_to_indices.get(t_sig, []):
            if jaccard(c_ings, kept_core_ings[idx]) >= 0.45 or not c_ings:
                dup_by_title = True
                break
        if dup_by_title:
            stats.dropped_by_title += 1
            continue

        # Stage 3: Near-duplicate ingredient + title clustering via inverted index
        # Only inspect candidates sharing at least 3 core ingredients (fast at 100K+ scale)
        dup_by_cluster = False
        if len(c_ings) >= 3:
            overlap_counts: dict[int, int] = defaultdict(int)
            # Pick up to 6 rarest/longest ingredient keys to bound candidate lookup
            probe_keys = sorted(c_ings, key=lambda k: len(ing_to_indices.get(k, [])))[:6]
            for key in probe_keys:
                for cand_idx in ing_to_indices.get(key, []):
                    overlap_counts[cand_idx] += 1

            for cand_idx, shared in overlap_counts.items():
                if shared < 2:
                    continue
                ing_sim = jaccard(c_ings, kept_core_ings[cand_idx])
                if ing_sim >= 0.85:
                    title_sim = jaccard(t_tokens, kept_title_toks[cand_idx])
                    if title_sim >= 0.50:
                        dup_by_cluster = True
                        break
                elif ing_sim >= 0.72:
                    title_sim = jaccard(t_tokens, kept_title_toks[cand_idx])
                    if title_sim >= 0.75:
                        dup_by_cluster = True
                        break

        if dup_by_cluster:
            stats.dropped_by_ingredient_cluster += 1
            continue

        # Keep this recipe and register in indexes
        new_idx = len(kept)
        kept.append(r)
        kept_core_ings.append(c_ings)
        kept_title_toks.append(t_tokens)
        seen_ids.add(rid)
        if canon_url:
            seen_urls.add(canon_url)
        title_sig_to_indices[t_sig].append(new_idx)
        for key in c_ings:
            # Cap posting list scan size for ultra-common ingredients to keep O(1) speed
            if len(ing_to_indices[key]) < 4000:
                ing_to_indices[key].append(new_idx)

    stats.output_count = len(kept)
    return kept, stats
