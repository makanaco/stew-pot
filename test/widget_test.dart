import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stew_pot/data/ingredient_catalog.dart';
import 'package:stew_pot/data/starter_recipes.dart';
import 'package:stew_pot/data/substitution_engine.dart';
import 'package:stew_pot/main.dart';
import 'package:stew_pot/models/models.dart';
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
      final equipment = IngredientCatalog.defaultEquipment(); // air_fryer=false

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

  group('Schema.org Recipe URL Importer & Share Roundtrip', () {
    test('Extracts JSON-LD Recipe from HTML and preserves sourceUrl', () {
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
      expect(reimported.sourceUrl, parsed.sourceUrl);
      expect(reimported.ingredients.length, 3);
    });
  });

  group('Stew Pot UI Smoke Test', () {
    testWidgets('Renders Today, Recipes, and Pantry & Gear tabs cleanly',
        (tester) async {
      final controller = StewPotController(
        healthService: _FakeWriteOnlyHealthSyncService(),
      );
      await controller.initialize();

      await tester.pumpWidget(StewPotApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('Stew Pot'), findsOneWidget);
      expect(find.text("Today's Macros"), findsOneWidget);
      expect(find.text('Suggested Meals for Today'), findsOneWidget);

      await tester.tap(find.text('Recipes'));
      await tester.pumpAndSettle();
      expect(find.text('Import URL'), findsOneWidget);

      await tester.tap(find.text('Pantry & Gear'));
      await tester.pumpAndSettle();
      expect(find.text('Add Ingredient'), findsOneWidget);
    });
  });
}
