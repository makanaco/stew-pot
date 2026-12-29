import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stew_pot/data/ingredient_catalog.dart';
import 'package:stew_pot/data/starter_recipes.dart';
import 'package:stew_pot/data/substitution_engine.dart';
import 'package:stew_pot/main.dart';
import 'package:stew_pot/models/models.dart';
import 'package:stew_pot/screens/recipe_detail_screen.dart';
import 'package:stew_pot/services/health_connect_service.dart';
import 'package:stew_pot/services/meal_suggestion_engine.dart';
import 'package:stew_pot/services/recipe_url_importer.dart';
import 'package:stew_pot/state/stew_pot_controller.dart';

class _FakeWriteOnlyHealthSyncService implements HealthSyncService {
  bool granted = true;
  final List<MealLogEntry> writtenEntries = [];

  @override
  Future<HealthConnectAvailability> getAvailability() async =>
      HealthConnectAvailability.available;

  @override
  Future<bool> hasWritePermission() async => granted;

  @override
  Future<bool> requestWritePermission() async {
    granted = true;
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
  Future<void> openHealthConnectSettings() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Health Connect Write-Only Guarantee', () {
    test('AndroidManifest declares WRITE_NUTRITION and zero READ permissions',
        () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(
        manifest.contains('android.permission.health.WRITE_NUTRITION'),
        isTrue,
      );
      expect(
        manifest.contains('android.permission.health.READ_'),
        isFalse,
      );
    });

    test('Logging a meal sends detailed nutrition with applied swap deltas',
        () async {
      final fakeHealth = _FakeWriteOnlyHealthSyncService();
      final controller = StewPotController(healthService: fakeHealth);
      await controller.initialize();

      final wrapRecipe = controller.recipes.firstWhere(
        (r) => r.id == 'rec_creamy_chicken_wrap',
      );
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
        wrapRecipe.nutritionPerServing.proteinGrams + yogurtSwap.proteinDelta,
      );
      expect(controller.todayMealLogs.first.healthConnectSynced, isTrue);
      expect(controller.todayMealLogs.first.healthConnectRecordId, 'hc_rec_1');
    });
  });

  group('Expanded Ingredient Catalog & USDA Macros', () {
    test('Covers 100+ ingredients across all 8 categories with valid macros',
        () {
      expect(IngredientCatalog.items.length, greaterThanOrEqualTo(100));

      for (final category in IngredientCategory.values) {
        final count = IngredientCatalog.items
            .where((item) => item.category == category)
            .length;
        expect(count, greaterThanOrEqualTo(5), reason: 'Category $category');
      }

      final chicken = IngredientCatalog.findByKey('chicken_breast')!;
      expect(chicken.nutritionPer100g.calories, 120);
      expect(chicken.nutritionPer100g.proteinGrams, 22.5);
      expect(chicken.nutritionPerServing.proteinGrams, closeTo(25.4, 0.2));

      final paprika = IngredientCatalog.findByKey('smoked_paprika')!;
      expect(paprika.category, IngredientCategory.spice);
      expect(paprika.nutritionPer100g.calories, 282);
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
      expect(parsed.sourceName, 'Example Kitchen');
      expect(parsed.ingredients.length, 3);
      expect(parsed.ingredients.first.ingredientKey, 'chicken_breast');
      expect(parsed.steps.length, 2);
      expect(parsed.steps.first.durationMinutes, 2);
      expect(parsed.nutritionPerServing.calories, 540);
      expect(parsed.nutritionPerServing.proteinGrams, 46);
      expect(parsed.requiredEquipmentIds, contains('skillet'));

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
      final fakeHealth = _FakeWriteOnlyHealthSyncService();
      final controller = StewPotController(healthService: fakeHealth);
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
      expect(controller.mealLogs.first.imageUrl, isNotNull);
    });
  });

  group('Narrow-Phone Overflow & 3-Tab UI Verification', () {
    testWidgets(
      'Renders Settings cog, Shelves/Spice Rack, Equipment & RecipeDetail with zero overflows on 360dp phone',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = StewPotController(
          healthService: _FakeWriteOnlyHealthSyncService(),
        );
        await controller.initialize();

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

        // Settings cog replaces HC Write-Only text chip
        expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
        expect(find.text('HC Write-Only'), findsNothing);

        // Tab 2: Pantry (Virtual Shelves + Virtual Spice Rack + Equipment)
        await tester.tap(find.text('Pantry'));
        await tester.pumpAndSettle();
        expect(find.text('Fruits'), findsWidgets);

        // Equipment sub-tab (verify zero bottom overflow!)
        await tester.tap(find.textContaining('Equipment'));
        await tester.pumpAndSettle();
        expect(find.text('Stew Pot / Dutch Oven'), findsOneWidget);

        // Tab 3: Saved
        await tester.tap(find.text('Saved'));
        await tester.pumpAndSettle();
        expect(find.textContaining('2-Wk Plan'), findsOneWidget);

        // Recipe Details (verify zero right overflow near Portion & Meal Slot!)
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(1.15),
            ),
            child: MaterialApp(
              home: RecipeDetailScreen(
                controller: controller,
                recipe: controller.recipes.first,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Portion & Meal Slot'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Portion & Meal Slot'), findsOneWidget);
        expect(find.text('0.5x'), findsOneWidget);
      },
    );
  });
}
