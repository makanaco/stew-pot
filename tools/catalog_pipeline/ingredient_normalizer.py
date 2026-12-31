#!/usr/bin/env python3
"""
Strict Pantry-List Ingredient Normalizer & Unmatched Ingredient Reporter
========================================================================
Maps raw recipe ingredient lines (Schema.org, TheMealDB, USDA, Wikibooks)
strictly to Stew Pot's canonical Pantry keys in `pantry_ingredients.json`.

Policy:
  - 100% of required ingredients MUST resolve to a canonical Pantry key.
  - Minor / optional / garnish unmatched ingredients are dropped cleanly
    (and logged for reporting) rather than polluting the catalog with
    non-pantry keys.
  - If any required ingredient fails to match, the recipe is quarantined
    and its missing required ingredients are tallied in the unmatched report.
"""

from __future__ import annotations

import json
import re
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

DEFAULT_TAXONOMY_PATH = Path(__file__).resolve().parent / "pantry_ingredients.json"

FRACTION_MAP = {
    "¼": " 0.25 ",
    "½": " 0.5 ",
    "¾": " 0.75 ",
    "⅓": " 0.333 ",
    "⅔": " 0.667 ",
    "⅛": " 0.125 ",
    "⅜": " 0.375 ",
    "⅝": " 0.625 ",
    "⅞": " 0.875 ",
    "⅕": " 0.2 ",
    "⅖": " 0.4 ",
    "⅗": " 0.6 ",
    "⅘": " 0.8 ",
    "⅙": " 0.167 ",
    "⅚": " 0.833 ",
}

UNIT_PATTERNS: list[tuple[str, str]] = [
    ("tbsp", r"^(?:tablespoons?|tbsps?|tbs|T)\.?\b"),
    ("tsp", r"^(?:teaspoons?|tsps?)\.?\b"),
    ("cup", r"^(?:cups?|c)\.?\b"),
    ("oz", r"^(?:fl\.?\s*oz|fluid\s+ounces?|ounces?|oz)\.?\b"),
    ("lb", r"^(?:pounds?|lbs?)\.?\b"),
    ("kg", r"^(?:kilograms?|kgs?)\.?\b"),
    ("g", r"^(?:grams?|g)\.?\b"),
    ("ml", r"^(?:milliliters?|millilitres?|mls?)\.?\b"),
    ("l", r"^(?:liters?|litres?|l)\.?\b"),
    ("cloves", r"^(?:cloves?)\b"),
    ("slices", r"^(?:slices?)\b"),
    ("cans", r"^(?:cans?|tins?)\b"),
    ("pinch", r"^(?:pinch(?:es)?|dash(?:es)?)\b"),
    ("bunch", r"^(?:bunch(?:es)?)\b"),
    ("sprigs", r"^(?:sprigs?)\b"),
    ("stalks", r"^(?:stalks?|ribs?)\b"),
    ("heads", r"^(?:heads?)\b"),
    ("pkg", r"^(?:packages?|packets?|pkgs?|bags?|boxes?|jars?|bottles?|containers?|sticks?|ears?|fillets?|breasts?|thighs?|strips?|pieces?|sheets?|loaves?|loaf|leaves?|leaf)\b"),
]

# Leading size/state/prep adjectives stripped before lookup (preserved in note if useful)
PREP_AND_NOISE_WORDS = {
    "fresh", "freshly", "organic", "raw", "cooked", "uncooked", "frozen", "thawed",
    "canned", "drained", "rinsed", "packed", "loosely", "firmly", "lightly",
    "finely", "coarsely", "roughly", "thinly", "thickly", "very", "extra",
    "chopped", "diced", "minced", "sliced", "shredded", "grated", "crushed",
    "mashed", "peeled", "seeded", "deseeded", "deveined", "trimmed", "halved",
    "quartered", "cubed", "julienned", "crumbled", "beaten", "whisked", "melted",
    "softened", "chilled", "cold", "warm", "hot", "boiling", "lukewarm", "room",
    "temperature", "divided", "plus", "more", "about", "approx", "approximately",
    "large", "medium", "small", "big", "baby", "mini", "jumbo", "whole", "half",
    "boneless", "skinless", "bone-in", "skin-on", "lean", "fat-free", "low-fat",
    "reduced-fat", "low-sodium", "reduced-sodium", "unsalted", "salted", "sweetened",
    "unsweetened", "plain", "pure", "natural", "real", "good", "quality", "best",
    "store-bought", "homemade", "prepared", "pre-cooked", "precooked", "instant",
    "quick-cooking", "old-fashioned", "regular", "standard", "basic", "classic",
    "ripe", "unripe", "firm", "tender", "crisp", "crispy", "toasted", "roasted",
    "blanched", "steamed", "sauteed", "grilled", "smoked", "dried", "ground",
    "powdered", "granulated", "sifted", "heaping", "scant", "level", "generous",
    "good-quality", "high-quality", "favorite", "preferred", "your", "choice",
    "optional", "needed", "desired", "taste", "serving", "garnish", "garnishing",
    "dusting", "greasing", "brushing", "drizzling", "sprinkling", "topping",
    "cut", "into", "pieces", "chunks", "bite-sized", "bite", "sized", "strips",
    "wedges", "rounds", "rings", "cubes", "florets", "leaves", "stems", "removed",
    "discarded", "reserved", "separated", "patted", "dry", "cleaned", "washed",
    "scrubbed", "cored", "pitted", "hulled", "stemmed", "snapped", "torn",
    "broken", "flaked", "squeezed", "zested", "juiced", "strained", "pressed",
    "grated", "microplaned", "shaved", "curled", "blended", "pureed", "whipped",
    "of", "for", "to", "the", "a", "an", "with", "without", "in", "on", "at",
    "from", "as", "if", "such", "like", "preferably", "ideally",
}

MINOR_OPTIONAL_MARKERS = re.compile(
    r"\b(?:optional|for garnish|to garnish|for serving|to serve|"
    r"for topping|for dusting|for greasing|for brushing|for sprinkling|"
    r"for drizzling|as garnish|as a garnish|if desired|if needed|"
    r"garnish with|to finish|for finishing|for rolling|for coating|"
    r"for the pan|for baking sheet|for frying)\b",
    flags=re.I,
)

# Section header / non-ingredient garbage lines sometimes embedded in Schema.org lists
NON_INGREDIENT_LINE = re.compile(
    r"^(?:for the\b|to make\b|to assemble\b|to serve\b|topping:|sauce:|dressing:|"
    r"marinade:|filling:|crust:|frosting:|glaze:|garnish:|optional:|notes?:|"
    r"ingredients?:|equipment:|tools?:|[\-\*\#\=\s]+)$",
    flags=re.I,
)

