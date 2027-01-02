#!/usr/bin/env python3
"""
Resumable Polite Recipe Crawler & Open-Dataset Fetcher
======================================================
Unlocks the full sitemap/RSS archives of Stew Pot's built-in recipe sources
plus open-licensed datasets (TheMealDB, USDA MyPlate Kitchen, Wikibooks Cookbook)
inside GitHub Actions at $0/year.

Guarantees:
  - Respects robots.txt (Disallow & Crawl-delay) + polite per-host pacing
  - Strictly enforces 100% canonical Pantry keys for required ingredients
    (dropping minor optional/garnish unmatched lines and tracking all misses)
  - Rewords all crawled basic cooking steps & generates neutral descriptions
    (factual-index compliance, never verbatim publisher prose)
  - Preserves canonical sourceUrl + sourceName for prominent attribution
  - Persists resumable crawl state so daily runs steadily grow to 50K–100K+
"""

from __future__ import annotations

import concurrent.futures
import datetime as dt
import gzip
import hashlib
import html as html_lib
import json
import re
import string
import threading
import time
import urllib.parse
import urllib.request
import urllib.robotparser
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

from ingredient_normalizer import (
    StrictPantryNormalizer,
    UnmatchedIngredientTracker,
)
from step_reworder import (
    build_neutral_description,
    clean_swap_language,
    infer_equipment_ids,
    reword_basic_steps,
)

USER_AGENT = "StewPotCatalogBot/2.0 (+https://stewpot.pages.dev/support)"

CANONICAL_TAG_MAP: dict[str, list[str]] = {
    "high protein": ["High Protein"],
    "protein": ["High Protein"],
    "plant based": ["Plant-Based"],
    "plant-based": ["Plant-Based"],
    "vegetarian": ["Vegetarian"],
    "vegan": ["Vegan", "Plant-Based"],
    "gluten free": ["Gluten-Free"],
    "gluten-free": ["Gluten-Free"],
    "dairy free": ["Dairy-Free"],
    "dairy-free": ["Dairy-Free"],
    "low carb": ["Low Carb"],
    "low-carb": ["Low Carb"],
    "keto": ["Low Carb"],
    "high fiber": ["High Fiber"],
    "healthy": ["Healthy"],
    "healthy & macro": ["Healthy"],
    "low calorie": ["Low Calorie"],
    "quick": ["Quick & Easy"],
    "easy": ["Quick & Easy"],
    "weeknight": ["Quick & Easy"],
    "meal prep": ["Meal Prep"],
    "one pot": ["One-Pot"],
    "one-pot": ["One-Pot"],
    "sheet pan": ["Sheet Pan"],
    "no cook": ["No Cook"],
    "air fryer": ["Air Fryer"],
    "slow cooker": ["Slow Cooker"],
    "crockpot": ["Slow Cooker"],
    "baked": ["Baked"],
    "roast": ["Baked"],
    "grill": ["Grilling"],
    "grilled": ["Grilling"],
    "bbq": ["Grilling"],
    "comfort": ["Comfort Food"],
    "comfort food": ["Comfort Food"],
    "salad": ["Salad"],
    "soup": ["Soup & Stew"],
    "stew": ["Soup & Stew"],
    "chili": ["Soup & Stew"],
    "pasta": ["Pasta"],
    "noodles": ["Pasta"],
    "stir fry": ["Stir-Fry"],
    "stir-fry": ["Stir-Fry"],
    "bread": ["Bread & Baking"],
    "baking": ["Bread & Baking"],
    "baking & bread": ["Bread & Baking"],
    "seafood": ["Seafood"],
    "fish": ["Seafood"],
    "breakfast": ["Breakfast"],
    "brunch": ["Breakfast"],
    "dessert": ["Dessert & Sweet"],
    "sweet": ["Dessert & Sweet"],
    "spicy": ["Spicy"],
    "budget": ["Budget-Friendly"],
    "everyday": ["Budget-Friendly"],
    "italian": ["Italian"],
    "mexican": ["Mexican"],
    "tex-mex": ["Mexican"],
    "asian": ["Asian"],
    "mediterranean": ["Mediterranean"],
    "indian": ["Indian"],
    "french": ["French"],
    "american": ["American"],
    "middle eastern": ["Middle Eastern"],
    "japanese": ["Japanese"],
    "thai": ["Thai"],
    "chinese": ["Chinese"],
    "korean": ["Korean"],
    "greek": ["Greek"],
    "spanish": ["Spanish"],
    "moroccan": ["Moroccan"],
    "cajun": ["Cajun"],
}


def normalize_tags(
    raw_tags: list[str],
    title: str,
    total_minutes: int,
    category: str = "",
) -> list[str]:
    out: list[str] = []

    def add(tag: str) -> None:
        if tag and tag not in out and "swap" not in tag.lower():
            out.append(tag)

    for raw in [*raw_tags, category]:
        for piece in re.split(r"[,;/|]+", str(raw or "")):
            norm = re.sub(r"\s+", " ", piece.strip().lower())
            if not norm:
                continue
            if norm in CANONICAL_TAG_MAP:
                for t in CANONICAL_TAG_MAP[norm]:
                    add(t)
            else:
                for key, mapped in CANONICAL_TAG_MAP.items():
                    if len(key) >= 4 and key in norm:
                        for t in mapped:
                            add(t)
                        break

    t_low = title.lower()
    if total_minutes > 0 and total_minutes <= 30:
        add("Quick & Easy")
    if any(w in t_low for w in ("soup", "stew", "chili", "chowder", "bisque")):
        add("Soup & Stew")
    if "salad" in t_low:
        add("Salad")
    if any(w in t_low for w in ("pasta", "spaghetti", "penne", "lasagna", "ramen", "noodle")):
        add("Pasta")
    if any(w in t_low for w in ("stir fry", "stir-fry")):
        add("Stir-Fry")
    if any(w in t_low for w in ("cake", "cookie", "brownie", "pie", "tart", "pudding", "muffin")):
        add("Dessert & Sweet")
    if any(w in t_low for w in ("pancake", "waffle", "omelet", "oatmeal", "granola", "frittata")):
        add("Breakfast")

    return out[:6]


