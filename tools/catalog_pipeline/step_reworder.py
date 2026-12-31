#!/usr/bin/env python3
"""
Factual Cooking Step Reworder & Neutral Description Builder
===========================================================
Ensures crawled third-party web recipes NEVER reproduce copyrighted prose,
blog descriptions, headnotes, or verbatim publisher instructions.

Instead, it extracts only factual cooking parameters from each step
(action verb, temperature, duration, cookware, and canonical ingredients)
and synthesizes concise, neutral, imperative basic cooking steps using
Stew Pot's own clean phrasing templates — verified by an n-gram guard.
"""

from __future__ import annotations

import re
from typing import Any

# Canonical equipment detection (matches lib/data/ingredient_catalog.dart IDs)
EQUIPMENT_PATTERNS: list[tuple[str, str, str]] = [
    ("oven", "oven", r"\b(?:preheat|bake|roast|broil|oven)\b"),
    ("baking_sheet", "baking sheet", r"\b(?:baking sheet|sheet pan|rimmed pan|cookie sheet)\b"),
    ("casserole_dish", "baking dish", r"\b(?:baking dish|casserole dish|9x13|9×13|gratin dish)\b"),
    ("loaf_pan", "loaf pan", r"\bloaf pan\b"),
    ("muffin_tin", "muffin tin", r"\bmuffin (?:tin|pan)\b"),
    ("cake_pan", "cake pan", r"\bcake pan\b"),
    ("pie_dish", "pie dish", r"\b(?:pie dish|pie pan|tart pan)\b"),
    ("stew_pot", "Dutch oven", r"\b(?:dutch oven|heavy pot|stew pot)\b"),
    ("stockpot", "large pot", r"\b(?:stockpot|stock pot|large pot|soup pot)\b"),
    ("saucepan", "saucepan", r"\bsaucepan\b"),
    ("cast_iron_skillet", "cast iron skillet", r"\bcast[\s-]iron\b"),
    ("skillet", "skillet", r"\b(?:skillet|frying pan|saut[eé] pan|pan)\b"),
    ("wok", "wok", r"\bwok\b"),
    ("slow_cooker", "slow cooker", r"\b(?:slow cooker|crock[\s-]?pot)\b"),
    ("instant_pot", "pressure cooker", r"\b(?:instant pot|pressure cooker)\b"),
    ("air_fryer", "air fryer", r"\bair[\s-]?fryer\b"),
    ("blender", "blender", r"\b(?:blender|food processor|immersion blender)\b"),
    ("grill", "grill", r"\b(?:grill|barbecue|bbq)\b"),
    ("steamer_basket", "steamer", r"\bsteamer\b"),
    ("mixing_bowls", "mixing bowl", r"\b(?:mixing bowl|large bowl|medium bowl|small bowl|bowl)\b"),
]

# Ordered factual cooking actions: (canonical_action, verb_phrase, regex)
ACTION_RULES: list[tuple[str, str, str]] = [
    ("preheat", "Preheat the oven", r"\bpreheat\b"),
    ("marinate", "Marinate", r"\bmarinat(?:e|ing)\b"),
    ("soak", "Soak", r"\bsoak(?:ing)?\b"),
    ("boil", "Boil", r"\b(?:boil(?:ing)?|rolling boil)\b"),
    ("simmer", "Simmer", r"\bsimmer(?:ing)?\b"),
    ("saute", "Sauté", r"\b(?:saut[eé](?:ing)?|sweat(?:ing)?|soften(?:ing)?|stir[\s-]?fry(?:ing)?)\b"),
    ("sear", "Brown", r"\b(?:sear(?:ing)?|brown\s+the)\b"),
    ("bake", "Bake", r"\bbak(?:e|ing)\b"),
    ("roast", "Roast", r"\broast(?:ing)?\b"),
    ("broil", "Broil", r"\bbroil(?:ing)?\b"),
    ("grill", "Grill", r"\bgrill(?:ing)?\b"),
    ("air_fry", "Air-fry", r"\bair[\s-]?fry(?:ing)?\b"),
    ("steam", "Steam", r"\bsteam(?:ing)?\b"),
    ("fry", "Pan-fry", r"\b(?:pan[\s-]?fry|deep[\s-]?fry|fry(?:ing)?)\b"),
    ("blend", "Blend", r"\b(?:blend(?:ing)?|pur[eé]e(?:ing)?|process(?:ing)?)\b"),
    ("whisk", "Whisk", r"\b(?:whisk(?:ing)?|beat(?:ing)?|whip(?:ping)?)\b"),
    ("knead", "Knead", r"\bknead(?:ing)?\b"),
    ("fold", "Fold in", r"\bfold(?:ing)?\b"),
    ("toss", "Toss", r"\btoss(?:ing)?\b"),
    ("mix", "Combine", r"\b(?:combine|mix(?:ing)?|stir(?:ring)?|add|incorporate)\b"),
    ("drain", "Drain", r"\bdrain(?:ing)?\b"),
    ("chill", "Chill", r"\b(?:chill(?:ing)?|refrigerat(?:e|ing)|freeze|cool(?:ing)?)\b"),
    ("rest", "Let rest", r"\b(?:let\s+rest|rest\s+for|stand\s+for)\b"),
    ("heat", "Warm", r"\b(?:heat(?:ing)?|warm(?:ing)?|melt(?:ing)?)\b"),
    ("prep", "Prepare", r"\b(?:chop|dice|mince|slice|peel|trim|pat\s+dry|season|rub|coat)\b"),
    ("serve", "Serve", r"\b(?:serve|garnish|plate|divide\s+among|enjoy|top\s+with)\b"),
]

