import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../data/ingredient_micronutrients.dart';
import '../models/models.dart';
import 'tag_normalizer.dart';

/// Platform-agnostic recipe database interface designed for 50,000–100,000+ recipes.
/// - Android / iOS / Desktop: backed by SQLite + FTS5 full-text search + inverted ingredient & tag indexes.
/// - Web: backed by an indexed in-memory store with browser localStorage persistence for user-created/edited recipes.
abstract class RecipeRepository {
  static RecipeRepository createDefault() {
    if (kIsWeb) {
      return InMemoryRecipeRepository(persistUserRecipes: true);
    }
    return SqliteRecipeRepository();
  }

  Future<void> initialize();
  Future<void> close();

  Future<int> countRecipes();
  Future<Recipe?> getRecipeById(String id);
  Future<List<Recipe>> getRecipesByIds(List<String> ids);
  Future<Set<String>> existingSourceUrls(Iterable<String> urls);

  Future<void> upsertRecipe(Recipe recipe);
  Future<void> upsertRecipesBatch(List<Recipe> recipes);
  Future<void> deleteRecipe(String id);

  /// Removes downloaded offline catalog recipes while strictly preserving
  /// user-created, curated starter, and referenced [keepIds] recipes.
  Future<int> purgeCachedCatalogRecipes({Set<String> keepIds = const {}});

  /// Paginated FTS5 full-text search with optional meal-slot, tag, and randomized order support.
  Future<List<Recipe>> queryRecipes({
    String query = '',
    MealSlot? slot,
    String? tag,
    int limit = 40,
    int offset = 0,
    int? randomSeed,
  });

  /// Returns standardized tags sorted by recipe count descending.
  Future<List<MapEntry<String, int>>> getPopularTags({int limit = 50});

  /// Paginated recipes that use a specific [ingredientKey] (for Pantry ingredient modal).
  Future<List<Recipe>> getRecipesUsingIngredient({
    required String ingredientKey,
    int limit = 20,
    int offset = 0,
  });

  /// Uses the inverted `recipe_ingredients` index to fetch recipes containing
  /// at least one of [ingredientKeys], optionally filtered by text/slot/tag.
  Future<List<Recipe>> getRecipesContainingAnyIngredients({
    required Set<String> ingredientKeys,
    String query = '',
    MealSlot? slot,
    String? tag,
    int limit = 250,
  });

  /// Uses the inverted `recipe_ingredients` index to return the highest-overlap
  /// candidate recipes for [slot] without scanning the full recipe table in Dart.
  Future<List<Recipe>> getCandidatesForSlot({
    required MealSlot slot,
    required Set<String> availableIngredientKeys,
    int limit = 60,
  });

  // --- RSS/Atom Publisher Feeds ---
  Future<List<RecipeFeed>> getFeeds();
  Future<void> seedDefaultFeedsIfEmpty(List<RecipeFeed> defaults);
  Future<void> upsertFeed(RecipeFeed feed);
  Future<void> deleteFeed(String feedId);

  // --- Dynamic Ingredients (Smart Auto-Categorized & Macro-Enriched) ---
  Future<List<IngredientProfile>> getDynamicIngredients();
  Future<void> upsertDynamicIngredient(IngredientProfile profile);

  // --- Metadata ---
  Future<String?> getMeta(String key);
  Future<void> setMeta(String key, String value);
}

/// High-performance on-device SQLite repository with:
/// - FTS5 full-text search across title, description, tags, ingredients, and source
/// - Inverted `recipe_ingredients` index for fast pantry-matched suggestions
/// - `recipe_slots` join table for instant Breakfast/Lunch/Dinner/Snack filtering
/// - Unique/indexed `source_url` for O(log N) RSS feed deduplication
class SqliteRecipeRepository implements RecipeRepository {
  SqliteRecipeRepository({this.dbPathOverride});

  /// Optional override (e.g. `inMemoryDatabasePath` in automated tests).
  final String? dbPathOverride;

  Database? _db;
  bool _ftsEnabled = false;

  Database get _requireDb {
    final db = _db;
    if (db == null) {
      throw StateError('SqliteRecipeRepository.initialize() must be called first.');
    }
    return db;
  }