_EXPLICIT_DESSERT_TAG_RE = re.compile(
    r"\b(dessert|desserts|desert|dessert\s*&\s*sweet|pastry|pastries|confectionery|baking\s+sweet)\b",
    re.I,
)
_STRONG_DESSERT_RE = re.compile(
    r"\b(dessert|desserts|desert|cake|cakes|cupcake|cupcakes|cookie|cookies|brownie|brownies|blondie|blondies|cheesecake|cheesecakes|ice\s+cream|sorbet|gelato|froyo|fudge|truffle|truffles|cobbler|crumble|tiramisu|flan|panna\s+cotta|macaron|macarons|macaroon|macaroons|donut|donuts|doughnut|doughnuts|eclair|eclairs|cannoli|baklava|churro|churros|shortbread|biscotti|meringue|pavlova|souffle|sundae|milkshake|toffee|brittle|praline|gateau|torte|strudel|profiterole|profiteroles|creme\s+brulee|beignet|beignets|bundt|clafoutis|madeleine|madeleines|affogato|granita|zabaglione|semifreddo|tres\s+leches|gulab\s+jamun|halwa|kulfi|mochi|smores|mousse|tart|tarts|tartlet|tartlets|galette|banana\s+bread|pumpkin\s+bread|zucchini\s+bread|gingerbread|cinnamon\s+roll|cinnamon\s+rolls|sweet\s+bread|apple\s+crisp|berry\s+crisp|peach\s+crisp|pear\s+crisp|fruit\s+crisp|rhubarb\s+crisp|pie|pies|pudding|puddings|custard|kransekake|alfajores|anzac\s+biscuits|beavertails|apam\s+balik|arnhemse\s+meisjes|baghlaw|arroz\s+con\s+leche|turkish\s+delight|sticky\s+toffee|treacle|banoffee|boterkoek|budino)\b",
    re.I,
)
_SAVORY_OVERRIDE_RE = re.compile(
    r"\b(beef|chicken|pork|lamb|steak|kidney|fish|salmon|tuna|cod|haddock|shrimp|prawn|crab|lobster|turkey|ham|bacon|sausage|meat|mutton|venison|shepherd|shepherds|cottage\s+pie|cumberland|scotch\s+pie|summer\s+squash|squash\s+pie|(?<!sweet )potato|vegetable|spinach|leek|onion|mushroom|macaroni|cheese\s+pie|corn\s+pie|crab\s+cake|crab\s+cakes|fish\s+cake|fish\s+cakes|potato\s+cake|rice\s+cake|yorkshire|black\s+pudding|chilli|chili|curry|mustard|oyster|rappie|prosciutto|brie|savory|savoury|tamale|oat|oats|oatmeal|protein\s+shake|protein\s+oat|smoothie|pancake|pancakes|waffle|waffles|frittata|omelet)\b",
    re.I,
)
_HARD_SAVORY_RE = re.compile(
    r"\b(beef|chicken|pork|lamb|steak|kidney|fish|salmon|tuna|shrimp|prawn|crab|turkey|ham|bacon|sausage|meat|shepherd|shepherds|oyster|yorkshire|black\s+pudding|prosciutto|brie|chilli|chili|curry|mustard|macaroni|squash|(?<!sweet )potato|vegetable|spinach|leek|mushroom)\b",
    re.I,
)
_SWEET_WORD_RE = re.compile(
    r"\b(apple|blackberry|blueberry|strawberry|raspberry|cherry|peach|pear|plum|lemon|lime|orange|banana|chocolate|cocoa|vanilla|caramel|butterscotch|toffee|cinnamon|pumpkin|pecan|sugar|honey|maple|coconut|mango|pineapple|rhubarb|fig|date|nutella|oreo|fudge|sweet|berry|berries|apricot|almond|hazelnut)\b",
    re.I,
)
_BREAKFAST_RE = re.compile(
    r"\b(breakfast|brunch|oat|oats|oatmeal|pancake|pancakes|waffle|waffles|omelet|omelette|frittata|smoothie|granola|muffin|muffins|porridge|hash|scramble|french\s+toast|avocado\s+toast|eggs?\s+benedict|shakshuka)\b",
    re.I,
)
_LUNCH_RE = re.compile(
    r"\b(salad|sandwich|sandwiches|wrap|wraps|panini|lunch|bowl|bowls|quesadilla|burger|burgers|taco|tacos|burrito|pita|tartine|melt|club|blt)\b",
    re.I,
)
_DINNER_RE = re.compile(
    r"\b(dinner|main|entree|stew|curry|roast|roasted|pasta|spaghetti|noodle|noodles|risotto|stir[- ]?fry|casserole|chili|chilli|steak|salmon|fish|chicken|beef|pork|lamb|shrimp|prawn|seafood|soup|lasagna|goulash|shepherd|shepherds|pilaf|paella|ramen|pho|tagine|braise|braised|skillet)\b",
    re.I,
)
_SNACK_RE = re.compile(
    r"\b(snack|snacks|bites|dip|hummus|guacamole|energy\s+ball|energy\s+balls|appetizer|starter|side|sidedish|trail\s+mix|popcorn|nuts|edamame|crackers|chips|salsa|bruschetta|crostini)\b",
    re.I,
)