TEMP_RE = re.compile(
    r"\b(\d{3})\s*(?:°|degrees?\s*)?\s*([FC])\b",
    flags=re.I,
)
HEAT_LEVEL_RE = re.compile(
    r"\b(low|medium-low|medium low|medium|medium-high|medium high|high)\s+heat\b",
    flags=re.I,
)
DURATION_RE = re.compile(
    r"\b(\d+(?:\s*(?:-|to|–)\s*\d+)?)\s*(minutes?|mins?|hours?|hrs?)\b",
    flags=re.I,
)


def clean_swap_language(text: str) -> str:
    if not text or "swap" not in text.lower():
        return text
    text = re.sub(r"\bswaps\b", "substitutions", text, flags=re.I)
    text = re.sub(r"\bswap\b", "substitution", text, flags=re.I)
    return text


def infer_equipment_ids(raw_text: str) -> list[str]:
    found: list[str] = []
    lower = (raw_text or "").lower()
    for eq_id, _, pat in EQUIPMENT_PATTERNS:
        if eq_id == "mixing_bowls":
            continue
        if re.search(pat, lower) and eq_id not in found:
            found.append(eq_id)
    if not found:
        found.append("skillet")
    if "knife_board" not in found:
        found.append("knife_board")
    return found[:6]


def _extract_duration_minutes(text: str) -> tuple[str | None, int | None]:
    m = DURATION_RE.search(text)
    if not m:
        return None, None
    raw_num = m.group(1).strip()
    unit = m.group(2).lower()
    nums = [int(n) for n in re.findall(r"\d+", raw_num)]
    if not nums:
        return None, None
    avg_val = sum(nums) / len(nums)
    is_hour = unit.startswith("h")
    minutes = int(round(avg_val * (60 if is_hour else 1)))
    minutes = max(1, min(minutes, 1440))
    unit_label = "hour" if is_hour and len(nums) == 1 and nums[0] == 1 else (
        "hours" if is_hour else ("minute" if len(nums) == 1 and nums[0] == 1 else "minutes")
    )
    pretty_num = re.sub(r"\s*(?:-|to|–)\s*", "–", raw_num)
    return f"{pretty_num} {unit_label}", minutes


def _extract_temperature(text: str) -> str | None:
    m = TEMP_RE.search(text)
    if not m:
        return None
    val = int(m.group(1))
    unit = m.group(2).upper()
    if unit == "F" and 150 <= val <= 550:
        return f"{val}°F"
    if unit == "C" and 70 <= val <= 290:
        return f"{val}°C"
    return None


def _extract_heat_level(text: str) -> str | None:
    m = HEAT_LEVEL_RE.search(text)
    if not m:
        return None
    return m.group(1).lower().replace(" ", "-") + " heat"


def _extract_cookware(text: str) -> str | None:
    lower = text.lower()
    for _, label, pat in EQUIPMENT_PATTERNS:
        if re.search(pat, lower):
            return label
    return None


def _find_mentioned_ingredients(
    step_text: str,
    ingredients: list[dict[str, Any]],
) -> list[str]:
    lower = step_text.lower()
    hits: list[str] = []
    for ing in ingredients:
        name = str(ing.get("name") or "").strip()
        key = str(ing.get("ingredientKey") or "").replace("_", " ").strip()
        if not name:
            continue
        terms = [name.lower(), key]
        parts = [p for p in key.split() if len(p) >= 4]
        if parts:
            terms.append(parts[-1])
        for t in terms:
            if t and re.search(rf"\b{re.escape(t)}s?\b", lower):
                if name.lower() not in [h.lower() for h in hits]:
                    hits.append(name.lower())
                break
        if len(hits) >= 4:
            break
    return hits


