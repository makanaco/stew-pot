import gzip
import json
import sys
import tempfile
import unittest
from pathlib import Path

PIPELINE_DIR = Path(__file__).resolve().parents[1]
if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

from build_catalog import build_catalog
from crawler import infer_meal_slots
from deduplicator import deduplicate_recipes
from ingredient_normalizer import (
    DEFAULT_TAXONOMY_PATH,
    StrictPantryNormalizer,
    UnmatchedIngredientTracker,
)
from step_reworder import (
    _has_high_ngram_overlap,
    build_neutral_description,
    reword_basic_steps,
)


class StrictPantryNormalizerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.normalizer = StrictPantryNormalizer(DEFAULT_TAXONOMY_PATH)

    def test_taxonomy_loaded_and_synonyms_valid(self) -> None:
        self.assertGreaterEqual(len(self.normalizer.profiles), 500)
        self.assertEqual(self.normalizer.match_key("courgettes"), "zucchini")
        self.assertEqual(self.normalizer.match_key("aubergine"), "eggplant")
        self.assertEqual(self.normalizer.match_key("caster sugar"), "sugar")
        self.assertEqual(self.normalizer.match_key("scallions"), "green_onion")
        self.assertEqual(self.normalizer.match_key("double cream"), "heavy_cream")
        self.assertEqual(
            self.normalizer.match_key("boneless skinless chicken breasts, diced"),
            "chicken_breast",
        )

    def test_compound_salt_and_pepper_split(self) -> None:
        res = self.normalizer.normalize_ingredients(
            [
                "2 tbsp extra-virgin olive oil",
                "1 lb chicken breast",
                "Kosher salt and freshly ground black pepper, to taste",
            ]
        )
        self.assertTrue(res.is_valid)
        keys = {i["ingredientKey"] for i in res.ingredients}
        self.assertIn("olive_oil", keys)
        self.assertIn("chicken_breast", keys)
        self.assertIn("kosher_salt", keys)
        self.assertIn("black_pepper", keys)

    def test_drops_minor_unmatched_garnish_but_rejects_missing_required(self) -> None:
        tracker = UnmatchedIngredientTracker()

        # Recipe 1: all required match, 1 minor garnish unmatched -> ACCEPTED with garnish dropped
        r1 = self.normalizer.normalize_ingredients(
            [
                "1 lb chicken breast",
                "2 cloves garlic, minced",
                "1 tbsp olive oil",
                "2 tbsp rare purple micro-petals, for garnish",
            ]
        )
        tracker.record("Garlic Chicken", r1)
        self.assertTrue(r1.is_valid)
        self.assertEqual(len(r1.unmatched_required), 0)
        self.assertEqual(len(r1.dropped_minor), 1)
        for ing in r1.ingredients:
            self.assertIn(ing["ingredientKey"], self.normalizer.profiles)

        # Recipe 2: 1 required ingredient missing -> QUARANTINED and tallied in report
        r2 = self.normalizer.normalize_ingredients(
            [
                "1 cup all-purpose flour",
                "2 tbsp dragonfruit glaze essence",
            ]
        )
        tracker.record("Mystery Tart", r2)
        self.assertFalse(r2.is_valid)
        self.assertEqual(len(r2.unmatched_required), 1)

        report = tracker.build_report()
        self.assertEqual(report["summary"]["recipesAccepted"], 1)
        self.assertEqual(report["summary"]["recipesRejected"], 1)
        self.assertEqual(report["summary"]["minorLinesDropped"], 1)
        self.assertEqual(
            report["topMissingRequiredIngredients"][0]["sampleRecipes"],
            ["Mystery Tart"],
        )


