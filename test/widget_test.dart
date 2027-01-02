import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:stew_pot/data/ingredient_catalog.dart';
import 'package:stew_pot/data/ingredient_micronutrients.dart';
import 'package:stew_pot/data/starter_recipes.dart';
import 'package:stew_pot/data/substitution_engine.dart';
import 'package:stew_pot/main.dart';
import 'package:stew_pot/models/models.dart';
import 'package:stew_pot/screens/cooking_mode_screen.dart';
import 'package:stew_pot/screens/recipe_detail_screen.dart';
import 'package:stew_pot/services/dietary_engine.dart';
import 'package:stew_pot/services/health_connect_service.dart';
import 'package:stew_pot/services/meal_suggestion_engine.dart';
import 'package:stew_pot/services/recipe_feed_sync_service.dart';
import 'package:stew_pot/services/recipe_repository.dart';
import 'package:stew_pot/services/recipe_text_parser.dart';
import 'package:stew_pot/services/recipe_url_importer.dart';
import 'package:stew_pot/services/shared_catalog_sync_service.dart';
import 'package:stew_pot/services/smart_ingredient_service.dart';
import 'package:stew_pot/services/standard_catalog_loader.dart';
import 'package:stew_pot/services/tag_normalizer.dart';
import 'package:stew_pot/state/stew_pot_controller.dart';
import 'package:stew_pot/widgets/pwa_install_banner.dart';

class _FakeHealthSyncService implements HealthSyncService {
  bool writeGranted = true;
  bool readGranted = true;
  final List<MealLogEntry> writtenEntries = [];
  final List<MealLogEntry> deletedEntries = [];
  List<MealLogEntry> externalEntriesToRead = [];

  @override
  Future<HealthConnectAvailability> getAvailability() async =>
      HealthConnectAvailability.available;

  @override
  Future<bool> hasWritePermission() async => writeGranted;

  @override
  Future<bool> hasReadPermission() async => readGranted;

  @override
  Future<bool> requestWritePermission() async {
    writeGranted = true;
    readGranted = true;
    return true;
  }

  @override
  Future<HealthConnectWriteResult> writeMealNutrition(
    MealLogEntry entry,
  ) async {
    writtenEntries.add(entry);
    return HealthConnectWriteResult(
      success: true,
      recordId: 'hc_rec_${writtenEntries.length}',
    );
  }

  @override
  Future<bool> deleteMealNutrition(MealLogEntry entry) async {
    deletedEntries.add(entry);
    return true;
  }

  @override
  Future<List<MealLogEntry>> readMealNutrition({
    required DateTime start,
    required DateTime end,
  }) async {
    return List<MealLogEntry>.from(externalEntriesToRead);
  }

