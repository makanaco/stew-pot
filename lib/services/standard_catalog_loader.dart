import 'dart:convert';

import 'package:flutter/services.dart';

import '../data/starter_recipes.dart';
import '../models/models.dart';
import 'recipe_repository.dart';

/// Seeds the bundled 260+ USDA-accurate standard recipe catalog into [RecipeRepository]
/// inside a single atomic transaction, version-tracked via `app_meta`.
class StandardCatalogLoader {
  static const String catalogVersion = '200_curated_v3';
  static const String _metaVersionKey = 'standard_catalog_version';
  static const String assetPath = 'assets/recipes/standard_catalog.json';

  static Future<int> seedIfNeeded(
    RecipeRepository repository, {
    AssetBundle? bundle,
  }) async {
    final currentVersion = await repository.getMeta(_metaVersionKey);
    final count = await repository.countRecipes();
    if (currentVersion == catalogVersion && count >= 200) {
      return 0;
    }

    final recipes = await loadBundledRecipes(bundle: bundle);
    await repository.upsertRecipesBatch(recipes);
    await repository.setMeta(_metaVersionKey, catalogVersion);
    return recipes.length;
  }

  static Future<List<Recipe>> loadBundledRecipes({AssetBundle? bundle}) async {
    try {
      final raw = await (bundle ?? rootBundle).loadString(assetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['recipes'] as List<dynamic>?) ?? const [];
      if (list.isNotEmpty) {
        return list
            .map((e) => Recipe.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Fall back to Dart starter recipes if asset bundle is unavailable.
    }
    return StarterRecipes.initialLibrary();
  }
}