class StepReworderTests(unittest.TestCase):
    def test_rewords_steps_without_verbatim_prose_or_swap_word(self) -> None:
        source_steps = [
            "My grandmother always said you must preheat your oven to 400°F and swap butter for oil before lining your rimmed baking sheet with love.",
            "In a large skillet over medium-high heat, lovingly sauté the minced garlic and yellow onion for 6 minutes until fragrant and golden brown.",
            "Bake the seasoned chicken breast on the baking sheet at 400°F for 22 minutes until juicy and cooked all the way through.",
        ]
        ingredients = [
            {"ingredientKey": "chicken_breast", "name": "Chicken Breast"},
            {"ingredientKey": "garlic", "name": "Garlic"},
            {"ingredientKey": "onion", "name": "Yellow Onion"},
            {"ingredientKey": "olive_oil", "name": "Olive Oil"},
        ]
        rewritten = reword_basic_steps(source_steps, ingredients)
        self.assertGreaterEqual(len(rewritten), 2)
        full_source = " ".join(source_steps)
        for step in rewritten:
            txt = step["instruction"]
            self.assertNotIn("swap", txt.lower())
            self.assertNotIn("grandmother", txt.lower())
            self.assertFalse(
                _has_high_ngram_overlap(txt, full_source, n=5),
                f"Detected verbatim 5-gram overlap in: {txt}",
            )

        desc = build_neutral_description(
            meal_slots=["dinner"],
            tags=["Italian", "Quick & Easy"],
            ingredients=ingredients,
            total_minutes=30,
        )
        self.assertNotIn("swap", desc.lower())
        self.assertIn("Italian", desc)


class DeduplicatorTests(unittest.TestCase):
    def test_aggressive_dedup_keeps_best_and_preserves_distinct_variants(self) -> None:
        base_ings = [
            {"ingredientKey": "banana", "name": "Banana"},
            {"ingredientKey": "all_purpose_flour", "name": "Flour"},
            {"ingredientKey": "eggs", "name": "Eggs"},
            {"ingredientKey": "cinnamon", "name": "Cinnamon"},
            {"ingredientKey": "walnuts", "name": "Walnuts"},
        ]
        recipes = [
            {
                "id": "web_a_1",
                "title": "The Best Easy Homemade Banana Bread",
                "sourceName": "Blog A",
                "sourceUrl": "https://example.com/banana-bread/?utm_source=rss",
                "imageUrl": "https://example.com/img.jpg",
                "prepMinutes": 10,
                "cookMinutes": 50,
                "ingredients": base_ings,
                "steps": [{"stepNumber": 1, "title": "Bake", "instruction": "Bake."}],
                "nutritionPerServing": {"calories": 240, "proteinGrams": 5},
                "useCalculatedNutrition": False,
                "tags": ["Bread & Baking"],
            },
            {
                "id": "web_b_2",
                "title": "Banana Bread",
                "sourceName": "Blog B",
                "sourceUrl": "https://other.com/banana-bread",
                "imageUrl": None,
                "prepMinutes": 10,
                "cookMinutes": 50,
                "ingredients": base_ings,
                "steps": [{"stepNumber": 1, "title": "Bake", "instruction": "Bake."}],
                "nutritionPerServing": {"calories": 0},
                "useCalculatedNutrition": True,
                "tags": ["Bread & Baking"],
            },
            {
                "id": "web_c_3",
                "title": "Vegan Black Bean Chili",
                "sourceName": "Blog C",
                "sourceUrl": "https://other.com/vegan-chili",
                "ingredients": [
                    {"ingredientKey": "black_beans", "name": "Black Beans"},
                    {"ingredientKey": "crushed_tomatoes", "name": "Crushed Tomatoes"},
                    {"ingredientKey": "cumin", "name": "Cumin"},
                    {"ingredientKey": "bell_pepper", "name": "Bell Pepper"},
                ],
                "steps": [{"stepNumber": 1, "title": "Simmer", "instruction": "Simmer."}],
            },
            {
                "id": "web_d_4",
                "title": "Beef Chili",
                "sourceName": "Blog D",
                "sourceUrl": "https://other.com/beef-chili",
                "ingredients": [
                    {"ingredientKey": "ground_beef", "name": "Ground Beef"},
                    {"ingredientKey": "kidney_beans", "name": "Kidney Beans"},
                    {"ingredientKey": "chili_powder", "name": "Chili Powder"},
                    {"ingredientKey": "cheddar", "name": "Cheddar"},
                ],
                "steps": [{"stepNumber": 1, "title": "Simmer", "instruction": "Simmer."}],
            },
        ]
        deduped, stats = deduplicate_recipes(recipes)
        ids = {r["id"] for r in deduped}
        self.assertEqual(len(deduped), 3)
        self.assertIn("web_a_1", ids)  # Higher-quality photo+nutrition Banana Bread won
        self.assertNotIn("web_b_2", ids)
        self.assertIn("web_c_3", ids)
        self.assertIn("web_d_4", ids)
        self.assertEqual(stats.dropped_by_title, 1)