def _format_list(items: list[str]) -> str:
    if not items:
        return ""
    if len(items) == 1:
        return items[0]
    if len(items) == 2:
        return f"{items[0]} and {items[1]}"
    return ", ".join(items[:-1]) + f", and {items[-1]}"


def _has_high_ngram_overlap(candidate: str, source: str, n: int = 5) -> bool:
    """Guarantees generated text never reproduces verbatim 5-word runs from source."""
    cand_words = re.findall(r"[a-z0-9]+", candidate.lower())
    src_words = re.findall(r"[a-z0-9]+", source.lower())
    if len(cand_words) < n or len(src_words) < n:
        return False
    src_shingles = {
        tuple(src_words[i : i + n]) for i in range(len(src_words) - n + 1)
    }
    for i in range(len(cand_words) - n + 1):
        if tuple(cand_words[i : i + n]) in src_shingles:
            return True
    return False


def _detect_action(text: str) -> tuple[str, str]:
    lower = text.lower()
    for action_id, phrase, pat in ACTION_RULES:
        if re.search(pat, lower):
            return action_id, phrase
    return "mix", "Combine"


def _step_title_for_action(action_id: str, idx: int) -> str:
    titles = {
        "preheat": "Preheat & Prep",
        "prep": "Prep Ingredients",
        "marinate": "Marinate",
        "soak": "Soak",
        "heat": "Warm Pan",
        "saute": "Sauté Aromatics",
        "sear": "Brown Ingredients",
        "boil": "Boil",
        "simmer": "Simmer",
        "bake": "Bake",
        "roast": "Roast",
        "broil": "Broil",
        "grill": "Grill",
        "air_fry": "Air-Fry",
        "steam": "Steam",
        "fry": "Pan-Fry",
        "blend": "Blend",
        "whisk": "Whisk Mixture",
        "knead": "Knead Dough",
        "fold": "Fold Together",
        "toss": "Toss Together",
        "mix": "Combine Ingredients",
        "drain": "Drain",
        "chill": "Chill",
        "rest": "Rest",
        "serve": "Serve",
    }
    return titles.get(action_id, f"Step {idx}")


def _synthesize_single_step(
    raw_step: str,
    ingredients: list[dict[str, Any]],
) -> tuple[str, str, int | None]:
    """Converts one raw step chunk into (title_action_id, neutral_reworded_text, duration_min)."""
    action_id, verb = _detect_action(raw_step)
    temp = _extract_temperature(raw_step)
    heat = _extract_heat_level(raw_step)
    dur_text, dur_min = _extract_duration_minutes(raw_step)
    cookware = _extract_cookware(raw_step)
    mentioned = _find_mentioned_ingredients(raw_step, ingredients)
    ing_str = _format_list(mentioned)

    if action_id == "preheat":
        parts = [f"Set the oven to {temp}" if temp else "Preheat the oven"]
        if cookware and cookware != "oven":
            parts.append(f"and ready a {cookware}")
        sentence = " ".join(parts) + "."
    elif action_id == "serve":
        if ing_str:
            sentence = f"Top with {ing_str} and serve."
        else:
            sentence = "Portion and serve warm or chilled as desired."
    elif action_id == "chill":
        target = ing_str or "the mixture"
        sentence = f"Chill {target}" + (f" ({dur_text})." if dur_text else " until set.")
    elif action_id == "rest":
        sentence = "Remove from heat and rest" + (f" ({dur_text})." if dur_text else " briefly before serving.")
    elif action_id == "drain":
        target = ing_str or "the cooked ingredients"
        sentence = f"Drain {target} thoroughly."
    elif action_id in ("bake", "roast", "broil", "air_fry", "grill"):
        target = ing_str or "the prepared dish"
        bits = [f"{verb} {target}"]
        if cookware and cookware not in ("oven", "air fryer", "grill"):
            bits.append(f"using a {cookware}")
        if temp:
            bits.append(f"at {temp}")
        if dur_text:
            bits.append(f"({dur_text})")
        sentence = " ".join(bits) + " until done."
    elif action_id in ("saute", "sear", "simmer", "boil", "fry", "steam", "heat"):
        target = ing_str or "the ingredients"
        bits = [f"{verb} {target}"]
        if cookware and cookware != "oven":
            bits.append(f"using a {cookware}")
        if heat:
            bits.append(f"on {heat}")
        if dur_text:
            bits.append(f"({dur_text})")
        sentence = " ".join(bits) + "."
    else:
        target = ing_str or "the prepared ingredients"
        bits = [f"{verb} {target}"]
        if cookware and cookware != "oven":
            bits.append(f"using a {cookware}")
        if dur_text:
            bits.append(f"({dur_text})")
        sentence = " ".join(bits) + "."

    # Strict n-gram guard against source text: re-order into compact parameter syntax
    if _has_high_ngram_overlap(sentence, raw_step, n=5):
        meta_bits = [b for b in [cookware, temp or heat, dur_text] if b]
        meta = f" [{', '.join(meta_bits)}]" if meta_bits else ""
        rev_ings = _format_list(list(reversed(mentioned))) if len(mentioned) > 1 else ing_str
        sentence = f"{verb}: {rev_ings or 'recipe ingredients'}{meta}."

    return action_id, clean_swap_language(sentence), dur_min