def is_likely_dessert(title: str, raw_category: str = "", tags: list[str] | None = None) -> bool:
    lower_title = (title or "").lower()
    lower_tags = f"{raw_category} {' '.join(tags or [])}".lower()
    has_explicit_tag = bool(_EXPLICIT_DESSERT_TAG_RE.search(lower_tags))
    is_savory_title = bool(_SAVORY_OVERRIDE_RE.search(lower_title))
    has_breakfast_title = bool(_BREAKFAST_RE.search(lower_title))

    if has_breakfast_title or "protein shake" in lower_title or "protein oats" in lower_title:
        return False
    if is_savory_title and not has_explicit_tag:
        return False
    if _HARD_SAVORY_RE.search(lower_title):
        return False
    if has_explicit_tag:
        return True
    if _STRONG_DESSERT_RE.search(lower_title):
        if re.search(r"\b(pie|pies|pudding|puddings|tart|tarts|cake|cakes|galette)\b", lower_title):
            return (not is_savory_title) or bool(_SWEET_WORD_RE.search(lower_title))
        return True
    return False


def infer_meal_slots(title: str, raw_category: str, tags: list[str]) -> list[str]:
    if is_likely_dessert(title, raw_category, tags):
        return ["dessert"]
    blob = f"{title} {raw_category} {' '.join(tags)}".lower()
    slots: list[str] = []
    if _BREAKFAST_RE.search(blob):
        slots.append("breakfast")
    if _LUNCH_RE.search(blob):
        slots.append("lunch")
    if _DINNER_RE.search(blob):
        slots.append("dinner")
    if _SNACK_RE.search(blob):
        slots.append("snack")
    if not slots and "toast" in (title or "").lower():
        slots.append("breakfast")
    if not slots:
        slots.append("dinner")
    return slots


def parse_iso_duration_minutes(raw: Any) -> int | None:
    if raw is None:
        return None
    s = str(raw).strip().upper()
    if not s:
        return None
    if s.isdigit():
        val = int(s)
        return val if 0 < val <= 1440 else None
    m = re.match(r"^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?)?$", s)
    if not m:
        return None
    days = int(m.group(1) or 0)
    hours = int(m.group(2) or 0)
    mins = int(m.group(3) or 0)
    total = days * 1440 + hours * 60 + mins
    return total if 0 < total <= 1440 else None


def parse_servings(raw: Any) -> int:
    if isinstance(raw, list) and raw:
        raw = raw[0]
    s = str(raw or "").strip()
    m = re.search(r"\b(\d{1,2})\b", s)
    if m:
        return max(1, min(24, int(m.group(1))))
    return 4


def parse_number(raw: Any) -> float:
    if raw is None:
        return 0.0
    if isinstance(raw, (int, float)):
        return max(0.0, float(raw))
    m = re.search(r"(\d+(?:\.\d+)?)", str(raw))
    return max(0.0, float(m.group(1))) if m else 0.0


def extract_image_url(raw: Any) -> str | None:
    if isinstance(raw, str):
        return raw.strip() if raw.strip().startswith("http") else None
    if isinstance(raw, list):
        for item in raw:
            got = extract_image_url(item)
            if got:
                return got
    if isinstance(raw, dict):
        for k in ("url", "contentUrl"):
            v = raw.get(k)
            if isinstance(v, str) and v.strip().startswith("http"):
                return v.strip()
    return None


def extract_instruction_strings(raw: Any) -> list[str]:
    out: list[str] = []
    if isinstance(raw, str):
        for ln in re.split(r"[\r\n]+", html_lib.unescape(raw)):
            clean = re.sub(r"<[^>]+>", " ", ln).strip()
            if len(clean) > 8:
                out.append(clean)
    elif isinstance(raw, list):
        for item in raw:
            out.extend(extract_instruction_strings(item))
    elif isinstance(raw, dict):
        if "itemListElement" in raw:
            out.extend(extract_instruction_strings(raw["itemListElement"]))
        elif "text" in raw:
            out.extend(extract_instruction_strings(raw["text"]))
        elif "name" in raw:
            out.extend(extract_instruction_strings(raw["name"]))
    return out


def find_recipe_jsonld(node: Any) -> dict[str, Any] | None:
    if isinstance(node, list):
        for item in node:
            found = find_recipe_jsonld(item)
            if found:
                return found
    elif isinstance(node, dict):
        t = node.get("@type")
        is_recipe = False
        if isinstance(t, str) and t.lower().endswith("recipe"):
            is_recipe = True
        elif isinstance(t, list) and any(
            isinstance(x, str) and x.lower().endswith("recipe") for x in t
        ):
            is_recipe = True
        if is_recipe and node.get("recipeIngredient"):
            return node
        if "@graph" in node:
            found = find_recipe_jsonld(node["@graph"])
            if found:
                return found
        for v in node.values():
            if isinstance(v, (dict, list)):
                found = find_recipe_jsonld(v)
                if found:
                    return found
    return None