  @override
  Future<void> initialize() async {
    if (_db != null) return;
    final dbPath = dbPathOverride ??
        p.join(await getDatabasesPath(), 'stew_pot_recipes_v1.db');

    _db = await openDatabase(
      dbPath,
      version: 5,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          try {
            await db.execute(
              "ALTER TABLE recipe_feeds ADD COLUMN source_type TEXT NOT NULL DEFAULT 'rss'",
            );
          } catch (_) {}
          try {
            await db.execute(
              "ALTER TABLE recipe_feeds ADD COLUMN category TEXT NOT NULL DEFAULT 'Everyday'",
            );
          } catch (_) {}
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS dynamic_ingredients (
              key TEXT PRIMARY KEY,
              payload_json TEXT NOT NULL
            )
          ''');
        }
        if (oldVersion < 4) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS recipe_tags (
              recipe_id TEXT NOT NULL,
              tag TEXT NOT NULL,
              PRIMARY KEY (recipe_id, tag),
              FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE
            )
          ''');
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_recipe_tags_tag ON recipe_tags(tag)',
          );
          // Backfill standardized tags for existing stored recipes
          final rows = await db.query('recipes', columns: ['id', 'payload_json']);
          if (rows.isNotEmpty) {
            final batch = db.batch();
            for (final row in rows) {
              try {
                final recipe = _decodeRecipe(row['payload_json'] as String);
                final normalized = TagNormalizer.normalizeTags(
                  recipe.tags,
                  title: recipe.title,
                  totalMinutes: recipe.totalMinutes,
                );
                for (final tag in normalized) {
                  batch.insert(
                    'recipe_tags',
                    {'recipe_id': recipe.id, 'tag': tag},
                    conflictAlgorithm: ConflictAlgorithm.replace,
                  );
                }
              } catch (_) {}
            }
            await batch.commit(noResult: true);
          }
        }
        if (oldVersion < 5) {
          // Reclassify stored catalog/imported recipes so desserts move out
          // of Lunch/Snack and into the new Dessert category.
          final rows = await db.query(
            'recipes',
            columns: ['id', 'is_user_created', 'payload_json'],
          );
          if (rows.isNotEmpty) {
            final batch = db.batch();
            for (final row in rows) {
              if ((row['is_user_created'] as int? ?? 0) == 1) continue;
              try {
                final recipe = _decodeRecipe(row['payload_json'] as String);
                final isDessert = Recipe.isLikelyDessert(
                  title: recipe.title,
                  tags: recipe.tags,
                );
                if (isDessert &&
                    (recipe.mealSlots.length != 1 ||
                        recipe.mealSlots.first != MealSlot.dessert)) {
                  final updated = recipe.copyWith(
                    mealSlots: const [MealSlot.dessert],
                  );
                  batch.update(
                    'recipes',
                    {'payload_json': jsonEncode(updated.toJson())},
                    where: 'id = ?',
                    whereArgs: [recipe.id],
                  );
                  batch.delete(
                    'recipe_slots',
                    where: 'recipe_id = ?',
                    whereArgs: [recipe.id],
                  );
                  batch.insert(
                    'recipe_slots',
                    {'recipe_id': recipe.id, 'slot': MealSlot.dessert.wireName},
                    conflictAlgorithm: ConflictAlgorithm.replace,
                  );
                }
              } catch (_) {}
            }
            await batch.commit(noResult: true);
          }
        }
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE recipes (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            source_name TEXT NOT NULL,
            source_url TEXT,
            is_user_created INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            calories REAL NOT NULL DEFAULT 0,
            protein REAL NOT NULL DEFAULT 0,
            total_minutes INTEGER NOT NULL DEFAULT 0,
            search_blob TEXT NOT NULL,
            payload_json TEXT NOT NULL
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_recipes_source_url ON recipes(source_url)',
        );
        await db.execute(
          'CREATE INDEX idx_recipes_created_at ON recipes(is_user_created DESC, created_at DESC)',
        );

        await db.execute('''
          CREATE TABLE recipe_ingredients (
            recipe_id TEXT NOT NULL,
            ingredient_key TEXT NOT NULL,
            optional INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (recipe_id, ingredient_key),
            FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_recipe_ingredients_key ON recipe_ingredients(ingredient_key)',
        );

        await db.execute('''
          CREATE TABLE recipe_slots (
            recipe_id TEXT NOT NULL,
            slot TEXT NOT NULL,
            PRIMARY KEY (recipe_id, slot),
            FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_recipe_slots_slot ON recipe_slots(slot)',
        );

        await db.execute('''
          CREATE TABLE recipe_tags (
            recipe_id TEXT NOT NULL,
            tag TEXT NOT NULL,
            PRIMARY KEY (recipe_id, tag),
            FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_recipe_tags_tag ON recipe_tags(tag)',
        );

        await db.execute('''
          CREATE TABLE dynamic_ingredients (
            key TEXT PRIMARY KEY,
            payload_json TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE recipe_feeds (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            feed_url TEXT NOT NULL UNIQUE,
            site_url TEXT NOT NULL DEFAULT '',
            source_type TEXT NOT NULL DEFAULT 'rss',
            category TEXT NOT NULL DEFAULT 'Everyday',
            enabled INTEGER NOT NULL DEFAULT 1,
            is_built_in INTEGER NOT NULL DEFAULT 0,
            last_synced_at TEXT,
            imported_count INTEGER NOT NULL DEFAULT 0,
            last_error TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE app_meta (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');

        try {
          await db.execute('''
            CREATE VIRTUAL TABLE recipes_fts USING fts5(
              recipe_id UNINDEXED,
              title,
              description,
              tags,
              ingredients_text,
              source_name,
              tokenize = 'unicode61'
            )
          ''');
        } catch (_) {
          // Fallback cleanly to indexed LIKE search if SQLite lacks FTS5.
        }
      },
    );

    // Probe whether recipes_fts exists.
    final ftsCheck = await _requireDb.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='recipes_fts'",
    );
    _ftsEnabled = ftsCheck.isNotEmpty;
  }

  @override
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  @override
  Future<int> countRecipes() async {
    final rows = await _requireDb.rawQuery('SELECT COUNT(*) AS c FROM recipes');
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<Recipe?> getRecipeById(String id) async {
    final rows = await _requireDb.query(
      'recipes',
      columns: ['payload_json'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _decodeRecipe(rows.first['payload_json'] as String);
  }

  @override
  Future<List<Recipe>> getRecipesByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final placeholders = List.filled(ids.length, '?').join(',');
    final rows = await _requireDb.rawQuery(
      'SELECT id, payload_json FROM recipes WHERE id IN ($placeholders)',
      ids,
    );
    final byId = <String, Recipe>{};
    for (final row in rows) {
      byId[row['id'] as String] = _decodeRecipe(row['payload_json'] as String);
    }
    return [
      for (final id in ids)
        if (byId.containsKey(id)) byId[id]!,
    ];
  }

  @override
  Future<Set<String>> existingSourceUrls(Iterable<String> urls) async {
    final normalized = urls
        .map((u) => u.trim())
        .where((u) => u.isNotEmpty)
        .toSet()
        .toList();
    if (normalized.isEmpty) return {};

    final existing = <String>{};
    const chunkSize = 200;
    for (int i = 0; i < normalized.length; i += chunkSize) {
      final chunk = normalized.sublist(
        i,
        (i + chunkSize).clamp(0, normalized.length),
      );
      final placeholders = List.filled(chunk.length, '?').join(',');
      final rows = await _requireDb.rawQuery(
        'SELECT source_url FROM recipes WHERE source_url IN ($placeholders)',
        chunk,
      );
      for (final row in rows) {
        final url = row['source_url'] as String?;
        if (url != null) existing.add(url);
      }
    }
    return existing;
  }

  @override
  Future<void> upsertRecipe(Recipe recipe) async {
    await upsertRecipesBatch([recipe]);
  }

  @override
  Future<void> upsertRecipesBatch(List<Recipe> recipes) async {
    if (recipes.isEmpty) return;
    await _requireDb.transaction((txn) async {
      final batch = txn.batch();
      for (final rawRecipe in recipes) {
        final normalizedTags = TagNormalizer.normalizeTags(
          rawRecipe.tags,
          title: rawRecipe.title,
          totalMinutes: rawRecipe.totalMinutes,
        );
        final hasSourceMacros = HealthConnectNutrientEnricher.hasPublishedMacros(
          rawRecipe.nutritionPerServing,
        );
        final resolvedNutrition = hasSourceMacros
            ? rawRecipe.nutritionPerServing
            : HealthConnectNutrientEnricher.calculateFromIngredients(
                rawRecipe.ingredients,
                servings: rawRecipe.servings,
              );
        final useCalculated =
            rawRecipe.useCalculatedNutrition || !hasSourceMacros;
        var normalizedSlots = Recipe.ensureDefaultMealSlots(
          rawRecipe.mealSlots,
          title: rawRecipe.title,
          tags: normalizedTags,
          calories: resolvedNutrition.calories,
        );
        if (!rawRecipe.isUserCreated &&
            Recipe.isLikelyDessert(
              title: rawRecipe.title,
              tags: normalizedTags,
            )) {
          normalizedSlots = const [MealSlot.dessert];
        }
        final recipe = Recipe(
          id: rawRecipe.id,
          title: rawRecipe.title,
          description: rawRecipe.description,
          mealSlots: normalizedSlots,
          servings: rawRecipe.servings,
          prepMinutes: rawRecipe.prepMinutes,
          cookMinutes: rawRecipe.cookMinutes,
          ingredients: rawRecipe.ingredients,
          requiredEquipmentIds: rawRecipe.requiredEquipmentIds,
          steps: rawRecipe.steps,
          nutritionPerServing: resolvedNutrition,
          sourceName: rawRecipe.sourceName,
          sourceUrl: rawRecipe.sourceUrl,
          imageUrl: rawRecipe.imageUrl,
          tags: normalizedTags,
          isUserCreated: rawRecipe.isUserCreated,
          useCalculatedNutrition: useCalculated,
          createdAt: rawRecipe.createdAt,
        );
        final effectiveNutrition =
            HealthConnectNutrientEnricher.enrichRecipeNutrition(recipe);

        final ingredientsText =
            recipe.ingredients.map((i) => i.name).join(' ');
        final tagsText = normalizedTags.join(' ');
        final searchBlob =
            '${recipe.title} ${recipe.description} $tagsText $ingredientsText ${recipe.sourceName}'
                .toLowerCase();

        batch.insert(
          'recipes',
          {
            'id': recipe.id,
            'title': recipe.title,
            'source_name': recipe.sourceName,
            'source_url': recipe.sourceUrl,
            'is_user_created': recipe.isUserCreated ? 1 : 0,
            'created_at':
                (recipe.createdAt ?? DateTime(2026, 1, 1)).millisecondsSinceEpoch,
            'calories': effectiveNutrition.calories,
            'protein': effectiveNutrition.proteinGrams,
            'total_minutes': recipe.totalMinutes,
            'search_blob': searchBlob,
            'payload_json': jsonEncode(recipe.toJson()),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        batch.delete(
          'recipe_ingredients',
          where: 'recipe_id = ?',
          whereArgs: [recipe.id],
        );
        final seenIngKeys = <String>{};
        for (final ing in recipe.ingredients) {
          if (ing.ingredientKey.isEmpty ||
              !seenIngKeys.add(ing.ingredientKey)) {
            continue;
          }
          batch.insert(
            'recipe_ingredients',
            {
              'recipe_id': recipe.id,
              'ingredient_key': ing.ingredientKey,
              'optional': ing.optional ? 1 : 0,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        batch.delete(
          'recipe_slots',
          where: 'recipe_id = ?',
          whereArgs: [recipe.id],
        );
        for (final slot in recipe.mealSlots.toSet()) {
          batch.insert(
            'recipe_slots',
            {'recipe_id': recipe.id, 'slot': slot.wireName},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        batch.delete(
          'recipe_tags',
          where: 'recipe_id = ?',
          whereArgs: [recipe.id],
        );
        for (final tag in normalizedTags.toSet()) {
          batch.insert(
            'recipe_tags',
            {'recipe_id': recipe.id, 'tag': tag},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        if (_ftsEnabled) {
          batch.delete(
            'recipes_fts',
            where: 'recipe_id = ?',
            whereArgs: [recipe.id],
          );
          batch.insert('recipes_fts', {
            'recipe_id': recipe.id,
            'title': recipe.title,
            'description': recipe.description,
            'tags': tagsText,
            'ingredients_text': ingredientsText,
            'source_name': recipe.sourceName,
          });
        }
      }
      await batch.commit(noResult: true);
    });
  }

  @override
  Future<void> deleteRecipe(String id) async {
    await _requireDb.transaction((txn) async {
      await txn.delete('recipes', where: 'id = ?', whereArgs: [id]);
      if (_ftsEnabled) {
        await txn.delete(
          'recipes_fts',
          where: 'recipe_id = ?',
          whereArgs: [id],
        );
      }
    });
  }

  @override
  Future<int> purgeCachedCatalogRecipes({Set<String> keepIds = const {}}) async {
    final rows = await _requireDb.query(
      'recipes',
      columns: ['id'],
      where:
          "is_user_created = 0 AND id NOT LIKE 'rec_%' AND id NOT LIKE 'staple_%' AND id NOT LIKE 'std_%' AND id NOT LIKE 'r_%' AND id NOT LIKE 'curated_%'",
    );
    final toDelete = rows
        .map((r) => r['id'] as String)
        .where((id) => !keepIds.contains(id))
        .toList();
    if (toDelete.isEmpty) return 0;

    await _requireDb.transaction((txn) async {
      for (int i = 0; i < toDelete.length; i += 400) {
        final chunk = toDelete.sublist(i, (i + 400).clamp(0, toDelete.length));
        final placeholders = List.filled(chunk.length, '?').join(',');
        await txn.delete(
          'recipes',
          where: 'id IN ($placeholders)',
          whereArgs: chunk,
        );
        if (_ftsEnabled) {
          await txn.delete(
            'recipes_fts',
            where: 'recipe_id IN ($placeholders)',
            whereArgs: chunk,
          );
        }
      }
    });
    if (toDelete.length >= 200) {
      try {
        await _requireDb.execute('VACUUM');
      } catch (_) {}
    }
    return toDelete.length;
  }

  @override
  Future<List<Recipe>> queryRecipes({
    String query = '',
    MealSlot? slot,
    String? tag,
    int limit = 40,
    int offset = 0,
    int? randomSeed,
  }) async {
    final trimmed = query.trim();
    final cleanTag = tag?.trim();
    final hasTag = cleanTag != null && cleanTag.isNotEmpty;

    // Fast FTS5 prefix search path
    if (trimmed.isNotEmpty && _ftsEnabled) {
      final ftsExpr = _buildFtsQuery(trimmed);
      if (ftsExpr.isNotEmpty) {
        try {
          final slotJoin = slot != null
              ? 'INNER JOIN recipe_slots s ON s.recipe_id = r.id AND s.slot = ?'
              : '';
          final tagJoin = hasTag
              ? 'INNER JOIN recipe_tags t ON t.recipe_id = r.id AND t.tag = ?'
              : '';

          final rows = await _requireDb.rawQuery('''
            SELECT r.payload_json
            FROM recipes_fts f
            INNER JOIN recipes r ON r.id = f.recipe_id
            $slotJoin
            $tagJoin
            WHERE recipes_fts MATCH ?
            ORDER BY bm25(recipes_fts), r.is_user_created DESC, r.created_at DESC
            LIMIT ? OFFSET ?
          ''', [
            if (slot != null) slot.wireName,
            if (hasTag) cleanTag,
            ftsExpr,
            limit,
            offset,
          ]);
          return rows
              .map((r) => _decodeRecipe(r['payload_json'] as String))
              .toList();
        } catch (_) {
          // Fall through to safe LIKE search if FTS query syntax fails.
        }
      }
    }

    final whereClauses = <String>[];
    final args = <Object?>[];

    String slotJoin = '';
    if (slot != null) {
      slotJoin = 'INNER JOIN recipe_slots s ON s.recipe_id = r.id';
      whereClauses.add('s.slot = ?');
      args.add(slot.wireName);
    }

    String tagJoin = '';
    if (hasTag) {
      tagJoin = 'INNER JOIN recipe_tags t ON t.recipe_id = r.id';
      whereClauses.add('t.tag = ?');
      args.add(cleanTag);
    }

    if (trimmed.isNotEmpty) {
      whereClauses.add('r.search_blob LIKE ?');
      args.add('%${trimmed.toLowerCase()}%');
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';

    final String orderSql;
    if (randomSeed != null && trimmed.isEmpty && slot == null && !hasTag) {
      final seedMult = ((randomSeed * 2654435761) & 0x1fffffff) | 1;
      final seedAdd = (randomSeed * 1013904223) & 0x7fffffff;
      orderSql = 'ORDER BY (((r.rowid * ? + ?) & 2147483647)) ASC';
      args.add(seedMult);
      args.add(seedAdd);
    } else {
      orderSql = 'ORDER BY r.is_user_created DESC, r.created_at DESC, r.title ASC';
    }
    args.addAll([limit, offset]);

    final rows = await _requireDb.rawQuery('''
      SELECT r.payload_json
      FROM recipes r
      $slotJoin
      $tagJoin
      $whereSql
      $orderSql
      LIMIT ? OFFSET ?
    ''', args);

    return rows.map((r) => _decodeRecipe(r['payload_json'] as String)).toList();
  }

  @override
  Future<List<MapEntry<String, int>>> getPopularTags({int limit = 50}) async {
    final rows = await _requireDb.rawQuery('''
      SELECT tag, COUNT(*) AS recipe_count
      FROM recipe_tags
      GROUP BY tag
      ORDER BY recipe_count DESC, tag ASC
      LIMIT ?
    ''', [limit]);
    return rows
        .map(
          (row) => MapEntry(
            row['tag'] as String,
            (row['recipe_count'] as num).toInt(),
          ),
        )
        .toList();
  }

  @override
  Future<List<Recipe>> getRecipesUsingIngredient({
    required String ingredientKey,
    int limit = 20,
    int offset = 0,
  }) async {
    final cleanKey = ingredientKey.trim().toLowerCase();
    if (cleanKey.isEmpty) return [];

    final rows = await _requireDb.rawQuery('''
      SELECT r.payload_json
      FROM recipes r
      INNER JOIN recipe_ingredients ri
        ON ri.recipe_id = r.id AND ri.ingredient_key = ?
      ORDER BY ri.optional ASC, r.is_user_created DESC, r.created_at DESC, r.title ASC
      LIMIT ? OFFSET ?
    ''', [cleanKey, limit, offset]);

    return rows.map((r) => _decodeRecipe(r['payload_json'] as String)).toList();
  }

  @override
  Future<List<Recipe>> getRecipesContainingAnyIngredients({
    required Set<String> ingredientKeys,
    String query = '',
    MealSlot? slot,
    String? tag,
    int limit = 250,
  }) async {
    if (ingredientKeys.isEmpty) return [];
    final keys = ingredientKeys.take(250).toList();
    final placeholders = List.filled(keys.length, '?').join(',');
    final trimmed = query.trim().toLowerCase();
    final cleanTag = tag?.trim();
    final hasTag = cleanTag != null && cleanTag.isNotEmpty;

    final whereClauses = <String>[];
    final args = <Object?>[...keys];

    String slotJoin = '';
    if (slot != null) {
      slotJoin = 'INNER JOIN recipe_slots s ON s.recipe_id = r.id';
      whereClauses.add('s.slot = ?');
      args.add(slot.wireName);
    }

    String tagJoin = '';
    if (hasTag) {
      tagJoin = 'INNER JOIN recipe_tags t ON t.recipe_id = r.id';
      whereClauses.add('t.tag = ?');
      args.add(cleanTag);
    }

    if (trimmed.isNotEmpty) {
      whereClauses.add('r.search_blob LIKE ?');
      args.add('%$trimmed%');
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';
    args.add(limit);

    final rows = await _requireDb.rawQuery('''
      SELECT r.payload_json, m.match_count, m.total_req
      FROM recipes r
      INNER JOIN (
        SELECT recipe_id,
               SUM(CASE WHEN ingredient_key IN ($placeholders) THEN 1 ELSE 0 END) AS match_count,
               SUM(CASE WHEN optional = 0 THEN 1 ELSE 0 END) AS total_req
        FROM recipe_ingredients
        GROUP BY recipe_id
        HAVING match_count > 0
      ) m ON m.recipe_id = r.id
      $slotJoin
      $tagJoin
      $whereSql
      ORDER BY (m.total_req - m.match_count) ASC, m.match_count DESC, r.title ASC
      LIMIT ?
    ''', args);

    return rows.map((r) => _decodeRecipe(r['payload_json'] as String)).toList();
  }

  @override
  Future<List<Recipe>> getCandidatesForSlot({
    required MealSlot slot,
    required Set<String> availableIngredientKeys,
    int limit = 60,
  }) async {
    if (availableIngredientKeys.isEmpty) {
      return queryRecipes(slot: slot, limit: limit);
    }

    final keys = availableIngredientKeys.take(250).toList();
    final placeholders = List.filled(keys.length, '?').join(',');

    final rows = await _requireDb.rawQuery('''
      SELECT r.payload_json,
             COALESCE(m.match_count, 0) AS overlap_count
      FROM recipes r
      INNER JOIN recipe_slots s
        ON s.recipe_id = r.id AND s.slot = ?
      LEFT JOIN (
        SELECT recipe_id, COUNT(*) AS match_count
        FROM recipe_ingredients
        WHERE optional = 0 AND ingredient_key IN ($placeholders)
        GROUP BY recipe_id
      ) m ON m.recipe_id = r.id
      ORDER BY overlap_count DESC, r.is_user_created DESC, r.created_at DESC
      LIMIT ?
    ''', [slot.wireName, ...keys, limit]);

    return rows.map((r) => _decodeRecipe(r['payload_json'] as String)).toList();
  }

  // --- Feeds ---

  @override
  Future<List<RecipeFeed>> getFeeds() async {
    final rows = await _requireDb.query(
      'recipe_feeds',
      orderBy: 'is_built_in DESC, name ASC',
    );
    return rows.map(RecipeFeed.fromMap).toList();
  }

  @override
  Future<void> seedDefaultFeedsIfEmpty(List<RecipeFeed> defaults) async {
    await _requireDb.transaction((txn) async {
      final batch = txn.batch();
      for (final feed in defaults) {
        batch.insert(
          'recipe_feeds',
          feed.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        batch.update(
          'recipe_feeds',
          {
            'feed_url': feed.feedUrl,
            'source_type': feed.sourceType,
            'site_url': feed.siteUrl,
            'last_error': null,
          },
          where:
              'id = ? AND is_built_in = 1 AND (feed_url != ? OR source_type != ?)',
          whereArgs: [feed.id, feed.feedUrl, feed.sourceType],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  @override
  Future<void> upsertFeed(RecipeFeed feed) async {
    await _requireDb.insert(
      'recipe_feeds',
      feed.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteFeed(String feedId) async {
    await _requireDb.delete(
      'recipe_feeds',
      where: 'id = ?',
      whereArgs: [feedId],
    );
  }

  // --- Dynamic Ingredients ---

  @override
  Future<List<IngredientProfile>> getDynamicIngredients() async {
    final rows = await _requireDb.query('dynamic_ingredients');
    final result = <IngredientProfile>[];
    for (final row in rows) {
      try {
        final decoded =
            jsonDecode(row['payload_json'] as String) as Map<String, dynamic>;
        result.add(IngredientProfile.fromJson(decoded));
      } catch (_) {}
    }
    return result;
  }

  @override
  Future<void> upsertDynamicIngredient(IngredientProfile profile) async {
    await _requireDb.insert(
      'dynamic_ingredients',
      {
        'key': profile.key,
        'payload_json': jsonEncode(profile.toJson()),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- Metadata ---

  @override
  Future<String?> getMeta(String key) async {
    final rows = await _requireDb.query(
      'app_meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  @override
  Future<void> setMeta(String key, String value) async {
    await _requireDb.insert(
      'app_meta',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static String _buildFtsQuery(String raw) {
    final tokens = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 2)
        .take(6)
        .toList();
    if (tokens.isEmpty) return '';
    return tokens.map((t) => '$t*').join(' AND ');
  }

  static Recipe _decodeRecipe(String jsonStr) {
    final raw = Recipe.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);
    if (HealthConnectNutrientEnricher.hasPublishedMacros(
            raw.nutritionPerServing) ||
        raw.ingredients.isEmpty) {
      return raw;
    }
    return raw.copyWith(
      nutritionPerServing:
          HealthConnectNutrientEnricher.calculateFromIngredients(
        raw.ingredients,
        servings: raw.servings,
      ),
      useCalculatedNutrition: true,
    );
  }
}

/// Cross-platform in-memory repository (used on Web where SQLite FFI is unavailable).
/// When [persistUserRecipes] is true (Web default), user-created/edited recipes
/// and deletions persist locally in browser storage across refreshes while the
/// shared public catalog re-hydrates automatically from the edge CDN cache.
class InMemoryRecipeRepository implements RecipeRepository {
  InMemoryRecipeRepository({this.persistUserRecipes = false});

  static const String _prefsUserRecipesKey = 'stewpot_web_user_recipes_v1';
  static const String _prefsDeletedIdsKey = 'stewpot_web_deleted_recipes_v1';

  final bool persistUserRecipes;
  final Map<String, Recipe> _recipes = {};
  final Map<String, Recipe> _userOverrides = {};
  final Set<String> _deletedIds = {};
  final Map<String, RecipeFeed> _feeds = {};
  final Map<String, IngredientProfile> _dynamicIngredients = {};
  final Map<String, String> _meta = {};

  @override
  Future<void> initialize() async {
    if (!persistUserRecipes) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final deletedRaw = prefs.getStringList(_prefsDeletedIdsKey);
      if (deletedRaw != null) {
        _deletedIds.addAll(deletedRaw);
      }
      final rawJson = prefs.getString(_prefsUserRecipesKey);
      if (rawJson != null && rawJson.isNotEmpty) {
        final decoded = jsonDecode(rawJson) as List<dynamic>;
        for (final entry in decoded) {
          if (entry is Map<String, dynamic>) {
            final recipe = _withNormalizedTags(Recipe.fromJson(entry));
            if (!_deletedIds.contains(recipe.id)) {
              _userOverrides[recipe.id] = recipe;
              _recipes[recipe.id] = recipe;
            }
          }
        }
      }
    } catch (_) {
      // Ignore malformed/unavailable storage gracefully.
    }
  }

  Future<void> _saveWebOverrides() async {
    if (!persistUserRecipes) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        _userOverrides.values.map((r) => r.toJson()).toList(),
      );
      await prefs.setString(_prefsUserRecipesKey, encoded);
      await prefs.setStringList(_prefsDeletedIdsKey, _deletedIds.toList());
    } catch (_) {
      // Ignore browser storage quota errors gracefully.
    }
  }

  @override
  Future<void> close() async {}

  @override
  Future<int> countRecipes() async => _recipes.length;

  @override
  Future<Recipe?> getRecipeById(String id) async => _recipes[id];

  @override
  Future<List<Recipe>> getRecipesByIds(List<String> ids) async => [
        for (final id in ids)
          if (_recipes.containsKey(id)) _recipes[id]!,
      ];

  @override
  Future<Set<String>> existingSourceUrls(Iterable<String> urls) async {
    final wanted = urls.toSet();
    return {
      for (final r in _recipes.values)
        if (r.sourceUrl != null && wanted.contains(r.sourceUrl)) r.sourceUrl!,
    };
  }

  Recipe _withNormalizedTags(Recipe raw) {
    final normalized = TagNormalizer.normalizeTags(
      raw.tags,
      title: raw.title,
      totalMinutes: raw.totalMinutes,
    );
    final hasSourceMacros = HealthConnectNutrientEnricher.hasPublishedMacros(
      raw.nutritionPerServing,
    );
    final resolvedNutrition = hasSourceMacros
        ? raw.nutritionPerServing
        : HealthConnectNutrientEnricher.calculateFromIngredients(
            raw.ingredients,
            servings: raw.servings,
          );
    final useCalculated = raw.useCalculatedNutrition || !hasSourceMacros;
    var slots = Recipe.ensureDefaultMealSlots(
      raw.mealSlots,
      title: raw.title,
      tags: normalized,
      calories: resolvedNutrition.calories,
    );
    if (!raw.isUserCreated &&
        Recipe.isLikelyDessert(
          title: raw.title,
          tags: normalized,
        )) {
      slots = const [MealSlot.dessert];
    }
    return raw.copyWith(
      mealSlots: slots,
      nutritionPerServing: resolvedNutrition,
      tags: normalized,
      useCalculatedNutrition: useCalculated,
    );
  }

  @override
  Future<void> upsertRecipe(Recipe recipe) async {
    final normalized = _withNormalizedTags(recipe);
    _deletedIds.remove(normalized.id);
    _recipes[normalized.id] = normalized;
    if (persistUserRecipes) {
      _userOverrides[normalized.id] = normalized;
      await _saveWebOverrides();
    }
  }

  @override
  Future<void> upsertRecipesBatch(List<Recipe> recipes) async {
    for (final r in recipes) {
      if (_deletedIds.contains(r.id)) continue;
      if (_userOverrides.containsKey(r.id)) {
        _recipes[r.id] = _userOverrides[r.id]!;
        continue;
      }
      _recipes[r.id] = _withNormalizedTags(r);
    }
  }

  @override
  Future<void> deleteRecipe(String id) async {
    _recipes.remove(id);
    if (persistUserRecipes) {
      _userOverrides.remove(id);
      _deletedIds.add(id);
      await _saveWebOverrides();
    }
  }

  @override
  Future<List<Recipe>> queryRecipes({
    String query = '',
    MealSlot? slot,
    String? tag,
    int limit = 40,
    int offset = 0,
    int? randomSeed,
  }) async {
    final q = query.trim().toLowerCase();
    final cleanTag = tag?.trim();
    final hasTag = cleanTag != null && cleanTag.isNotEmpty;
    final matches = _recipes.values.where((r) {
      if (slot != null && !r.mealSlots.contains(slot)) return false;
      if (hasTag && !r.tags.contains(cleanTag)) return false;
      if (q.isNotEmpty) {
        final hitTitle = r.title.toLowerCase().contains(q);
        final hitIng =
            r.ingredients.any((i) => i.name.toLowerCase().contains(q));
        final hitTag = r.tags.any((t) => t.toLowerCase().contains(q));
        final hitSrc = r.sourceName.toLowerCase().contains(q);
        if (!hitTitle && !hitIng && !hitTag && !hitSrc) return false;
      }
      return true;
    }).toList();

    if (randomSeed != null && q.isEmpty && slot == null && !hasTag) {
      matches.sort((a, b) => a.id.compareTo(b.id));
      matches.shuffle(Random(randomSeed));
    } else {
      matches.sort((a, b) {
        if (a.isUserCreated != b.isUserCreated) {
          return a.isUserCreated ? -1 : 1;
        }
        return (b.createdAt ?? DateTime(2026))
            .compareTo(a.createdAt ?? DateTime(2026));
      });
    }

    if (offset >= matches.length) return [];
    final end = (offset + limit).clamp(0, matches.length);
    return matches.sublist(offset, end);
  }

  @override
  Future<List<MapEntry<String, int>>> getPopularTags({int limit = 50}) async {
    final counts = <String, int>{};
    for (final r in _recipes.values) {
      for (final t in r.tags.toSet()) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });
    return sorted.take(limit).toList();
  }

  @override
  Future<List<Recipe>> getRecipesUsingIngredient({
    required String ingredientKey,
    int limit = 20,
    int offset = 0,
  }) async {
    final cleanKey = ingredientKey.trim().toLowerCase();
    if (cleanKey.isEmpty) return [];
    final matches = _recipes.values
        .where((r) => r.ingredients.any((i) => i.ingredientKey == cleanKey))
        .toList()
      ..sort((a, b) {
        if (a.isUserCreated != b.isUserCreated) {
          return a.isUserCreated ? -1 : 1;
        }
        return a.title.compareTo(b.title);
      });
    if (offset >= matches.length) return [];
    final end = (offset + limit).clamp(0, matches.length);
    return matches.sublist(offset, end);
  }

  @override
  Future<List<Recipe>> getRecipesContainingAnyIngredients({
    required Set<String> ingredientKeys,
    String query = '',
    MealSlot? slot,
    String? tag,
    int limit = 250,
  }) async {
    if (ingredientKeys.isEmpty) return [];
    final q = query.trim().toLowerCase();
    final cleanTag = tag?.trim();
    final hasTag = cleanTag != null && cleanTag.isNotEmpty;

    final matches = _recipes.values.where((r) {
      if (!r.ingredients.any((i) => ingredientKeys.contains(i.ingredientKey))) {
        return false;
      }
      if (slot != null && !r.mealSlots.contains(slot)) return false;
      if (hasTag && !r.tags.contains(cleanTag)) return false;
      if (q.isNotEmpty) {
        final hitTitle = r.title.toLowerCase().contains(q);
        final hitIng =
            r.ingredients.any((i) => i.name.toLowerCase().contains(q));
        final hitTag = r.tags.any((t) => t.toLowerCase().contains(q));
        final hitSrc = r.sourceName.toLowerCase().contains(q);
        if (!hitTitle && !hitIng && !hitTag && !hitSrc) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        int missing(Recipe r) => r.ingredients
            .where((i) => !i.optional && !ingredientKeys.contains(i.ingredientKey))
            .length;
        final cmp = missing(a).compareTo(missing(b));
        return cmp != 0 ? cmp : a.title.compareTo(b.title);
      });
    return matches.take(limit).toList();
  }

  @override
  Future<List<Recipe>> getCandidatesForSlot({
    required MealSlot slot,
    required Set<String> availableIngredientKeys,
    int limit = 60,
  }) async {
    final list = _recipes.values
        .where((r) => r.mealSlots.contains(slot))
        .toList()
      ..sort((a, b) {
        int score(Recipe r) => r.ingredients
            .where((i) => !i.optional && availableIngredientKeys.contains(i.ingredientKey))
            .length;
        return score(b).compareTo(score(a));
      });
    return list.take(limit).toList();
  }

  @override
  Future<List<RecipeFeed>> getFeeds() async => _feeds.values.toList();

  @override
  Future<void> seedDefaultFeedsIfEmpty(List<RecipeFeed> defaults) async {
    for (final f in defaults) {
      _feeds.putIfAbsent(f.id, () => f);
    }
  }

  @override
  Future<void> upsertFeed(RecipeFeed feed) async {
    _feeds[feed.id] = feed;
  }

  @override
  Future<void> deleteFeed(String feedId) async {
    _feeds.remove(feedId);
  }

  @override
  Future<List<IngredientProfile>> getDynamicIngredients() async =>
      _dynamicIngredients.values.toList();

  @override
  Future<void> upsertDynamicIngredient(IngredientProfile profile) async {
    _dynamicIngredients[profile.key] = profile;
  }

  @override
  Future<int> purgeCachedCatalogRecipes({Set<String> keepIds = const {}}) async {
    final toRemove = _recipes.values
        .where(
          (r) =>
              !r.isUserCreated &&
              !r.id.startsWith('rec_') &&
              !r.id.startsWith('staple_') &&
              !r.id.startsWith('std_') &&
              !r.id.startsWith('r_') &&
              !r.id.startsWith('curated_') &&
              !keepIds.contains(r.id),
        )
        .map((r) => r.id)
        .toList();
    for (final id in toRemove) {
      _recipes.remove(id);
    }
    return toRemove.length;
  }

  @override
  Future<String?> getMeta(String key) async => _meta[key];

  @override
  Future<void> setMeta(String key, String value) async {
    _meta[key] = value;
  }
}