# Curated US/UK/AU/global culinary synonyms -> canonical Stew Pot pantry key.
# Every target key is verified against pantry_ingredients.json on load.
CULINARY_SYNONYMS: dict[str, str] = {
    # Salts & Peppers
    "salt": "kosher_salt",
    "table salt": "kosher_salt",
    "fine salt": "kosher_salt",
    "fine sea salt": "sea_salt",
    "flaky sea salt": "sea_salt",
    "flaky salt": "sea_salt",
    "maldon salt": "sea_salt",
    "himalayan salt": "sea_salt",
    "pink salt": "sea_salt",
    "coarse salt": "kosher_salt",
    "seasoning salt": "kosher_salt",
    "garlic salt": "garlic_powder",
    "pepper": "black_pepper",
    "ground pepper": "black_pepper",
    "cracked pepper": "black_pepper",
    "cracked black pepper": "black_pepper",
    "black peppercorns": "black_pepper",
    "peppercorns": "black_pepper",
    "crushed red pepper": "red_pepper_flakes",
    "crushed red pepper flakes": "red_pepper_flakes",
    "chili flakes": "red_pepper_flakes",
    "chilli flakes": "red_pepper_flakes",
    "red chili flakes": "red_pepper_flakes",
    "red chilli flakes": "red_pepper_flakes",
    "hot pepper flakes": "red_pepper_flakes",
    "cayenne": "cayenne_pepper",
    "ground cayenne": "cayenne_pepper",
    # Oils & Fats
    "oil": "olive_oil",
    "cooking oil": "vegetable_oil",
    "neutral oil": "vegetable_oil",
    "canola oil": "vegetable_oil",
    "rapeseed oil": "vegetable_oil",
    "sunflower oil": "vegetable_oil",
    "safflower oil": "vegetable_oil",
    "corn oil": "vegetable_oil",
    "extra virgin olive oil": "olive_oil",
    "extra-virgin olive oil": "olive_oil",
    "evoo": "olive_oil",
    "light olive oil": "olive_oil",
    "virgin olive oil": "olive_oil",
    "cooking spray": "olive_oil",
    "nonstick cooking spray": "olive_oil",
    "non-stick cooking spray": "olive_oil",
    "oil spray": "olive_oil",
    "toasted sesame oil": "sesame_oil",
    "dark sesame oil": "sesame_oil",
    "unsalted butter": "butter",
    "salted butter": "butter",
    "sweet cream butter": "butter",
    "cold butter": "butter",
    "melted butter": "butter",
    "softened butter": "butter",
    "margarine": "vegan_butter",
    "plant butter": "vegan_butter",
    "dairy-free butter": "vegan_butter",
    "earth balance": "vegan_butter",
    "shortening": "vegetable_oil",
    "lard": "butter",
    # Sugars & Sweeteners
    "white sugar": "sugar",
    "granulated sugar": "sugar",
    "caster sugar": "sugar",
    "superfine sugar": "sugar",
    "cane sugar": "sugar",
    "raw sugar": "turbinado_sugar",
    "demerara sugar": "turbinado_sugar",
    "coarse sugar": "turbinado_sugar",
    "sparkling sugar": "turbinado_sugar",
    "light brown sugar": "brown_sugar",
    "dark brown sugar": "brown_sugar",
    "muscovado sugar": "brown_sugar",
    "coconut sugar": "brown_sugar",
    "palm sugar": "brown_sugar",
    "confectioners sugar": "powdered_sugar",
    "confectioner sugar": "powdered_sugar",
    "icing sugar": "powdered_sugar",
    "pure maple syrup": "maple_syrup",
    "agave": "agave_nectar",
    "agave syrup": "agave_nectar",
    "corn syrup": "honey",
    "golden syrup": "honey",
    # Flours & Baking
    "flour": "all_purpose_flour",
    "plain flour": "all_purpose_flour",
    "white flour": "all_purpose_flour",
    "unbleached flour": "all_purpose_flour",
    "unbleached all-purpose flour": "all_purpose_flour",
    "all purpose flour": "all_purpose_flour",
    "ap flour": "all_purpose_flour",
    "self-rising flour": "all_purpose_flour",
    "self raising flour": "all_purpose_flour",
    "pastry flour": "cake_flour",
    "00 flour": "bread_flour",
    "strong bread flour": "bread_flour",
    "wholemeal flour": "whole_wheat_flour",
    "whole grain flour": "whole_wheat_flour",
    "gluten-free flour": "all_purpose_flour",
    "gluten free all purpose flour": "all_purpose_flour",
    "cornflour": "cornstarch",
    "corn flour": "cornmeal",
    "corn starch": "cornstarch",
    "potato starch": "cornstarch",
    "tapioca starch": "tapioca_flour",
    "arrowroot": "cornstarch",
    "arrowroot powder": "cornstarch",
    "arrowroot starch": "cornstarch",
    "bicarbonate of soda": "baking_soda",
    "bicarb soda": "baking_soda",
    "baking bicarb": "baking_soda",
    "active dry yeast": "yeast",
    "instant yeast": "yeast",
    "rapid rise yeast": "yeast",
    "dry yeast": "yeast",
    "vanilla": "vanilla_extract",
    "pure vanilla extract": "vanilla_extract",
    "pure vanilla": "vanilla_extract",
    "vanilla essence": "vanilla_extract",
    "cocoa": "cocoa_powder",
    "unsweetened cocoa": "cocoa_powder",
    "unsweetened cocoa powder": "cocoa_powder",
    "dutch process cocoa": "cocoa_powder",
    "dutch-processed cocoa powder": "cocoa_powder",
    "chocolate chips": "dark_chocolate",
    "semisweet chocolate chips": "dark_chocolate",
    "semi-sweet chocolate chips": "dark_chocolate",
    "bittersweet chocolate": "dark_chocolate",
    "semi-sweet chocolate": "dark_chocolate",
    "dark chocolate chips": "dark_chocolate",
    "milk chocolate": "dark_chocolate",
    "milk chocolate chips": "dark_chocolate",
    "panko": "breadcrumbs",
    "panko breadcrumbs": "breadcrumbs",
    "panko bread crumbs": "breadcrumbs",
    "bread crumbs": "breadcrumbs",
    "italian breadcrumbs": "breadcrumbs",
    # Dairy & Eggs
    "egg": "eggs",
    "large egg": "eggs",
    "large eggs": "eggs",
    "whole egg": "eggs",
    "egg yolk": "egg_yolks",
    "egg white": "egg_whites",
    "heavy whipping cream": "heavy_cream",
    "whipping cream": "heavy_cream",
    "double cream": "heavy_cream",
    "single cream": "heavy_cream",
    "thickened cream": "heavy_cream",
    "half and half": "heavy_cream",
    "half-and-half": "heavy_cream",
    "cream": "heavy_cream",
    "yogurt": "greek_yogurt",
    "plain yogurt": "greek_yogurt",
    "plain greek yogurt": "greek_yogurt",
    "natural yogurt": "greek_yogurt",
    "full-fat yogurt": "greek_yogurt",
    "milk": "milk",
    "2% milk": "milk",
    "skim milk": "milk",
    "low fat milk": "milk",
    "dairy milk": "milk",
    "plant milk": "almond_milk",
    "non-dairy milk": "almond_milk",
    "nondairy milk": "almond_milk",
    "parmesan cheese": "parmesan",
    "parmigiano reggiano": "parmesan",
    "parmigiano-reggiano": "parmesan",
    "pecorino": "pecorino_romano",
    "pecorino cheese": "pecorino_romano",
    "cheddar cheese": "cheddar",
    "sharp cheddar": "cheddar",
    "sharp cheddar cheese": "cheddar",
    "mild cheddar": "cheddar",
    "white cheddar": "cheddar",
    "mozzarella cheese": "mozzarella",
    "fresh mozzarella": "mozzarella",
    "feta cheese": "feta",
    "ricotta cheese": "ricotta",
    "monterey jack": "monterey_jack",
    "monterey jack cheese": "monterey_jack",
    "colby jack": "cheddar",
    "mexican cheese blend": "cheddar",
    "mexican blend cheese": "cheddar",
    "shredded cheese": "cheddar",
    "gruyere cheese": "gruyere",
    "fontina cheese": "fontina",
    "provolone cheese": "provolone",
    "havarti cheese": "havarti",
    "gouda cheese": "gouda",
    "brie cheese": "brie",
    "manchego cheese": "manchego",
    "cotija": "cotija_cheese",
    "queso fresco": "cotija_cheese",
    "paneer cheese": "paneer",
    "mascarpone cheese": "mascarpone",
    "creme fraiche": "sour_cream",
    "crème fraîche": "sour_cream",
    "mexican crema": "sour_cream",
    "sweetened condensed milk": "condensed_milk",
    # Onions, Garlic & Aromatics
    "yellow onion": "onion",
    "white onion": "onion",
    "sweet onion": "onion",
    "brown onion": "onion",
    "vidalia onion": "onion",
    "onions": "onion",
    "red onions": "red_onion",
    "purple onion": "red_onion",
    "scallion": "green_onion",
    "scallions": "green_onion",
    "spring onion": "green_onion",
    "spring onions": "green_onion",
    "green onions": "green_onion",
    "shallots": "shallot",
    "garlic clove": "garlic",
    "garlic cloves": "garlic",
    "cloves garlic": "garlic",
    "minced garlic": "garlic",
    "fresh ginger": "ginger",
    "ginger root": "ginger",
    "gingerroot": "ginger",
    "fresh ginger root": "ginger",
    "minced ginger": "ginger",
    "grated ginger": "ginger",
    # Vegetables
    "courgette": "zucchini",
    "courgettes": "zucchini",
    "aubergine": "eggplant",
    "aubergines": "eggplant",
    "capsicum": "bell_pepper",
    "red bell pepper": "bell_pepper",
    "green bell pepper": "bell_pepper",
    "yellow bell pepper": "bell_pepper",
    "orange bell pepper": "bell_pepper",
    "sweet bell pepper": "bell_pepper",
    "red pepper": "bell_pepper",
    "green pepper": "bell_pepper",
    "sweet pepper": "bell_pepper",
    "sweet peppers": "bell_pepper",
    "bell peppers": "bell_pepper",
    "chili": "jalapeno",
    "chili pepper": "jalapeno",
    "red chili": "jalapeno",
    "green chili": "jalapeno",
    "jalapeño": "jalapeno",
    "jalapenos": "jalapeno",
    "jalapeños": "jalapeno",
    "jalapeno pepper": "jalapeno",
    "serrano": "serrano_pepper",
    "serrano chili": "serrano_pepper",
    "serrano chile": "serrano_pepper",
    "poblano": "poblano_pepper",
    "poblano chili": "poblano_pepper",
    "poblano chile": "poblano_pepper",
    "green chiles": "green_chiles",
    "diced green chiles": "green_chiles",
    "green chilies": "green_chiles",
    "chipotle in adobo": "chipotle_peppers",
    "chipotle pepper": "chipotle_peppers",
    "chipotle peppers in adobo": "chipotle_peppers",
    "potato": "russet_potato",
    "potatoes": "russet_potato",
    "baking potato": "russet_potato",
    "baking potatoes": "russet_potato",
    "idaho potato": "russet_potato",
    "yukon gold potato": "yukon_potato",
    "yukon gold potatoes": "yukon_potato",
    "gold potatoes": "yukon_potato",
    "yellow potatoes": "yukon_potato",
    "baby potatoes": "yukon_potato",
    "new potatoes": "yukon_potato",
    "red potatoes": "yukon_potato",
    "fingerling potatoes": "yukon_potato",
    "sweet potatoes": "sweet_potato",
    "yam": "sweet_potato",
    "yams": "sweet_potato",
    "tomatoes": "tomato",
    "plum tomato": "roma_tomato",
    "plum tomatoes": "roma_tomato",
    "vine tomatoes": "tomato",
    "heirloom tomato": "tomato",
    "grape tomatoes": "cherry_tomatoes",
    "diced tomatoes": "crushed_tomatoes",
    "canned diced tomatoes": "crushed_tomatoes",
    "fire roasted tomatoes": "crushed_tomatoes",
    "fire-roasted diced tomatoes": "crushed_tomatoes",
    "canned tomatoes": "crushed_tomatoes",
    "whole peeled tomatoes": "crushed_tomatoes",
    "san marzano tomatoes": "crushed_tomatoes",
    "chopped tomatoes": "crushed_tomatoes",
    "passata": "tomato_sauce",
    "tomato puree": "tomato_sauce",
    "tomato purée": "tomato_paste",
    "sundried tomatoes": "sun_dried_tomatoes",
    "sun-dried tomatoes": "sun_dried_tomatoes",
    "mushrooms": "mushroom",
    "cremini mushrooms": "mushroom",
    "crimini mushrooms": "mushroom",
    "button mushrooms": "mushroom",
    "white mushrooms": "mushroom",
    "baby bella mushrooms": "mushroom",
    "chestnut mushrooms": "mushroom",
    "brown mushrooms": "mushroom",
    "portabella": "portobello_mushroom",
    "portobello": "portobello_mushroom",
    "shiitake": "shiitake_mushroom",
    "carrots": "carrot",
    "baby carrots": "carrot",
    "celery stalks": "celery",
    "celery ribs": "celery",
    "baby spinach": "spinach",
    "fresh spinach": "spinach",
    "frozen spinach": "spinach",
    "rocket": "arugula",
    "wild rocket": "arugula",
    "baby arugula": "arugula",
    "lettuce": "romaine_lettuce",
    "mixed greens": "spring_mix",
    "salad greens": "spring_mix",
    "baby greens": "spring_mix",
    "green cabbage": "cabbage",
    "savoy cabbage": "cabbage",
    "purple cabbage": "red_cabbage",
    "coleslaw mix": "cabbage",
    "peas": "green_peas",
    "frozen peas": "green_peas",
    "sweet peas": "green_peas",
    "english peas": "green_peas",
    "garden peas": "green_peas",
    "sweet corn": "corn_kernels",
    "frozen corn": "corn_kernels",
    "canned corn": "corn_kernels",
    "corn on the cob": "corn",
    "mangetout": "snow_peas",
    "sugar snap peas": "snap_peas",
    "string beans": "green_beans",
    "french beans": "green_beans",
    "haricots verts": "green_beans",
    "cucumbers": "cucumber",
    "english cucumber": "cucumber",
    "persian cucumber": "cucumber",
    "radishes": "radish",
    "beets": "beet",
    "beetroot": "beet",
    "leeks": "leek",
    "parsnips": "parsnip",
    "turnips": "turnip",
    "artichoke hearts": "artichoke",
    "brussels sprout": "brussels_sprouts",
    "brussel sprouts": "brussels_sprouts",
    "cauliflower florets": "cauliflower",
    "broccoli florets": "broccoli",
    "sweetcorn": "corn_kernels",
    "swede": "rutabaga",
    # Herbs & Spices
    "coriander": "cilantro",
    "fresh coriander": "cilantro",
    "coriander leaves": "cilantro",
    "fresh cilantro": "cilantro",
    "cilantro leaves": "cilantro",
    "flat-leaf parsley": "parsley",
    "flat leaf parsley": "parsley",
    "italian parsley": "parsley",
    "fresh parsley": "parsley",
    "curly parsley": "parsley",
    "basil": "fresh_basil",
    "basil leaves": "fresh_basil",
    "sweet basil": "fresh_basil",
    "dried basil": "basil_dried",
    "dried oregano": "oregano",
    "fresh oregano": "oregano",
    "fresh thyme": "thyme",
    "dried thyme": "thyme",
    "thyme leaves": "thyme",
    "fresh rosemary": "rosemary",
    "dried rosemary": "rosemary",
    "fresh sage": "sage",
    "dried sage": "sage",
    "fresh dill": "dill",
    "dried dill": "dill",
    "dill weed": "dill",
    "fresh mint": "mint",
    "mint leaves": "mint",
    "fresh chives": "chives",
    "paprika": "sweet_paprika",
    "ground paprika": "sweet_paprika",
    "hungarian paprika": "sweet_paprika",
    "ground cumin": "cumin",
    "cumin seeds": "cumin",
    "ground coriander": "coriander_seed",
    "coriander powder": "coriander_seed",
    "coriander seeds": "coriander_seed",
    "ground cinnamon": "cinnamon",
    "cinnamon stick": "cinnamon",
    "cinnamon sticks": "cinnamon",
    "ground nutmeg": "nutmeg",
    "ground cloves": "cloves",
    "whole cloves": "cloves",
    "ground allspice": "allspice",
    "ground cardamom": "cardamom",
    "cardamom pods": "cardamom",
    "ground turmeric": "turmeric",
    "turmeric powder": "turmeric",
    "ground ginger": "ground_ginger",
    "dried ginger": "ground_ginger",
    "ginger powder": "ground_ginger",
    "chilli powder": "chili_powder",
    "red chili powder": "chili_powder",
    "kashmiri chili powder": "chili_powder",
    "bay leaf": "bay_leaves",
    "dried bay leaf": "bay_leaves",
    "italian herbs": "italian_seasoning",
    "mixed herbs": "italian_seasoning",
    "dried italian seasoning": "italian_seasoning",
    "taco seasoning": "chili_powder",
    "fajita seasoning": "chili_powder",
    "cajun seasoning": "cajun_seasoning",
    "creole seasoning": "cajun_seasoning",
    "old bay": "cajun_seasoning",
    "old bay seasoning": "cajun_seasoning",
    "pumpkin pie spice": "cinnamon",
    "apple pie spice": "cinnamon",
    "curry powder": "curry_powder",
    "madras curry powder": "curry_powder",
    "garam masala": "garam_masala",
    "five spice": "five_spice_powder",
    "chinese five spice": "five_spice_powder",
    "mustard powder": "mustard_seed",
    "dry mustard": "mustard_seed",
    "ground mustard": "mustard_seed",
    "fennel seeds": "fennel_seed",
    "sesame seeds": "sesame_seeds",
    "white sesame seeds": "sesame_seeds",
    "black sesame seeds": "sesame_seeds",
    "toasted sesame seeds": "sesame_seeds",
    # Fruits & Citrus
    "fresh lemon juice": "lemon_juice",
    "juice of lemon": "lemon_juice",
    "lemon zest": "lemon",
    "fresh lime juice": "lime_juice",
    "juice of lime": "lime_juice",
    "lime zest": "lime",
    "orange zest": "orange",
    "fresh orange juice": "orange_juice",
    "dried cranberries": "cranberries",
    "craisins": "cranberries",
    "sultanas": "raisins",
    "golden raisins": "raisins",
    "currants": "raisins",
    "medjool dates": "dates",
    "pitted dates": "dates",
    "apple": "apple",
    "granny smith apple": "apple",
    "honeycrisp apple": "apple",
    "gala apple": "apple",
    "fuji apple": "apple",
    "bananas": "banana",
    "strawberries": "strawberries",
    "blueberries": "blueberries",
    "raspberries": "raspberries",
    "blackberries": "blackberries",
    "mixed berries": "blueberries",
    "berries": "blueberries",
    "coconut": "shredded_coconut",
    "desiccated coconut": "shredded_coconut",
    "coconut flakes": "shredded_coconut",
    # Proteins
    "chicken": "chicken_breast",
    "chicken breasts": "chicken_breast",
    "chicken cutlets": "chicken_breast",
    "chicken tenderloins": "chicken_tenders",
    "chicken thighs": "chicken_thigh",
    "chicken legs": "chicken_drumsticks",
    "rotisserie chicken": "chicken_breast",
    "shredded chicken": "chicken_breast",
    "cooked chicken": "chicken_breast",
    "minced chicken": "ground_chicken",
    "beef": "beef_chuck",
    "stew beef": "beef_chuck",
    "beef stew meat": "beef_chuck",
    "chuck roast": "beef_chuck",
    "beef steak": "beef_tenderloin",
    "sirloin": "beef_tenderloin",
    "sirloin steak": "beef_tenderloin",
    "flank steak": "beef_tenderloin",
    "skirt steak": "beef_tenderloin",
    "ribeye": "beef_tenderloin",
    "strip steak": "beef_tenderloin",
    "beef mince": "ground_beef",
    "minced beef": "ground_beef",
    "hamburger meat": "ground_beef",
    "lean ground beef": "ground_beef",
    "pork": "pork_shoulder",
    "pork butt": "pork_shoulder",
    "pork loin": "pork_tenderloin",
    "pork chops": "pork_chop",
    "pork mince": "ground_pork",
    "minced pork": "ground_pork",
    "bacon strips": "bacon",
    "streaky bacon": "bacon",
    "center cut bacon": "bacon",
    "turkey": "ground_turkey",
    "turkey mince": "ground_turkey",
    "minced turkey": "ground_turkey",
    "turkey breast": "deli_turkey",
    "sausage": "italian_sausage",
    "pork sausage": "italian_sausage",
    "breakfast sausage": "italian_sausage",
    "andouille": "andouille_sausage",
    "kielbasa": "smoked_sausage",
    "chorizo sausage": "chorizo",
    "lamb": "lamb_shoulder",
    "lamb mince": "ground_lamb",
    "minced lamb": "ground_lamb",
    "prawns": "shrimp",
    "king prawns": "shrimp",
    "tiger prawns": "shrimp",
    "jumbo shrimp": "shrimp",
    "large shrimp": "shrimp",
    "salmon fillets": "salmon",
    "salmon fillet": "salmon",
    "white fish": "cod",
    "white fish fillets": "cod",
    "cod fillets": "cod",
    "tilapia fillets": "tilapia",
    "canned tuna": "tuna",
    "tuna in water": "tuna",
    "firm tofu": "tofu",
    "extra-firm tofu": "tofu",
    "extra firm tofu": "tofu",
    "silken tofu": "tofu",
    # Grains, Pasta, Bread & Legumes
    "spaghetti": "pasta",
    "penne": "pasta",
    "rigatoni": "pasta",
    "fettuccine": "pasta",
    "linguine": "pasta",
    "macaroni": "pasta",
    "elbow macaroni": "pasta",
    "fusilli": "pasta",
    "farfalle": "pasta",
    "rotini": "pasta",
    "ziti": "pasta",
    "orzo": "pasta",
    "orecchiette": "pasta",
    "bucatini": "pasta",
    "pappardelle": "pasta",
    "tagliatelle": "pasta",
    "angel hair": "pasta",
    "lasagna noodles": "pasta",
    "lasagne sheets": "pasta",
    "shells": "pasta",
    "pasta shells": "pasta",
    "gnocchi": "pasta",
    "tortellini": "pasta",
    "ravioli": "pasta",
    "white rice": "rice",
    "long grain rice": "rice",
    "long-grain white rice": "rice",
    "basmati rice": "jasmine_rice",
    "short grain rice": "sushi_rice",
    "risotto rice": "arborio_rice",
    "rolled oats": "oats",
    "old-fashioned oats": "oats",
    "old fashioned rolled oats": "oats",
    "quick oats": "oats",
    "steel cut oats": "oats",
    "oatmeal": "oats",
    "oat flour": "oats",
    "bread": "whole_wheat_bread",
    "white bread": "sourdough_bread",
    "crusty bread": "sourdough_bread",
    "french bread": "sourdough_bread",
    "baguette": "sourdough_bread",
    "ciabatta": "sourdough_bread",
    "brioche": "sourdough_bread",
    "sandwich bread": "whole_wheat_bread",
    "toast": "whole_wheat_bread",
    "hamburger buns": "sourdough_bread",
    "burger buns": "sourdough_bread",
    "hot dog buns": "sourdough_bread",
    "tortilla": "flour_tortilla",
    "tortillas": "flour_tortilla",
    "flour tortillas": "flour_tortilla",
    "corn tortillas": "corn_tortilla",
    "wraps": "flour_tortilla",
    "pita": "pita_bread",
    "naan bread": "naan",
    "garbanzo beans": "chickpeas",
    "canned chickpeas": "chickpeas",
    "cannellini beans": "white_beans",
    "great northern beans": "white_beans",
    "butter beans": "white_beans",
    "haricot beans": "navy_beans",
    "red kidney beans": "kidney_beans",
    "red lentils": "lentils",
    "green lentils": "lentils",
    "brown lentils": "lentils",
    "french lentils": "lentils",
    "black lentils": "lentils",
    "polenta": "cornmeal",
    "grits": "cornmeal",
    # Broths, Condiments, Sauces & Vinegars
    "broth": "chicken_broth",
    "stock": "chicken_broth",
    "chicken stock": "chicken_broth",
    "low-sodium chicken broth": "chicken_broth",
    "beef stock": "beef_broth",
    "vegetable stock": "vegetable_broth",
    "veggie broth": "vegetable_broth",
    "veggie stock": "vegetable_broth",
    "ice": "water",
    "ice cubes": "water",
    "ice water": "water",
    "cold water": "water",
    "warm water": "water",
    "hot water": "water",
    "boiling water": "water",
    "sparkling water": "water",
    "vinegar": "white_wine_vinegar",
    "white vinegar": "white_wine_vinegar",
    "distilled white vinegar": "white_wine_vinegar",
    "cider vinegar": "apple_cider_vinegar",
    "rice wine vinegar": "rice_vinegar",
    "seasoned rice vinegar": "rice_vinegar",
    "balsamic": "balsamic_vinegar",
    "balsamic glaze": "balsamic_vinegar",
    "shoyu": "soy_sauce",
    "light soy sauce": "soy_sauce",
    "dark soy sauce": "soy_sauce",
    "low-sodium soy sauce": "soy_sauce",
    "reduced-sodium soy sauce": "soy_sauce",
    "tamari": "soy_sauce",
    "coconut aminos": "soy_sauce",
    "liquid aminos": "soy_sauce",
    "mayo": "mayonnaise",
    "mustard": "dijon_mustard",
    "yellow mustard": "dijon_mustard",
    "spicy brown mustard": "whole_grain_mustard",
    "stone ground mustard": "whole_grain_mustard",
    "grainy mustard": "whole_grain_mustard",
    "worcestershire": "worcestershire_sauce",
    "sriracha": "hot_sauce",
    "tabasco": "hot_sauce",
    "frank's redhot": "buffalo_sauce",
    "barbecue sauce": "bbq_sauce",
    "tomato ketchup": "ketchup",
    "catsup": "ketchup",
    "salsa": "salsa",
    "pico de gallo": "salsa",
    "marinara": "marinara_sauce",
    "spaghetti sauce": "marinara_sauce",
    "pasta sauce": "marinara_sauce",
    "pizza sauce": "marinara_sauce",
    "pesto": "basil_pesto",
    "red curry paste": "curry_paste",
    "green curry paste": "curry_paste",
    "thai curry paste": "curry_paste",
    "miso": "miso_paste",
    "white miso": "miso_paste",
    "red miso": "miso_paste",
    "tahini paste": "tahini",
    "smooth peanut butter": "peanut_butter",
    "creamy peanut butter": "peanut_butter",
    "crunchy peanut butter": "peanut_butter",
    "coconut milk": "coconut_milk",
    "full-fat coconut milk": "coconut_milk",
    "light coconut milk": "coconut_milk",
    "unsweetened coconut milk": "coconut_milk",
    "white wine": "dry_white_wine",
    "dry white wine": "dry_white_wine",
    "red wine": "dry_red_wine",
    "dry red wine": "dry_red_wine",
    "cooking wine": "dry_white_wine",
    "shaoxing wine": "mirin",
    "rice wine": "mirin",
    "sake": "mirin",
    "sherry": "dry_white_wine",
    "beer": "beer",
    "lager": "beer",
    "ale": "beer",
    "stout": "beer",
    "coffee": "espresso",
    "brewed coffee": "espresso",
    "espresso powder": "espresso",
    "instant coffee": "espresso",
    # Nuts & Seeds
    "sliced almonds": "almonds",
    "slivered almonds": "almonds",
    "almond meal": "almond_flour",
    "walnut halves": "walnuts",
    "pecan halves": "pecans",
    "pine nut": "pine_nuts",
    "pignoli": "pine_nuts",
    "cashew nuts": "cashews",
    "roasted peanuts": "peanuts",
    "pepitas": "pumpkin_seeds",
    "sunflower seed": "sunflower_seeds",
    "flaxseed": "flax_seeds",
    "flax meal": "flax_seeds",
    "ground flaxseed": "flax_seeds",
    "chia seed": "chia_seeds",
    "hemp hearts": "hemp_seeds",
}