  @override
  Future<void> openHealthConnectSettings() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SQLite FTS5, Curated 200 Staple Catalog & Scale Tests', () {
    test(
      'Seeds exact 200 curated USDA staple recipes into SQLite FTS5 and handles 1,500+ rows cleanly',
      () async {
        final repo = SqliteRecipeRepository(
          dbPathOverride: inMemoryDatabasePath,
        );
        await repo.initialize();

        final seeded = await StandardCatalogLoader.seedIfNeeded(repo);
        expect(seeded, 200);
        expect(await repo.countRecipes(), 200);

        // Verify iconic in-house staple recipes are present
        for (final stapleQuery in [
          'artisan bread',
          'marinara pasta sauce',
          'creamy caesar salad',
          'vegetable chicken stir-fry',
        ]) {
          final hits = await repo.queryRecipes(query: stapleQuery);
          expect(hits, isNotEmpty, reason: 'Expected staple: $stapleQuery');
        }

        // FTS5 search across titles, tags, and ingredients
        final salmonHits = await repo.queryRecipes(query: 'moroccan salmon');
        expect(salmonHits, isNotEmpty);
        expect(
          salmonHits.first.title.toLowerCase(),
          contains('moroccan'),
        );

        // Inverted ingredient index candidate retrieval
        final dinnerCandidates = await repo.getCandidatesForSlot(
          slot: MealSlot.dinner,
          availableIngredientKeys: {
            'chicken_breast',
            'spinach',
            'carrot',
            'chicken_broth',
            'chickpeas',
          },
          limit: 20,
        );
        expect(dinnerCandidates, isNotEmpty);

        // Bulk insert 1,300 additional synthetic recipes -> 1,500 total in SQLite FTS5
        final sample = salmonHits.first;
        final synthetic = List<Recipe>.generate(
          1300,
          (i) => Recipe(
            id: 'bench_$i',
            title: i == 999
                ? 'Midnight Saffron Lentil Pot'
                : 'Weeknight Kitchen Bowl #$i',
            description: 'Indexed benchmark recipe $i',
            mealSlots: const [MealSlot.dinner],
            servings: 2,
            prepMinutes: 10,
            cookMinutes: 15,
            ingredients: sample.ingredients,
            requiredEquipmentIds: const ['stew_pot'],
            steps: sample.steps,
            nutritionPerServing: sample.nutritionPerServing,
            sourceName: 'Stew Pot Benchmark',
            sourceUrl: 'https://example.com/bench/$i',
            tags: const ['Benchmark'],
          ),
        );
        await repo.upsertRecipesBatch(synthetic);
        expect(await repo.countRecipes(), 1500);

        final sw = Stopwatch()..start();
        final needle = await repo.queryRecipes(query: 'saffron lentil');
        sw.stop();
        expect(needle.length, 1);
        expect(needle.first.id, 'bench_999');
        expect(sw.elapsedMilliseconds, lessThan(500));

        await repo.close();
      },
    );
  });

  group('85+ Dynamic RSS Feeds, Sitemaps & Public Databases', () {
    test('Includes 85 enabled default feeds/databases including NYT & BBC Good Food',
        () {
      const feeds = RecipeFeedSyncService.defaultFeeds;
      expect(feeds.length, inInclusiveRange(50, 200));
      expect(feeds.length, 85);
      expect(feeds.every((f) => f.enabled), isTrue);

      final ids = feeds.map((f) => f.id).toSet();
      expect(ids.length, feeds.length, reason: 'Feed IDs must be unique');

      final names = feeds.map((f) => f.name).toList();
      expect(names, contains('TheMealDB Open Database'));
      expect(names, contains('NYT Food & Dining'));
      expect(names, contains('NYT Cooking Recipes'));
      expect(names, contains('BBC Good Food Catalogue'));
      expect(names, contains('Serious Eats Recipes'));
    });

    test('Parses XML sitemapindex, urlset, and TheMealDB JSON meals', () {
      const sitemapIndexXml = '''
      <?xml version="1.0" encoding="UTF-8"?>
      <sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
        <sitemap><loc>https://www.bbcgoodfood.com/sitemap-recipes-1.xml</loc></sitemap>
        <sitemap><loc>https://www.bbcgoodfood.com/sitemap-news.xml</loc></sitemap>
      </sitemapindex>
      ''';
      final childMaps =
          RecipeFeedSyncService.extractChildSitemaps(sitemapIndexXml);
      expect(childMaps.length, 2);
      expect(childMaps.first, contains('sitemap-recipes-1.xml'));

      const urlsetXml = '''
      <?xml version="1.0" encoding="UTF-8"?>
      <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
        <url><loc>https://www.bbcgoodfood.com/recipes/classic-lasagne</loc></url>
        <url><loc>https://www.bbcgoodfood.com/recipes/chicken-curry</loc></url>
      </urlset>
      ''';
      expect(
        RecipeFeedSyncService.extractFeedLinks(urlsetXml),
        [
          'https://www.bbcgoodfood.com/recipes/classic-lasagne',
          'https://www.bbcgoodfood.com/recipes/chicken-curry',
        ],
      );

      final meal = RecipeFeedSyncService.parseTheMealDbMeal({
        'idMeal': '52772',
        'strMeal': 'Teriyaki Chicken Casserole',
        'strCategory': 'Chicken',
        'strArea': 'Japanese',
        'strInstructions':
            'Preheat oven to 350F. Simmer soy sauce and honey, glaze chicken, and bake 30 minutes.',
        'strMealThumb': 'https://www.themealdb.com/images/media/meals/wvpsxx1468256321.jpg',
        'strSource': 'https://www.themealdb.com/meal/52772',
        'strIngredient1': 'Chicken Breast',
        'strMeasure1': '1 lb',
        'strIngredient2': 'Soy Sauce',
        'strMeasure2': '3 tbsp',
        'strIngredient3': 'Jasmine Rice',
        'strMeasure3': '1 cup',
      });
      expect(meal, isNotNull);
      expect(meal!.title, 'Teriyaki Chicken Casserole');
      expect(meal.ingredients.length, 3);
      // Fallback calculation: TheMealDB omits nutrition, so macros are summed from ingredients.
      expect(meal.nutritionPerServing.calories, greaterThan(200));
      expect(meal.nutritionPerServing.proteinGrams, greaterThan(25));
      expect(meal.imageUrl, contains('themealdb.com'));
    });

    test('Handles SocketException cleanly without aborting other feeds and calculates fallback macros from ingredients',
        () async {
      expect(
        RecipeFeedSyncService.friendlyError(
          Exception('ClientException with SocketException: Failed host lookup'),
        ),
        isNot(contains('ClientException')),
      );

      const rssXml = '''
      <?xml version="1.0" encoding="UTF-8"?>
      <rss version="2.0">
        <channel>
          <title>Test Food Blog</title>
          <item>
            <title>New Garlic Shrimp Pasta</title>
            <link>https://blog.example.com/garlic-shrimp-pasta</link>
          </item>
          <item>
            <title>Weekly Roundup (No Recipe)</title>
            <link>https://blog.example.com/weekly-roundup</link>
          </item>
        </channel>
      </rss>
      ''';

      const atomXml = '''
      <?xml version="1.0" encoding="utf-8"?>
      <feed xmlns="http://www.w3.org/2005/Atom">
        <entry>
          <title>Berry Oats</title>
          <link rel="alternate" href="https://atom.example.com/berry-oats"/>
        </entry>
      </feed>
      ''';

      expect(
        RecipeFeedSyncService.extractFeedLinks(rssXml),
        [
          'https://blog.example.com/garlic-shrimp-pasta',
          'https://blog.example.com/weekly-roundup',
        ],
      );
      expect(
        RecipeFeedSyncService.extractFeedLinks(atomXml),
        ['https://atom.example.com/berry-oats'],
      );

      const recipeHtmlWithoutNutrition = '''
      <html>
        <head>
          <meta property="og:image" content="https://cdn.example.com/shrimp.jpg" />
          <script type="application/ld+json">
          {
            "@type": "Recipe",
            "name": "Garlic Lemon Shrimp Bowl",
            "recipeYield": "2 servings",
            "recipeIngredient": ["12 oz shrimp", "1 cup jasmine rice", "1 tbsp olive oil"],
            "recipeInstructions": "Cook rice and sear shrimp with olive oil."
          }
          </script>
        </head>
      </html>
      ''';

      final mockClient = MockClient((request) async {
        final url = request.url.toString();
        if (url == 'https://broken.example.com/feed/') {
          throw Exception(
            'ClientException with SocketException: Failed host lookup: broken.example.com',
          );
        }
        if (url == 'https://blog.example.com/feed/') {
          return http.Response(rssXml, 200);
        }
        if (url == 'https://blog.example.com/garlic-shrimp-pasta') {
          return http.Response(recipeHtmlWithoutNutrition, 200);
        }
        return http.Response('<html><body>Not a recipe</body></html>', 200);
      });

      final repo = SqliteRecipeRepository(dbPathOverride: inMemoryDatabasePath);
      await repo.initialize();
      await repo.upsertFeed(
        const RecipeFeed(
          id: 'broken_feed',
          name: 'Offline Blog',
          feedUrl: 'https://broken.example.com/feed/',
          enabled: true,
        ),
      );
      await repo.upsertFeed(
        const RecipeFeed(
          id: 'test_feed',
          name: 'Test Food Blog',
          feedUrl: 'https://blog.example.com/feed/',
          enabled: true,
        ),
      );

      final firstRun = await RecipeFeedSyncService.syncEnabledFeeds(
        repository: repo,
        client: mockClient,
      );
      // Must survive the broken feed and still import from the working feed!
      expect(firstRun.feedsChecked, 2);
      expect(firstRun.recipesAdded, 1);
      expect(firstRun.addedTitles, ['Garlic Lemon Shrimp Bowl']);
      expect(
        firstRun.errors['Offline Blog'],
        isNot(contains('SocketException')),
      );

      // Source omitted nutrition, so fallback sums 12 oz shrimp + 1 cup rice + 1 tbsp oil / 2 servings
      final imported = await repo.queryRecipes(query: 'garlic lemon shrimp');
      expect(imported.length, 1);
      expect(imported.first.imageUrl, 'https://cdn.example.com/shrimp.jpg');
      expect(imported.first.nutritionPerServing.calories, greaterThan(200));
      expect(imported.first.nutritionPerServing.proteinGrams, greaterThan(20));

      // Second sync deduplicates existing source_url -> 0 new recipes added.
      final secondRun = await RecipeFeedSyncService.syncEnabledFeeds(
        repository: repo,
        client: mockClient,
      );
      expect(secondRun.recipesAdded, 0);

      await repo.close();
    });
  });

  group('Health Connect Full Nutrition Read/Write/Delete Integration', () {
    test(
        'AndroidManifest declares both READ_NUTRITION and WRITE_NUTRITION (food-only scope)',
        () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(
        manifest.contains('android.permission.health.WRITE_NUTRITION'),
        isTrue,
      );
      expect(
        manifest.contains('android.permission.health.READ_NUTRITION'),
        isTrue,
      );
      expect(
        manifest.contains('android.permission.health.READ_HEART_RATE'),
        isFalse,
      );
      expect(
        manifest.contains('android.permission.health.READ_STEPS'),
        isFalse,
      );
    });

    test(
        'Logging writes detailed nutrition, deleting removes that exact meal from Health Connect, and reading pulls external records',
        () async {
      final fakeHealth = _FakeHealthSyncService();
      final controller = StewPotController(
        healthService: fakeHealth,
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();
      expect(controller.hasFullHealthPermissions, isTrue);

      final wrapMatches = await controller.searchRecipesNow('Tangy Herb Chicken');
      final wrapRecipe = wrapMatches.first;
      await controller.addPantryItemsBatch([
        IngredientCatalog.findByKey('greek_yogurt')!,
      ]);
      final yogurtSwap = SubstitutionEngine.bestInPantrySubstitution(
        ingredientKey: 'sour_cream',
        pantry: controller.pantry,
      );
      expect(yogurtSwap, isNotNull);
      expect(yogurtSwap!.substituteKey, 'greek_yogurt');

      final res = await controller.logMeal(
        recipe: wrapRecipe,
        slot: MealSlot.lunch,
        servings: 1.0,
        appliedSubstitutions: {'sour_cream': yogurtSwap},
      );

      expect(res, isNotNull);
      expect(res!.success, isTrue);
      expect(fakeHealth.writtenEntries.length, 1);
      final written = fakeHealth.writtenEntries.first;
      expect(written.slot, MealSlot.lunch);
      expect(
        written.nutrition.proteinGrams,
        closeTo(
          wrapRecipe.nutritionPerServing.proteinGrams + yogurtSwap.proteinDelta,
          0.01,
        ),
      );
      final logged = controller.todayMealLogs.first;
      expect(logged.healthConnectSynced, isTrue);
      expect(logged.healthConnectRecordId, 'hc_rec_1');

      // Deleting from meal history deletes that specific meal record from Health Connect
      await controller.deleteMealLog(logged.id);
      expect(controller.mealLogs, isEmpty);
      expect(fakeHealth.deletedEntries.length, 1);
      expect(fakeHealth.deletedEntries.first.id, logged.id);
      expect(fakeHealth.deletedEntries.first.healthConnectRecordId, 'hc_rec_1');

      // Reading from Health Connect pulls external nutrition records without duplicating
      fakeHealth.externalEntriesToRead = [
        MealLogEntry(
          id: 'hc_ext_1',
          recipeId: 'hc_external',
          recipeTitle: 'External Protein Shake',
          slot: MealSlot.snack,
          servings: 1.0,
          loggedAt: DateTime.now(),
          nutrition: const NutritionInfo(
            calories: 240,
            proteinGrams: 30,
            carbsGrams: 12,
            fatGrams: 6,
          ),
          healthConnectSynced: true,
          healthConnectRecordId: 'hc_ext_rec_42',
        ),
      ];
      final imported1 = await controller.syncMealsFromHealthConnect();
      expect(imported1, 1);
      expect(
        controller.mealLogs.any((m) => m.recipeTitle == 'External Protein Shake'),
        isTrue,
      );
      // Second pull deduplicates by healthConnectRecordId
      final imported2 = await controller.syncMealsFromHealthConnect();
      expect(imported2, 0);
    });
  });

  group('Recipe Servings Scaling & Kitchen Fraction Formatting', () {
    test('Intelligently scales measurements with clean kitchen fractions', () {
      const flour = RecipeIngredient(
        ingredientKey: 'flour',
        name: 'All-Purpose Flour',
        quantity: 0.5,
        unit: 'cup',
      );
      expect(flour.formattedAmountForScale(1.0), '1/2 cup');
      expect(flour.formattedAmountForScale(2.0), '1 cup');
      expect(flour.formattedAmountForScale(3.0), '1 1/2 cups');
      expect(flour.formattedAmountForScale(0.5), '1/4 cup');

      const garlic = RecipeIngredient(
        ingredientKey: 'garlic',
        name: 'Garlic',
        quantity: 1,
        unit: 'clove',
      );
      expect(garlic.formattedAmountForScale(1.0), '1 clove');
      expect(garlic.formattedAmountForScale(3.0), '3 cloves');
    });
  });

  group('Expanded 500+ Ingredient Catalog, Canonical Matching & Swaps', () {
    test('Covers 500+ USDA-backed ingredients across all 8 categories & aggressively matches canonical keys',
        () {
      expect(IngredientCatalog.items.length, greaterThanOrEqualTo(500));

      for (final category in IngredientCategory.values) {
        final count = IngredientCatalog.items
            .where((item) => item.category == category)
            .length;
        expect(count, greaterThanOrEqualTo(15), reason: 'Category $category');
      }

      final chicken = IngredientCatalog.findByKey('chicken_breast')!;
      expect(chicken.nutritionPer100g.calories, 120);
      expect(chicken.nutritionPer100g.proteinGrams, 22.5);
      expect(chicken.nutritionPerServing.proteinGrams, closeTo(25.4, 0.2));

      // Aggressive canonical matching prevents single-recipe-specific bloat
      expect(
        IngredientCatalog.matchIngredientKey('aged sharp white Vermont cheddar'),
        'cheddar',
      );
      expect(
        IngredientCatalog.matchIngredientKey('heirloom beefsteak tomatoes'),
        'tomato',
      );
      expect(
        IngredientCatalog.matchIngredientKey('organic boneless skinless chicken breasts'),
        'chicken_breast',
      );
    });

    test('Returns 1-5 culinary swaps ranked strictly from most similar to least similar',
        () {
      final now = DateTime(2026, 12, 29);
      // Put a LOWER-similarity swap in the pantry to verify strict similarity ordering!
      final pantry = [
        PantryItem(
          id: 'p1',
          ingredientKey: 'cottage_cheese',
          name: 'Cottage Cheese',
          category: IngredientCategory.dairy,
          quantity: 1,
          unit: '',
          addedDate: now,
          expirationDate: now.add(const Duration(days: 5)),
        ),
      ];

      for (final key in [
        'sour_cream',
        'heavy_cream',
        'chicken_breast',
        'olive_oil',
        'jasmine_rice',
        'broccolini',
        'halloumi',
        'tamari',
      ]) {
        final swaps = SubstitutionEngine.findSubstitutions(
          ingredientKey: key,
          pantry: pantry,
          now: now,
        );
        expect(swaps.length, inInclusiveRange(1, 5), reason: 'Swaps for $key');
        for (int i = 0; i < swaps.length - 1; i++) {
          expect(
            swaps[i].compatibilityScore,
            greaterThanOrEqualTo(swaps[i + 1].compatibilityScore),
            reason:
                'Swaps for $key must be ordered most similar -> least similar',
          );
        }
      }
    });
  });

  group('Substitution & Meal Suggestion Engines', () {
    test('Ignores expired pantry items and prioritizes fresh in-pantry swaps',
        () {
      final now = DateTime(2026, 12, 29);
      final pantry = [
        PantryItem(
          id: '1',
          ingredientKey: 'greek_yogurt',
          name: 'Plain Greek Yogurt',
          category: IngredientCategory.dairy,
          quantity: 2,
          unit: 'cup',
          addedDate: now.subtract(const Duration(days: 2)),
          expirationDate: now.add(const Duration(days: 2)),
        ),
        PantryItem(
          id: '2',
          ingredientKey: 'sour_cream',
          name: 'Expired Sour Cream',
          category: IngredientCategory.dairy,
          quantity: 1,
          unit: 'cup',
          addedDate: now.subtract(const Duration(days: 20)),
          expirationDate: now.subtract(const Duration(days: 2)),
        ),
      ];

      final best = SubstitutionEngine.bestInPantrySubstitution(
        ingredientKey: 'sour_cream',
        pantry: pantry,
        now: now,
      );
      expect(best, isNotNull);
      expect(best!.substituteKey, 'greek_yogurt');
      expect(best.inPantry, isTrue);
      expect(best.expiringSoon, isTrue);
    });

    test('Penalizes recipes requiring unowned equipment (e.g. Air Fryer)', () {
      final recipes = StarterRecipes.initialLibrary();
      final pantry = IngredientCatalog.starterPantry();
      final equipment = IngredientCatalog.defaultEquipment();

      final plan = MealSuggestionEngine.suggestDailyPlan(
        recipes: recipes,
        pantry: pantry,
        equipment: equipment,
        consumedToday: NutritionInfo.zero,
        targets: const DailyMacroTargets(),
      );

      final dinnerSuggestions = plan[MealSlot.dinner]!;
      expect(dinnerSuggestions.first.recipe.id, 'rec_golden_chicken_stew');
      final airFryerSuggestion = dinnerSuggestions
          .firstWhere((s) => s.recipe.id == 'rec_air_fryer_crispy_chicken');
      expect(airFryerSuggestion.missingEquipmentIds, contains('air_fryer'));
      expect(
        dinnerSuggestions.first.matchScore,
        greaterThan(airFryerSuggestion.matchScore),
      );
    });
  });

  group('Standardized Tags, Pantry Ingredient Recipes & 3-Tier Multi-Ingredient Filter',
      () {
    test(
        'TagNormalizer standardizes noisy source tags, filters junk, and preserves truly novel tags',
        () {
      final normalized = TagNormalizer.normalizeTags(
        const [
          '15-Minute',
          'High-Protein',
          'Tex-Mex',
          'Imported',
          'Database',
          'Vietnamese',
          'Sourdough',
        ],
        title: 'Spicy Ramen Soup',
        totalMinutes: 15,
      );
      expect(normalized, contains('Quick & Easy'));
      expect(normalized, contains('High Protein'));
      expect(normalized, contains('Mexican'));
      expect(normalized, contains('Soup & Stew'));
      expect(normalized, isNot(contains('Imported')));
      expect(normalized, isNot(contains('Database')));

      final novelOnly = TagNormalizer.normalizeTags(
        const ['Vietnamese', 'Fermented'],
      );
      expect(novelOnly, containsAll(['Vietnamese', 'Fermented']));
    });

    test('SQLite v4 indexes standardized tags and paginates recipes by ingredient',
        () async {
      final repo = SqliteRecipeRepository(dbPathOverride: inMemoryDatabasePath);
      await repo.initialize();
      await StandardCatalogLoader.seedIfNeeded(repo);

      final popularTags = await repo.getPopularTags(limit: 20);
      expect(popularTags, isNotEmpty);
      expect(popularTags.first.value, greaterThan(5));

      final firstTag = popularTags.first.key;
      final taggedRecipes = await repo.queryRecipes(tag: firstTag, limit: 20);
      expect(taggedRecipes, isNotEmpty);
      expect(taggedRecipes.every((r) => r.tags.contains(firstTag)), isTrue);

      // Paginated ingredient lookup for Pantry modal endless scroll
      final page1 = await repo.getRecipesUsingIngredient(
        ingredientKey: 'garlic',
        limit: 5,
        offset: 0,
      );
      final page2 = await repo.getRecipesUsingIngredient(
        ingredientKey: 'garlic',
        limit: 5,
        offset: 5,
      );
      expect(page1.length, 5);
      expect(page2, isNotEmpty);
      expect(
        page1.map((r) => r.id).toSet().intersection(page2.map((r) => r.id).toSet()),
        isEmpty,
      );
      expect(
        page1.every(
          (r) => r.ingredients.any((i) => i.ingredientKey == 'garlic'),
        ),
        isTrue,
      );

      await repo.close();
    });

    test(
        '3-tier multi-ingredient classifier separates exact-only, smart swaps, and +1/+2 additional buckets',
        () {
      Recipe makeRecipe(String id, String title, List<String> keys) => Recipe(
            id: id,
            title: title,
            description: '',
            mealSlots: const [MealSlot.dinner],
            servings: 2,
            prepMinutes: 5,
            cookMinutes: 10,
            ingredients: keys
                .map(
                  (k) => RecipeIngredient(
                    ingredientKey: k,
                    name: k,
                    quantity: 1,
                    unit: 'cup',
                  ),
                )
                .toList(),
            requiredEquipmentIds: const ['skillet'],
            steps: const [
              CookingStep(stepNumber: 1, title: 'Cook', instruction: 'Cook.'),
            ],
            nutritionPerServing: NutritionInfo.zero,
            sourceName: 'Test',
          );

      final exactRecipe = makeRecipe(
        'r_exact',
        'Garlic Chicken Skillet',
        ['chicken_breast', 'garlic'],
      );
      final swapRecipe = makeRecipe(
        'r_swap',
        'Creamy Sour Cream Chicken',
        ['chicken_breast', 'sour_cream'],
      );
      final plusOneRecipe = makeRecipe(
        'r_plus1',
        'Lemon Garlic Chicken',
        ['chicken_breast', 'garlic', 'lemon'],
      );
      final plusTwoRecipe = makeRecipe(
        'r_plus2',
        'Hearty Chicken Rice Bowl',
        ['chicken_breast', 'garlic', 'broccoli', 'jasmine_rice'],
      );
      final unrelatedRecipe = makeRecipe(
        'r_other',
        'Mango Chia Pudding',
        ['mango', 'chia_seeds'],
      );

      final result = IngredientFilterResult.classify(
        candidates: [
          exactRecipe,
          swapRecipe,
          plusOneRecipe,
          plusTwoRecipe,
          unrelatedRecipe,
        ],
        // Selected chicken_breast, garlic, and greek_yogurt (swaps for sour_cream!)
        selectedIngredientKeys: {'chicken_breast', 'garlic', 'greek_yogurt'},
      );

      expect(result.exactOnlyMatches.map((m) => m.recipe.id), ['r_exact']);
      expect(result.smartSwapMatches.map((m) => m.recipe.id), ['r_swap']);
      expect(
        result.smartSwapMatches.first.swapsUsed['sour_cream']?.substituteKey,
        'greek_yogurt',
      );
      expect(result.additionalMatchesByCount.keys.toList(), [1, 2]);
      expect(
        result.additionalMatchesByCount[1]!.map((m) => m.recipe.id),
        ['r_plus1'],
      );
      expect(
        result.additionalMatchesByCount[2]!.map((m) => m.recipe.id),
        ['r_plus2'],
      );
    });
  });

  group('Schema.org Recipe Importer, Primary Image & Share Roundtrip', () {
    test('Extracts widest ImageObject primary photo & preserves on share', () {
      const sampleHtml = '''
      <html>
        <head>
          <script type="application/ld+json">
          {
            "@context": "https://schema.org",
            "@graph": [
              {
                "@type": "Recipe",
                "name": "Weeknight Garlic Chicken & Rice",
                "description": "Simple skillet dinner.",
                "image": [
                  {"@type": "ImageObject", "url": "https://cdn.example.com/thumb.jpg", "width": 400},
                  {"@type": "ImageObject", "url": "https://cdn.example.com/hero-1200.jpg", "width": 1200}
                ],
                "recipeYield": "2 servings",
                "prepTime": "PT10M",
                "cookTime": "PT20M",
                "recipeCategory": "Dinner",
                "recipeIngredient": [
                  "12 oz chicken breast, diced",
                  "1 cup jasmine rice",
                  "2 cloves garlic"
                ],
                "recipeInstructions": [
                  {"@type": "HowToStep", "text": "Heat olive oil in a skillet for 2 minutes."},
                  {"@type": "HowToStep", "text": "Cook chicken and garlic for 8 minutes until golden."}
                ],
                "nutrition": {
                  "calories": "540 kcal",
                  "proteinContent": "46 g",
                  "carbohydrateContent": "52 g",
                  "fatContent": "14 g",
                  "fiberContent": "3 g",
                  "sodiumContent": "410 mg"
                },
                "publisher": {"name": "Example Kitchen"}
              }
            ]
          }
          </script>
        </head>
        <body></body>
      </html>
      ''';

      final parsed = RecipeUrlImporter.parseHtml(
        sampleHtml,
        'https://example.com/garlic-chicken',
      );
      expect(parsed.title, 'Weeknight Garlic Chicken & Rice');
      expect(parsed.sourceUrl, 'https://example.com/garlic-chicken');
      expect(parsed.imageUrl, 'https://cdn.example.com/hero-1200.jpg');

      final reimported =
          RecipeUrlImporter.parseSharedRecipeText(parsed.toShareJson());
      expect(reimported.title, parsed.title);
      expect(reimported.imageUrl, 'https://cdn.example.com/hero-1200.jpg');
    });

    test('Falls back to relative og:image meta tag when JSON-LD has no image',
        () {
      const sampleHtml = '''
      <html>
        <head>
          <meta property="og:image" content="/images/stew-hero.webp" />
          <script type="application/ld+json">
          {
            "@type": "Recipe",
            "name": "Cozy Stew",
            "recipeIngredient": ["1 cup chickpeas"],
            "recipeInstructions": "Simmer 15 minutes."
          }
          </script>
        </head>
      </html>
      ''';

      final parsed = RecipeUrlImporter.parseHtml(
        sampleHtml,
        'https://recipes.example.org/dinners/cozy-stew',
      );
      expect(
        parsed.imageUrl,
        'https://recipes.example.org/images/stew-hero.webp',
      );
    });
  });

  group('Saved Meals, 2-Week Planner & Meal History', () {
    test('Supports saving, 14-day planning limits, and completing into history',
        () async {
      final fakeHealth = _FakeHealthSyncService();
      final controller = StewPotController(
        healthService: fakeHealth,
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();

      await controller.toggleSavedRecipe('rec_apple_pb_bites');
      expect(controller.isRecipeSaved('rec_apple_pb_bites'), isTrue);

      expect(controller.plannerDates.length, 14);
      final day10 = controller.plannerDates[10];
      final planned = await controller.scheduleMeal(
        recipeId: 'rec_golden_chicken_stew',
        date: day10,
        slot: MealSlot.dinner,
      );
      expect(controller.plannedMealsForDate(day10).length, 1);

      final day20 = controller.plannerDates.first.add(const Duration(days: 20));
      expect(
        () => controller.scheduleMeal(
          recipeId: 'rec_golden_chicken_stew',
          date: day20,
          slot: MealSlot.dinner,
        ),
        throwsArgumentError,
      );

      final syncRes = await controller.completePlannedMeal(planned.id);
      expect(syncRes?.success, isTrue);
      expect(controller.mealHistoryByDate.isNotEmpty, isTrue);
      expect(controller.mealLogs.first.recipeId, 'rec_golden_chicken_stew');
    });
  });

  group('Simplified Duplicate-Free Pantry, Multi-Select & Smart Ingredients', () {
    test(
        'Catalog has 500+ ingredients, smartly categorizes unknowns, and persists to SQLite v4',
        () async {
      expect(IngredientCatalog.items.length, greaterThanOrEqualTo(500));
      expect(
        IngredientCatalog.matchIngredientKey('freshly sliced spring onions'),
        'green_onion',
      );
      expect(
        IngredientCatalog.matchIngredientKey('double cream'),
        'heavy_cream',
      );
      expect(
        IngredientCatalog.matchIngredientKey('aubergines'),
        'eggplant',
      );

      // Smart categorization for brand-new unknown ingredients
      expect(
        SmartIngredientService.classifyCategory('yuzu juice'),
        IngredientCategory.liquid,
      );
      expect(
        SmartIngredientService.classifyCategory('gochugaru chili flakes'),
        IngredientCategory.spice,
      );
      expect(
        SmartIngredientService.classifyCategory('persimmon'),
        IngredientCategory.fruit,
      );
      expect(
        SmartIngredientService.classifyCategory('duck confit'),
        IngredientCategory.protein,
      );

      // Dynamic swap-only macro computation for extended catalog pairs
      final creamSwaps = SubstitutionEngine.findSubstitutions(
        ingredientKey: 'heavy_cream',
        pantry: const [],
      );
      expect(creamSwaps, isNotEmpty);
      expect(creamSwaps.first.caloriesDelta, isNot(0));

      // SQLite dynamic_ingredients persistence roundtrip
      final repo = SqliteRecipeRepository(dbPathOverride: inMemoryDatabasePath);
      await repo.initialize();
      final resolved = await SmartIngredientService.resolveAndPersistIngredient(
        rawName: 'Yuzu Kosho Paste',
        repository: repo,
        fetchOnlineMacros: false,
      );
      expect(resolved.category, IngredientCategory.condiment);
      final persisted = await repo.getDynamicIngredients();
      expect(persisted.any((p) => p.key == resolved.key), isTrue);
      await repo.close();
    });

    test(
        'Prevents duplicate pantry items, supports batch multi-select add, and 1-click toggles cleanly',
        () async {
      final controller = StewPotController(
        healthService: _FakeHealthSyncService(),
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();

      const ingredient = RecipeIngredient(
        ingredientKey: 'tahini',
        name: 'Tahini',
        quantity: 2,
        unit: 'tbsp',
      );
      expect(controller.isIngredientInPantry('tahini'), isFalse);

      // 1st click adds to pantry without units
      final added = await controller.toggleRecipeIngredientInPantry(ingredient);
      expect(added, isTrue);
      expect(controller.isIngredientInPantry('tahini'), isTrue);
      final tahiniItem =
          controller.pantry.firstWhere((p) => p.ingredientKey == 'tahini');
      expect(tahiniItem.unit, isEmpty);

      // Attempting to add tahini again must be prevented (no duplicates!)
      final duplicateAdded = await controller.addPantryItem(tahiniItem);
      expect(duplicateAdded, isFalse);
      expect(
        controller.pantry.where((p) => p.ingredientKey == 'tahini').length,
        1,
      );

      // Batch multi-select add adds only new items and skips already-in-pantry items
      final batchCount = await controller.addPantryItemsBatch([
        IngredientCatalog.findByKey('tahini')!,
        IngredientCatalog.findByKey('gochujang')!,
        IngredientCatalog.findByKey('shallot')!,
      ]);
      expect(batchCount, 2);
      expect(controller.isIngredientInPantry('gochujang'), isTrue);
      expect(controller.isIngredientInPantry('shallot'), isTrue);

      // 2nd click removes from pantry
      final removed =
          await controller.toggleRecipeIngredientInPantry(ingredient);
      expect(removed, isFalse);
      expect(controller.isIngredientInPantry('tahini'), isFalse);
    });
  });

  group(
      '52 Equipment Items, Unique 2-Wk Auto-Fill, Randomized Feed, Least-Swaps Sort, Diets & 42 Health Connect Nutrients',
      () {
    test('Expands default equipment list to ~50 items (<=100) across 5 categories',
        () {
      final equipment = IngredientCatalog.defaultEquipment();
      expect(equipment.length, inInclusiveRange(45, 65));
      expect(equipment.length, lessThanOrEqualTo(100));
      final ids = equipment.map((e) => e.id).toSet();
      expect(ids.length, equipment.length);
      final categories = equipment.map((e) => e.category).toSet();
      expect(categories.length, greaterThanOrEqualTo(5));
    });

    test('Every recipe has a default meal slot even when source omits mealSlots',
        () async {
      final parsed = Recipe.fromJson({
        'id': 'rec_no_slot',
        'title': 'Blueberry Pancake Stack',
        'description': 'Fluffy morning pancakes.',
        'mealSlots': const <String>[],
        'servings': 2,
        'prepMinutes': 5,
        'cookMinutes': 10,
        'ingredients': const [],
        'requiredEquipmentIds': const [],
        'steps': const [
          {'stepNumber': 1, 'title': 'Cook', 'instruction': 'Cook on griddle.'},
        ],
        'nutritionPerServing': const {'calories': 320},
        'sourceName': 'Test',
      });
      expect(parsed.mealSlots, isNotEmpty);
      expect(parsed.defaultMealSlot, MealSlot.breakfast);

      final repo = SqliteRecipeRepository(dbPathOverride: inMemoryDatabasePath);
      await repo.initialize();
      await StandardCatalogLoader.seedIfNeeded(repo);
      final all = await repo.queryRecipes(limit: 250);
      expect(all.length, 200);
      expect(all.every((r) => r.mealSlots.isNotEmpty), isTrue);
      await repo.close();
    });

    test(
        'Randomized default feed changes order across seeds without duplicating pages',
        () async {
      final repo = SqliteRecipeRepository(dbPathOverride: inMemoryDatabasePath);
      await repo.initialize();
      await StandardCatalogLoader.seedIfNeeded(repo);

      final page1SeedA = await repo.queryRecipes(
        limit: 20,
        offset: 0,
        randomSeed: 101,
      );
      final page2SeedA = await repo.queryRecipes(
        limit: 20,
        offset: 20,
        randomSeed: 101,
      );
      final page1SeedB = await repo.queryRecipes(
        limit: 20,
        offset: 0,
        randomSeed: 909,
      );

      expect(page1SeedA.length, 20);
      expect(page2SeedA.length, 20);
      expect(
        page1SeedA
            .map((r) => r.id)
            .toSet()
            .intersection(page2SeedA.map((r) => r.id).toSet()),
        isEmpty,
      );
      expect(
        page1SeedA.map((r) => r.id).toList(),
        isNot(equals(page1SeedB.map((r) => r.id).toList())),
      );
      await repo.close();
    });

    test(
        'Multi-ingredient filter sorts least substitutions first within each additional-ingredients bucket',
        () {
      Recipe makeRecipe(String id, String title, List<String> keys) => Recipe(
            id: id,
            title: title,
            description: '',
            mealSlots: const [MealSlot.dinner],
            servings: 2,
            prepMinutes: 5,
            cookMinutes: 10,
            ingredients: keys
                .map(
                  (k) => RecipeIngredient(
                    ingredientKey: k,
                    name: k,
                    quantity: 1,
                    unit: 'cup',
                  ),
                )
                .toList(),
            requiredEquipmentIds: const ['skillet'],
            steps: const [
              CookingStep(stepNumber: 1, title: 'Cook', instruction: 'Cook.'),
            ],
            nutritionPerServing: NutritionInfo.zero,
            sourceName: 'Test',
          );

      // Selected: chicken_breast, garlic, greek_yogurt (swaps sour_cream), olive_oil (swaps butter)
      // All 3 recipes need exactly +1 additional ingredient (lemon):
      final zeroSwapsPlus1 = makeRecipe(
        'r_0swaps',
        'Zebra Zero-Swap Chicken',
        ['chicken_breast', 'garlic', 'lemon'],
      );
      final oneSwapPlus1 = makeRecipe(
        'r_1swap',
        'Mid One-Swap Chicken',
        ['chicken_breast', 'sour_cream', 'lemon'],
      );
      final twoSwapsPlus1 = makeRecipe(
        'r_2swaps',
        'Alpha Two-Swap Chicken',
        ['chicken_breast', 'sour_cream', 'butter', 'lemon'],
      );

      final result = IngredientFilterResult.classify(
        candidates: [twoSwapsPlus1, oneSwapPlus1, zeroSwapsPlus1],
        selectedIngredientKeys: {
          'chicken_breast',
          'garlic',
          'greek_yogurt',
          'olive_oil',
        },
      );

      final bucket1 = result.additionalMatchesByCount[1]!;
      expect(bucket1.map((m) => m.recipe.id).toList(), [
        'r_0swaps',
        'r_1swap',
        'r_2swaps',
      ]);
      expect(bucket1[0].swapsUsed.length, 0);
      expect(bucket1[1].swapsUsed.length, 1);
      expect(bucket1[2].swapsUsed.length, 2);
    });

    test(
        '2-week autoFillDayPlan never duplicates already-planned recipes across days',
        () async {
      final controller = StewPotController(
        healthService: _FakeHealthSyncService(),
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();

      final d0 = controller.plannerDates[0];
      final d1 = controller.plannerDates[1];
      final d2 = controller.plannerDates[2];

      await controller.autoFillDayPlan(d0);
      await controller.autoFillDayPlan(d1);
      await controller.autoFillDayPlan(d2);

      final allPlanned = [
        ...controller.plannedMealsForDate(d0),
        ...controller.plannedMealsForDate(d1),
        ...controller.plannedMealsForDate(d2),
      ];
      expect(allPlanned.length, greaterThanOrEqualTo(9));
      final uniqueRecipeIds = allPlanned.map((m) => m.recipeId).toSet();
      expect(
        uniqueRecipeIds.length,
        allPlanned.length,
        reason: 'Auto-fill must never plan an already-planned recipe',
      );
    });

    test(
        'DietaryEngine covers medical, religious, and lifestyle diets and rescues recipes via smart swaps',
        () {
      expect(DietaryPreference.values.length, greaterThanOrEqualTo(20));
      for (final group in DietaryPreferenceGroup.values) {
        expect(
          DietaryPreference.values.where((p) => p.group == group).length,
          greaterThanOrEqualTo(5),
        );
      }

      // Ingredient profiling across medical, religious & lifestyle flags
      expect(DietaryEngine.attributesFor('bacon').isPork, isTrue);
      expect(DietaryEngine.attributesFor('bacon').isMeat, isTrue);
      expect(DietaryEngine.attributesFor('shrimp').isShellfish, isTrue);
      expect(DietaryEngine.attributesFor('cheddar').isDairy, isTrue);
      expect(DietaryEngine.attributesFor('flour').isGluten, isTrue);
      expect(DietaryEngine.attributesFor('garlic').isAllium, isTrue);

      Recipe makeSimple(String id, List<String> keys) => Recipe(
            id: id,
            title: id,
            description: '',
            mealSlots: const [MealSlot.dinner],
            servings: 2,
            prepMinutes: 5,
            cookMinutes: 10,
            ingredients: keys
                .map(
                  (k) => RecipeIngredient(
                    ingredientKey: k,
                    name: k,
                    quantity: 1,
                    unit: 'cup',
                  ),
                )
                .toList(),
            requiredEquipmentIds: const ['skillet'],
            steps: const [
              CookingStep(stepNumber: 1, title: 'Cook', instruction: 'Cook.'),
            ],
            nutritionPerServing: const NutritionInfo(
              calories: 400,
              proteinGrams: 28,
              carbsGrams: 30,
              fatGrams: 16,
            ),
            sourceName: 'Test',
          );

      // Dairy-Free rescues a butter + chicken + broccoli recipe via olive oil / plant butter swap!
      final butteryChicken = makeSimple(
        'butter_chicken',
        ['chicken_breast', 'butter', 'broccoli'],
      );
      final dairyFreeEval = DietaryEngine.evaluateRecipe(
        butteryChicken,
        const {DietaryPreference.dairyFree},
      );
      expect(dairyFreeEval.isCompatible, isTrue);
      expect(dairyFreeEval.requiresSwaps, isTrue);
      expect(dairyFreeEval.requiredSwaps.containsKey('butter'), isTrue);
      expect(
        DietaryEngine.isIngredientAllowed(
          dairyFreeEval.requiredSwaps['butter']!.substituteKey,
          const {DietaryPreference.dairyFree},
        ),
        isTrue,
      );

      // Kosher rescues meat + dairy conflict by swapping dairy to a pareve substitute!
      final kosherEval = DietaryEngine.evaluateRecipe(
        butteryChicken,
        const {DietaryPreference.kosher},
      );
      expect(kosherEval.isCompatible, isTrue);
      expect(kosherEval.requiresSwaps, isTrue);
      expect(kosherEval.requiredSwaps.containsKey('butter'), isTrue);

      // Halal rejects bacon if no compliant pork-free swap exists, or rescues only with halal swap
      final porkDish = makeSimple('pork_dish', ['pork_chop', 'rice']);
      final halalEval = DietaryEngine.evaluateRecipe(
        porkDish,
        const {DietaryPreference.halal},
      );
      if (halalEval.isCompatible) {
        expect(halalEval.requiresSwaps, isTrue);
        final subKey = halalEval.requiredSwaps['pork_chop']!.substituteKey;
        expect(DietaryEngine.attributesFor(subKey).isPork, isFalse);
      }

      // Jain rejects root veggies / alliums when no jain-compliant swap exists
      final jainSafe = makeSimple('jain_dal', ['lentils', 'tomato', 'spinach']);
      expect(
        DietaryEngine.evaluateRecipe(
          jainSafe,
          const {DietaryPreference.jain},
        ).isCompatible,
        isTrue,
      );
    });

    test(
        '42-nutrient Health Connect schema roundtrips JSON and enriches ingredients/recipes while respecting recipe-first zero macros',
        () async {
      final chickenProfile = IngredientCatalog.findByKey('chicken_breast')!;
      final enrichedChicken =
          HealthConnectNutrientEnricher.fullNutritionPer100g(
        chickenProfile,
      );
      expect(enrichedChicken.calories, chickenProfile.nutritionPer100g.calories);
      expect(enrichedChicken.niacinMg, greaterThan(0));
      expect(enrichedChicken.vitaminB6Mg, greaterThan(0));
      expect(enrichedChicken.seleniumMcg, greaterThan(0));
      expect(enrichedChicken.phosphorusMg, greaterThan(0));
      expect(enrichedChicken.effectiveEnergyFromFatKcal, greaterThan(0));

      // Full 42-field JSON roundtrip
      final roundtrip = NutritionInfo.fromJson(enrichedChicken.toJson());
      expect(roundtrip.magnesiumMg, closeTo(enrichedChicken.magnesiumMg, 0.001));
      expect(roundtrip.zincMg, closeTo(enrichedChicken.zincMg, 0.001));
      expect(roundtrip.vitaminB12Mcg,
          closeTo(enrichedChicken.vitaminB12Mcg, 0.001));
      expect(roundtrip.vitaminKMcg, closeTo(enrichedChicken.vitaminKMcg, 0.001));
      expect(roundtrip.folateMcg, closeTo(enrichedChicken.folateMcg, 0.001));
      expect(
        roundtrip.monounsaturatedFatGrams,
        closeTo(enrichedChicken.monounsaturatedFatGrams, 0.001),
      );
      expect(
        roundtrip.polyunsaturatedFatGrams,
        closeTo(enrichedChicken.polyunsaturatedFatGrams, 0.001),
      );

      // Fallback calculation: when a recipe has zero published macros, sum from ingredient amounts
      final noMacroRecipe = Recipe(
        id: 'no_macros',
        title: 'Online No-Macro Recipe',
        description: '',
        mealSlots: const [MealSlot.dinner],
        servings: 2,
        prepMinutes: 5,
        cookMinutes: 10,
        ingredients: const [
          RecipeIngredient(
            ingredientKey: 'chicken_breast',
            name: 'Chicken Breast',
            quantity: 12,
            unit: 'oz',
          ),
          RecipeIngredient(
            ingredientKey: 'olive_oil',
            name: 'Olive Oil',
            quantity: 2,
            unit: 'tbsp',
          ),
        ],
        requiredEquipmentIds: const ['skillet'],
        steps: const [
          CookingStep(stepNumber: 1, title: 'Cook', instruction: 'Cook.'),
        ],
        nutritionPerServing: NutritionInfo.zero,
        sourceName: 'Blog',
      );
      final calcTwoServings =
          HealthConnectNutrientEnricher.enrichRecipeNutrition(noMacroRecipe);
      // 12 oz chicken (~340g -> ~408 kcal) + 2 tbsp olive oil (~28g -> ~248 kcal) / 2 servings ≈ 328 kcal
      expect(calcTwoServings.calories, closeTo(328, 35));
      expect(calcTwoServings.proteinGrams, closeTo(38, 5));
      expect(calcTwoServings.hasExtendedMicronutrients, isTrue);

      // Doubling servings halves per-serving calculated calories
      final fourServingVersion = Recipe(
        id: 'no_macros_4',
        title: 'Online No-Macro Recipe',
        description: '',
        mealSlots: const [MealSlot.dinner],
        servings: 4,
        prepMinutes: 5,
        cookMinutes: 10,
        ingredients: noMacroRecipe.ingredients,
        requiredEquipmentIds: const ['skillet'],
        steps: noMacroRecipe.steps,
        nutritionPerServing: NutritionInfo.zero,
        sourceName: 'Blog',
      );
      final calcFourServings =
          HealthConnectNutrientEnricher.enrichRecipeNutrition(fourServingVersion);
      expect(
        calcFourServings.calories,
        closeTo(calcTwoServings.calories / 2, 0.5),
      );

      // Logging a meal with published macros sends enriched Health Connect micronutrients!
      final fakeHealth = _FakeHealthSyncService();
      final controller = StewPotController(
        healthService: fakeHealth,
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();
      final stew = (await controller.searchRecipesNow('One-Pot Golden Chicken'))
          .first;
      await controller.logMeal(recipe: stew, slot: MealSlot.dinner);
      final written = fakeHealth.writtenEntries.first.nutrition;
      expect(written.calories, closeTo(stew.nutritionPerServing.calories, 0.01));
      expect(written.hasExtendedMicronutrients, isTrue);
      expect(written.magnesiumMg, greaterThan(0));
      expect(written.vitaminAMcg, greaterThan(0));
    });
  });

  group(
      'Editable History Timestamps, Full Recipe Editing, Nutrition Toggle & Clean Sync',
      () {
    test(
        'Editing a meal history timestamp updates local log and syncs delete+write to Health Connect',
        () async {
      final fakeHealth = _FakeHealthSyncService();
      final controller = StewPotController(
        healthService: fakeHealth,
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();

      final stew =
          (await controller.searchRecipesNow('One-Pot Golden Chicken')).first;
      final originalTime = DateTime(2026, 12, 29, 12, 30);
      await controller.logMeal(
        recipe: stew,
        slot: MealSlot.lunch,
        loggedAt: originalTime,
      );
      expect(fakeHealth.writtenEntries.length, 1);
      final logged = controller.mealLogs.first;

      final editedTime = DateTime(2026, 12, 29, 18, 45);
      final res = await controller.updateMealLogTimestamp(logged.id, editedTime);
      expect(res?.success, isTrue);
      expect(controller.mealLogs.first.loggedAt, editedTime);
      // Old record deleted and new timestamped record written to Health Connect
      expect(fakeHealth.deletedEntries.length, 1);
      expect(fakeHealth.deletedEntries.first.loggedAt, originalTime);
      expect(fakeHealth.writtenEntries.length, 2);
      expect(fakeHealth.writtenEntries.last.loggedAt, editedTime);
    });

    test(
        'Imported recipes can be freely edited and toggled between Recipe vs From Ingredients nutrition (synced to Health Connect)',
        () async {
      final fakeHealth = _FakeHealthSyncService();
      final controller = StewPotController(
        healthService: fakeHealth,
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();

      final imported = Recipe(
        id: 'imp_edit_test',
        title: 'Imported Chicken Bowl',
        description: 'Original description',
        mealSlots: const [MealSlot.dinner],
        servings: 2,
        prepMinutes: 10,
        cookMinutes: 15,
        ingredients: const [
          RecipeIngredient(
            ingredientKey: 'chicken_breast',
            name: 'Chicken Breast',
            quantity: 12,
            unit: 'oz',
          ),
          RecipeIngredient(
            ingredientKey: 'olive_oil',
            name: 'Olive Oil',
            quantity: 2,
            unit: 'tbsp',
          ),
        ],
        requiredEquipmentIds: const ['skillet'],
        steps: const [
          CookingStep(stepNumber: 1, title: 'Step 1', instruction: 'Cook.'),
        ],
        nutritionPerServing: const NutritionInfo(
          calories: 600,
          proteinGrams: 50,
          carbsGrams: 20,
          fatGrams: 30,
        ),
        sourceName: 'Example Blog',
        sourceUrl: 'https://example.com/chicken-bowl',
        imageUrl: 'https://example.com/old.jpg',
        isUserCreated: false,
      );
      await controller.addRecipe(imported);

      // Edit imported recipe fields (name, description, image, ingredients, steps, recipe nutrition)
      final edited = await controller.updateRecipe(
        imported.copyWith(
          title: 'My Custom Chicken Bowl',
          description: 'Updated notes',
          imageUrl: 'https://example.com/new.jpg',
          nutritionPerServing: const NutritionInfo(
            calories: 550,
            proteinGrams: 48,
            carbsGrams: 18,
            fatGrams: 26,
          ),
        ),
      );
      expect(edited.title, 'My Custom Chicken Bowl');
      expect(edited.imageUrl, 'https://example.com/new.jpg');
      expect(controller.findRecipeById(imported.id)?.title, 'My Custom Chicken Bowl');

      // Log with Recipe-level nutrition (default false) -> Health Connect receives 550 kcal
      await controller.logMeal(recipe: edited, slot: MealSlot.dinner);
      expect(fakeHealth.writtenEntries.last.nutrition.calories, closeTo(550, 1));

      // Toggle to From Ingredients -> persisted and Health Connect receives calculated (~328 kcal)
      final toggledCalc = await controller.setRecipeNutritionMode(
        imported.id,
        useCalculatedNutrition: true,
      );
      expect(toggledCalc!.useCalculatedNutrition, isTrue);
      await controller.logMeal(recipe: toggledCalc, slot: MealSlot.dinner);
      expect(fakeHealth.writtenEntries.last.nutrition.calories, closeTo(328, 35));

      // Toggle back to Recipe -> Health Connect receives 550 kcal again
      final toggledRecipe = await controller.setRecipeNutritionMode(
        imported.id,
        useCalculatedNutrition: false,
      );
      expect(toggledRecipe!.useCalculatedNutrition, isFalse);
      await controller.logMeal(recipe: toggledRecipe, slot: MealSlot.dinner);
      expect(fakeHealth.writtenEntries.last.nutrition.calories, closeTo(550, 1));
    });

    test(
        'Sync friendlyError uses plain non-technical language and sync prioritizes 0-recipe sources first',
        () async {
      for (final err in [
        Exception('HTTP 403'),
        Exception('HTTP 429'),
        Exception('HTTP 404'),
        Exception('ClientException with SocketException: Failed host lookup'),
        Exception('TimeoutException: timed out'),
      ]) {
        final msg = RecipeFeedSyncService.friendlyError(err);
        expect(msg, isNot(contains('HTTP')));
        expect(msg, isNot(contains('403')));
        expect(msg, isNot(contains('404')));
        expect(msg, isNot(contains('429')));
        expect(msg, isNot(contains('DNS')));
        expect(msg, isNot(contains('Rate-limited')));
        expect(msg, isNot(contains('Feed address moved')));
        expect(msg, isNot(contains('automated sync')));
      }

      final visitedOrder = <String>[];
      final repo = SqliteRecipeRepository(dbPathOverride: inMemoryDatabasePath);
      await repo.initialize();
      await repo.upsertFeed(
        RecipeFeed(
          id: 'already_populated',
          name: 'Already Populated',
          feedUrl: 'https://pop.example.com/feed/',
          enabled: true,
          importedCount: 25,
          lastSyncedAt: DateTime.now(),
        ),
      );
      await repo.upsertFeed(
        const RecipeFeed(
          id: 'zero_source',
          name: 'Zero Recipe Source',
          feedUrl: 'https://zero.example.com/feed/',
          enabled: true,
          importedCount: 0,
        ),
      );

      final mockClient = MockClient((req) async {
        visitedOrder.add(req.url.host);
        return http.Response('<rss><channel></channel></rss>', 200);
      });

      await RecipeFeedSyncService.syncEnabledFeeds(
        repository: repo,
        client: mockClient,
      );
      expect(visitedOrder.first, 'zero.example.com');
      await repo.close();
    });
  });

  group(
      'Cooking Cleanliness, Plain-Text Sharing, Terminology, Verified Images & Fresh Onboarding',
      () {
    test(
        'buildShareText formats clean plain text with name, optional link, ingredients, and basic steps (no JSON)',
        () {
      final recipeWithLink = Recipe(
        id: 'share_test_1',
        title: 'Lemon Herb Chicken',
        description: 'Bright weeknight skillet.',
        mealSlots: const [MealSlot.dinner],
        servings: 2,
        prepMinutes: 5,
        cookMinutes: 15,
        ingredients: const [
          RecipeIngredient(
            ingredientKey: 'chicken_breast',
            name: 'Chicken Breast',
            quantity: 12,
            unit: 'oz',
          ),
          RecipeIngredient(
            ingredientKey: 'butter',
            name: 'Butter',
            quantity: 1,
            unit: 'tbsp',
          ),
        ],
        requiredEquipmentIds: const ['skillet'],
        steps: const [
          CookingStep(
            stepNumber: 1,
            title: 'Sear',
            instruction: 'Sear chicken 6 minutes per side.',
          ),
          CookingStep(
            stepNumber: 2,
            title: 'Finish',
            instruction: 'Add lemon juice and serve.',
          ),
        ],
        nutritionPerServing: NutritionInfo.zero,
        sourceName: 'Test Kitchen',
        sourceUrl: 'https://example.com/lemon-herb-chicken',
      );

      final text = RecipeDetailScreen.buildShareText(
        recipeWithLink,
        appliedSubstitutions: const {
          'butter': SubstitutionOption(
            originalKey: 'butter',
            substituteKey: 'olive_oil',
            substituteName: 'Extra Virgin Olive Oil',
            ratioText: '1:1 substitution',
            culinaryNote: 'Lighter everyday fat.',
            caloriesDelta: 0,
            proteinDelta: 0,
            carbsDelta: 0,
            fatDelta: 0,
            compatibilityScore: 0.92,
            inPantry: true,
          ),
        },
      );

      expect(text, contains('Lemon Herb Chicken'));
      expect(text, contains('https://example.com/lemon-herb-chicken'));
      expect(text, contains('Ingredients:'));
      expect(text, contains('- 12 oz Chicken Breast'));
      expect(
        text,
        contains('- 1 tbsp Extra Virgin Olive Oil (replaces Butter)'),
      );
      expect(text, contains('Cooking Steps:'));
      expect(text, contains('1. Sear chicken 6 minutes per side.'));
      expect(text, contains('2. Add lemon juice and serve.'));
      expect(text, isNot(contains('{')));
      expect(text, isNot(contains('"id"')));
      expect(text, isNot(contains('Import into Stew Pot')));
      expect(text.toLowerCase(), isNot(contains('swap')));

      // When no sourceUrl exists, no empty link line is inserted
      final noLink = recipeWithLink.copyWith(clearSourceUrl: true);
      final noLinkText = RecipeDetailScreen.buildShareText(noLink);
      expect(noLinkText, startsWith('Lemon Herb Chicken\n\nIngredients:'));
    });

    test(
        'Consistent terminology uses substitution / replaces and never swap in user-facing copy',
        () async {
      final subs = SubstitutionEngine.findSubstitutions(
        ingredientKey: 'heavy_cream',
        pantry: const [],
      );
      expect(subs, isNotEmpty);
      for (final s in subs) {
        expect(s.ratioText.toLowerCase(), isNot(contains('swap')));
        expect(s.culinaryNote.toLowerCase(), isNot(contains('swap')));
      }

      final fakeHealth = _FakeHealthSyncService();
      final controller = StewPotController(
        healthService: fakeHealth,
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();
      final stew =
          (await controller.searchRecipesNow('One-Pot Golden Chicken')).first;
      await controller.logMeal(
        recipe: stew,
        slot: MealSlot.dinner,
        appliedSubstitutions: const {
          'chicken_breast': SubstitutionOption(
            originalKey: 'chicken_breast',
            substituteKey: 'chicken_thigh',
            substituteName: 'Chicken Thigh',
            ratioText: '1:1 substitution',
            culinaryNote: 'Richer flavor.',
            caloriesDelta: 25,
            proteinDelta: -3,
            carbsDelta: 0,
            fatDelta: 4,
            compatibilityScore: 0.94,
            inPantry: true,
          ),
        },
      );
      expect(
        controller.mealLogs.first.appliedSubstitutions,
        contains('Chicken Thigh replaces Chicken Breast'),
      );
    });

    test(
        'All 200 curated original recipes have verified non-mismatched photos and zero swap text',
        () {
      final raw = File('assets/recipes/standard_catalog.json').readAsStringSync();
      expect(raw.toLowerCase(), isNot(contains('swap')));
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = decoded['recipes'] as List<dynamic>;
      expect(list.length, 200);
      final urls = <String>{};
      for (final item in list) {
        final r = item as Map<String, dynamic>;
        final url = (r['imageUrl'] as String?) ?? '';
        expect(url, startsWith('https://'));
        // Never use the unrelated stack-of-books photo or single plain studio apple
        expect(url, isNot(contains('1517673132405-a56a62b18caf')));
        expect(url, isNot(contains('1568702846914-96b305d2aaeb')));
        urls.add(url);
      }
      expect(urls.length, greaterThanOrEqualTo(60));
    });

    test(
        'Fresh install starts with completely empty pantry, empty saved list, and tutorial pending',
        () async {
      final controller = StewPotController(
        healthService: _FakeHealthSyncService(),
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();

      expect(controller.pantry, isEmpty);
      expect(controller.savedRecipeIds, isEmpty);
      expect(controller.savedRecipes, isEmpty);
      expect(controller.shouldShowTutorial, isTrue);

      await controller.completeTutorial();
      expect(controller.shouldShowTutorial, isFalse);

      await controller.restartTutorial();
      expect(controller.shouldShowTutorial, isTrue);
    });
  });

  group(
      'Cross-Platform Launch: CDN Snapshot/Delta Sync, stewpot.app Links, Local Backup & iOS HealthKit',
      () {
    test(
        'SharedCatalogSyncService downloads gzipped base snapshot once, skips when current, and applies incremental deltas only',
        () async {
      final repo = SqliteRecipeRepository(dbPathOverride: inMemoryDatabasePath);
      await repo.initialize();

      final baseRecipeJson = {
        'id': 'cdn_base_1',
        'title': 'CDN Base Lentil Soup',
        'description': 'Warm shared catalog soup.',
        'mealSlots': ['dinner'],
        'servings': 4,
        'prepMinutes': 10,
        'cookMinutes': 25,
        'ingredients': [
          {
            'ingredientKey': 'lentils',
            'name': 'Lentils',
            'quantity': 1,
            'unit': 'cup',
          },
        ],
        'requiredEquipmentIds': ['stew_pot'],
        'steps': [
          {'stepNumber': 1, 'title': 'Simmer', 'instruction': 'Simmer 25 min.'},
        ],
        'nutritionPerServing': {'calories': 280, 'proteinGrams': 18},
        'sourceName': 'Stew Pot Shared',
        'tags': ['Soup'],
      };
      final deltaRecipeJson = {
        ...baseRecipeJson,
        'id': 'cdn_delta_1',
        'title': 'CDN Delta Chickpea Stew',
      };

      final baseGzip = gzip.encode(
        utf8.encode(jsonEncode({'recipes': [baseRecipeJson]})),
      );
      final deltaGzip = gzip.encode(
        utf8.encode(jsonEncode({'recipes': [deltaRecipeJson]})),
      );

      var phase = 1;
      var baseDownloads = 0;
      var deltaDownloads = 0;

      final client = MockClient((req) async {
        final u = req.url.toString();
        if (u.endsWith('/manifest.json')) {
          final manifest = {
            'schemaVersion': 1,
            'version': phase == 1 ? 'v1' : 'v2',
            'totalRecipes': phase == 1 ? 1 : 2,
            'base': {
              'url': 'https://catalog.stewpot.app/catalog_base.json.gz',
              'count': 1,
              'sizeBytes': baseGzip.length,
              'sha256': 'sha_base_v1',
            },
            'deltas': phase == 1
                ? []
                : [
                    {
                      'id': 'delta_2026-12-30',
                      'url': 'https://catalog.stewpot.app/deltas/2026-12-30.json.gz',
                      'count': 1,
                      'sizeBytes': deltaGzip.length,
                      'sha256': 'sha_delta_1',
                    },
                  ],
          };
          return http.Response(jsonEncode(manifest), 200);
        }
        if (u.endsWith('/catalog_base.json.gz')) {
          baseDownloads++;
          return http.Response.bytes(baseGzip, 200);
        }
        if (u.endsWith('/deltas/2026-12-30.json.gz')) {
          deltaDownloads++;
          return http.Response.bytes(deltaGzip, 200);
        }
        return http.Response('Not Found', 404);
      });

      // 1. First sync downloads compressed base snapshot
      final r1 = await SharedCatalogSyncService.syncFromManifest(
        repository: repo,
        client: client,
      );
      expect(r1.succeeded, isTrue);
      expect(r1.recipesUpserted, 1);
      expect(r1.usedDeltaOnly, isFalse);
      expect(baseDownloads, 1);
      expect(await repo.getRecipeById('cdn_base_1'), isNotNull);

      // 2. Second sync with same manifest skips all downloads
      final r2 = await SharedCatalogSyncService.syncFromManifest(
        repository: repo,
        client: client,
      );
      expect(r2.succeeded, isTrue);
      expect(r2.alreadyUpToDate, isTrue);
      expect(baseDownloads, 1);
      expect(deltaDownloads, 0);

      // 3. Newer manifest with daily delta downloads ONLY the tiny delta file!
      phase = 2;
      final r3 = await SharedCatalogSyncService.syncFromManifest(
        repository: repo,
        client: client,
      );
      expect(r3.succeeded, isTrue);
      expect(r3.usedDeltaOnly, isTrue);
      expect(r3.recipesUpserted, 1);
      expect(baseDownloads, 1);
      expect(deltaDownloads, 1);
      expect(await repo.getRecipeById('cdn_delta_1'), isNotNull);

      await repo.close();
    });

    test(
        'stewpot.app/r/<id> link extraction and remote lookup cache shared recipes locally',
        () async {
      expect(
        SharedCatalogSyncService.extractRecipeIdFromLink(
          'https://stewpot.app/r/abc123XYZ',
        ),
        'abc123XYZ',
      );
      expect(
        SharedCatalogSyncService.extractRecipeIdFromLink(
          'https://stewpot.app/?recipe=rec_query_42',
        ),
        'rec_query_42',
      );
      expect(
        SharedCatalogSyncService.buildRecipeWebUrl('rec_123'),
        'https://stewpot.app/r/rec_123',
      );
      expect(
        SharedCatalogSyncService.extractRecipeIdFromLink('rec_golden_chicken_stew'),
        'rec_golden_chicken_stew',
      );

      final controller = StewPotController(
        healthService: _FakeHealthSyncService(),
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await controller.initialize();

      final mockClient = MockClient((req) async {
        if (req.url.path == '/api/recipes/shared_99') {
          return http.Response(
            jsonEncode({
              'recipe': {
                'id': 'shared_99',
                'title': 'Cross-Platform Shared Chili',
                'description': 'Opened from stewpot.app link.',
                'mealSlots': ['dinner'],
                'servings': 4,
                'prepMinutes': 10,
                'cookMinutes': 30,
                'ingredients': [
                  {
                    'ingredientKey': 'black_beans',
                    'name': 'Black Beans',
                    'quantity': 2,
                    'unit': 'cup',
                  },
                ],
                'requiredEquipmentIds': ['stew_pot'],
                'steps': [
                  {
                    'stepNumber': 1,
                    'title': 'Simmer',
                    'instruction': 'Simmer beans and spices 30 minutes.',
                  },
                ],
                'nutritionPerServing': {'calories': 340, 'proteinGrams': 19},
                'sourceName': 'Shared on Stew Pot',
              },
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final fetched = await controller.openSharedRecipeLink(
        'https://stewpot.app/r/shared_99',
        client: mockClient,
      );
      expect(fetched, isNotNull);
      expect(fetched!.title, 'Cross-Platform Shared Chili');
      expect(controller.findRecipeById('shared_99')?.title, 'Cross-Platform Shared Chili');
    });

    test(
        'Zero-account local backup roundtrips Pantry, Saved, Plan, History, Targets & Dietary Preferences',
        () async {
      final ctrlA = StewPotController(
        healthService: _FakeHealthSyncService(),
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await ctrlA.initialize();

      await ctrlA.addPantryItemsBatch([
        IngredientCatalog.findByKey('avocado')!,
        IngredientCatalog.findByKey('olive_oil')!,
      ]);
      await ctrlA.toggleSavedRecipe('rec_golden_chicken_stew');
      await ctrlA.toggleDietaryPreference(DietaryPreference.dairyFree);
      await ctrlA.updateMacroTargets(
        const DailyMacroTargets(
          calories: 2300,
          proteinGrams: 170,
          carbsGrams: 220,
          fatGrams: 75,
        ),
      );
      final stew = ctrlA.findRecipeById('rec_golden_chicken_stew')!;
      await ctrlA.logMeal(recipe: stew, slot: MealSlot.dinner);

      final backupJson = ctrlA.exportLocalBackupJson();

      // Fresh device / fresh browser with empty state restores everything locally
      SharedPreferences.setMockInitialValues({});
      final ctrlB = StewPotController(
        healthService: _FakeHealthSyncService(),
        recipeRepository: InMemoryRecipeRepository(),
        enableAutoFeedSyncOnInit: false,
      );
      await ctrlB.initialize();
      expect(ctrlB.pantry, isEmpty);
      expect(ctrlB.savedRecipeIds, isEmpty);

      final restored = await ctrlB.importLocalBackupJson(backupJson);
      expect(restored, greaterThanOrEqualTo(4));
      expect(ctrlB.isIngredientInPantry('avocado'), isTrue);
      expect(ctrlB.isIngredientInPantry('olive_oil'), isTrue);
      expect(ctrlB.isRecipeSaved('rec_golden_chicken_stew'), isTrue);
      expect(ctrlB.dietaryPreferences, contains(DietaryPreference.dairyFree));
      expect(ctrlB.targets.calories, 2300);
      expect(ctrlB.mealLogs.length, 1);
    });

    test(
        'iOS HealthKit bridge, Universal/App Links & stewpot.app Cloudflare deployment assets are properly configured',
        () {
      final swiftBridge =
          File('ios/Runner/HealthKitManager.swift').readAsStringSync();
      expect(swiftBridge, contains('HKCorrelation'));
      expect(swiftBridge, contains('dietaryEnergyConsumed'));
      expect(swiftBridge, contains('HKMetadataKeySyncIdentifier'));
      expect(swiftBridge, contains('deleteNutrition'));
      expect(swiftBridge, contains('readNutrition'));

      final appDelegate =
          File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(appDelegate, contains('HealthKitManager'));

      final entitlements =
          File('ios/Runner/Runner.entitlements').readAsStringSync();
      expect(entitlements, contains('com.apple.developer.healthkit'));
      expect(entitlements, contains('applinks:stewpot.app'));

      final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(infoPlist, contains('NSHealthShareUsageDescription'));
      expect(infoPlist, contains('NSHealthUpdateUsageDescription'));

      final pbxproj =
          File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
      expect(pbxproj, contains('HealthKitManager.swift'));
      expect(pbxproj, contains('CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;'));

      final manifestXml =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifestXml, contains('android:host="stewpot.app"'));
      expect(manifestXml, contains('android:pathPrefix="/r/"'));

      final workerJs =
          File('infra/cloudflare-worker/src/index.js').readAsStringSync();
      expect(workerJs, contains('/.well-known/assetlinks.json'));
      expect(workerJs, contains('/.well-known/apple-app-site-association'));
      expect(workerJs, contains('/privacy'));
      expect(workerJs, contains('/api/share'));

      final deployWebYml =
          File('.github/workflows/deploy-web.yml').readAsStringSync();
      expect(deployWebYml, contains('wrangler pages deploy build/web'));

      final buildGradle =
          File('android/app/build.gradle.kts').readAsStringSync();
      expect(buildGradle, contains('key.properties'));

      expect(File('web/icons/Icon-512.png').lengthSync(), greaterThan(10000));
      expect(
        File('android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png')
            .lengthSync(),
        greaterThan(2000),
      );
    });

    testWidgets(
      'PwaInstallBanner renders cleanly on 360dp @ 1.15x and dismisses when tapped',
      (tester) async {
        var dismissed = false;
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(1.15),
            ),
            child: MaterialApp(
              home: Scaffold(
                body: PwaInstallBanner(
                  onDismiss: () => dismissed = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Add to Home Screen'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byIcon(Icons.close_rounded));
        expect(dismissed, isTrue);
      },
    );
  });

  group('Narrow-Phone Overflow & 4-Tab UI Verification', () {
    testWidgets(
      'Walks 4-step interactive tutorial on fresh empty install, verifies 4 tabs, per-row History substitutions, clean Cooking Mode, and zero overflows on 360dp phone',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = StewPotController(
          healthService: _FakeHealthSyncService(),
          recipeRepository: InMemoryRecipeRepository(),
          enableAutoFeedSyncOnInit: false,
        );
        await tester.runAsync(() => controller.initialize());
        expect(controller.totalRecipeCount, 200);
        expect(controller.feeds.length, 85);
        expect(controller.pantry, isEmpty);
        expect(controller.savedRecipeIds, isEmpty);
        expect(controller.shouldShowTutorial, isTrue);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(1.15),
            ),
            child: StewPotApp(controller: controller),
          ),
        );
        await tester.pumpAndSettle();

        // Walk interactively through all 4 onboarding tutorial steps (one per tab)
        expect(find.text('Step 1 of 4 • Recipes'), findsOneWidget);
        expect(find.text('Browse & Search Recipes'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Tutorial step 1');

        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Step 2 of 4 • Pantry'), findsOneWidget);
        expect(find.text('Track Your Pantry & Gear'), findsOneWidget);
        // Fresh Pantry is genuinely empty behind the overlay
        expect(find.text('Your pantry is empty.'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Tutorial step 2');

        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Step 3 of 4 • Plan'), findsOneWidget);
        expect(find.text('Plan Two Weeks Ahead'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Tutorial step 3');

        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Step 4 of 4 • Saved'), findsOneWidget);
        expect(find.text('Favorites & Meal History'), findsOneWidget);
        // Fresh Saved tab is genuinely empty behind the overlay
        expect(find.text('No Saved Meals Yet'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Tutorial step 4');

        await tester.tap(find.text('Get Started'));
        await tester.pumpAndSettle();
        expect(controller.shouldShowTutorial, isFalse);
        expect(find.text('Step 4 of 4 • Saved'), findsNothing);

        // 4 bottom navigation tabs: Recipes, Pantry, Plan (calendar icon), Saved
        expect(find.text('Recipes'), findsOneWidget);
        expect(find.text('Pantry'), findsOneWidget);
        expect(find.text('Plan'), findsOneWidget);
        expect(find.text('Saved'), findsOneWidget);
        expect(find.byIcon(Icons.calendar_today_outlined), findsWidgets);

        // Main Recipes tab must NOT show Import & Feeds, recipe counts, or Health Connect text
        expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
        expect(find.text('Import & Feeds'), findsNothing);
        expect(find.textContaining('200 recipes'), findsNothing);
        expect(find.textContaining('Health Connect'), findsNothing);
        expect(find.byIcon(Icons.content_paste_go_rounded), findsNothing);
        expect(find.byIcon(Icons.tune_rounded), findsOneWidget);

        // Add a few pantry items as a user would so we can test Pantry filters & ingredient matching
        await tester.runAsync(() async {
          await controller.addPantryItemsBatch([
            IngredientCatalog.findByKey('avocado')!,
            IngredientCatalog.findByKey('chicken_breast')!,
            IngredientCatalog.findByKey('olive_oil')!,
            IngredientCatalog.findByKey('garlic')!,
            IngredientCatalog.findByKey('carrot')!,
          ]);
        });
        await tester.pumpAndSettle();

        // Open Multi-Ingredient Filter modal & verify zero overflow
        await tester.tap(find.byIcon(Icons.tune_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Filter by Ingredients'), findsOneWidget);
        await tester.tap(find.textContaining('Use My Pantry'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining(RegExp(r'Filter by \d+')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Ingredient Matches'), findsOneWidget);

        // Clear ingredient filter back to normal library
        await tester.tap(find.text('Clear'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Recipes tab');

        // Open Settings -> check Dietary Preferences + Recipe Sync & Import + Health Connect
        await tester.tap(find.byIcon(Icons.settings_outlined));
        await tester.pumpAndSettle();
        expect(find.text('Dietary Preferences'), findsOneWidget);
        expect(find.text('Recipe Sync & Import'), findsOneWidget);
        expect(find.text('Health Connect'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Settings sheet');

        // Toggle a dietary preference from Settings
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        expect(find.text('Medical & Allergens'), findsOneWidget);
        await tester.tap(find.text(DietaryPreference.dairyFree.label));
        await tester.pumpAndSettle();
        expect(controller.dietaryPreferences, contains(DietaryPreference.dairyFree));
        await tester.tap(find.textContaining('Apply'));
        await tester.pumpAndSettle();

        // Clear dietary preference so subsequent steps see the full starter library
        await tester.runAsync(() => controller.clearDietaryPreferences());
        await tester.pumpAndSettle();

        // Open simplified Recipe Sync & Import modal (Sync, Link, Scan)
        await tester.tap(find.text('Recipe Sync & Import'));
        await tester.pumpAndSettle();
        expect(find.text('Recipe Sync & Import'), findsOneWidget);
        expect(find.text('Sync'), findsOneWidget);
        expect(find.text('Link'), findsOneWidget);
        expect(find.text('Scan'), findsOneWidget);
        expect(find.text('Sync Recipes'), findsOneWidget);
        expect(find.text('Auto-sync monthly on launch'), findsOneWidget);
        expect(find.text('Not synced yet'), findsOneWidget);
        // No individual source toggles or add-source UI remain
        expect(find.text('NYT Food & Dining'), findsNothing);
        expect(find.text('Add a Recipe Source'), findsNothing);
        expect(find.text('Quick Sync'), findsNothing);
        expect(find.textContaining('SQLite'), findsNothing);
        expect(tester.takeException(), isNull, reason: 'RecipeSyncModal Sync');

        // Switch to Link tab
        await tester.tap(find.text('Link'));
        await tester.pumpAndSettle();
        expect(find.text('Import a Recipe'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'RecipeSyncModal Link');

        // Switch to Scan tab
        await tester.tap(find.text('Scan'));
        await tester.pumpAndSettle();
        expect(find.text('Scan a Written Recipe'), findsOneWidget);
        expect(find.text('Format & Review Recipe'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'RecipeSyncModal Scan');

        Navigator.of(tester.element(find.text('Recipe Sync & Import'))).pop();
        await tester.pumpAndSettle();

        // Tab 2: Pantry — no shelf subtitles, interactive Use Soon & Expired filters, long-press details
        await tester.tap(find.text('Pantry'));
        await tester.pumpAndSettle();
        expect(find.text('Fruits'), findsWidgets);
        expect(find.textContaining('Produce Shelf'), findsNothing);
        expect(find.textContaining('Crisper Shelf'), findsNothing);
        expect(find.textContaining('Virtual Spice Rack'), findsNothing);

        // Tap "Use Soon" -> filters Pantry to only expiring-soon items!
        await tester.tap(find.text('Use Soon'));
        await tester.pumpAndSettle();
        // Tap "Expired" -> filters Pantry to only expired items!
        await tester.tap(find.text('Expired'));
        await tester.pumpAndSettle();
        expect(find.text('No expired ingredients.'), findsOneWidget);
        // Tap "Total" -> restores full Pantry view!
        await tester.tap(find.text('Total'));
        await tester.pumpAndSettle();
        expect(find.text('Fruits'), findsWidgets);
        expect(tester.takeException(), isNull, reason: 'Pantry tab');

        // Long-press Avocado on the top Fruits shelf -> opens endless-scroll IngredientDetailModal
        await tester.ensureVisible(find.text('Avocado').first);
        await tester.pumpAndSettle();
        await tester.longPress(find.text('Avocado').first);
        await tester.pumpAndSettle();
        expect(find.text('Nutrition Facts'), findsOneWidget);
        expect(find.textContaining('Health Connect'), findsNothing);
        await tester.scrollUntilVisible(
          find.text('Recipes Using Avocado'),
          180,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Recipes Using Avocado'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'IngredientDetailModal');
        Navigator.of(
          tester.element(find.text('Recipes Using Avocado')),
        ).pop();
        await tester.pumpAndSettle();

        // Open Add Ingredients search & long-press an ingredient card -> opens IngredientDetailModal
        await tester.tap(find.text('Add Ingredients'));
        await tester.pumpAndSettle();
        expect(find.text('Select Ingredients to Add'), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, 'almond butter');
        await tester.pumpAndSettle();
        await tester.longPress(find.text('Almond Butter').first);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Recipes Using Almond Butter'),
          180,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Recipes Using Almond Butter'), findsOneWidget);
        Navigator.of(
          tester.element(find.text('Recipes Using Almond Butter')),
        ).pop();
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.text('Select Ingredients to Add')))
            .pop();
        await tester.pumpAndSettle();

        await tester.tap(find.textContaining('Equipment'));
        await tester.pumpAndSettle();
        expect(find.text('Stew Pot / Dutch Oven'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Equipment tab');

        // Tab 3: Dedicated Plan tab (between Pantry and Saved)
        await tester.tap(find.text('Plan'));
        await tester.pumpAndSettle();
        expect(find.text('Auto-Fill'), findsOneWidget);
        expect(find.text('Day Total'), findsOneWidget);
        expect(find.textContaining('Health Connect'), findsNothing);
        expect(tester.takeException(), isNull, reason: 'Plan tab');

        // Log a meal with TWO substitutions so History renders each pair on its own row!
        final stewMatches = await tester.runAsync(
          () => controller.searchRecipesNow('One-Pot Golden Chicken'),
        );
        final chickenStew = stewMatches!.first;
        const twoSubs = {
          'chicken_breast': SubstitutionOption(
            originalKey: 'chicken_breast',
            substituteKey: 'chicken_thigh',
            substituteName: 'Chicken Thigh',
            ratioText: '1:1 substitution',
            culinaryNote: 'Richer flavor.',
            caloriesDelta: 25,
            proteinDelta: -3,
            carbsDelta: 0,
            fatDelta: 4,
            compatibilityScore: 0.94,
            inPantry: true,
          ),
          'olive_oil': SubstitutionOption(
            originalKey: 'olive_oil',
            substituteKey: 'avocado_oil',
            substituteName: 'Avocado Oil',
            ratioText: '1:1 substitution',
            culinaryNote: 'High smoke point.',
            caloriesDelta: 0,
            proteinDelta: 0,
            carbsDelta: 0,
            fatDelta: 0,
            compatibilityScore: 0.96,
            inPantry: true,
          ),
        };
        await tester.runAsync(
          () => controller.logMeal(
            recipe: chickenStew,
            slot: MealSlot.dinner,
            appliedSubstitutions: twoSubs,
          ),
        );

        // Tab 4: Saved (History displays each substitution pair on its own dedicated row, never "Swaps:")
        await tester.tap(find.text('Saved'));
        await tester.pumpAndSettle();
        expect(find.textContaining('2-Wk Plan'), findsNothing);
        expect(find.textContaining('History'), findsOneWidget);
        await tester.tap(find.textContaining('History'));
        await tester.pumpAndSettle();
        expect(find.text('Meal History'), findsOneWidget);
        expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
        expect(find.text('Substitutions:'), findsOneWidget);
        expect(find.text('Chicken Thigh replaces Chicken Breast'), findsOneWidget);
        expect(find.text('Avocado Oil replaces Extra Virgin Olive Oil'), findsOneWidget);
        expect(find.textContaining('Swap'), findsNothing);
        expect(find.textContaining('swap'), findsNothing);
        expect(find.textContaining('Health Connect'), findsNothing);
        expect(tester.takeException(), isNull, reason: 'Saved History tab');

        // Cooking Mode with applied substitutions: step card MUST NOT show substituted ingredients;
        // only the Ingredients modal shows them using 'replaces' wording.
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(1.15),
            ),
            child: MaterialApp(
              home: CookingModeScreen(
                controller: controller,
                recipe: chickenStew,
                mealSlot: MealSlot.dinner,
                servings: 2,
                appliedSubstitutions: twoSubs,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Active Smart Substitutions'), findsNothing);
        expect(find.textContaining('Chicken Thigh'), findsNothing);
        expect(find.textContaining('swap'), findsNothing);
        expect(find.text('Ingredients (2 substitutions)'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'CookingModeScreen step');

        // Open Ingredients modal inside Cooking Mode -> substitutions appear ONLY here!
        await tester.tap(find.text('Ingredients (2 substitutions)'));
        await tester.pumpAndSettle();
        expect(find.text('Chicken Thigh'), findsOneWidget);
        expect(find.textContaining('replaces Chicken Breast'), findsOneWidget);
        expect(find.textContaining('swap'), findsNothing);
        expect(tester.takeException(), isNull, reason: 'CookingMode Ingredients modal');
        Navigator.of(tester.element(find.text('Chicken Thigh'))).pop();
        await tester.pumpAndSettle();

        // Recipe Details: Edit Recipe, Servings scaler, LogMealSheet, Compact Substitutions, Long-Press, & Nutrition Toggle
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(1.15),
            ),
            child: MaterialApp(
              home: RecipeDetailScreen(
                controller: controller,
                recipe: chickenStew,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'RecipeDetailScreen top');

        // Tap Edit Recipe -> opens Edit Recipe form pre-populated with zero overflows
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        expect(find.text('Edit Recipe'), findsOneWidget);
        expect(find.text('Save Changes'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Edit Recipe screen');
        Navigator.of(tester.element(find.text('Edit Recipe'))).pop();
        await tester.pumpAndSettle();

        // Portion & Meal Slot must NOT appear on RecipeDetailScreen anymore
        expect(find.text('Portion & Meal Slot'), findsNothing);

        // Servings scaler IS visible and updates ingredient measurements
        await tester.scrollUntilVisible(
          find.text('Servings'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Servings'), findsOneWidget);

        // Tap Log Meal -> opens LogMealSheet with Portion & Meal Slot
        await tester.tap(find.text('Log Meal'));
        await tester.pumpAndSettle();
        expect(find.text('Portion & Meal Slot'), findsOneWidget);
        expect(find.textContaining('Log to '), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'LogMealSheet');
        Navigator.of(tester.element(find.text('Portion & Meal Slot'))).pop();
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Ingredients'),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.drag(find.byType(ListView).first, const Offset(0, -260));
        await tester.pumpAndSettle();

        // Long-press a recipe ingredient -> opens IngredientDetailModal
        await tester.ensureVisible(find.text('Chicken Breast').first);
        await tester.pumpAndSettle();
        await tester.longPress(find.text('Chicken Breast').first);
        await tester.pumpAndSettle();
        expect(find.text('Nutrition Facts'), findsOneWidget);
        expect(find.textContaining('Health Connect'), findsNothing);
        Navigator.of(
          tester.element(find.text('Nutrition Facts')),
        ).pop();
        await tester.pumpAndSettle();

        // Consistent terminology: zero 'swap' text on recipe detail
        expect(find.textContaining('swap'), findsNothing);
        expect(find.byIcon(Icons.swap_horiz_rounded), findsWidgets);
        expect(find.text('In Pantry'), findsWidgets);

        // Open Substitutions modal by tapping the first compact substitution icon
        await tester.ensureVisible(find.byIcon(Icons.swap_horiz_rounded).first);
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.swap_horiz_rounded).first);
        await tester.pumpAndSettle();

        // Modal shows Intended original ingredient at top + Potential Substitutions + 1-tap Pantry
        expect(find.text('Substitutions'), findsOneWidget);
        expect(find.text('Intended'), findsOneWidget);
        expect(find.text('Potential Substitutions'), findsOneWidget);
        expect(find.textContaining('swap'), findsNothing);

        // Apply the first substitute (Chicken Thigh replaces Chicken Breast)
        await tester.tap(find.text('Chicken Thigh'));
        await tester.pumpAndSettle();
        // Substituted ingredient is now displayed in the recipe row with 'replaces'
        expect(find.text('Chicken Thigh'), findsOneWidget);
        expect(find.textContaining('replaces Chicken Breast'), findsOneWidget);

        // Reopen modal -> original ingredient still shown as Intended at top!
        await tester.tap(find.byIcon(Icons.swap_horiz_rounded).first);
        await tester.pumpAndSettle();
        expect(find.text('Intended'), findsOneWidget);
        expect(find.text('Chicken Breast'), findsOneWidget);
        expect(find.text('Chicken Thigh'), findsWidgets);
        Navigator.of(tester.element(find.text('Substitutions'))).pop();
        await tester.pumpAndSettle();

        // Tap first In Pantry pill -> one-click removes from pantry live
        final initialInPantryCount =
            tester.widgetList(find.text('In Pantry')).length;
        await tester.ensureVisible(find.text('In Pantry').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('In Pantry').first);
        await tester.pumpAndSettle();
        final afterRemoveCount =
            tester.widgetList(find.text('In Pantry')).length;
        expect(afterRemoveCount, initialInPantryCount - 1);

        // Scroll to Nutrition Facts card -> toggle Recipe vs From Ingredients live with zero overflows!
        ScaffoldMessenger.of(
          tester.element(find.byType(RecipeDetailScreen)),
        ).hideCurrentSnackBar();
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('From Ingredients'),
          260,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Nutrition Facts'), findsOneWidget);
        expect(find.text('Recipe'), findsOneWidget);
        expect(find.text('From Ingredients'), findsOneWidget);
        await tester.tap(find.text('From Ingredients'));
        await tester.pumpAndSettle();
        expect(
          controller.findRecipeById(chickenStew.id)?.useCalculatedNutrition,
          isTrue,
        );
        expect(find.textContaining('Health Connect'), findsNothing);
        expect(tester.takeException(), isNull, reason: 'RecipeDetailScreen Nutrition');
      },
    );
  });

  group('Closed Testing Feedback: Central Monthly Sync, Scan Parser & Dessert Category', () {
    test('MealSlot.dessert classifies true desserts and protects savory pies and tartines', () {
      expect(
        Recipe.classifyMealSlots(title: 'Carrot Cake', tags: const ['Cake']),
        const [MealSlot.dessert],
      );
      expect(
        Recipe.classifyMealSlots(title: 'Apple Pie', tags: const ['Baking']),
        const [MealSlot.dessert],
      );
      expect(
        Recipe.classifyMealSlots(
          title: 'Jamaican Sweet Potato Pudding',
          tags: const ['Dessert'],
        ),
        const [MealSlot.dessert],
      );
      expect(
        Recipe.classifyMealSlots(title: 'Chocolate Chip Cookies'),
        const [MealSlot.dessert],
      );
      expect(
        MealSlot.fromWire('desert'),
        MealSlot.dessert,
      );

      expect(
        Recipe.classifyMealSlots(title: 'Beef and Mustard Pie', tags: const ['Pie']),
        isNot(contains(MealSlot.dessert)),
      );
      expect(
        Recipe.classifyMealSlots(title: 'Chicken Ham and Leek Pie', tags: const ['Pie']),
        isNot(contains(MealSlot.dessert)),
      );
      expect(
        Recipe.classifyMealSlots(title: 'Yorkshire Puddings', tags: const ['British']),
        isNot(contains(MealSlot.dessert)),
      );
      expect(
        Recipe.classifyMealSlots(title: 'Smashed Chickpea & Avocado Tartine'),
        isNot(contains(MealSlot.dessert)),
      );
      expect(
        Recipe.classifyMealSlots(title: 'Crisp Apple & Peanut Butter Slices'),
        isNot(contains(MealSlot.dessert)),
      );
      expect(
        Recipe.classifyMealSlots(title: 'Banana Pancakes', tags: const ['Dessert', 'Breakfast']),
        contains(MealSlot.breakfast),
      );
    });

    test('RecipeTextParser extracts title, servings, times, fractions, ingredients, steps & Dessert slot', () {
      const sample = '''
Grandma's Chocolate Chip Cookies
Serves 12
Prep time: 15 min
Cook time: 12 min

Ingredients
- 2 ¼ cups all-purpose flour
- 1 tsp baking soda
- ½ cup butter, softened
- 1 cup brown sugar
- 2 large eggs
- 2 cups chocolate chips

Directions
1. Preheat oven to 375 degrees F.
2. Whisk flour and baking soda in a bowl.
3. Cream butter and sugar, add eggs, fold in dry mix and chocolate chips.
4. Scoop onto a baking sheet and bake 12 minutes until golden.
''';
      final parsed = RecipeTextParser.parseRecipeText(sample);
      expect(parsed.title, "Grandma's Chocolate Chip Cookies");
      expect(parsed.servings, 12);
      expect(parsed.prepMinutes, 15);
      expect(parsed.cookMinutes, 12);
      expect(parsed.ingredients.length, 6);
      expect(parsed.ingredients.first.quantity, closeTo(2.25, 0.01));
      expect(parsed.ingredients.first.unit, 'cups');
      expect(parsed.steps.length, 4);
      expect(parsed.mealSlots, const [MealSlot.dessert]);
      expect(parsed.requiredEquipmentIds, contains('baking_sheet'));
      expect(parsed.isUserCreated, isTrue);
    });

    test('Central sync respects 30-day monthly interval and persists last sync count & partial flag', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = SqliteRecipeRepository(dbPathOverride: inMemoryDatabasePath);
      final ctrl = StewPotController(
        healthService: _FakeHealthSyncService(),
        recipeRepository: repo,
        enableAutoFeedSyncOnInit: false,
      );
      await ctrl.initialize();
      expect(ctrl.isMonthlyAutoSyncDue, isTrue);

      final fakeClient = MockClient((req) async {
        if (req.url.path.endsWith('/manifest.json')) {
          return http.Response(
            jsonEncode({
              'schemaVersion': 1,
              'version': 'catalog_test_v1',
              'totalRecipes': 1,
              'base': {
                'url': 'https://stewpot.pages.dev/catalog/base.json',
                'count': 1,
                'sha256': 'abc123',
              },
              'deltas': [],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'recipes': [
              {
                'id': 'central_dessert_1',
                'title': 'Classic Lemon Tart',
                'description': 'Bright citrus tart.',
                'mealSlots': ['lunch'],
                'servings': 8,
                'prepMinutes': 20,
                'cookMinutes': 30,
                'ingredients': [
                  {'ingredientKey': 'lemon', 'name': 'Lemon', 'quantity': 3, 'unit': 'unit'},
                ],
                'steps': [
                  {'stepNumber': 1, 'title': 'Bake', 'instruction': 'Bake crust and fill.'},
                ],
                'tags': ['Baking'],
              },
            ],
          }),
          200,
        );
      });

      final report = await ctrl.syncRecipeFeeds(
        manifestUrl: 'https://stewpot.pages.dev/catalog/manifest.json',
        client: fakeClient,
      );
      expect(report.recipesAdded, 1);
      expect(ctrl.lastFeedAutoSync, isNotNull);
      expect(ctrl.lastSyncNewRecipes, 1);
      expect(ctrl.lastSyncWasPartial, isFalse);
      expect(ctrl.isMonthlyAutoSyncDue, isFalse);

      // Verify dessert auto-reclassification on sync (lunch -> dessert)
      final synced = await repo.getRecipeById('central_dessert_1');
      expect(synced?.mealSlots, const [MealSlot.dessert]);

      // Verify persisted metadata across fresh reload
      expect(await repo.getMeta('last_sync_new_recipes'), '1');
      expect(await repo.getMeta('last_sync_was_partial'), 'false');

      await repo.setMeta(
        'last_feed_auto_sync',
        DateTime.now().subtract(const Duration(days: 31)).toIso8601String(),
      );
      final ctrl2 = StewPotController(
        healthService: _FakeHealthSyncService(),
        recipeRepository: repo,
        enableAutoFeedSyncOnInit: false,
      );
      await ctrl2.initialize();
      expect(ctrl2.isMonthlyAutoSyncDue, isTrue);
      expect(ctrl2.lastSyncNewRecipes, 1);
    });
  });
}
