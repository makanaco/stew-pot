import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stew_pot/main.dart';
import 'package:stew_pot/models/models.dart';
import 'package:stew_pot/screens/recipe_detail_screen.dart';
import 'package:stew_pot/services/recipe_repository.dart';
import 'package:stew_pot/state/stew_pot_controller.dart';
import 'package:stew_pot/theme/stew_pot_theme.dart';

void main() {
  group('Web Polish: Persistence, Desktop Responsive Layout & HTML Splash', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        'stew_pot_tutorial_completed_v1': true,
      });
    });

    test(
      'InMemoryRecipeRepository(persistUserRecipes: true) persists user recipes & edits across reloads and preserves overrides during catalog batch sync',
      () async {
        final repo1 = InMemoryRecipeRepository(persistUserRecipes: true);
        await repo1.initialize();

        const customRecipe = Recipe(
          id: 'web_custom_soup',
          title: 'Grandma Tomato Soup',
          description: 'Velvety roasted tomato soup.',
          sourceName: 'My Kitchen',
          mealSlots: [MealSlot.dinner],
          prepMinutes: 10,
          cookMinutes: 25,
          servings: 4,
          requiredEquipmentIds: ['stew_pot'],
          ingredients: [
            RecipeIngredient(
              ingredientKey: 'tomato',
              name: 'Tomato',
              quantity: 4,
              unit: 'whole',
            ),
          ],
          steps: [
            CookingStep(
              stepNumber: 1,
              title: 'Simmer',
              instruction: 'Simmer tomatoes until tender.',
            ),
          ],
          nutritionPerServing: NutritionInfo(
            calories: 210,
            proteinGrams: 5,
            carbsGrams: 28,
            fatGrams: 9,
          ),
          isUserCreated: true,
        );

        await repo1.upsertRecipe(customRecipe);
        await repo1.deleteRecipe('starter_removed');

        // Simulate browser refresh with a brand-new repository instance
        final repo2 = InMemoryRecipeRepository(persistUserRecipes: true);
        await repo2.initialize();

        final restored = await repo2.getRecipeById('web_custom_soup');
        expect(restored, isNotNull);
        expect(restored!.title, 'Grandma Tomato Soup');

        // Bulk catalog batch sync must NOT overwrite user-edited recipes or resurrect deleted ones
        await repo2.upsertRecipesBatch([
          customRecipe.copyWith(title: 'Catalog Overwrite Attempt'),
          customRecipe.copyWith(id: 'starter_removed', title: 'Deleted Starter'),
          customRecipe.copyWith(id: 'catalog_new', title: 'Fresh Catalog Pasta'),
        ]);

        expect(
          (await repo2.getRecipeById('web_custom_soup'))?.title,
          'Grandma Tomato Soup',
        );
        expect(await repo2.getRecipeById('starter_removed'), isNull);
        expect(
          (await repo2.getRecipeById('catalog_new'))?.title,
          'Fresh Catalog Pasta',
        );
      },
    );

    testWidgets(
      'Desktop 1280x900 renders extended NavigationRail, 3-column recipe grid & 2-column Recipe Details with zero overflows',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final ctrl = StewPotController(
          recipeRepository: InMemoryRecipeRepository(),
          enableAutoFeedSyncOnInit: false,
        );
        await tester.runAsync(() => ctrl.initialize());

        await tester.pumpWidget(StewPotApp(controller: ctrl));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Extended NavigationRail on wide desktop
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byType(SliverGrid), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);

        // Open 2-column cookbook Recipe Details on desktop (1280x900)
        final firstRecipe = ctrl.visibleRecipes.first;
        await tester.pumpWidget(
          MaterialApp(
            theme: StewPotTheme.light(),
            home: RecipeDetailScreen(controller: ctrl, recipe: firstRecipe),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text(firstRecipe.title), findsOneWidget);
        expect(find.text('Servings'), findsOneWidget);
        expect(find.text('Ingredients'), findsOneWidget);
        expect(find.text('Nutrition Facts'), findsOneWidget);
        expect(find.text('Basic Cooking Steps'), findsOneWidget);
        // Full-width title above both columns
        expect(
          tester.getTopLeft(find.text(firstRecipe.title)).dy,
          lessThan(tester.getTopLeft(find.text('Servings')).dy),
        );
        // Left column: Ingredients
        expect(tester.getCenter(find.text('Ingredients')).dx, lessThan(640));
        // Right column: Servings, Basic Cooking Steps & Nutrition Facts
        expect(tester.getCenter(find.text('Servings')).dx, greaterThan(640));
        expect(
          tester.getCenter(find.text('Basic Cooking Steps')).dx,
          greaterThan(640),
        );
        expect(
          tester.getCenter(find.text('Nutrition Facts')).dx,
          greaterThan(640),
        );
        expect(tester.takeException(), isNull);

        // Also verify 2-column layout on tablet width (768x1024)
        tester.view.physicalSize = const Size(768, 1024);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          tester.getTopLeft(find.text(firstRecipe.title)).dy,
          lessThan(tester.getTopLeft(find.text('Servings')).dy),
        );
        expect(tester.getCenter(find.text('Ingredients')).dx, lessThan(384));
        expect(tester.getCenter(find.text('Servings')).dx, greaterThan(384));
        expect(
          tester.getCenter(find.text('Basic Cooking Steps')).dx,
          greaterThan(384),
        );
        expect(
          tester.getCenter(find.text('Nutrition Facts')).dx,
          greaterThan(384),
        );
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'web/index.html includes branded splash, accessible progress spinner, reduced-motion & OpenGraph preview image',
      () {
        final html = File('web/index.html').readAsStringSync();
        expect(html, contains('id="stewpot-splash"'));
        expect(html, contains('<progress'));
        expect(html, contains('prefers-reduced-motion'));
        expect(html, contains('flutter-first-frame'));
        expect(html, contains('og:image'));
        expect(html, contains('og-preview.png'));
        expect(File('web/og-preview.png').existsSync(), isTrue);
      },
    );
  });
}
