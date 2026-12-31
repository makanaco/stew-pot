import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:stew_pot/models/models.dart';
import 'package:stew_pot/screens/recipe_detail_screen.dart';
import 'package:stew_pot/screens/settings_sheet.dart';
import 'package:stew_pot/services/edge_catalog_service.dart';
import 'package:stew_pot/services/health_connect_service.dart';
import 'package:stew_pot/services/recipe_repository.dart';
import 'package:stew_pot/state/stew_pot_controller.dart';
import 'package:stew_pot/theme/stew_pot_theme.dart';

class _StubHealthService implements HealthSyncService {
  @override
  Future<HealthConnectAvailability> getAvailability() async =>
      HealthConnectAvailability.unavailable;

  @override
  Future<bool> hasReadPermission() async => false;

  @override
  Future<bool> hasWritePermission() async => false;

  @override
  Future<bool> requestWritePermission() async => false;

  @override
  Future<HealthConnectWriteResult> writeMealNutrition(MealLogEntry entry) async =>
      const HealthConnectWriteResult(success: false);

  @override
  Future<bool> deleteMealNutrition(MealLogEntry entry) async => false;

  @override
  Future<List<MealLogEntry>> readMealNutrition({
    required DateTime start,
    required DateTime end,
  }) async =>
      const [];

  @override
  Future<void> openHealthConnectSettings() async {}
}