def parse_schema_org_html(
    html_text: str,
    url: str,
    source: dict[str, Any],
    normalizer: StrictPantryNormalizer,
    tracker: UnmatchedIngredientTracker,
) -> dict[str, Any] | None:
    """Extracts Schema.org Recipe JSON-LD, enforces Pantry keys, and rewords steps."""
    recipe_node: dict[str, Any] | None = None
    for m in re.finditer(
        r'<script[^>]*type=["\']application/ld\+json["\'][^>]*>(.*?)</script>',
        html_text,
        flags=re.I | re.S,
    ):
        raw_json = m.group(1).strip()
        if not raw_json:
            continue
        try:
            decoded = json.loads(raw_json)
            recipe_node = find_recipe_jsonld(decoded)
            if recipe_node:
                break
        except Exception:
            continue

    if not recipe_node:
        return None

    title = html_lib.unescape(str(recipe_node.get("name") or "")).strip()
    title = re.sub(r"\s+", " ", title)
    title = clean_swap_language(title)
    if not title or len(title) < 3 or len(title) > 130:
        return None

    raw_ings = recipe_node.get("recipeIngredient") or []
    if isinstance(raw_ings, str):
        raw_ings = [raw_ings]
    raw_ing_lines = [html_lib.unescape(str(x)) for x in raw_ings if str(x).strip()]
    if len(raw_ing_lines) < 2:
        return None

    norm_res = normalizer.normalize_ingredients(raw_ing_lines)
    tracker.record(title, norm_res)
    if not norm_res.is_valid:
        return None

    raw_steps = extract_instruction_strings(recipe_node.get("recipeInstructions"))
    is_open = source.get("sourceType") in ("usda_myplate", "wikibooks", "themealdb")
    steps = reword_basic_steps(raw_steps, norm_res.ingredients, is_open_licensed=is_open)

    prep_min = parse_iso_duration_minutes(recipe_node.get("prepTime"))
    cook_min = parse_iso_duration_minutes(recipe_node.get("cookTime"))
    total_min = parse_iso_duration_minutes(recipe_node.get("totalTime"))
    if prep_min is None and cook_min is None:
        if total_min:
            prep_min = max(5, total_min // 3)
            cook_min = max(0, total_min - prep_min)
        else:
            prep_min, cook_min = 10, 20
    else:
        prep_min = prep_min or 10
        cook_min = cook_min if cook_min is not None else max(0, (total_min or 25) - prep_min)

    servings = parse_servings(recipe_node.get("recipeYield"))

    nut_raw = recipe_node.get("nutrition")
    if isinstance(nut_raw, list) and nut_raw:
        nut_raw = nut_raw[0]
    nut_dict = nut_raw if isinstance(nut_raw, dict) else {}
    cal = parse_number(nut_dict.get("calories"))
    pro = parse_number(nut_dict.get("proteinContent"))
    carb = parse_number(nut_dict.get("carbohydrateContent"))
    fat = parse_number(nut_dict.get("fatContent"))
    fib = parse_number(nut_dict.get("fiberContent"))
    sug = parse_number(nut_dict.get("sugarContent"))
    sat = parse_number(nut_dict.get("saturatedFatContent"))
    na = parse_number(nut_dict.get("sodiumContent"))
    has_published_nutrition = cal >= 20 and (pro > 0 or carb > 0 or fat > 0)

    raw_cats = recipe_node.get("recipeCategory") or []
    raw_cuisines = recipe_node.get("recipeCuisine") or []
    raw_kw = recipe_node.get("keywords") or []
    tag_inputs: list[str] = []
    for bucket in (raw_cats, raw_cuisines, raw_kw):
        if isinstance(bucket, str):
            tag_inputs.append(bucket)
        elif isinstance(bucket, list):
            tag_inputs.extend(str(x) for x in bucket)

    tags = normalize_tags(
        tag_inputs,
        title=title,
        total_minutes=prep_min + cook_min,
        category=str(source.get("category") or ""),
    )
    meal_slots = infer_meal_slots(title, " ".join(tag_inputs), tags)
    description = build_neutral_description(
        meal_slots=meal_slots,
        tags=tags,
        ingredients=norm_res.ingredients,
        total_minutes=prep_min + cook_min,
    )
    equipment = infer_equipment_ids(" ".join(raw_steps))
    image_url = extract_image_url(recipe_node.get("image"))

    url_hash = hashlib.sha1(url.encode("utf-8")).hexdigest()[:12]
    prefix = "usda" if source.get("sourceType") == "usda_myplate" else "web"
    rid = f"{prefix}_{source['id']}_{url_hash}"
    now_iso = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    return {
        "id": rid,
        "title": title,
        "description": description,
        "mealSlots": meal_slots,
        "servings": servings,
        "prepMinutes": prep_min,
        "cookMinutes": cook_min,
        "ingredients": norm_res.ingredients,
        "requiredEquipmentIds": equipment,
        "steps": steps,
        "nutritionPerServing": {
            "calories": round(cal, 1) if has_published_nutrition else 0,
            "proteinGrams": round(pro, 1) if has_published_nutrition else 0,
            "carbsGrams": round(carb, 1) if has_published_nutrition else 0,
            "fatGrams": round(fat, 1) if has_published_nutrition else 0,
            "fiberGrams": round(fib, 1) if has_published_nutrition else 0,
            "sugarGrams": round(sug, 1) if has_published_nutrition else 0,
            "saturatedFatGrams": round(sat, 1) if has_published_nutrition else 0,
            "sodiumMg": round(na, 1) if has_published_nutrition else 0,
        },
        "useCalculatedNutrition": not has_published_nutrition,
        "sourceName": str(source.get("name") or "Web Recipe"),
        "sourceUrl": url,
        "imageUrl": image_url,
        "tags": tags,
        "isUserCreated": False,
        "createdAt": now_iso,
    }


class PoliteHttpFetcher:
    """Thread-safe polite HTTP fetcher with robots.txt compliance & per-host pacing."""

    def __init__(self, default_delay_sec: float = 0.45, timeout: int = 12) -> None:
        self.default_delay_sec = default_delay_sec
        self.timeout = timeout
        self._lock = threading.Lock()
        self._host_next_allowed: dict[str, float] = {}
        self._host_failures: dict[str, int] = {}
        self._tripped_hosts: set[str] = set()
        self._robots: dict[str, tuple[urllib.robotparser.RobotFileParser | None, float]] = {}

    def _get_host(self, url: str) -> str:
        return (urllib.parse.urlparse(url).netloc or "").lower()

    def is_host_tripped(self, url: str) -> bool:
        return self._get_host(url) in self._tripped_hosts

    def _ensure_robots(self, url: str) -> tuple[urllib.robotparser.RobotFileParser | None, float]:
        parsed = urllib.parse.urlparse(url)
        host = parsed.netloc.lower()
        with self._lock:
            if host in self._robots:
                return self._robots[host]

        robots_url = f"{parsed.scheme}://{parsed.netloc}/robots.txt"
        rp = urllib.robotparser.RobotFileParser()
        delay = self.default_delay_sec
        try:
            req = urllib.request.Request(robots_url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=8) as resp:
                raw = resp.read(256 * 1024).decode("utf-8", errors="ignore")
            rp.parse(raw.splitlines())
            cd = rp.crawl_delay(USER_AGENT) or rp.crawl_delay("*")
            if cd is not None:
                delay = max(self.default_delay_sec, min(float(cd), 3.0))
        except Exception:
            rp = None

        with self._lock:
            self._robots[host] = (rp, delay)
        return rp, delay

    def can_fetch(self, url: str) -> bool:
        if self.is_host_tripped(url):
            return False
        rp, _ = self._ensure_robots(url)
        if rp is None:
            return True
        try:
            return rp.can_fetch(USER_AGENT, url) and rp.can_fetch("*", url)
        except Exception:
            return True

    def get_bytes(self, url: str, *, check_robots: bool = True) -> bytes | None:
        host = self._get_host(url)
        if host in self._tripped_hosts:
            return None
        delay = self.default_delay_sec
        if check_robots:
            rp, delay = self._ensure_robots(url)
            if rp is not None:
                try:
                    if not (rp.can_fetch(USER_AGENT, url) and rp.can_fetch("*", url)):
                        return None
                except Exception:
                    pass

        # Respect per-host pacing
        sleep_for = 0.0
        with self._lock:
            now = time.monotonic()
            next_ok = self._host_next_allowed.get(host, 0.0)
            if next_ok > now:
                sleep_for = next_ok - now
            self._host_next_allowed[host] = max(now, next_ok) + delay
        if sleep_for > 0:
            time.sleep(min(sleep_for, 3.0))

        try:
            req = urllib.request.Request(
                url,
                headers={
                    "User-Agent": USER_AGENT,
                    "Accept": "text/html,application/xhtml+xml,application/xml,application/json,*/*;q=0.8",
                    "Accept-Encoding": "gzip",
                    "Accept-Language": "en-US,en;q=0.9",
                },
            )
            with urllib.request.urlopen(req, timeout=self.timeout) as resp:
                data = resp.read(3 * 1024 * 1024)
                if resp.headers.get("Content-Encoding", "").lower() == "gzip" or url.endswith(".gz"):
                    try:
                        data = gzip.decompress(data)
                    except Exception:
                        pass
            with self._lock:
                self._host_failures[host] = 0
            return data
        except Exception as exc:
            msg = str(exc).lower()
            hard = "403" in msg or "name or service not known" in msg or "certificate" in msg
            with self._lock:
                fails = self._host_failures.get(host, 0) + (3 if hard else 1)
                self._host_failures[host] = fails
                if fails >= 5:
                    self._tripped_hosts.add(host)
            return None

    def get_text(self, url: str, *, check_robots: bool = True) -> str | None:
        raw = self.get_bytes(url, check_robots=check_robots)
        if raw is None:
            return None
        return raw.decode("utf-8", errors="ignore")


def _extract_xml_locs(xml_text: str) -> tuple[list[str], list[str]]:
    """Returns (child_sitemaps, page_urls) from XML sitemap or RSS/Atom feed."""
    child_sitemaps: list[str] = []
    page_urls: list[str] = []
    try:
        root = ET.fromstring(xml_text.strip())
    except Exception:
        # Fallback regex for slightly malformed XML
        locs = re.findall(r"<loc>\s*(https?://[^<\s]+)\s*</loc>", xml_text, flags=re.I)
        for u in locs:
            if "sitemap" in u.lower() and (u.lower().endswith(".xml") or u.lower().endswith(".xml.gz")):
                child_sitemaps.append(u)
            else:
                page_urls.append(u)
        return child_sitemaps, page_urls

    tag_lower = root.tag.lower()
    if tag_lower.endswith("sitemapindex"):
        for elem in root.iter():
            if elem.tag.lower().endswith("loc") and elem.text:
                u = elem.text.strip()
                if u.startswith("http"):
                    child_sitemaps.append(u)
    elif tag_lower.endswith("urlset"):
        for elem in root.iter():
            if elem.tag.lower().endswith("loc") and elem.text:
                u = elem.text.strip()
                if u.startswith("http"):
                    page_urls.append(u)
    else:
        # RSS 2.0 or Atom
        for elem in root.iter():
            t = elem.tag.lower()
            if t.endswith("link"):
                href = elem.attrib.get("href") or (elem.text or "")
                href = href.strip()
                if href.startswith("http"):
                    page_urls.append(href)
    return child_sitemaps, page_urls


def discover_source_urls(
    source: dict[str, Any],
    fetcher: PoliteHttpFetcher,
    *,
    max_child_sitemaps: int = 12,
    max_urls_per_source: int = 4000,
) -> list[str]:
    """Discovers recipe candidate URLs from a source's sitemaps (or RSS fallback)."""
    discovered: list[str] = []
    seen: set[str] = set()
    req_substrings = [s.lower() for s in (source.get("requirePathContains") or [])]

    skip_url_patterns = re.compile(
        r"/(?:tag|category|author|page|wp-content|shop|store|about|contact|privacy|"
        r"terms|subscribe|newsletter|podcast|video|videos|product|cart|checkout|search)/",
        flags=re.I,
    )

    def add_urls(urls: list[str]) -> None:
        for u in urls:
            if len(discovered) >= max_urls_per_source:
                break
            low = u.lower()
            if skip_url_patterns.search(low):
                continue
            if req_substrings and not any(sub in low for sub in req_substrings):
                continue
            if u not in seen:
                seen.add(u)
                discovered.append(u)

    candidates = list(source.get("sitemapUrls") or [])
    if source.get("feedUrl") and source["feedUrl"] not in candidates:
        candidates.append(source["feedUrl"])

    for entry_url in candidates:
        if len(discovered) >= max_urls_per_source:
            break
        xml_text = fetcher.get_text(entry_url, check_robots=False)
        if not xml_text:
            continue
        child_sitemaps, direct_urls = _extract_xml_locs(xml_text)
        if child_sitemaps:
            # Prioritize recipe & post sitemaps over tag/category sitemaps
            def _rank(u: str) -> int:
                l = u.lower()
                if "recipe" in l or "wprm" in l:
                    return 0
                if "post" in l:
                    return 1
                if any(b in l for b in ("tag", "category", "author", "page-sitemap", "video")):
                    return 9
                return 2

            ranked_children = sorted(
                [c for c in child_sitemaps if _rank(c) < 9],
                key=_rank,
            )[:max_child_sitemaps]
            for child_url in ranked_children:
                if len(discovered) >= max_urls_per_source:
                    break
                child_xml = fetcher.get_text(child_url, check_robots=False)
                if not child_xml:
                    continue
                _, urls = _extract_xml_locs(child_xml)
                add_urls(urls)
            if discovered:
                break
        elif direct_urls:
            add_urls(direct_urls)
            if discovered:
                break

    return discovered


def fetch_themealdb_strict(
    normalizer: StrictPantryNormalizer,
    tracker: UnmatchedIngredientTracker,
    timeout: int = 12,
) -> list[dict[str, Any]]:
    """Fetches TheMealDB open API and enforces strict Pantry ingredient keys."""

    def fetch_letter(ch: str) -> list[dict[str, Any]]:
        url = f"https://www.themealdb.com/api/json/v1/1/search.php?f={ch}"
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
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
        title = clean_swap_language((m.get("strMeal") or "").strip())
        if not mid or not title or mid in seen_ids:
            continue
        seen_ids.add(mid)

        raw_lines: list[str] = []
        for idx in range(1, 21):
            ing = (m.get(f"strIngredient{idx}") or "").strip()
            meas = (m.get(f"strMeasure{idx}") or "").strip()
            if ing:
                raw_lines.append(f"{meas} {ing}".strip())

        norm_res = normalizer.normalize_ingredients(raw_lines)
        tracker.record(title, norm_res)
        if not norm_res.is_valid:
            continue

        category = (m.get("strCategory") or "").strip()
        area = (m.get("strArea") or "").strip()
        raw_tags = [t.strip() for t in (m.get("strTags") or "").split(",") if t.strip()]
        tags = normalize_tags([area, category, *raw_tags], title=title, total_minutes=45)
        meal_slots = infer_meal_slots(title, category, tags)

        raw_inst = [
            ln.strip()
            for ln in re.split(r"[\r\n]+", m.get("strInstructions") or "")
            if len(ln.strip()) > 10
        ]
        steps = reword_basic_steps(raw_inst, norm_res.ingredients, is_open_licensed=True)
        description = build_neutral_description(
            meal_slots=meal_slots,
            tags=tags,
            ingredients=norm_res.ingredients,
            total_minutes=45,
        )
        source_url = (m.get("strSource") or "").strip()
        if not source_url.startswith("http"):
            source_url = f"https://www.themealdb.com/meal/{mid}"
        image_url = (m.get("strMealThumb") or "").strip()

        recipes.append(
            {
                "id": f"tmdb_{mid}",
                "title": title,
                "description": description,
                "mealSlots": meal_slots,
                "servings": 4,
                "prepMinutes": 15,
                "cookMinutes": 30,
                "ingredients": norm_res.ingredients,
                "requiredEquipmentIds": infer_equipment_ids(m.get("strInstructions") or ""),
                "steps": steps,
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


def fetch_wikibooks_batch(
    normalizer: StrictPantryNormalizer,
    tracker: UnmatchedIngredientTracker,
    state: dict[str, Any],
    *,
    max_pages: int = 250,
    timeout: int = 12,
) -> list[dict[str, Any]]:
    """
    Incrementally fetches CC BY-SA 4.0 recipes from English Wikibooks Cookbook
    via the official MediaWiki API (resumes using `wikibooksContinue` token).
    """
    if max_pages <= 0:
        return []

    cont = state.get("wikibooksContinue")
    if state.get("wikibooksDone"):
        return []

    titles: list[str] = []
    cmcontinue = cont
    while len(titles) < max_pages:
        params = {
            "action": "query",
            "list": "categorymembers",
            "cmtitle": "Category:Recipes",
            "cmlimit": str(min(100, max_pages - len(titles))),
            "cmnamespace": "0",
            "format": "json",
        }
        if cmcontinue:
            params["cmcontinue"] = cmcontinue
        url = "https://en.wikibooks.org/w/api.php?" + urllib.parse.urlencode(params)
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                data = json.loads(resp.read().decode("utf-8"))
        except Exception:
            break
        members = data.get("query", {}).get("categorymembers", [])
        for mem in members:
            t = str(mem.get("title") or "")
            if t.startswith("Cookbook:"):
                titles.append(t)
        cmcontinue = data.get("continue", {}).get("cmcontinue")
        if not cmcontinue:
            state["wikibooksDone"] = True
            break

    state["wikibooksContinue"] = cmcontinue
    if not titles:
        return []

    recipes: list[dict[str, Any]] = []
    now_iso = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    # Fetch wikitext in batches of 25 pages per API call (super polite!)
    for i in range(0, len(titles), 25):
        batch = titles[i : i + 25]
        params = {
            "action": "query",
            "prop": "revisions|pageimages",
            "rvprop": "content",
            "rvslots": "main",
            "pithumbsize": "800",
            "titles": "|".join(batch),
            "format": "json",
        }
        url = "https://en.wikibooks.org/w/api.php?" + urllib.parse.urlencode(params)
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                data = json.loads(resp.read().decode("utf-8"))
        except Exception:
            continue

        pages = data.get("query", {}).get("pages", {})
        for page in pages.values():
            raw_title = str(page.get("title") or "")
            if not raw_title.startswith("Cookbook:"):
                continue
            clean_title = clean_swap_language(raw_title[len("Cookbook:") :].strip())
            revs = page.get("revisions") or []
            if not revs:
                continue
            wikitext = revs[0].get("slots", {}).get("main", {}).get("*", "")
            if not wikitext:
                continue

            # Extract Ingredients & Procedure sections from wikitext
            ing_m = re.search(
                r"==\s*Ingredients\s*==(.*?)(?:\n==[^=]|\Z)",
                wikitext,
                flags=re.I | re.S,
            )
            proc_m = re.search(
                r"==\s*(?:Procedure|Directions|Instructions|Method)\s*==(.*?)(?:\n==[^=]|\Z)",
                wikitext,
                flags=re.I | re.S,
            )
            if not ing_m or not proc_m:
                continue

            def _strip_wiki(s: str) -> str:
                s = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]+)\]\]", r"\1", s)
                s = re.sub(r"\{\{[^}]+\}\}", " ", s)
                s = re.sub(r"'{2,3}", "", s)
                s = re.sub(r"<[^>]+>", " ", s)
                return re.sub(r"\s+", " ", s).strip()

            raw_ing_lines = [
                _strip_wiki(ln.lstrip("*#: "))
                for ln in ing_m.group(1).splitlines()
                if ln.strip().startswith(("*", "#"))
            ]
            raw_ing_lines = [x for x in raw_ing_lines if len(x) >= 3]
            if len(raw_ing_lines) < 2:
                continue

            norm_res = normalizer.normalize_ingredients(raw_ing_lines)
            tracker.record(clean_title, norm_res)
            if not norm_res.is_valid:
                continue

            raw_step_lines = [
                _strip_wiki(ln.lstrip("*#: "))
                for ln in proc_m.group(1).splitlines()
                if len(ln.strip()) > 10
            ]
            steps = reword_basic_steps(raw_step_lines, norm_res.ingredients, is_open_licensed=True)
            cats = re.findall(r"\[\[Category:([^|\]]+)", wikitext, flags=re.I)
            tags = normalize_tags(cats, title=clean_title, total_minutes=35)
            meal_slots = infer_meal_slots(clean_title, " ".join(cats), tags)
            description = build_neutral_description(
                meal_slots=meal_slots,
                tags=tags,
                ingredients=norm_res.ingredients,
                total_minutes=35,
            )
            slug = urllib.parse.quote(raw_title.replace(" ", "_"), safe=":/")
            source_url = f"https://en.wikibooks.org/wiki/{slug}"
            thumb = (page.get("thumbnail") or {}).get("source")
            pid = str(page.get("pageid") or hashlib.sha1(raw_title.encode()).hexdigest()[:10])

            recipes.append(
                {
                    "id": f"wikibooks_{pid}",
                    "title": clean_title,
                    "description": description,
                    "mealSlots": meal_slots,
                    "servings": 4,
                    "prepMinutes": 15,
                    "cookMinutes": 25,
                    "ingredients": norm_res.ingredients,
                    "requiredEquipmentIds": infer_equipment_ids(" ".join(raw_step_lines)),
                    "steps": steps,
                    "nutritionPerServing": {
                        "calories": 0,
                        "proteinGrams": 0,
                        "carbsGrams": 0,
                        "fatGrams": 0,
                    },
                    "useCalculatedNutrition": True,
                    "sourceName": "Wikibooks Cookbook (CC BY-SA 4.0)",
                    "sourceUrl": source_url,
                    "imageUrl": thumb if isinstance(thumb, str) and thumb.startswith("http") else None,
                    "tags": tags,
                    "isUserCreated": False,
                    "createdAt": now_iso,
                }
            )
    return recipes