class BuildCatalogEndToEndTests(unittest.TestCase):
    def test_offline_curated_build_outputs_shards_and_delta_sql(self) -> None:
        repo_root = PIPELINE_DIR.parents[1]
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = Path(tmp) / "catalog"
            manifest = build_catalog(
                out_dir=out_dir,
                curated_path=repo_root / "assets" / "recipes" / "standard_catalog.json",
                sources_path=PIPELINE_DIR / "sources.json",
                taxonomy_path=DEFAULT_TAXONOMY_PATH,
                previous_store_path=None,
                previous_state_path=None,
                base_url="https://stewpot.pages.dev/catalog",
                offline_curated_only=True,
                shard_size=100,
                d1_prod_max_recipes=150,
                d1_staging_max_total=50,
            )
            self.assertEqual(manifest["schemaVersion"], 2)
            self.assertGreaterEqual(manifest["totalRecipes"], 180)
            self.assertGreaterEqual(len(manifest["shards"]), 2)
            self.assertTrue((out_dir / "manifest.json").exists())
            self.assertTrue((out_dir / "d1_delta_prod.sql").exists())
            self.assertTrue((out_dir / "d1_delta_staging.sql").exists())
            self.assertTrue((out_dir / "unmatched_ingredients_report.json").exists())
            self.assertTrue((out_dir / "unmatched_ingredients_report.md").exists())
            self.assertTrue((out_dir / "_pipeline" / "crawl_state.json.gz").exists())
            self.assertEqual(manifest["stats"]["d1ProdBatchUpserts"], 150)

            # Verify every recipe in shard 0 has 100% valid pantry keys
            shard_file = out_dir / "shards" / f"{manifest['shards'][0]['id']}.json.gz"
            shard_data = json.loads(gzip.decompress(shard_file.read_bytes()).decode())
            normalizer = StrictPantryNormalizer(DEFAULT_TAXONOMY_PATH)
            for r in shard_data["recipes"]:
                for ing in r["ingredients"]:
                    self.assertIn(ing["ingredientKey"], normalizer.profiles)


class MealSlotClassificationTests(unittest.TestCase):
    def test_desserts_classified_accurately_and_savory_pies_protected(self) -> None:
        self.assertEqual(infer_meal_slots("Carrot Cake", "Dessert", ["Dessert", "Cake"]), ["dessert"])
        self.assertEqual(infer_meal_slots("Apple Pie", "", ["Baking"]), ["dessert"])
        self.assertEqual(infer_meal_slots("Peanut Butter Cookies", "Dessert", ["Breakfast"]), ["dessert"])
        self.assertEqual(infer_meal_slots("Jamaican Sweet Potato Pudding", "Dessert", ["Dessert"]), ["dessert"])
        self.assertEqual(infer_meal_slots("Chocolate Souffle", "Dessert", ["DinnerParty"]), ["dessert"])

        self.assertNotIn("dessert", infer_meal_slots("Beef and Mustard Pie", "Beef", ["Pie"]))
        self.assertNotIn("dessert", infer_meal_slots("Chicken Ham and Leek Pie", "Chicken", ["Pie"]))
        self.assertNotIn("dessert", infer_meal_slots("Fish Pie", "Seafood", ["Pie"]))
        self.assertNotIn("dessert", infer_meal_slots("Yorkshire Puddings", "Side", ["British"]))
        self.assertNotIn("dessert", infer_meal_slots("Smashed Chickpea & Avocado Tartine", "Lunch", []))
        self.assertNotIn("dessert", infer_meal_slots("Crisp Apple & Peanut Butter Slices", "Snack", []))
        self.assertIn("breakfast", infer_meal_slots("Banana Pancakes", "Dessert", ["Breakfast"]))


if __name__ == "__main__":
    unittest.main()