Map<String, dynamic> _sampleRemoteRecipeJson({
  required String id,
  required String title,
  String sourceName = 'Budget Bytes',
  String sourceUrl = 'https://www.budgetbytes.com/garlic-chicken/',
}) {
  return {
    'id': id,
    'title': title,
    'description': 'Home-cooked dinner featuring chicken breast and garlic.',
    'mealSlots': ['dinner'],
    'servings': 4,
    'prepMinutes': 10,
    'cookMinutes': 20,
    'ingredients': [
      {
        'ingredientKey': 'chicken_breast',
        'name': 'Chicken Breast',
        'quantity': 1.0,
        'unit': 'lb',
        'note': 'diced',
        'optional': false,
      },
      {
        'ingredientKey': 'garlic',
        'name': 'Garlic',
        'quantity': 3.0,
        'unit': 'cloves',
        'note': 'minced',
        'optional': false,
      },
    ],
    'requiredEquipmentIds': ['skillet', 'knife_board'],
    'steps': [
      {
        'stepNumber': 1,
        'title': 'Sauté Aromatics',
        'instruction': 'Sauté garlic in a skillet over medium heat for 2 minutes.',
        'durationMinutes': 2,
      },
      {
        'stepNumber': 2,
        'title': 'Cook Chicken',
        'instruction': 'Cook chicken breast in a skillet for 12 minutes.',
        'durationMinutes': 12,
      },
    ],
    'nutritionPerServing': {
      'calories': 340.0,
      'proteinGrams': 38.0,
      'carbsGrams': 4.0,
      'fatGrams': 16.0,
    },
    'useCalculatedNutrition': false,
    'sourceName': sourceName,
    'sourceUrl': sourceUrl,
    'imageUrl': null,
    'tags': ['Quick & Easy', 'High Protein'],
    'isUserCreated': false,
    'createdAt': '2026-12-30T12:00:00Z',
  };
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Lightweight Mode (default) queries EdgeCatalogService and persists saved recipes locally',
      () async {
    final remoteRecipe = _sampleRemoteRecipeJson(
      id: 'web_remote_42',
      title: 'Edge Garlic Chicken Skillet',
    );
    final mockEdgeClient = MockClient((req) async {
      final path = req.url.path;
      if (path == '/api/catalog/stats') {
        return http.Response(
          jsonEncode({
            'totalRecipes': 48500,
            'searchableRecipes': 48500,
            'shardCount': 20,
            'totalShardSizeBytes': 15 * 1024 * 1024,
            'version': 'catalog_2026-12-31_48500',
          }),
          200,
        );
      }
      if (path == '/api/recipes/tags') {
        return http.Response(
          jsonEncode({
            'tags': [
              {'tag': 'Quick & Easy', 'count': 12000},
              {'tag': 'High Protein', 'count': 9500},
            ],
          }),
          200,
        );
      }
      if (path == '/api/recipes/search' ||
          path == '/api/recipes/by-ingredient' ||
          path == '/api/recipes/match-ingredients') {
        return http.Response(
          jsonEncode({
            'recipes': [remoteRecipe],
            'count': 1,
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final repo = InMemoryRecipeRepository();
    final edge = EdgeCatalogService(
      apiOrigin: 'https://edge.test',
      client: mockEdgeClient,
    );
    final ctrl = StewPotController(
      recipeRepository: repo,
      healthService: _StubHealthService(),
      edgeCatalog: edge,
      enableAutoFeedSyncOnInit: false,
    );

    await ctrl.initialize();
    await ctrl.refreshRemoteCatalogStats();

    expect(ctrl.offlineCatalogEnabled, isFalse);
    expect(ctrl.isUsingEdgeCatalog, isTrue);
    expect(ctrl.totalRecipeCount, 48500);
    expect(
      ctrl.visibleRecipes.any((r) => r.id == 'web_remote_42'),
      isTrue,
    );

    // Saving a remotely browsed recipe persists it locally so it works offline
    await ctrl.toggleSavedRecipe('web_remote_42');
    expect(ctrl.isRecipeSaved('web_remote_42'), isTrue);
    final persisted = await repo.getRecipeById('web_remote_42');
    expect(persisted, isNotNull);
    expect(persisted!.title, 'Edge Garlic Chicken Skillet');
  });

  test('Optional Full Offline Catalog downloads shards and Remove Offline Copy preserves saved recipes',
      () async {
    final shard1Recipes = [
      _sampleRemoteRecipeJson(id: 'web_shard_1', title: 'Offline Lemon Pasta'),
      _sampleRemoteRecipeJson(id: 'web_shard_2', title: 'Offline Herb Chicken'),
    ];
    final shard1Bytes = gzip.encode(
      utf8.encode(jsonEncode({'recipes': shard1Recipes})),
    );
    final manifestJson = jsonEncode({
      'schemaVersion': 2,
      'version': 'catalog_2026-12-31_2',
      'totalRecipes': 2,
      'totalShardSizeBytes': shard1Bytes.length,
      'shards': [
        {
          'id': 'chunk_000_abc123',
          'url': 'https://cdn.test/shards/chunk_000_abc123.json.gz',
          'count': 2,
          'sizeBytes': shard1Bytes.length,
          'sha256': 'abc123',
        },
      ],
      'base': {
        'url': 'https://cdn.test/catalog_base.json.gz',
        'count': 2,
        'sizeBytes': shard1Bytes.length,
      },
      'deltas': [],
    });

    final mockClient = MockClient((req) async {
      if (req.url.path.endsWith('manifest.json')) {
        return http.Response(manifestJson, 200);
      }
      if (req.url.path.endsWith('chunk_000_abc123.json.gz')) {
        return http.Response.bytes(shard1Bytes, 200);
      }
      return http.Response('not found', 404);
    });

    final repo = InMemoryRecipeRepository();
    final ctrl = StewPotController(
      recipeRepository: repo,
      healthService: _StubHealthService(),
      enableAutoFeedSyncOnInit: false,
      enableEdgeCatalog: false,
    );
    await ctrl.initialize();
    final beforeCount = ctrl.localRecipeCount;

    final result = await ctrl.downloadFullOfflineCatalog(
      manifestUrl: 'https://cdn.test/manifest.json',
      client: mockClient,
    );
    expect(result.succeeded, isTrue);
    expect(result.recipesUpserted, 2);
    expect(ctrl.offlineCatalogEnabled, isTrue);
    expect(ctrl.localRecipeCount, beforeCount + 2);

    // Save one downloaded recipe before removing the offline catalog
    await ctrl.toggleSavedRecipe('web_shard_1');

    final removed = await ctrl.removeOfflineCatalog();
    expect(ctrl.offlineCatalogEnabled, isFalse);
    expect(removed, 1); // web_shard_2 purged, web_shard_1 preserved!
    expect(await repo.getRecipeById('web_shard_1'), isNotNull);
    expect(await repo.getRecipeById('web_shard_2'), isNull);
  });

  testWidgets(
      'Narrow 360dp phone: RecipeDetailScreen shows prominent Visit Site source card and SettingsSheet shows Offline Recipe Catalog card without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = InMemoryRecipeRepository();
    final ctrl = StewPotController(
      recipeRepository: repo,
      healthService: _StubHealthService(),
      enableAutoFeedSyncOnInit: false,
      enableEdgeCatalog: false,
    );
    await tester.runAsync(() => ctrl.initialize());

    final webRecipe = Recipe.fromJson(
      _sampleRemoteRecipeJson(
        id: 'web_test_detail',
        title: 'Roasted Garlic Herb Chicken',
        sourceName: 'Budget Bytes',
        sourceUrl: 'https://www.budgetbytes.com/roasted-garlic-chicken/',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: StewPotTheme.light(),
        home: RecipeDetailScreen(controller: ctrl, recipe: webRecipe),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Original recipe from Budget Bytes'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Original recipe from Budget Bytes'), findsOneWidget);
    expect(find.text('Visit Site'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Also render SettingsSheet at 360dp width
    await tester.pumpWidget(
      MaterialApp(
        theme: StewPotTheme.light(),
        home: Scaffold(body: SettingsSheet(controller: ctrl)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Offline Recipe Catalog'), findsOneWidget);
    expect(find.textContaining('Download Full Catalog'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