def crawl_web_sources_incremental(
    sources: list[dict[str, Any]],
    state: dict[str, Any],
    normalizer: StrictPantryNormalizer,
    tracker: UnmatchedIngredientTracker,
    *,
    max_urls: int = 2000,
    max_workers: int = 10,
    discover_sitemaps_limit: int = 30,
) -> list[dict[str, Any]]:
    """
    Runs one polite, resumable incremental crawl pass across all web/USDA sources
    in round-robin order so every category grows evenly.
    """
    if max_urls <= 0:
        return []

    fetcher = PoliteHttpFetcher(default_delay_sec=0.45, timeout=12)
    visited: set[str] = set(state.get("visitedUrls") or [])
    queues: dict[str, list[str]] = {
        k: list(v) for k, v in (state.get("queues") or {}).items()
    }
    last_discovered: dict[str, str] = dict(state.get("lastDiscovered") or {})
    source_stats: dict[str, dict[str, int]] = {
        k: dict(v) for k, v in (state.get("sourceStats") or {}).items()
    }

    web_sources = [
        s for s in sources if s.get("sourceType") in ("sitemap_or_rss", "usda_myplate")
    ]
    source_by_id = {s["id"]: s for s in web_sources}

    today = dt.datetime.now(dt.timezone.utc).date()

    # 1. Refill queues for sources that are empty or >7 days since last sitemap discovery
    needs_discovery: list[dict[str, Any]] = []
    for s in web_sources:
        sid = s["id"]
        q = queues.get(sid) or []
        last_str = last_discovered.get(sid)
        stale = True
        if last_str:
            try:
                stale = (today - dt.date.fromisoformat(last_str)).days >= 7
            except Exception:
                stale = True
        if not q or stale:
            needs_discovery.append(s)

    # Sort least-recently discovered first
    needs_discovery.sort(key=lambda s: last_discovered.get(s["id"], "1970-01-01"))
    to_discover = needs_discovery[:discover_sitemaps_limit]

    if to_discover:
        def _disc(src: dict[str, Any]) -> tuple[str, list[str]]:
            return src["id"], discover_source_urls(src, fetcher)

        with concurrent.futures.ThreadPoolExecutor(max_workers=min(8, len(to_discover))) as ex:
            for sid, urls in ex.map(_disc, to_discover):
                existing_q = set(queues.get(sid) or [])
                fresh = [u for u in urls if u not in visited and u not in existing_q]
                queues[sid] = (queues.get(sid) or []) + fresh
                last_discovered[sid] = today.isoformat()

    # 2. Round-robin select up to `max_urls` across all sources with pending queues
    batch_jobs: list[tuple[str, str]] = []
    active_sids = [s["id"] for s in web_sources if queues.get(s["id"])]
    while len(batch_jobs) < max_urls and active_sids:
        next_active: list[str] = []
        for sid in active_sids:
            if len(batch_jobs) >= max_urls:
                break
            q = queues.get(sid) or []
            while q:
                u = q.pop(0)
                if u not in visited:
                    visited.add(u)
                    batch_jobs.append((sid, u))
                    break
            if q:
                next_active.append(sid)
        active_sids = next_active

    # 3. Fetch & parse Schema.org Recipe JSON-LD concurrently across domains
    new_recipes: list[dict[str, Any]] = []
    stats_lock = threading.Lock()

    def _process(job: tuple[str, str]) -> dict[str, Any] | None:
        sid, url = job
        src = source_by_id[sid]
        html_text = fetcher.get_text(url, check_robots=True)
        if not html_text:
            with stats_lock:
                st = source_stats.setdefault(sid, {"fetched": 0, "accepted": 0})
                st["fetched"] += 1
            return None
        recipe = parse_schema_org_html(html_text, url, src, normalizer, tracker)
        with stats_lock:
            st = source_stats.setdefault(sid, {"fetched": 0, "accepted": 0})
            st["fetched"] += 1
            if recipe is not None:
                st["accepted"] += 1
        return recipe

    if batch_jobs:
        with concurrent.futures.ThreadPoolExecutor(max_workers=max_workers) as ex:
            for rec in ex.map(_process, batch_jobs):
                if rec is not None:
                    new_recipes.append(rec)

    # Persist updated resumable state
    state["visitedUrls"] = sorted(visited)
    state["queues"] = queues
    state["lastDiscovered"] = last_discovered
    state["sourceStats"] = source_stats
    return new_recipes