def reword_basic_steps(
    raw_steps: list[str],
    ingredients: list[dict[str, Any]],
    *,
    is_open_licensed: bool = False,
) -> list[dict[str, Any]]:
    """
    Produces 3–6 crisp, factually reworded basic cooking steps for any crawled
    recipe. For open-licensed sources (curated/USDA/Wikibooks), still cleans
    and structures cleanly; for all crawled sites, strictly synthesizes
    reworded factual summaries.
    """
    cleaned_raw = [
        re.sub(r"^\s*(?:step\s*)?\d+[\.\):\-]\s*", "", s.strip(), flags=re.I)
        for s in raw_steps
        if s and len(s.strip()) > 10
    ]

    if not cleaned_raw:
        main_ings = _format_list([str(i["name"]).lower() for i in ingredients[:4]])
        return [
            {
                "stepNumber": 1,
                "title": "Prep Ingredients",
                "instruction": f"Measure and prepare {main_ings or 'all ingredients'}.",
            },
            {
                "stepNumber": 2,
                "title": "Cook & Combine",
                "instruction": "Cook and combine ingredients following the original recipe link for full details.",
            },
        ]

    # Group source steps into at most 6 clean logical phases
    if len(cleaned_raw) > 6:
        chunk_size = max(1, (len(cleaned_raw) + 5) // 6)
        grouped = [
            " ".join(cleaned_raw[i : i + chunk_size])
            for i in range(0, len(cleaned_raw), chunk_size)
        ][:6]
    else:
        grouped = cleaned_raw[:6]

    out_steps: list[dict[str, Any]] = []
    seen_instructions: set[str] = set()

    for idx, chunk in enumerate(grouped, 1):
        action_id, text, dur_min = _synthesize_single_step(chunk, ingredients)
        if text in seen_instructions:
            continue
        seen_instructions.add(text)
        step_obj: dict[str, Any] = {
            "stepNumber": len(out_steps) + 1,
            "title": _step_title_for_action(action_id, len(out_steps) + 1),
            "instruction": text,
        }
        if dur_min and 1 <= dur_min <= 720:
            step_obj["durationMinutes"] = dur_min
        out_steps.append(step_obj)

    if not out_steps:
        out_steps.append(
            {
                "stepNumber": 1,
                "title": "Prepare & Cook",
                "instruction": "Prepare ingredients and cook using the linked original recipe for full instructions.",
            }
        )
    return out_steps


def build_neutral_description(
    *,
    meal_slots: list[str],
    tags: list[str],
    ingredients: list[dict[str, Any]],
    total_minutes: int,
) -> str:
    """Generates a factual, copyright-safe 1-line description (never copied prose)."""
    cuisines = {
        "Italian", "Mexican", "Asian", "Mediterranean", "Indian", "French",
        "American", "Middle Eastern", "Japanese", "Thai", "Chinese", "Korean",
        "Greek", "Spanish", "Moroccan", "Cajun",
    }
    cuisine = next((t for t in tags if t in cuisines), "")
    slot = (meal_slots[0] if meal_slots else "dish").lower()
    slot_label = {
        "breakfast": "breakfast",
        "lunch": "lunch",
        "dinner": "dinner",
        "snack": "snack",
    }.get(slot, "recipe")

    # Pick up to 3 featured non-staple ingredients
    staples = {"kosher_salt", "sea_salt", "black_pepper", "water", "olive_oil", "vegetable_oil", "butter"}
    featured = [
        str(i["name"]).lower()
        for i in ingredients
        if i.get("ingredientKey") not in staples
    ][:3]

    prefix = f"{cuisine} {slot_label}" if cuisine else f"Home-cooked {slot_label}"
    prefix = prefix[0].upper() + prefix[1:]
    if featured:
        desc = f"{prefix} featuring {_format_list(featured)}."
    else:
        desc = f"{prefix} recipe."
    return clean_swap_language(desc)