def _clean_swap_language(text: str) -> str:
    if not text or "swap" not in text.lower():
        return text
    text = re.sub(r"\bswaps\b", "substitutions", text, flags=re.I)
    text = re.sub(r"\bswap\b", "substitution", text, flags=re.I)
    return text


def _singularize(token: str) -> str:
    if len(token) <= 3:
        return token
    if token.endswith("ies") and len(token) > 4:
        return token[:-3] + "y"
    if token.endswith("ves") and len(token) > 4:
        return token[:-3] + "f"
    if token.endswith("oes") and len(token) > 4:
        return token[:-2]
    if token.endswith(("ches", "shes", "xes", "zes")):
        return token[:-2]
    if token.endswith("s") and not token.endswith(("ss", "us", "is")):
        return token[:-1]
    return token


def _norm_phrase(text: str) -> str:
    s = text.lower().strip()
    s = s.replace("’", "'").replace("–", "-").replace("—", "-")
    s = re.sub(r"[^a-z0-9'\-\s]", " ", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s


@dataclass
class NormalizedIngredientResult:
    ingredients: list[dict[str, Any]]
    unmatched_required: list[str]
    dropped_minor: list[str]

    @property
    def is_valid(self) -> bool:
        return len(self.unmatched_required) == 0 and len(self.ingredients) >= 2


@dataclass
class UnmatchedIngredientTracker:
    required_counts: Counter[str] = field(default_factory=Counter)
    minor_counts: Counter[str] = field(default_factory=Counter)
    sample_recipes: dict[str, list[str]] = field(default_factory=lambda: defaultdict(list))
    recipes_evaluated: int = 0
    recipes_accepted: int = 0
    recipes_rejected: int = 0
    minor_lines_dropped: int = 0

    def record(self, recipe_title: str, result: NormalizedIngredientResult) -> None:
        self.recipes_evaluated += 1
        self.minor_lines_dropped += len(result.dropped_minor)
        for m in result.dropped_minor:
            self.minor_counts[m] += 1
        if result.is_valid:
            self.recipes_accepted += 1
        else:
            self.recipes_rejected += 1
            for req in result.unmatched_required:
                self.required_counts[req] += 1
                samples = self.sample_recipes[req]
                if len(samples) < 3 and recipe_title not in samples:
                    samples.append(recipe_title)

    def build_report(self, top_n: int = 100) -> dict[str, Any]:
        accept_rate = (
            round(100.0 * self.recipes_accepted / self.recipes_evaluated, 2)
            if self.recipes_evaluated
            else 0.0
        )
        return {
            "summary": {
                "recipesEvaluated": self.recipes_evaluated,
                "recipesAccepted": self.recipes_accepted,
                "recipesRejected": self.recipes_rejected,
                "acceptanceRatePercent": accept_rate,
                "minorLinesDropped": self.minor_lines_dropped,
                "uniqueMissingRequired": len(self.required_counts),
                "uniqueDroppedMinor": len(self.minor_counts),
            },
            "topMissingRequiredIngredients": [
                {
                    "ingredient": name,
                    "missedRecipeCount": count,
                    "sampleRecipes": self.sample_recipes.get(name, []),
                }
                for name, count in self.required_counts.most_common(top_n)
            ],
            "topDroppedMinorIngredients": [
                {
                    "ingredient": name,
                    "droppedCount": count,
                }
                for name, count in self.minor_counts.most_common(top_n)
            ],
        }

    def build_markdown_summary(self, top_n: int = 40) -> str:
        report = self.build_report(top_n=top_n)
        s = report["summary"]
        lines = [
            "# Top Missing Pantry Ingredients Report",
            "",
            f"- Recipes evaluated: **{s['recipesEvaluated']}**",
            f"- Accepted (100% required pantry match): **{s['recipesAccepted']}** ({s['acceptanceRatePercent']}%)",
            f"- Quarantined (missing required ingredient): **{s['recipesRejected']}**",
            f"- Minor optional/garnish lines dropped: **{s['minorLinesDropped']}**",
            "",
            "## Top Missing Required Ingredients (Candidates for Pantry Additions / Synonyms)",
            "",
            "| Rank | Normalized Ingredient | Recipes Blocked | Example Recipes |",
            "| ---: | :--- | ---: | :--- |",
        ]
        for idx, item in enumerate(report["topMissingRequiredIngredients"], 1):
            examples = "; ".join(item["sampleRecipes"][:2])
            lines.append(
                f"| {idx} | `{item['ingredient']}` | {item['missedRecipeCount']} | {examples} |"
            )
        lines.extend(
            [
                "",
                "## Top Dropped Minor / Optional Ingredients",
                "",
                "| Rank | Normalized Ingredient | Times Dropped |",
                "| ---: | :--- | ---: |",
            ]
        )
        for idx, item in enumerate(report["topDroppedMinorIngredients"][:25], 1):
            lines.append(f"| {idx} | `{item['ingredient']}` | {item['droppedCount']} |")
        return "\n".join(lines) + "\n"


class StrictPantryNormalizer:
    """Strictly resolves ingredient text to canonical Pantry keys."""

    def __init__(self, taxonomy_path: Path = DEFAULT_TAXONOMY_PATH) -> None:
        raw = json.loads(taxonomy_path.read_text(encoding="utf-8"))
        self.profiles: dict[str, dict[str, Any]] = {}
        self.exact_lookup: dict[str, str] = {}
        self.key_tokens: dict[str, set[str]] = {}
        self.alias_phrases: list[tuple[str, str]] = []

        for item in raw.get("ingredients", []):
            key = item["key"]
            self.profiles[key] = item
            # Register canonical key, display name, and all Dart aliases
            candidates = [
                key.replace("_", " "),
                item["name"],
                *(item.get("aliases") or []),
            ]
            for c in candidates:
                norm = _norm_phrase(c)
                if norm:
                    self.exact_lookup.setdefault(norm, key)
                    self.exact_lookup.setdefault(norm.replace("-", " "), key)
                    # Also register singularized form
                    sing = " ".join(_singularize(t) for t in norm.split())
                    if sing:
                        self.exact_lookup.setdefault(sing, key)
            toks = {
                _singularize(t)
                for t in key.split("_")
                if len(t) >= 3
            }
            self.key_tokens[key] = toks

        # Register validated culinary synonyms (skip any whose target isn't in taxonomy)
        for phrase, target_key in CULINARY_SYNONYMS.items():
            if target_key not in self.profiles:
                continue
            norm = _norm_phrase(phrase)
            self.exact_lookup[norm] = target_key
            self.exact_lookup[norm.replace("-", " ")] = target_key
            sing = " ".join(_singularize(t) for t in norm.split())
            if sing:
                self.exact_lookup.setdefault(sing, target_key)

        # Longest phrases first for substring boundary matching
        self.alias_phrases = sorted(
            [(p, k) for p, k in self.exact_lookup.items() if len(p) >= 4],
            key=lambda kv: len(kv[0]),
            reverse=True,
        )

    def parse_qty_and_unit(self, raw_line: str) -> tuple[float, str, str]:
        """Extracts (quantity, unit, remaining_ingredient_text) from a raw line."""
        s = (raw_line or "").strip()
        for sym, val in FRACTION_MAP.items():
            if sym in s:
                s = s.replace(sym, val)
        s = re.sub(r"\s+", " ", s).strip()

        qty = 1.0
        rest = s

        # Handle range like "1-2 cups" or "1 to 2 tbsp"
        m = re.match(
            r"^(?:about\s+|approx\.?\s+)?(\d+(?:\.\d+)?)\s*(?:-|to|–|—)\s*(\d+(?:\.\d+)?)\b(.*)$",
            s,
            flags=re.I,
        )
        if m:
            qty = (float(m.group(1)) + float(m.group(2))) / 2.0
            rest = m.group(3).strip()
        else:
            # Mixed number: "1 1/2"
            m = re.match(r"^(\d+)\s+(\d+)\s*/\s*(\d+)\b(.*)$", s)
            if m:
                qty = float(m.group(1)) + float(m.group(2)) / max(1.0, float(m.group(3)))
                rest = m.group(4).strip()
            else:
                # Fraction: "1/2"
                m = re.match(r"^(\d+)\s*/\s*(\d+)\b(.*)$", s)
                if m:
                    qty = float(m.group(1)) / max(1.0, float(m.group(2)))
                    rest = m.group(3).strip()
                else:
                    # Mixed decimal from unicode replacement: "1 0.5"
                    m = re.match(r"^(\d+)\s+(0\.\d+)\b(.*)$", s)
                    if m:
                        qty = float(m.group(1)) + float(m.group(2))
                        rest = m.group(3).strip()
                    else:
                        # Plain number
                        m = re.match(r"^(\d+(?:\.\d+)?)\b(.*)$", s)
                        if m:
                            qty = float(m.group(1))
                            rest = m.group(2).strip()

        # Strip parenthetical package sizes immediately after qty, e.g. "(14.5 oz)"
        rest = re.sub(r"^\([^)]{1,28}\)\s*", "", rest).strip()

        unit = ""
        for canonical_unit, pat in UNIT_PATTERNS:
            um = re.match(pat, rest, flags=re.I)
            if um:
                unit = canonical_unit
                rest = rest[um.end() :].strip()
                # Strip secondary unit like "(400g)" or "of "
                rest = re.sub(r"^\([^)]{1,28}\)\s*", "", rest).strip()
                rest = re.sub(r"^of\s+", "", rest, flags=re.I).strip()
                break

        qty = round(max(0.1, min(qty, 5000.0)), 2)
        return qty, unit or "unit", rest

    def _strip_prep_to_core(self, raw_name: str) -> tuple[str, str]:
        """Returns (core_candidate_text, extracted_prep_note)."""
        s = raw_name.strip()
        notes: list[str] = []

        # Pull parenthetical notes
        for pm in re.findall(r"\(([^)]*)\)", s):
            p = pm.strip()
            if p and len(p) <= 45 and not re.search(r"\d+\s*(?:g|ml|oz|lb|kg)\b", p, re.I):
                notes.append(p)
        s = re.sub(r"\([^)]*\)", " ", s)

        # Pull trailing comma prep phrase (e.g. "yellow onion, finely diced")
        if "," in s:
            head, tail = s.split(",", 1)
            if len(head.strip()) >= 3:
                tail_clean = tail.strip()
                if tail_clean and len(tail_clean) <= 50:
                    notes.append(tail_clean)
                s = head

        # Remove trailing "for serving / to taste / divided" clauses
        s = re.sub(
            r"\b(?:to taste|as needed|for serving|for garnish|to garnish|to serve|"
            r"divided|plus more.*|optional.*)$",
            "",
            s,
            flags=re.I,
        )
        s = re.sub(r"\s+", " ", s).strip(" ,;:-*")
        note_str = _clean_swap_language(", ".join(notes)[:80])
        return s, note_str

    def match_key(self, raw_name: str) -> str | None:
        """Strictly resolves an ingredient name to a canonical Pantry key, or None."""
        core, _ = self._strip_prep_to_core(raw_name)
        if not core:
            return None

        norm = _norm_phrase(core)
        if not norm:
            return None

        # 1. Exact lookup (original & hyphen-normalized & singularized)
        for cand in (
            norm,
            norm.replace("-", " "),
            " ".join(_singularize(t) for t in norm.split()),
        ):
            if cand in self.exact_lookup:
                return self.exact_lookup[cand]

        # 2. Strip noise/prep adjectives and retry exact lookup
        tokens = [
            t for t in norm.replace("-", " ").split()
            if t not in PREP_AND_NOISE_WORDS and not t.isdigit()
        ]
        if not tokens:
            return None

        stripped = " ".join(tokens)
        stripped_sing = " ".join(_singularize(t) for t in tokens)
        for cand in (stripped, stripped_sing):
            if cand in self.exact_lookup:
                return self.exact_lookup[cand]

        # 3. Try trailing 2-word and 3-word noun phrases (e.g. "boneless chicken breast" -> "chicken breast")
        for n in (3, 2):
            if len(tokens) > n:
                tail = " ".join(tokens[-n:])
                tail_sing = " ".join(_singularize(t) for t in tokens[-n:])
                for cand in (tail, tail_sing):
                    if cand in self.exact_lookup:
                        return self.exact_lookup[cand]

        # 4. Word-boundary phrase match against known multi-word canonical/alias phrases
        padded = f" {stripped} "
        padded_sing = f" {stripped_sing} "
        for phrase, key in self.alias_phrases:
            if " " not in phrase and len(tokens) > 1:
                # Avoid matching single generic words inside unrelated phrases yet
                continue
            needle = f" {phrase} "
            if needle in padded or needle in padded_sing:
                return key

        # 5. Controlled head-noun / token overlap match against the 534 canonical Pantry keys
        sig_tokens = [_singularize(t) for t in tokens if len(t) >= 3]
        if not sig_tokens:
            return None

        # Exact single head-noun match (last word, e.g. "organic honeycrisp apples" -> "apple")
        head = sig_tokens[-1]
        if head in self.exact_lookup:
            # Guard against false matches like "peanut oil" -> "oil" (already caught above)
            # or "chicken broth" -> "broth" (already caught above) or "coconut cream" -> "cream"
            if len(sig_tokens) == 1 or head not in {"sauce", "paste", "powder", "oil", "milk", "cream", "butter", "cheese", "broth", "stock", "vinegar", "flour", "sugar", "beans", "pepper", "seeds", "bread", "rice", "noodles", "water", "juice"}:
                return self.exact_lookup[head]

        query_set = set(sig_tokens)
        best_key: str | None = None
        best_score = 0.0
        for key, key_toks in self.key_tokens.items():
            if not key_toks:
                continue
            overlap = len(query_set & key_toks)
            if overlap == 0:
                continue
            head_match = 1.5 if head in key_toks else 0.0
            coverage = overlap / len(key_toks)
            score = overlap + coverage + head_match
            if score > best_score and (overlap >= 2 or (head_match > 0 and coverage >= 1.0)):
                best_score = score
                best_key = key

        return best_key

    def _split_compound_line(self, raw_line: str) -> list[str]:
        """Splits obvious compound seasoning lines like 'salt and black pepper'."""
        lower = raw_line.lower()
        if re.search(r"\bsalt\s+(?:and|&)\s+(?:freshly\s+)?(?:ground\s+|cracked\s+)?(?:black\s+)?pepper\b", lower):
            return ["1/2 tsp kosher salt", "1/4 tsp black pepper"]
        return [raw_line]

    def normalize_ingredients(
        self,
        raw_lines: list[str] | list[dict[str, Any]],
    ) -> NormalizedIngredientResult:
        """
        Normalizes a list of raw ingredient strings OR pre-parsed dicts
        (such as from TheMealDB/curated JSON) strictly against Pantry keys.
        """
        normalized: list[dict[str, Any]] = []
        seen_keys: set[str] = set()
        unmatched_required: list[str] = []
        dropped_minor: list[str] = []

        expanded: list[tuple[str, float | None, str | None, bool]] = []
        for entry in raw_lines:
            if isinstance(entry, dict):
                name = str(entry.get("name") or "").strip()
                if not name:
                    continue
                qty = float(entry.get("quantity") or 1.0)
                unit = str(entry.get("unit") or "unit").strip() or "unit"
                opt = bool(entry.get("optional", False))
                expanded.append((name, qty, unit, opt))
            else:
                text = str(entry or "").strip()
                if not text or NON_INGREDIENT_LINE.match(text):
                    continue
                # Skip header lines ending with ":"
                if text.endswith(":") and len(text) < 48:
                    continue
                for piece in self._split_compound_line(text):
                    expanded.append((piece, None, None, False))

        for raw_text, preset_qty, preset_unit, preset_opt in expanded:
            is_minor = preset_opt or bool(MINOR_OPTIONAL_MARKERS.search(raw_text))
            if preset_qty is not None and preset_unit is not None:
                qty, unit, body = round(max(0.1, preset_qty), 2), preset_unit, raw_text
            else:
                qty, unit, body = self.parse_qty_and_unit(raw_text)

            if not body or NON_INGREDIENT_LINE.match(body):
                continue

            # Handle "X or Y" alternatives cleanly
            key: str | None = None
            note = ""
            if re.search(r"\bor\b", body, flags=re.I) and len(body) < 90:
                parts = [p.strip() for p in re.split(r"\bor\b", body, maxsplit=1, flags=re.I)]
                for idx, part in enumerate(parts):
                    matched = self.match_key(part)
                    if matched:
                        key = matched
                        _, note = self._strip_prep_to_core(part)
                        break
            else:
                key = self.match_key(body)
                _, note = self._strip_prep_to_core(body)

            if key is None:
                core_clean, _ = self._strip_prep_to_core(body)
                missing_label = _norm_phrase(core_clean) or _norm_phrase(body)
                if not missing_label:
                    continue
                if is_minor:
                    dropped_minor.append(missing_label)
                else:
                    unmatched_required.append(missing_label)
                continue

            if key in seen_keys:
                continue
            seen_keys.add(key)

            profile = self.profiles[key]
            normalized.append(
                {
                    "ingredientKey": key,
                    "name": profile["name"],
                    "quantity": qty,
                    "unit": unit[:18],
                    "note": note,
                    "optional": is_minor,
                }
            )

        return NormalizedIngredientResult(
            ingredients=normalized,
            unmatched_required=unmatched_required,
            dropped_minor=dropped_minor,
        )
