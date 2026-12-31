import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/ingredient_catalog.dart';
import '../data/ingredient_micronutrients.dart';
import '../data/substitution_engine.dart';
import '../models/models.dart';
import '../services/background_sync_service.dart';
import '../services/dietary_engine.dart';
import '../services/edge_catalog_service.dart';
import '../services/health_connect_service.dart';
import '../services/meal_suggestion_engine.dart';
import '../services/recipe_feed_sync_service.dart';
import '../services/recipe_repository.dart';
import '../services/recipe_url_importer.dart';
import '../services/shared_catalog_sync_service.dart';
import '../services/smart_ingredient_service.dart';
import '../services/standard_catalog_loader.dart';
import '../services/storage_service.dart';

/// A recipe match produced by the multi-ingredient search filter.
class IngredientFilterMatch {
  const IngredientFilterMatch({
    required this.recipe,
    required this.directMatchCount,
    required this.swapsUsed,
    required this.additionalIngredients,
  });

  final Recipe recipe;
  final int directMatchCount;
  final Map<String, SubstitutionOption> swapsUsed;
  final List<RecipeIngredient> additionalIngredients;

  int get additionalCount => additionalIngredients.length;
}

/// 3-tier grouped result for multi-ingredient recipe filtering:
/// 1. [exactOnlyMatches]: recipes using ONLY the selected ingredients
/// 2. [smartSwapMatches]: recipes using the selected ingredients + smart swap ingredients
/// 3. [additionalMatchesByCount]: recipes using the selected ingredients + additional
///    ingredients, grouped ascending by the number of additional ingredients needed (+1, +2, ...).
///
/// Within each category, recipes are sorted with the LEAST number of substitutions first,
/// followed by recipes requiring more substitutions below them.
class IngredientFilterResult {
  const IngredientFilterResult({
    this.exactOnlyMatches = const [],
    this.smartSwapMatches = const [],
    this.additionalMatchesByCount = const {},
  });

  final List<IngredientFilterMatch> exactOnlyMatches;
  final List<IngredientFilterMatch> smartSwapMatches;
  final Map<int, List<IngredientFilterMatch>> additionalMatchesByCount;

  bool get isEmpty =>
      exactOnlyMatches.isEmpty &&
      smartSwapMatches.isEmpty &&
      additionalMatchesByCount.isEmpty;

  int get totalCount {
    int count = exactOnlyMatches.length + smartSwapMatches.length;
    for (final bucket in additionalMatchesByCount.values) {
      count += bucket.length;
    }
    return count;
  }

  /// Pure classifier for 3-tier multi-ingredient recipe matching.
  static IngredientFilterResult classify({
    required Iterable<Recipe> candidates,
    required Set<String> selectedIngredientKeys,
    Set<DietaryPreference> dietaryPreferences = const {},
  }) {
    if (selectedIngredientKeys.isEmpty) {
      return const IngredientFilterResult();
    }

    final now = DateTime.now();
    final virtualPantry = selectedIngredientKeys.map((key) {
      final profile = IngredientCatalog.findByKey(key);
      return PantryItem(
        id: 'vp_$key',
        ingredientKey: key,
        name: profile?.name ?? key.replaceAll('_', ' '),
        category: profile?.category ?? IngredientCategory.dryGoods,
        quantity: 1,
        unit: '',
        addedDate: now,
        expirationDate: now.add(const Duration(days: 30)),
      );
    }).toList();

    final exactOnly = <IngredientFilterMatch>[];
    final smartSwap = <IngredientFilterMatch>[];
    final additionalBuckets = <int, List<IngredientFilterMatch>>{};

    for (final recipe in candidates) {
      final dietaryEval = DietaryEngine.evaluateRecipe(
        recipe,
        dietaryPreferences,
        pantry: virtualPantry,
      );
      if (!dietaryEval.isCompatible) continue;

      final requiredIngs =
          recipe.ingredients.where((i) => !i.optional).toList();
      final effectiveIngs =
          requiredIngs.isNotEmpty ? requiredIngs : recipe.ingredients;
      if (effectiveIngs.isEmpty) continue;

      int directMatches = 0;
      final swapsUsed = <String, SubstitutionOption>{};
      final additional = <RecipeIngredient>[];

      for (final ing in effectiveIngs) {
        final forcedDietarySwap = dietaryEval.requiredSwaps[ing.ingredientKey];
        if (forcedDietarySwap != null) {
          swapsUsed[ing.ingredientKey] = forcedDietarySwap;
          if (!selectedIngredientKeys.contains(forcedDietarySwap.substituteKey)) {
            additional.add(
              RecipeIngredient(
                ingredientKey: forcedDietarySwap.substituteKey,
                name: forcedDietarySwap.substituteName,
                quantity: ing.quantity,
                unit: ing.unit,
              ),
            );
          }
        } else if (selectedIngredientKeys.contains(ing.ingredientKey)) {
          directMatches++;
        } else {
          final subs = SubstitutionEngine.findSubstitutions(
            ingredientKey: ing.ingredientKey,
            pantry: virtualPantry,
            maxResults: 5,
          );
          final matchedSub = subs.cast<SubstitutionOption?>().firstWhere(
                (s) =>
                    s != null &&
                    selectedIngredientKeys.contains(s.substituteKey) &&
                    DietaryEngine.isIngredientAllowed(
                      s.substituteKey,
                      dietaryPreferences,
                      nameOverride: s.substituteName,
                    ),
                orElse: () => null,
              );
          if (matchedSub != null) {
            swapsUsed[ing.ingredientKey] = matchedSub;
          } else {
            additional.add(ing);
          }
        }
      }

      // Skip recipes that don't actually use any selected ingredient (direct or swapped)
      if (directMatches == 0 && swapsUsed.isEmpty) continue;

      final match = IngredientFilterMatch(
        recipe: recipe,
        directMatchCount: directMatches,
        swapsUsed: swapsUsed,
        additionalIngredients: additional,
      );

      if (additional.isEmpty && swapsUsed.isEmpty) {
        exactOnly.add(match);
      } else if (additional.isEmpty && swapsUsed.isNotEmpty) {
        smartSwap.add(match);
      } else {
        additionalBuckets.putIfAbsent(additional.length, () => []).add(match);
      }
    }

    // Within each category, show recipes with the LEAST substitutions first,
    // then more substitutions below those.
    int compareMatches(IngredientFilterMatch a, IngredientFilterMatch b) {
      final swapCmp = a.swapsUsed.length.compareTo(b.swapsUsed.length);
      if (swapCmp != 0) return swapCmp;
      final directCmp = b.directMatchCount.compareTo(a.directMatchCount);
      if (directCmp != 0) return directCmp;
      return a.recipe.title.compareTo(b.recipe.title);
    }

    exactOnly.sort(compareMatches);
    smartSwap.sort(compareMatches);

    final sortedCounts = additionalBuckets.keys.toList()..sort();
    final orderedAdditional = <int, List<IngredientFilterMatch>>{};
    for (final count in sortedCounts) {
      final list = additionalBuckets[count]!..sort(compareMatches);
      orderedAdditional[count] = list;
    }

    return IngredientFilterResult(
      exactOnlyMatches: exactOnly,
      smartSwapMatches: smartSwap,
      additionalMatchesByCount: orderedAdditional,
    );
  }
}

class StewPotController extends ChangeNotifier {
  StewPotController({
    StorageService? storage,
    HealthSyncService? healthService,
    RecipeRepository? recipeRepository,
    EdgeCatalogService? edgeCatalog,
    this.enableAutoFeedSyncOnInit = true,
    this.enableEdgeCatalog = true,
  })  : _storage = storage ?? StorageService(),
        _healthService = healthService ?? AndroidHealthConnectService(),
        _recipeRepo = recipeRepository ?? RecipeRepository.createDefault(),
        _edgeCatalog =
            enableEdgeCatalog ? (edgeCatalog ?? EdgeCatalogService()) : null;

  static const int maxPlannerDays = 14;
  static const int pageSize = 30;

  final StorageService _storage;
  final HealthSyncService _healthService;
  final RecipeRepository _recipeRepo;
  final EdgeCatalogService? _edgeCatalog;
  final bool enableAutoFeedSyncOnInit;
  final bool enableEdgeCatalog;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  // --- Catalog Mode: Lightweight (Default, Edge D1) vs. Optional Full Offline (Android SQLite) ---
  bool _offlineCatalogEnabled = false;
  bool get offlineCatalogEnabled => _offlineCatalogEnabled;

  bool get isUsingEdgeCatalog => !_offlineCatalogEnabled && _edgeCatalog != null;

  bool _isDownloadingOfflineCatalog = false;
  bool get isDownloadingOfflineCatalog => _isDownloadingOfflineCatalog;

  bool _offlineDownloadCancelled = false;

  OfflineCatalogProgress? _offlineCatalogProgress;
  OfflineCatalogProgress? get offlineCatalogProgress => _offlineCatalogProgress;

  EdgeCatalogStats? _remoteCatalogStats;
  EdgeCatalogStats? get remoteCatalogStats => _remoteCatalogStats;

  // --- SQLite-backed Recipe State (Paginated & Indexed for 50K–100K+ scale) ---
  int _totalRecipeCount = 0;
  int get localRecipeCount => _totalRecipeCount;
  int get totalRecipeCount {
    if (_offlineCatalogEnabled) return _totalRecipeCount;
    final remote = _remoteCatalogStats?.totalRecipes ?? 0;
    return remote > _totalRecipeCount ? remote : _totalRecipeCount;
  }

  List<Recipe> _visibleRecipes = [];
  List<Recipe> get visibleRecipes => List.unmodifiable(_visibleRecipes);

  /// Backward-compatible alias returning currently hydrated recipes in memory.
  List<Recipe> get recipes => List.unmodifiable(_visibleRecipes);

  bool _hasMoreRecipes = false;
  bool get hasMoreRecipes => _hasMoreRecipes;

  bool _isLoadingRecipes = false;
  bool get isLoadingRecipes => _isLoadingRecipes;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  MealSlot? _searchSlot;
  MealSlot? get searchSlot => _searchSlot;

  String? _selectedTag;
  String? get selectedTag => _selectedTag;

  List<MapEntry<String, int>> _availableTags = [];
  List<MapEntry<String, int>> get availableTags =>
      List.unmodifiable(_availableTags);

  Set<String> _selectedIngredientKeys = {};
  Set<String> get selectedIngredientKeys =>
      Set.unmodifiable(_selectedIngredientKeys);

  IngredientFilterResult _ingredientFilterResult =
      const IngredientFilterResult();
  IngredientFilterResult get ingredientFilterResult => _ingredientFilterResult;

  bool get isIngredientFilterActive => _selectedIngredientKeys.isNotEmpty;

  bool _onlyReadyFilter = false;
  bool get onlyReadyFilter => _onlyReadyFilter;

  int _loadedOffset = 0;

  /// Fast lookup cache for saved, planned, suggested, and visible recipes.
  final Map<String, Recipe> _recipeCache = {};

  /// Cached meal suggestions per slot (recomputed via SQLite inverted index only when pantry/gear/recipes/macros change).
  Map<MealSlot, List<MealSuggestion>> _dailySuggestions = {
    for (final slot in MealSlot.values) slot: const [],
  };
  Map<MealSlot, List<MealSuggestion>> get dailySuggestions => _dailySuggestions;

  // --- RSS/Atom Dynamic Feed State ---
  List<RecipeFeed> _feeds = [];
  List<RecipeFeed> get feeds => List.unmodifiable(_feeds);

  bool _autoSyncFeeds = true;
  bool get autoSyncFeeds => _autoSyncFeeds;

  bool _isSyncingFeeds = false;
  bool get isSyncingFeeds => _isSyncingFeeds;

  bool _syncCancelled = false;

  FeedSyncProgress? _feedSyncProgress;
  FeedSyncProgress? get feedSyncProgress => _feedSyncProgress;

  DateTime? _lastFeedAutoSync;
  DateTime? get lastFeedAutoSync => _lastFeedAutoSync;

  // --- Pantry, Equipment, Meal Logs, Saved, Planner ---
  List<PantryItem> _pantry = [];
  List<PantryItem> get pantry => List.unmodifiable(_pantry);

  List<EquipmentItem> _equipment = [];
  List<EquipmentItem> get equipment => List.unmodifiable(_equipment);

  List<MealLogEntry> _mealLogs = [];
  List<MealLogEntry> get mealLogs => List.unmodifiable(_mealLogs);

  List<String> _savedRecipeIds = [];
  List<String> get savedRecipeIds => List.unmodifiable(_savedRecipeIds);

  List<PlannedMeal> _plannedMeals = [];
  List<PlannedMeal> get plannedMeals => List.unmodifiable(_plannedMeals);

  DailyMacroTargets _targets = const DailyMacroTargets();
  DailyMacroTargets get targets => _targets;

  bool _autoSyncHealthConnect = true;
  bool get autoSyncHealthConnect => _autoSyncHealthConnect;

  HealthConnectAvailability _healthAvailability =
      HealthConnectAvailability.unsupportedPlatform;
  HealthConnectAvailability get healthAvailability => _healthAvailability;

  bool _hasHealthWritePermission = false;
  bool get hasHealthWritePermission => _hasHealthWritePermission;

  bool _hasHealthReadPermission = false;
  bool get hasHealthReadPermission => _hasHealthReadPermission;

  bool get hasFullHealthPermissions =>
      _hasHealthWritePermission && _hasHealthReadPermission;

  // --- Dietary Preferences (Medical, Religious, Lifestyle) ---
  Set<DietaryPreference> _dietaryPreferences = {};
  Set<DietaryPreference> get dietaryPreferences =>
      Set.unmodifiable(_dietaryPreferences);

  // --- First-Launch 4-Step Interactive Tutorial ---
  bool _hasCompletedTutorial = false;
  bool get hasCompletedTutorial => _hasCompletedTutorial;
  bool get shouldShowTutorial => _isInitialized && !_hasCompletedTutorial;

  Future<void> completeTutorial() async {
    if (_hasCompletedTutorial) return;
    _hasCompletedTutorial = true;
    await _storage.saveTutorialCompleted(true);
    notifyListeners();
  }

  Future<void> restartTutorial() async {
    _hasCompletedTutorial = false;
    await _storage.saveTutorialCompleted(false);
    notifyListeners();
  }

  // --- Randomized Default Feed Seed (fresh per session) ---
  int _feedRandomSeed = Random().nextInt(1 << 30) + 1;
  int get feedRandomSeed => _feedRandomSeed;

  bool get isDefaultUnfilteredFeed =>
      _searchQuery.isEmpty &&
      _searchSlot == null &&
      _selectedTag == null &&
      !_onlyReadyFilter &&
      _selectedIngredientKeys.isEmpty;

  DietaryRecipeEvaluation evaluateDietaryForRecipe(Recipe recipe) {
    return DietaryEngine.evaluateRecipe(
      recipe,
      _dietaryPreferences,
      pantry: _pantry,
    );
  }

  Future<void> toggleDietaryPreference(DietaryPreference preference) async {
    final next = Set<DietaryPreference>.from(_dietaryPreferences);
    if (!next.remove(preference)) {
      next.add(preference);
    }
    _dietaryPreferences = next;
    await _storage.saveDietaryPreferences(_dietaryPreferences);
    await _refreshVisibleRecipes(reset: true);
    await _recomputeSuggestions();
    notifyListeners();
  }

  Future<void> clearDietaryPreferences() async {
    if (_dietaryPreferences.isEmpty) return;
    _dietaryPreferences = {};
    await _storage.saveDietaryPreferences(_dietaryPreferences);
    await _refreshVisibleRecipes(reset: true);
    await _recomputeSuggestions();
    notifyListeners();
  }

  Future<void> reshuffleDefaultFeed() async {
    _feedRandomSeed = Random().nextInt(1 << 30) + 1;
    await _refreshVisibleRecipes(reset: true);
  }

  List<EquipmentItem> _mergeDefaultEquipment(List<EquipmentItem>? saved) {
    final defaults = IngredientCatalog.defaultEquipment();
    if (saved == null || saved.isEmpty) return defaults;
    final savedById = {for (final item in saved) item.id: item};
    final merged = <EquipmentItem>[];
    final seen = <String>{};
    for (final def in defaults) {
      final existing = savedById[def.id];
      merged.add(
        existing != null
            ? def.copyWith(isOwned: existing.isOwned)
            : def,
      );
      seen.add(def.id);
    }
    for (final item in saved) {
      if (!seen.contains(item.id)) {
        merged.add(item);
      }
    }
    return merged;
  }

  Future<void> initialize() async {
    await _recipeRepo.initialize();
    final snapshot = await _storage.load();

    // Migrate any legacy SharedPreferences recipes into SQLite seamlessly.
    if (snapshot.recipes != null && snapshot.recipes!.isNotEmpty) {
      await _recipeRepo.upsertRecipesBatch(snapshot.recipes!);
    }

    // Hydrate dynamically discovered ingredients (auto-categorized + macro-enriched)
    final dynamicIngredients = await _recipeRepo.getDynamicIngredients();
    IngredientCatalog.registerDynamicProfiles(dynamicIngredients);

    // Seed the bundled 200 top-tier in-house staple recipes atomically.
    await StandardCatalogLoader.seedIfNeeded(_recipeRepo);
    await _recipeRepo.seedDefaultFeedsIfEmpty(RecipeFeedSyncService.defaultFeeds);

    // Fresh installs start with a completely empty pantry and empty saved list.
    _pantry = _dedupePantry(snapshot.pantry ?? const []);
    _equipment = _mergeDefaultEquipment(snapshot.equipment);
    _mealLogs = snapshot.mealLogs ?? [];
    _savedRecipeIds = List<String>.from(snapshot.savedRecipeIds ?? const []);
    _plannedMeals = snapshot.plannedMeals ?? [];
    _targets = snapshot.targets ?? const DailyMacroTargets();
    _autoSyncHealthConnect = snapshot.autoSyncHealthConnect;
    _dietaryPreferences = Set<DietaryPreference>.from(
      snapshot.dietaryPreferences,
    );
    _hasCompletedTutorial = snapshot.hasCompletedTutorial;

    final autoSyncMeta = await _recipeRepo.getMeta('auto_sync_feeds');
    _autoSyncFeeds = autoSyncMeta != 'false';
    final offlineMeta = await _recipeRepo.getMeta('offline_catalog_enabled');
    _offlineCatalogEnabled = !kIsWeb && offlineMeta == 'true';
    final lastSyncMeta = await _recipeRepo.getMeta('last_feed_auto_sync');
    _lastFeedAutoSync =
        lastSyncMeta != null ? DateTime.tryParse(lastSyncMeta) : null;

    _sortPantryByExpiration();
    _feeds = await _recipeRepo.getFeeds();
    _totalRecipeCount = await _recipeRepo.countRecipes();

    await _hydrateReferencedRecipes();
    await _refreshAvailableTags();
    await _refreshVisibleRecipes(reset: true);
    await _recomputeSuggestions();
    await refreshHealthConnectStatus();

    _isInitialized = true;
    notifyListeners();

    // Non-blocking startup catalog refresh:
    // - Lightweight mode (default on Android & Web): fetch online catalog stats &
    //   hydrate edge search/tags without heavy on-device web scraping.
    // - Full Offline mode (optional Android setting): apply tiny daily deltas to SQLite.
    if (enableAutoFeedSyncOnInit && _autoSyncFeeds) {
      if (_offlineCatalogEnabled) {
        downloadFullOfflineCatalog(quiet: true);
      } else {
        _warmupLightweightEdgeCatalog();
      }
    }
  }

  Future<void> _warmupLightweightEdgeCatalog() async {
    await refreshRemoteCatalogStats();
    if (_remoteCatalogStats != null &&
        _remoteCatalogStats!.searchableRecipes > 0) {
      await _refreshAvailableTags();
      await _refreshVisibleRecipes(reset: true);
      await _recomputeSuggestions();
      notifyListeners();
    }
  }

  Future<void> refreshRemoteCatalogStats() async {
    if (_edgeCatalog == null) return;
    final stats = await _edgeCatalog.fetchStats();
    if (stats != null) {
      _remoteCatalogStats = stats;
      notifyListeners();
      return;
    }
    final manifest = await SharedCatalogSyncService.fetchManifest();
    if (manifest != null) {
      _remoteCatalogStats = EdgeCatalogStats(
        totalRecipes: manifest.totalRecipes,
        searchableRecipes: manifest.totalRecipes,
        shardCount: manifest.shards.length,
        totalShardSizeBytes: manifest.estimatedDownloadBytes,
        version: manifest.version,
      );
      notifyListeners();
    }
  }

  Future<void> _hydrateReferencedRecipes() async {
    final neededIds = <String>{
      ..._savedRecipeIds,
      for (final p in _plannedMeals) p.recipeId,
    }.where((id) => !_recipeCache.containsKey(id)).toList();
    if (neededIds.isEmpty) return;
    final loaded = await _recipeRepo.getRecipesByIds(neededIds);
    for (final r in loaded) {
      _recipeCache[r.id] = r;
    }
  }

  void _cacheRecipes(Iterable<Recipe> list) {
    for (final r in list) {
      _recipeCache[r.id] = r;
    }
  }

  Future<void> _refreshAvailableTags() async {
    if (isUsingEdgeCatalog) {
      final remoteTags = await _edgeCatalog!.fetchPopularTags(limit: 60);
      if (remoteTags != null && remoteTags.isNotEmpty) {
        _availableTags = remoteTags;
        return;
      }
    }
    _availableTags = await _recipeRepo.getPopularTags(limit: 60);
  }

  // --- Search, Tags, Multi-Ingredient Filter & Pagination (SQLite FTS5) ---

  Future<void> updateRecipeFilter({
    String? query,
    MealSlot? slot,
    bool clearSlot = false,
    String? tag,
    bool clearTag = false,
    bool? onlyReady,
    Set<String>? ingredientKeys,
    bool clearIngredients = false,
  }) async {
    if (query != null) _searchQuery = query.trim();
    if (clearSlot) {
      _searchSlot = null;
    } else if (slot != null) {
      _searchSlot = slot;
    }
    if (clearTag) {
      _selectedTag = null;
    } else if (tag != null) {
      _selectedTag = tag.trim().isEmpty ? null : tag.trim();
    }
    if (onlyReady != null) _onlyReadyFilter = onlyReady;
    if (clearIngredients) {
      _selectedIngredientKeys = {};
    } else if (ingredientKeys != null) {
      _selectedIngredientKeys = Set<String>.from(ingredientKeys);
    }
    await _refreshVisibleRecipes(reset: true);
  }

  Future<void> toggleFilterIngredient(String ingredientKey) async {
    final next = Set<String>.from(_selectedIngredientKeys);
    if (!next.remove(ingredientKey)) {
      next.add(ingredientKey);
    }
    await updateRecipeFilter(ingredientKeys: next);
  }

  Future<void> loadMoreRecipes() async {
    if (_isLoadingRecipes || !_hasMoreRecipes || isIngredientFilterActive) {
      return;
    }
    await _refreshVisibleRecipes(reset: false);
  }

  Future<void> _refreshVisibleRecipes({required bool reset}) async {
    _isLoadingRecipes = true;
    if (reset) {
      _loadedOffset = 0;
    }
    notifyListeners();

    if (_selectedIngredientKeys.isNotEmpty) {
      final now = DateTime.now();
      final virtualPantry = _selectedIngredientKeys.map((key) {
        final profile = IngredientCatalog.findByKey(key);
        return PantryItem(
          id: 'vp_$key',
          ingredientKey: key,
          name: profile?.name ?? key.replaceAll('_', ' '),
          category: profile?.category ?? IngredientCategory.dryGoods,
          quantity: 1,
          unit: '',
          addedDate: now,
          expirationDate: now.add(const Duration(days: 30)),
        );
      }).toList();

      final expandedKeys = Set<String>.from(_selectedIngredientKeys);
      for (final profile in IngredientCatalog.items) {
        if (!expandedKeys.contains(profile.key)) {
          final subs = SubstitutionEngine.findSubstitutions(
            ingredientKey: profile.key,
            pantry: virtualPantry,
            maxResults: 5,
          );
          if (subs.any(
            (s) => _selectedIngredientKeys.contains(s.substituteKey),
          )) {
            expandedKeys.add(profile.key);
          }
        }
      }

      List<Recipe>? remoteCandidates;
      if (isUsingEdgeCatalog) {
        remoteCandidates = await _edgeCatalog!.matchIngredients(
          ingredientKeys: expandedKeys,
          query: _searchQuery,
          slot: _searchSlot,
          tag: _selectedTag,
          limit: 120,
        );
      }

      final localCandidates = await _recipeRepo.getRecipesContainingAnyIngredients(
        ingredientKeys: expandedKeys,
        query: _searchQuery,
        slot: _searchSlot,
        tag: _selectedTag,
        limit: remoteCandidates != null && remoteCandidates.isNotEmpty ? 40 : 250,
      );

      final mergedById = <String, Recipe>{};
      for (final r in localCandidates) {
        if (remoteCandidates == null ||
            remoteCandidates.isEmpty ||
            r.isUserCreated) {
          mergedById[r.id] = r;
        }
      }
      if (remoteCandidates != null) {
        for (final r in remoteCandidates) {
          mergedById.putIfAbsent(r.id, () => r);
        }
      }
      var candidates = mergedById.values.toList();
      if (_onlyReadyFilter) {
        candidates =
            candidates.where((r) => evaluateRecipe(r).isReadyToCook).toList();
      }
      _cacheRecipes(candidates);

      _ingredientFilterResult = IngredientFilterResult.classify(
        candidates: candidates,
        selectedIngredientKeys: _selectedIngredientKeys,
        dietaryPreferences: _dietaryPreferences,
      );
      _visibleRecipes = [
        for (final m in _ingredientFilterResult.exactOnlyMatches) m.recipe,
        for (final m in _ingredientFilterResult.smartSwapMatches) m.recipe,
        for (final bucket
            in _ingredientFilterResult.additionalMatchesByCount.values)
          for (final m in bucket) m.recipe,
      ];
      _hasMoreRecipes = false;
      _isLoadingRecipes = false;
      notifyListeners();
      return;
    }

    _ingredientFilterResult = const IngredientFilterResult();

    final needsPostFilter = _onlyReadyFilter || _dietaryPreferences.isNotEmpty;
    final fetchLimit = needsPostFilter ? 100 : pageSize;
    final useRandomOrder = isDefaultUnfilteredFeed;

    List<Recipe>? remoteBatch;
    if (isUsingEdgeCatalog) {
      remoteBatch = await _edgeCatalog!.searchRecipes(
        query: _searchQuery,
        slot: _searchSlot,
        tag: _selectedTag,
        limit: fetchLimit,
        offset: _loadedOffset,
        randomSeed: useRandomOrder ? _feedRandomSeed : null,
      );
    }

    final List<Recipe> batch;
    if (remoteBatch != null && (remoteBatch.isNotEmpty || _loadedOffset > 0)) {
      if (reset) {
        final localUserCreated = (await _recipeRepo.queryRecipes(
          query: _searchQuery,
          slot: _searchSlot,
          tag: _selectedTag,
          limit: 20,
        ))
            .where((r) => r.isUserCreated)
            .toList();
        final seen = <String>{for (final r in localUserCreated) r.id};
        batch = [
          ...localUserCreated,
          for (final r in remoteBatch)
            if (seen.add(r.id)) r,
        ];
      } else {
        batch = remoteBatch;
      }
      _loadedOffset += remoteBatch.length;
      _hasMoreRecipes = remoteBatch.length == fetchLimit;
    } else {
      final localBatch = await _recipeRepo.queryRecipes(
        query: _searchQuery,
        slot: _searchSlot,
        tag: _selectedTag,
        limit: fetchLimit,
        offset: _loadedOffset,
        randomSeed: useRandomOrder ? _feedRandomSeed : null,
      );
      batch = localBatch;
      _loadedOffset += localBatch.length;
      _hasMoreRecipes = localBatch.length == fetchLimit;
    }

    _cacheRecipes(batch);

    var filtered = batch;
    if (_dietaryPreferences.isNotEmpty) {
      filtered = filtered
          .where((r) => evaluateDietaryForRecipe(r).isCompatible)
          .toList();
    }
    if (_onlyReadyFilter) {
      filtered = filtered.where((r) => evaluateRecipe(r).isReadyToCook).toList();
    }

    if (reset) {
      _visibleRecipes = filtered;
    } else {
      final existingIds = _visibleRecipes.map((r) => r.id).toSet();
      _visibleRecipes = [
        ..._visibleRecipes,
        for (final r in filtered)
          if (!existingIds.contains(r.id)) r,
      ];
    }

    _isLoadingRecipes = false;
    notifyListeners();
  }

  /// Queries Edge D1 (Lightweight) or local SQLite FTS5 (Offline) directly.
  Future<List<Recipe>> searchRecipesNow(
    String query, {
    MealSlot? slot,
    String? tag,
    int limit = 40,
  }) async {
    List<Recipe> results;
    if (isUsingEdgeCatalog) {
      final remote = await _edgeCatalog!.searchRecipes(
        query: query,
        slot: slot,
        tag: tag,
        limit: limit,
      );
      if (remote != null && remote.isNotEmpty) {
        final localUser = (await _recipeRepo.queryRecipes(
          query: query,
          slot: slot,
          tag: tag,
          limit: 15,
        ))
            .where((r) => r.isUserCreated)
            .toList();
        final seen = <String>{for (final r in localUser) r.id};
        results = [
          ...localUser,
          for (final r in remote)
            if (seen.add(r.id)) r,
        ];
      } else {
        results = await _recipeRepo.queryRecipes(
          query: query,
          slot: slot,
          tag: tag,
          limit: limit,
        );
      }
    } else {
      results = await _recipeRepo.queryRecipes(
        query: query,
        slot: slot,
        tag: tag,
        limit: limit,
      );
    }
    _cacheRecipes(results);
    if (_dietaryPreferences.isEmpty) return results;
    return results
        .where((r) => evaluateDietaryForRecipe(r).isCompatible)
        .toList();
  }

  /// Paginated lookup of recipes featuring a specific [ingredientKey] (used in Ingredient Detail modal).
  Future<List<Recipe>> getRecipesUsingIngredient(
    String ingredientKey, {
    int limit = 20,
    int offset = 0,
  }) async {
    List<Recipe> results;
    if (isUsingEdgeCatalog) {
      final remote = await _edgeCatalog!.getRecipesUsingIngredient(
        ingredientKey: ingredientKey,
        limit: limit,
        offset: offset,
      );
      if (remote != null && (remote.isNotEmpty || offset > 0)) {
        results = remote;
      } else {
        results = await _recipeRepo.getRecipesUsingIngredient(
          ingredientKey: ingredientKey,
          limit: limit,
          offset: offset,
        );
      }
    } else {
      results = await _recipeRepo.getRecipesUsingIngredient(
        ingredientKey: ingredientKey,
        limit: limit,
        offset: offset,
      );
    }
    _cacheRecipes(results);
    if (_dietaryPreferences.isEmpty) return results;
    return results
        .where((r) => evaluateDietaryForRecipe(r).isCompatible)
        .toList();
  }

  /// Computes daily suggestions per slot using Edge D1 (Lightweight) or local
  /// SQLite inverted index (Offline), respecting active dietary preferences.
  Future<void> _recomputeSuggestions() async {
    final activeKeys = <String>{};
    for (final item in _pantry) {
      if (!item.isExpired() && item.quantity > 0) {
        activeKeys.add(item.ingredientKey);
      }
    }

    // Expand candidate key set with ingredients that have an in-pantry substitute!
    final candidateLookupKeys = Set<String>.from(activeKeys);
    for (final profile in IngredientCatalog.items) {
      if (!activeKeys.contains(profile.key)) {
        final sub = SubstitutionEngine.bestInPantrySubstitution(
          ingredientKey: profile.key,
          pantry: _pantry,
        );
        if (sub != null) {
          candidateLookupKeys.add(profile.key);
        }
      }
    }

    final next = <MealSlot, List<MealSuggestion>>{};
    for (final slot in MealSlot.values) {
      List<Recipe>? remoteCandidates;
      if (isUsingEdgeCatalog) {
        if (candidateLookupKeys.isNotEmpty) {
          remoteCandidates = await _edgeCatalog!.matchIngredients(
            ingredientKeys: candidateLookupKeys,
            slot: slot,
            limit: 60,
          );
        } else {
          remoteCandidates = await _edgeCatalog!.searchRecipes(
            slot: slot,
            limit: 40,
            randomSeed: _feedRandomSeed,
          );
        }
      }

      final localCandidates = await _recipeRepo.getCandidatesForSlot(
        slot: slot,
        availableIngredientKeys: candidateLookupKeys,
        limit: remoteCandidates != null && remoteCandidates.isNotEmpty ? 20 : 80,
      );
      final byId = <String, Recipe>{};
      if (remoteCandidates != null) {
        for (final r in remoteCandidates) {
          byId[r.id] = r;
        }
      }
      for (final r in localCandidates) {
        byId.putIfAbsent(r.id, () => r);
      }
      final candidates = byId.values.toList();
      _cacheRecipes(candidates);
      final scored = <MealSuggestion>[];
      for (final recipe in candidates) {
        final dietEval = evaluateDietaryForRecipe(recipe);
        if (!dietEval.isCompatible) continue;
        final eval = MealSuggestionEngine.evaluateRecipe(
          recipe: recipe,
          slot: slot,
          pantry: _pantry,
          equipment: _equipment,
          consumedToday: consumedToday,
          targets: _targets,
        );
        if (dietEval.requiresSwaps) {
          scored.add(_mergeDietarySwaps(eval, dietEval.requiredSwaps));
        } else {
          scored.add(eval);
        }
      }
      scored.sort((a, b) => b.matchScore.compareTo(a.matchScore));
      next[slot] = scored;
    }

    _dailySuggestions = next;
  }

  // --- Optional Full Offline Recipe Catalog (Android User Choice) ---

  void cancelOfflineCatalogDownload() {
    if (_isDownloadingOfflineCatalog) {
      _offlineDownloadCancelled = true;
      notifyListeners();
    }
  }

  /// Downloads the full sharded recipe catalog locally into SQLite so Android
  /// users can search, browse, and pantry-match 100% offline.
  Future<SharedCatalogSyncResult> downloadFullOfflineCatalog({
    String manifestUrl = SharedCatalogSyncService.defaultManifestUrl,
    http.Client? client,
    bool quiet = false,
  }) async {
    if (kIsWeb) {
      return const SharedCatalogSyncResult(
        error: 'Offline catalog downloads are available on the Android app.',
      );
    }
    if (_isDownloadingOfflineCatalog) {
      return const SharedCatalogSyncResult(alreadyUpToDate: true);
    }

    _isDownloadingOfflineCatalog = true;
    _offlineDownloadCancelled = false;
    _offlineCatalogProgress = null;
    notifyListeners();

    if (!quiet) {
      await BackgroundSyncService.startOrUpdate(
        title: 'Downloading Offline Recipes',
        text: 'Preparing full recipe catalog for offline use...',
        progress: 0,
        max: 100,
      );
    }

    try {
      final result = await SharedCatalogSyncService.syncFullOfflineShards(
        repository: _recipeRepo,
        manifestUrl: manifestUrl,
        client: client,
        isCancelled: () => _offlineDownloadCancelled,
        onProgress: (progress) {
          _offlineCatalogProgress = progress;
          notifyListeners();
          if (!quiet) {
            BackgroundSyncService.startOrUpdate(
              title: 'Downloading Offline Recipes',
              text:
                  'Part ${progress.completedParts} of ${progress.totalParts} • ${progress.recipesSaved} recipes saved',
              progress: progress.completedParts,
              max: progress.totalParts > 0 ? progress.totalParts : 1,
            );
          }
        },
        onShardCommitted: () async {
          _totalRecipeCount = await _recipeRepo.countRecipes();
          notifyListeners();
        },
      );

      _totalRecipeCount = await _recipeRepo.countRecipes();

      if (result.succeeded && !result.wasCancelled) {
        _offlineCatalogEnabled = true;
        await _recipeRepo.setMeta('offline_catalog_enabled', 'true');
        _lastFeedAutoSync = DateTime.now();
        await _recipeRepo.setMeta(
          'last_feed_auto_sync',
          _lastFeedAutoSync!.toIso8601String(),
        );
        await _hydrateReferencedRecipes();
        await _refreshAvailableTags();
        await _refreshVisibleRecipes(reset: true);
        await _recomputeSuggestions();
      }
      return result;
    } finally {
      if (!quiet) {
        await BackgroundSyncService.stop();
      }
      _isDownloadingOfflineCatalog = false;
      _offlineDownloadCancelled = false;
      _offlineCatalogProgress = null;
      notifyListeners();
    }
  }

  /// Switches back to Lightweight Mode and removes cached offline catalog
  /// recipes while strictly preserving Saved, Planned, History, Curated, and
  /// user-created recipes.
  Future<int> removeOfflineCatalog() async {
    _offlineCatalogEnabled = false;
    await _recipeRepo.setMeta('offline_catalog_enabled', 'false');
    await SharedCatalogSyncService.clearSyncState(_recipeRepo);

    final keepIds = <String>{
      ..._savedRecipeIds,
      for (final p in _plannedMeals) p.recipeId,
      for (final m in _mealLogs)
        if (m.recipeId.isNotEmpty) m.recipeId,
    };
    final removed =
        await _recipeRepo.purgeCachedCatalogRecipes(keepIds: keepIds);
    _totalRecipeCount = await _recipeRepo.countRecipes();

    await _hydrateReferencedRecipes();
    await _refreshAvailableTags();
    await _refreshVisibleRecipes(reset: true);
    await _recomputeSuggestions();
    notifyListeners();
    return removed;
  }

  // --- Dynamic RSS/Atom/Sitemap/Database Feed Sync ---

  void cancelFeedSync() {
    if (_isSyncingFeeds) {
      _syncCancelled = true;
      notifyListeners();
    }
  }

  Future<FeedSyncReport> syncRecipeFeeds({
    int maxNewPerFeed = 120,
    bool deepSync = true,
    int targetTotalRecipes = RecipeFeedSyncService.defaultFirstSyncTarget,
    http.Client? client,
  }) async {
    if (_isSyncingFeeds) {
      return FeedSyncReport(
        feedsChecked: 0,
        recipesAdded: 0,
        totalRecipesNow: _totalRecipeCount,
        addedTitles: const [],
        errors: const {},
      );
    }

    _isSyncingFeeds = true;
    _syncCancelled = false;
    _feedSyncProgress = null;
    notifyListeners();

    DateTime lastNotificationUpdate = DateTime.fromMillisecondsSinceEpoch(0);
    await BackgroundSyncService.startOrUpdate(
      title: 'Updating Recipes',
      text: 'Checking your recipe sources in the background...',
      progress: 0,
      max: _feeds.where((f) => f.enabled).length,
    );

    try {
      // 1. Try fast single-file CDN snapshot + incremental delta sync first
      // (works identically on Android, iOS & Web with zero personal data sent).
      int sharedAdded = 0;
      if (client == null && !_syncCancelled) {
        final cdnResult = await SharedCatalogSyncService.syncFromManifest(
          repository: _recipeRepo,
        );
        if (cdnResult.succeeded && cdnResult.recipesUpserted > 0) {
          sharedAdded = cdnResult.recipesUpserted;
          _totalRecipeCount = await _recipeRepo.countRecipes();
          await _hydrateReferencedRecipes();
          await _refreshAvailableTags();
          await _refreshVisibleRecipes(reset: true);
          await _recomputeSuggestions();
          notifyListeners();
        }
      }

      // 2. Sync any additional enabled recipe sources (non-web native platforms)
      if (kIsWeb) {
        _lastFeedAutoSync = DateTime.now();
        return FeedSyncReport(
          feedsChecked: 1,
          recipesAdded: sharedAdded,
          totalRecipesNow: _totalRecipeCount,
          addedTitles: const [],
          errors: const {},
        );
      }

      final report = await RecipeFeedSyncService.syncEnabledFeeds(
        repository: _recipeRepo,
        maxNewPerFeed: maxNewPerFeed,
        deepSync: deepSync,
        targetTotalRecipes: targetTotalRecipes,
        client: client,
        isCancelled: () => _syncCancelled,
        onProgress: (progress) {
          _feedSyncProgress = progress;
          _totalRecipeCount = progress.totalRecipesNow;
          notifyListeners();
          final now = DateTime.now();
          if (now.difference(lastNotificationUpdate).inMilliseconds >= 1500) {
            lastNotificationUpdate = now;
            BackgroundSyncService.startOrUpdate(
              title: 'Updating ${progress.feedName}',
              text:
                  '${progress.completedFeeds + 1} of ${progress.totalFeeds} sources • ${progress.totalRecipesNow} recipes saved',
              progress: progress.completedFeeds + 1,
              max: progress.totalFeeds,
            );
          }
        },
        onBatchCommitted: () async {
          _totalRecipeCount = await _recipeRepo.countRecipes();
          _feeds = await _recipeRepo.getFeeds();
          if (_visibleRecipes.length < pageSize) {
            await _refreshVisibleRecipes(reset: true);
          } else {
            notifyListeners();
          }
        },
      );

      _feeds = await _recipeRepo.getFeeds();
      _totalRecipeCount = await _recipeRepo.countRecipes();
      _lastFeedAutoSync = DateTime.now();

      if (report.recipesAdded > 0 || sharedAdded > 0) {
        await _refreshAvailableTags();
        await _refreshVisibleRecipes(reset: true);
        await _recomputeSuggestions();
      }
      return FeedSyncReport(
        feedsChecked: report.feedsChecked,
        recipesAdded: report.recipesAdded + sharedAdded,
        totalRecipesNow: _totalRecipeCount,
        addedTitles: report.addedTitles,
        errors: report.errors,
        wasCancelled: report.wasCancelled,
      );
    } catch (e) {
      return FeedSyncReport(
        feedsChecked: 0,
        recipesAdded: 0,
        totalRecipesNow: _totalRecipeCount,
        addedTitles: const [],
        errors: {'Sync': RecipeFeedSyncService.friendlyError(e)},
      );
    } finally {
      await BackgroundSyncService.stop();
      _isSyncingFeeds = false;
      _syncCancelled = false;
      _feedSyncProgress = null;
      notifyListeners();
    }
  }

  Future<void> setAutoSyncFeeds(bool enabled) async {
    _autoSyncFeeds = enabled;
    notifyListeners();
    await _recipeRepo.setMeta('auto_sync_feeds', enabled ? 'true' : 'false');
  }

  Future<void> toggleFeedEnabled(String feedId) async {
    final target = _feeds.firstWhere((f) => f.id == feedId);
    final updated = target.copyWith(enabled: !target.enabled);
    await _recipeRepo.upsertFeed(updated);
    _feeds = await _recipeRepo.getFeeds();
    notifyListeners();
  }

  Future<void> addCustomFeed(String name, String feedUrl) async {
    final cleanUrl = feedUrl.trim();
    final normalizedUrl =
        cleanUrl.startsWith('http://') || cleanUrl.startsWith('https://')
            ? cleanUrl
            : 'https://$cleanUrl';
    final uri = Uri.tryParse(normalizedUrl);
    if (uri == null || !uri.hasAuthority) {
      throw ArgumentError('Please enter a valid website link.');
    }
    final cleanName = name.trim().isEmpty
        ? uri.host.replaceFirst('www.', '')
        : name.trim();
    final feed = RecipeFeed(
      id: 'feed_custom_${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      feedUrl: normalizedUrl,
      siteUrl: '${uri.scheme}://${uri.host}',
      enabled: true,
      isBuiltIn: false,
    );
    await _recipeRepo.upsertFeed(feed);
    _feeds = await _recipeRepo.getFeeds();
    notifyListeners();
  }

  Future<void> deleteFeed(String feedId) async {
    await _recipeRepo.deleteFeed(feedId);
    _feeds = await _recipeRepo.getFeeds();
    notifyListeners();
  }

  // --- Health Connect ---

  Future<void> refreshHealthConnectStatus() async {
    _healthAvailability = await _healthService.getAvailability();
    if (_healthAvailability == HealthConnectAvailability.available) {
      _hasHealthWritePermission = await _healthService.hasWritePermission();
      _hasHealthReadPermission = await _healthService.hasReadPermission();
    } else {
      _hasHealthWritePermission = false;
      _hasHealthReadPermission = false;
    }
    notifyListeners();
  }

  Future<bool> requestHealthConnectWritePermission() async {
    final granted = await _healthService.requestWritePermission();
    await refreshHealthConnectStatus();
    return granted || _hasHealthWritePermission;
  }

  /// Reads recent Nutrition records from Health Connect (default last 14 days)
  /// and imports any meals not already in Stew Pot's meal log.
  Future<int> syncMealsFromHealthConnect({int days = 14}) async {
    if (_healthAvailability != HealthConnectAvailability.available ||
        !_hasHealthReadPermission) {
      return 0;
    }
    final end = DateTime.now();
    final start = end.subtract(Duration(days: days));
    final externalRecords = await _healthService.readMealNutrition(
      start: start,
      end: end,
    );
    if (externalRecords.isEmpty) return 0;

    final existingRecordIds = {
      for (final m in _mealLogs)
        if (m.healthConnectRecordId != null) m.healthConnectRecordId!,
    };
    final existingIds = {for (final m in _mealLogs) m.id};

    final additions = <MealLogEntry>[];
    for (final rec in externalRecords) {
      if (rec.healthConnectRecordId != null &&
          existingRecordIds.contains(rec.healthConnectRecordId)) {
        continue;
      }
      if (existingIds.contains(rec.id)) continue;
      additions.add(rec);
    }

    if (additions.isEmpty) return 0;
    _mealLogs = [...additions, ..._mealLogs]
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    await _storage.saveMealLogs(_mealLogs);
    await _recomputeSuggestions();
    notifyListeners();
    return additions.length;
  }

  Future<void> openHealthConnectSettings() async {
    await _healthService.openHealthConnectSettings();
  }

  Future<void> setAutoSyncHealthConnect(bool value) async {
    _autoSyncHealthConnect = value;
    notifyListeners();
    await _storage.saveAutoSync(value);
  }

  // --- Saved Meals ---

  bool isRecipeSaved(String recipeId) => _savedRecipeIds.contains(recipeId);

  List<Recipe> get savedRecipes => [
        for (final id in _savedRecipeIds)
          if (_recipeCache.containsKey(id)) _recipeCache[id]!,
      ];

  Recipe? findRecipeById(String id) => _recipeCache[id];

  Future<void> toggleSavedRecipe(String recipeId) async {
    if (_savedRecipeIds.contains(recipeId)) {
      _savedRecipeIds = _savedRecipeIds.where((id) => id != recipeId).toList();
    } else {
      _savedRecipeIds = [recipeId, ..._savedRecipeIds];
      final cached = _recipeCache[recipeId];
      if (cached != null) {
        await _recipeRepo.upsertRecipe(cached);
      } else {
        final loaded = await _recipeRepo.getRecipeById(recipeId);
        if (loaded != null) _recipeCache[loaded.id] = loaded;
      }
    }
    notifyListeners();
    await _storage.saveSavedRecipeIds(_savedRecipeIds);
  }

  // --- 2-Week Meal Planner ---

  DateTime get _todayDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  List<DateTime> get plannerDates => List<DateTime>.generate(
        maxPlannerDays,
        (i) => _todayDate.add(Duration(days: i)),
      );

  DateTime get maxPlannerDate =>
      _todayDate.add(const Duration(days: maxPlannerDays - 1));

  List<PlannedMeal> plannedMealsForDate(DateTime date) {
    final target = DateTime(date.year, date.month, date.day);
    final matches = _plannedMeals.where((p) {
      final d = p.normalizedDate;
      return d.year == target.year &&
          d.month == target.month &&
          d.day == target.day;
    }).toList();
    matches.sort((a, b) => a.slot.index.compareTo(b.slot.index));
    return matches;
  }

  NutritionInfo plannedMacrosForDate(DateTime date) {
    var total = NutritionInfo.zero;
    for (final planned in plannedMealsForDate(date)) {
      final recipe = findRecipeById(planned.recipeId);
      if (recipe != null) {
        final n = HealthConnectNutrientEnricher.enrichRecipeNutrition(recipe);
        total = total + n.scale(planned.servings);
      }
    }
    return total;
  }

  Future<PlannedMeal> scheduleMeal({
    required String recipeId,
    required DateTime date,
    required MealSlot slot,
    double servings = 1.0,
    String notes = '',
  }) async {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized.isBefore(_todayDate) || normalized.isAfter(maxPlannerDate)) {
      throw ArgumentError(
        'Meals can only be planned between today and 2 weeks ahead.',
      );
    }

    final cached = _recipeCache[recipeId];
    if (cached != null) {
      await _recipeRepo.upsertRecipe(cached);
    } else {
      final loaded = await _recipeRepo.getRecipeById(recipeId);
      if (loaded != null) _recipeCache[loaded.id] = loaded;
    }

    final planned = PlannedMeal(
      id: 'plan_${DateTime.now().microsecondsSinceEpoch}',
      recipeId: recipeId,
      date: normalized,
      slot: slot,
      servings: servings,
      notes: notes,
    );

    _plannedMeals = [..._plannedMeals, planned];
    notifyListeners();
    await _storage.savePlannedMeals(_plannedMeals);
    return planned;
  }

  Future<void> removePlannedMeal(String plannedMealId) async {
    _plannedMeals = _plannedMeals.where((p) => p.id != plannedMealId).toList();
    notifyListeners();
    await _storage.savePlannedMeals(_plannedMeals);
  }

  Future<void> reschedulePlannedMeal({
    required String plannedMealId,
    required DateTime newDate,
    MealSlot? newSlot,
  }) async {
    final normalized = DateTime(newDate.year, newDate.month, newDate.day);
    if (normalized.isBefore(_todayDate) || normalized.isAfter(maxPlannerDate)) {
      throw ArgumentError(
        'Meals can only be planned between today and 2 weeks ahead.',
      );
    }
    _plannedMeals = _plannedMeals.map((p) {
      if (p.id != plannedMealId) return p;
      return p.copyWith(date: normalized, slot: newSlot ?? p.slot);
    }).toList();
    notifyListeners();
    await _storage.savePlannedMeals(_plannedMeals);
  }

  Future<HealthConnectWriteResult?> completePlannedMeal(
    String plannedMealId,
  ) async {
    final idx = _plannedMeals.indexWhere((p) => p.id == plannedMealId);
    if (idx == -1) return null;
    final planned = _plannedMeals[idx];
    final recipe =
        findRecipeById(planned.recipeId) ??
        await _recipeRepo.getRecipeById(planned.recipeId);
    if (recipe == null) return null;

    final updated = List<PlannedMeal>.from(_plannedMeals);
    updated[idx] = planned.copyWith(isCompleted: true);
    _plannedMeals = updated;
    await _storage.savePlannedMeals(_plannedMeals);

    return logMeal(
      recipe: recipe,
      slot: planned.slot,
      servings: planned.servings,
    );
  }

  Future<void> autoFillDayPlan(DateTime date) async {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized.isBefore(_todayDate) || normalized.isAfter(maxPlannerDate)) {
      return;
    }

    final existingForDay = plannedMealsForDate(normalized);
    final existingSlots = existingForDay.map((p) => p.slot).toSet();
    // Never schedule any recipe that is already planned anywhere in the 2-week planner.
    final alreadyPlannedIds = _plannedMeals.map((p) => p.recipeId).toSet();
    final usedDayTags = <String>{};
    for (final planned in existingForDay) {
      final r = findRecipeById(planned.recipeId);
      if (r != null) usedDayTags.addAll(r.tags);
    }

    var runningMacros = plannedMacrosForDate(normalized);
    final additions = <PlannedMeal>[];
    final rng = Random();

    final remainingSlots =
        MealSlot.values.where((s) => !existingSlots.contains(s)).toList();

    for (int idx = 0; idx < remainingSlots.length; idx++) {
      final slot = remainingSlots[idx];
      final slotsLeft = remainingSlots.length - idx;
      final targetCalForSlot =
          ((_targets.calories - runningMacros.calories).clamp(150.0, 1200.0)) /
              slotsLeft;
      final targetProteinForSlot =
          ((_targets.proteinGrams - runningMacros.proteinGrams)
                  .clamp(10.0, 80.0)) /
              slotsLeft;

      // Gather unplanned candidates from suggestions + fallback slot query
      final pool = <Recipe>[];
      final seenInPool = <String>{};
      for (final suggestion in (_dailySuggestions[slot] ?? const [])) {
        final r = suggestion.recipe;
        if (!alreadyPlannedIds.contains(r.id) && seenInPool.add(r.id)) {
          pool.add(r);
        }
      }
      if (pool.length < 10) {
        final extra = await _recipeRepo.queryRecipes(slot: slot, limit: 120);
        _cacheRecipes(extra);
        for (final r in extra) {
          if (alreadyPlannedIds.contains(r.id) || !seenInPool.add(r.id)) {
            continue;
          }
          if (!evaluateDietaryForRecipe(r).isCompatible) continue;
          pool.add(r);
        }
      }
      if (pool.isEmpty) continue;

      final scored = <(Recipe, double)>[];
      for (final recipe in pool) {
        final eval = MealSuggestionEngine.evaluateRecipe(
          recipe: recipe,
          slot: slot,
          pantry: _pantry,
          equipment: _equipment,
          consumedToday: runningMacros,
          targets: _targets,
        );
        final n = HealthConnectNutrientEnricher.enrichRecipeNutrition(recipe);
        // Macro balance score (0..22 pts)
        double macroFit = 11.0;
        if (n.calories > 0) {
          final calDiff =
              (n.calories - targetCalForSlot).abs() / targetCalForSlot;
          final protDiff =
              (n.proteinGrams - targetProteinForSlot).abs() /
                  (targetProteinForSlot > 1 ? targetProteinForSlot : 20);
          macroFit = (22.0 - calDiff * 12.0 - protDiff * 8.0).clamp(0.0, 22.0);
        }
        // Mild variety bonus/penalty relative to meals already on this day
        final tagOverlap =
            recipe.tags.where((t) => usedDayTags.contains(t)).length;
        final varietyDelta = tagOverlap == 0 ? 5.0 : -(tagOverlap * 4.0);
        final totalScore = eval.matchScore + macroFit + varietyDelta;
        scored.add((recipe, totalScore));
      }

      scored.sort((a, b) => b.$2.compareTo(a.$2));
      final bestScore = scored.first.$2;
      // Introduce controlled variety among the top unplanned high-scoring matches
      final topBand = scored
          .where((e) => e.$2 >= bestScore - 10.0)
          .take(4)
          .toList();
      final chosen = topBand[rng.nextInt(topBand.length)].$1;

      alreadyPlannedIds.add(chosen.id);
      usedDayTags.addAll(chosen.tags);
      runningMacros =
          runningMacros + HealthConnectNutrientEnricher.enrichRecipeNutrition(chosen);
      _recipeCache[chosen.id] = chosen;

      additions.add(
        PlannedMeal(
          id: 'plan_${DateTime.now().microsecondsSinceEpoch}_${slot.name}',
          recipeId: chosen.id,
          date: normalized,
          slot: slot,
          servings: 1.0,
        ),
      );
    }

    if (additions.isNotEmpty) {
      _plannedMeals = [..._plannedMeals, ...additions];
      notifyListeners();
      await _storage.savePlannedMeals(_plannedMeals);
    }
  }

  // --- Daily Nutrition & History ---

  List<MealLogEntry> get todayMealLogs {
    final now = DateTime.now();
    return _mealLogs.where((entry) {
      return entry.loggedAt.year == now.year &&
          entry.loggedAt.month == now.month &&
          entry.loggedAt.day == now.day;
    }).toList()
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
  }

  Map<DateTime, List<MealLogEntry>> get mealHistoryByDate {
    final sorted = List<MealLogEntry>.from(_mealLogs)
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    final grouped = <DateTime, List<MealLogEntry>>{};
    for (final entry in sorted) {
      final day = DateTime(
        entry.loggedAt.year,
        entry.loggedAt.month,
        entry.loggedAt.day,
      );
      grouped.putIfAbsent(day, () => []).add(entry);
    }
    return grouped;
  }

  NutritionInfo get consumedToday {
    return todayMealLogs.fold(
      NutritionInfo.zero,
      (sum, entry) => sum + entry.nutrition,
    );
  }

  MealSuggestion evaluateRecipe(Recipe recipe, [MealSlot? slot]) {
    final eval = MealSuggestionEngine.evaluateRecipe(
      recipe: recipe,
      slot: slot ?? recipe.defaultMealSlot,
      pantry: _pantry,
      equipment: _equipment,
      consumedToday: consumedToday,
      targets: _targets,
    );
    if (_dietaryPreferences.isEmpty) return eval;
    final dietEval = evaluateDietaryForRecipe(recipe);
    if (!dietEval.requiresSwaps) return eval;
    return _mergeDietarySwaps(eval, dietEval.requiredSwaps);
  }

  MealSuggestion _mergeDietarySwaps(
    MealSuggestion eval,
    Map<String, SubstitutionOption> requiredSwaps,
  ) {
    final mergedSwaps = {
      ...eval.recommendedSubstitutions,
      ...requiredSwaps,
    };
    return MealSuggestion(
      recipe: eval.recipe,
      slot: eval.slot,
      matchScore: eval.matchScore,
      matchedIngredientCount: eval.matchedIngredientCount,
      substitutedIngredientCount: mergedSwaps.length,
      missingIngredientCount: eval.missingIngredientCount,
      expiringSoonMatches: eval.expiringSoonMatches,
      missingEquipmentIds: eval.missingEquipmentIds,
      recommendedSubstitutions: mergedSwaps,
      fitsRemainingMacros: eval.fitsRemainingMacros,
    );
  }

  List<PantryItem> get expiringSoonPantryItems =>
      _pantry.where((i) => i.isExpiringSoon() || i.isExpired()).toList();

  Future<HealthConnectWriteResult?> logMeal({
    required Recipe recipe,
    required MealSlot slot,
    double servings = 1.0,
    Map<String, SubstitutionOption> appliedSubstitutions = const {},
    bool syncToHealthConnect = true,
    DateTime? loggedAt,
  }) async {
    var nutrition = HealthConnectNutrientEnricher.enrichRecipeNutrition(recipe);
    final subLabels = <String>[];
    final ingNameByKey = {
      for (final ing in recipe.ingredients) ing.ingredientKey: ing.name,
    };
    for (final entry in appliedSubstitutions.entries) {
      final sub = entry.value;
      nutrition = nutrition.applyDelta(
        caloriesDelta: sub.caloriesDelta,
        proteinDelta: sub.proteinDelta,
        carbsDelta: sub.carbsDelta,
        fatDelta: sub.fatDelta,
      );
      final origName = ingNameByKey[sub.originalKey] ??
          IngredientCatalog.findByKey(sub.originalKey)?.name ??
          sub.originalKey
              .replaceAll('_', ' ')
              .split(RegExp(r'\s+'))
              .where((w) => w.isNotEmpty)
              .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
              .join(' ');
      subLabels.add('${sub.substituteName} replaces $origName');
    }
    final scaledNutrition = nutrition.scale(servings);

    var logEntry = MealLogEntry(
      id: 'meal_${DateTime.now().microsecondsSinceEpoch}',
      recipeId: recipe.id,
      recipeTitle: recipe.title,
      slot: slot,
      servings: servings,
      loggedAt: loggedAt ?? DateTime.now(),
      nutrition: scaledNutrition,
      imageUrl: recipe.imageUrl,
      appliedSubstitutions: subLabels,
    );

    HealthConnectWriteResult? syncResult;
    if (syncToHealthConnect &&
        _autoSyncHealthConnect &&
        _healthAvailability == HealthConnectAvailability.available &&
        _hasHealthWritePermission) {
      syncResult = await _healthService.writeMealNutrition(logEntry);
      if (syncResult.success) {
        logEntry = logEntry.copyWith(
          healthConnectSynced: true,
          healthConnectRecordId: syncResult.recordId,
        );
      }
    }

    _mealLogs = [logEntry, ..._mealLogs];
    await _storage.saveMealLogs(_mealLogs);
    await _recomputeSuggestions();
    notifyListeners();
    return syncResult;
  }

  Future<HealthConnectWriteResult> syncMealLogToHealthConnect(
    String mealLogId,
  ) async {
    final index = _mealLogs.indexWhere((e) => e.id == mealLogId);
    if (index == -1) {
      return const HealthConnectWriteResult(
        success: false,
        errorMessage: 'Meal log entry not found.',
      );
    }

    if (_healthAvailability == HealthConnectAvailability.available &&
        !_hasHealthWritePermission) {
      final granted = await requestHealthConnectWritePermission();
      if (!granted) {
        return const HealthConnectWriteResult(
          success: false,
          errorMessage: 'Write-only Nutrition permission was not granted.',
        );
      }
    }

    final result = await _healthService.writeMealNutrition(_mealLogs[index]);
    if (result.success) {
      final updated = List<MealLogEntry>.from(_mealLogs);
      updated[index] = updated[index].copyWith(
        healthConnectSynced: true,
        healthConnectRecordId: result.recordId,
      );
      _mealLogs = updated;
      notifyListeners();
      await _storage.saveMealLogs(_mealLogs);
    }
    return result;
  }

  Future<void> deleteMealLog(String id) async {
    final removed = _mealLogs
        .cast<MealLogEntry?>()
        .firstWhere((m) => m?.id == id, orElse: () => null);
    _mealLogs = _mealLogs.where((m) => m.id != id).toList();
    await _storage.saveMealLogs(_mealLogs);

    if (removed != null &&
        _healthAvailability == HealthConnectAvailability.available &&
        _hasHealthWritePermission) {
      await _healthService.deleteMealNutrition(removed);
    }

    await _recomputeSuggestions();
    notifyListeners();
  }

  /// Updates the date/time (and optional meal slot) of an existing logged meal
  /// in History and syncs the updated timestamp to Health Connect.
  Future<HealthConnectWriteResult?> updateMealLogTimestamp(
    String id,
    DateTime newLoggedAt, {
    MealSlot? newSlot,
  }) async {
    final index = _mealLogs.indexWhere((m) => m.id == id);
    if (index == -1) return null;

    final previous = _mealLogs[index];
    var updatedEntry = previous.copyWith(
      loggedAt: newLoggedAt,
      slot: newSlot ?? previous.slot,
    );

    HealthConnectWriteResult? syncResult;
    if (_autoSyncHealthConnect &&
        _healthAvailability == HealthConnectAvailability.available &&
        _hasHealthWritePermission) {
      // Remove the previous timestamped record and write the updated timestamp cleanly.
      await _healthService.deleteMealNutrition(previous);
      syncResult = await _healthService.writeMealNutrition(updatedEntry);
      if (syncResult.success) {
        updatedEntry = updatedEntry.copyWith(
          healthConnectSynced: true,
          healthConnectRecordId: syncResult.recordId,
        );
      }
    }

    final nextLogs = List<MealLogEntry>.from(_mealLogs);
    nextLogs[index] = updatedEntry;
    nextLogs.sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    _mealLogs = nextLogs;
    await _storage.saveMealLogs(_mealLogs);
    await _recomputeSuggestions();
    notifyListeners();
    return syncResult;
  }

  Future<void> updateMacroTargets(DailyMacroTargets newTargets) async {
    _targets = newTargets;
    await _storage.saveTargets(newTargets);
    await _recomputeSuggestions();
    notifyListeners();
  }

  // --- Recipe CRUD ---

  Future<void> addRecipe(Recipe recipe, {bool saveToFavorites = false}) async {
    await _recipeRepo.upsertRecipe(recipe);
    final persisted = await _recipeRepo.getRecipeById(recipe.id);
    _recipeCache[recipe.id] = persisted ?? recipe;
    _totalRecipeCount = await _recipeRepo.countRecipes();
    if (saveToFavorites && !_savedRecipeIds.contains(recipe.id)) {
      _savedRecipeIds = [recipe.id, ..._savedRecipeIds];
      await _storage.saveSavedRecipeIds(_savedRecipeIds);
    }
    await _refreshAvailableTags();
    await _refreshVisibleRecipes(reset: true);
    await _recomputeSuggestions();
    notifyListeners();
  }

  /// Updates any recipe (including imported or built-in recipes) in SQLite,
  /// cache, suggestions, and visible feeds.
  Future<Recipe> updateRecipe(Recipe recipe) async {
    await _recipeRepo.upsertRecipe(recipe);
    final persisted = (await _recipeRepo.getRecipeById(recipe.id)) ?? recipe;
    _recipeCache[persisted.id] = persisted;
    _visibleRecipes = [
      for (final r in _visibleRecipes) r.id == persisted.id ? persisted : r,
    ];
    await _refreshAvailableTags();
    await _recomputeSuggestions();
    notifyListeners();
    return persisted;
  }

  /// Toggles whether [recipeId] uses its recipe-level nutrition or dynamically
  /// calculates total nutrition from its ingredients, persisting the choice.
  Future<Recipe?> setRecipeNutritionMode(
    String recipeId, {
    required bool useCalculatedNutrition,
  }) async {
    final existing =
        findRecipeById(recipeId) ?? await _recipeRepo.getRecipeById(recipeId);
    if (existing == null) return null;
    if (existing.useCalculatedNutrition == useCalculatedNutrition) {
      return existing;
    }
    final updated = existing.copyWith(
      useCalculatedNutrition: useCalculatedNutrition,
    );
    return updateRecipe(updated);
  }

  Future<void> deleteRecipe(String id) async {
    await _recipeRepo.deleteRecipe(id);
    _recipeCache.remove(id);
    _totalRecipeCount = await _recipeRepo.countRecipes();
    _savedRecipeIds = _savedRecipeIds.where((sid) => sid != id).toList();
    _plannedMeals = _plannedMeals.where((p) => p.recipeId != id).toList();
    await Future.wait([
      _storage.saveSavedRecipeIds(_savedRecipeIds),
      _storage.savePlannedMeals(_plannedMeals),
    ]);
    await _refreshAvailableTags();
    await _refreshVisibleRecipes(reset: true);
    await _recomputeSuggestions();
    notifyListeners();
  }

  Future<Recipe> importRecipeFromUrl(String url) async {
    final recipe = await RecipeUrlImporter.importFromUrl(url);
    await addRecipe(recipe, saveToFavorites: true);
    return recipe;
  }

  Future<Recipe> importSharedRecipeText(String rawText) async {
    final recipe = RecipeUrlImporter.parseSharedRecipeText(rawText);
    await addRecipe(recipe, saveToFavorites: true);
    return recipe;
  }

  // --- Simplified Duplicate-Free Pantry Inventory (Have / Don't Have + Freshness) ---

  List<PantryItem> _dedupePantry(List<PantryItem> raw) {
    final seen = <String>{};
    final result = <PantryItem>[];
    for (final item in raw) {
      if (seen.add(item.ingredientKey)) {
        result.add(item);
      }
    }
    return result;
  }

  /// True if [ingredientKey] is currently on a pantry shelf (prevents duplicate adds).
  bool hasPantryIngredientKey(String ingredientKey) {
    return _pantry.any((p) => p.ingredientKey == ingredientKey);
  }

  /// Adds [item] if its `ingredientKey` is not already in the pantry.
  /// Returns `true` if added, `false` if already present (no duplicates allowed).
  Future<bool> addPantryItem(PantryItem item) async {
    if (hasPantryIngredientKey(item.ingredientKey)) {
      return false;
    }
    _pantry = [..._pantry, item.copyWith(quantity: 1, unit: '')];
    _sortPantryByExpiration();
    await _storage.savePantry(_pantry);
    await _recomputeSuggestions();
    notifyListeners();
    return true;
  }

  /// Batch-adds multiple selected ingredients at once, automatically skipping duplicates.
  /// Returns the number of newly added ingredients.
  Future<int> addPantryItemsBatch(
    Iterable<IngredientProfile> profiles, {
    DateTime? customExpiration,
  }) async {
    final now = DateTime.now();
    final existingKeys = _pantry.map((p) => p.ingredientKey).toSet();
    final additions = <PantryItem>[];

    for (final profile in profiles) {
      if (!existingKeys.add(profile.key)) continue;
      additions.add(
        PantryItem(
          id: 'p_${profile.key}_${now.microsecondsSinceEpoch}_${additions.length}',
          ingredientKey: profile.key,
          name: profile.name,
          category: profile.category,
          quantity: 1,
          unit: '',
          addedDate: now,
          expirationDate: customExpiration ??
              now.add(Duration(days: profile.typicalShelfLifeDays)),
        ),
      );
    }

    if (additions.isEmpty) return 0;
    _pantry = [..._pantry, ...additions];
    _sortPantryByExpiration();
    await _storage.savePantry(_pantry);
    await _recomputeSuggestions();
    notifyListeners();
    return additions.length;
  }

  /// Resolves a custom typed ingredient name via SmartIngredientService (auto-categorized
  /// + iconified + persisted), preventing duplicates, and adds it to the pantry.
  Future<bool> addCustomPantryIngredient(
    String rawName, {
    IngredientCategory? categoryOverride,
  }) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return false;

    final key = IngredientCatalog.matchIngredientKey(trimmed);
    if (hasPantryIngredientKey(key)) return false;

    var profile = IngredientCatalog.findByKey(key);
    if (profile == null) {
      profile = SmartIngredientService.registerSmartUnknown(
        rawName: trimmed,
        keyOverride: key,
        categoryOverride: categoryOverride,
      );
      await _recipeRepo.upsertDynamicIngredient(profile);
      // Enrich macros in the background without blocking UI
      if (!kIsWeb && enableAutoFeedSyncOnInit) {
        SmartIngredientService.resolveAndPersistIngredient(
          rawName: trimmed,
          keyOverride: profile.key,
          repository: _recipeRepo,
          fetchOnlineMacros: true,
        );
      }
    }

    final added = await addPantryItemsBatch([profile]);
    return added > 0;
  }

  Future<void> updatePantryItem(PantryItem item) async {
    _pantry = _pantry.map((p) => p.id == item.id ? item : p).toList();
    _sortPantryByExpiration();
    await _storage.savePantry(_pantry);
    await _recomputeSuggestions();
    notifyListeners();
  }

  Future<void> adjustPantryQuantity(String id, double delta) async {
    if (delta < 0) {
      await removePantryItem(id);
    }
  }

  Future<void> removePantryItem(String id) async {
    _pantry = _pantry.where((p) => p.id != id).toList();
    await _storage.savePantry(_pantry);
    await _recomputeSuggestions();
    notifyListeners();
  }

  bool isIngredientInPantry(String ingredientKey) {
    return _pantry.any(
      (p) =>
          p.ingredientKey == ingredientKey &&
          !p.isExpired() &&
          p.quantity > 0,
    );
  }

  /// One-click pantry toggle by canonical ingredient key (used by Recipe Details
  /// AND the Smart Swap modal). Returns `true` if added, `false` if removed.
  Future<bool> toggleIngredientInPantryByKey(
    String ingredientKey, {
    String? fallbackName,
  }) async {
    if (hasPantryIngredientKey(ingredientKey)) {
      _pantry = _pantry
          .where((p) => p.ingredientKey != ingredientKey)
          .toList();
      await _storage.savePantry(_pantry);
      await _recomputeSuggestions();
      notifyListeners();
      return false;
    }

    var profile = IngredientCatalog.findByKey(ingredientKey);
    if (profile == null) {
      final label = (fallbackName != null && fallbackName.trim().isNotEmpty)
          ? fallbackName.trim()
          : ingredientKey.replaceAll('_', ' ');
      profile = SmartIngredientService.registerSmartUnknown(
        rawName: label,
        keyOverride: ingredientKey,
      );
      await _recipeRepo.upsertDynamicIngredient(profile);
    }

    final now = DateTime.now();
    final item = PantryItem(
      id: 'p_${profile.key}_${now.microsecondsSinceEpoch}',
      ingredientKey: profile.key,
      name: profile.name,
      category: profile.category,
      quantity: 1,
      unit: '',
      addedDate: now,
      expirationDate: now.add(Duration(days: profile.typicalShelfLifeDays)),
    );
    await addPantryItem(item);
    return true;
  }

  /// One-click pantry maintenance directly from a recipe view.
  /// Returns `true` if added to pantry, `false` if removed from pantry.
  Future<bool> toggleRecipeIngredientInPantry(
    RecipeIngredient ingredient,
  ) {
    return toggleIngredientInPantryByKey(
      ingredient.ingredientKey,
      fallbackName: ingredient.name,
    );
  }

  void _sortPantryByExpiration() {
    _pantry.sort((a, b) => a.expirationDate.compareTo(b.expirationDate));
  }

  // --- Cooking Equipment ---

  Future<void> toggleEquipment(String id) async {
    _equipment = _equipment
        .map((e) => e.id == id ? e.copyWith(isOwned: !e.isOwned) : e)
        .toList();
    await _storage.saveEquipment(_equipment);
    await _recomputeSuggestions();
    notifyListeners();
  }

  Future<void> addCustomEquipment(String name, String category) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final id = trimmed
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (_equipment.any((e) => e.id == id)) return;
    _equipment = [
      ..._equipment,
      EquipmentItem(id: id, name: trimmed, category: category, isOwned: true),
    ];
    await _storage.saveEquipment(_equipment);
    await _recomputeSuggestions();
    notifyListeners();
  }

  // --- Shared Catalog CDN Sync & Cross-Platform Recipe Links (stewpot.app) ---

  Future<SharedCatalogSyncResult> syncSharedCatalog({
    String manifestUrl = SharedCatalogSyncService.defaultManifestUrl,
    http.Client? client,
  }) async {
    final result = await SharedCatalogSyncService.syncFromManifest(
      repository: _recipeRepo,
      manifestUrl: manifestUrl,
      client: client,
    );
    if (result.succeeded && result.recipesUpserted > 0) {
      _totalRecipeCount = await _recipeRepo.countRecipes();
      await _refreshAvailableTags();
      await _refreshVisibleRecipes(reset: true);
      await _recomputeSuggestions();
      notifyListeners();
    }
    return result;
  }

  /// Opens a cross-platform `stewpot.app/r/<id>` link (or recipe ID), checking
  /// the local database first and fetching from `stewpot.app` if not yet cached.
  Future<Recipe?> openSharedRecipeLink(
    String idOrUrl, {
    String webOrigin = SharedCatalogSyncService.defaultWebOrigin,
    http.Client? client,
  }) async {
    final id = SharedCatalogSyncService.extractRecipeIdFromLink(idOrUrl);
    if (id == null) return null;

    final local = _recipeCache[id] ?? await _recipeRepo.getRecipeById(id);
    if (local != null) {
      _recipeCache[local.id] = local;
      return local;
    }

    final remote = await SharedCatalogSyncService.fetchSharedRecipe(
      id,
      webOrigin: webOrigin,
      client: client,
    );
    if (remote == null) return null;

    await _recipeRepo.upsertRecipe(remote);
    _recipeCache[remote.id] = remote;
    _totalRecipeCount = await _recipeRepo.countRecipes();
    notifyListeners();
    return remote;
  }

  // --- Zero-Account Local Backup & Restore (100% On-Device Portability) ---

  /// Exports all personal on-device data (Pantry, Equipment, Saved, Plan,
  /// History, Macro Targets, Dietary Preferences) as a private backup string.
  String exportLocalBackupJson() {
    final payload = {
      'schemaVersion': 1,
      'app': 'Stew Pot',
      'exportedAt': DateTime.now().toIso8601String(),
      'pantry': _pantry.map((p) => p.toJson()).toList(),
      'equipment': _equipment.map((e) => e.toJson()).toList(),
      'savedRecipeIds': _savedRecipeIds,
      'plannedMeals': _plannedMeals.map((p) => p.toJson()).toList(),
      'mealLogs': _mealLogs.map((m) => m.toJson()).toList(),
      'targets': _targets.toJson(),
      'dietaryPreferences': _dietaryPreferences.map((d) => d.name).toList(),
      'customRecipes': _recipeCache.values
          .where((r) => r.isUserCreated)
          .map((r) => r.toJson())
          .toList(),
    };
    return jsonEncode(payload);
  }

  /// Restores a previously exported local backup without requiring any account.
  Future<int> importLocalBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson.trim()) as Map<String, dynamic>;
    if (decoded['app'] != 'Stew Pot') {
      throw const FormatException('Not a valid Stew Pot backup.');
    }

    int restoredCount = 0;

    if (decoded['pantry'] is List) {
      _pantry = _dedupePantry(
        (decoded['pantry'] as List)
            .whereType<Map<String, dynamic>>()
            .map(PantryItem.fromJson)
            .toList(),
      );
      _sortPantryByExpiration();
      await _storage.savePantry(_pantry);
      restoredCount += _pantry.length;
    }

    if (decoded['equipment'] is List) {
      final restoredGear = (decoded['equipment'] as List)
          .whereType<Map<String, dynamic>>()
          .map(EquipmentItem.fromJson)
          .toList();
      _equipment = _mergeDefaultEquipment(restoredGear);
      await _storage.saveEquipment(_equipment);
    }

    if (decoded['savedRecipeIds'] is List) {
      _savedRecipeIds = (decoded['savedRecipeIds'] as List)
          .map((e) => e.toString())
          .toSet()
          .toList();
      await _storage.saveSavedRecipeIds(_savedRecipeIds);
      restoredCount += _savedRecipeIds.length;
    }

    if (decoded['plannedMeals'] is List) {
      _plannedMeals = (decoded['plannedMeals'] as List)
          .whereType<Map<String, dynamic>>()
          .map(PlannedMeal.fromJson)
          .toList();
      await _storage.savePlannedMeals(_plannedMeals);
      restoredCount += _plannedMeals.length;
    }

    if (decoded['mealLogs'] is List) {
      _mealLogs = (decoded['mealLogs'] as List)
          .whereType<Map<String, dynamic>>()
          .map(MealLogEntry.fromJson)
          .toList()
        ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
      await _storage.saveMealLogs(_mealLogs);
      restoredCount += _mealLogs.length;
    }

    if (decoded['targets'] is Map<String, dynamic>) {
      _targets = DailyMacroTargets.fromJson(
        decoded['targets'] as Map<String, dynamic>,
      );
      await _storage.saveTargets(_targets);
    }

    if (decoded['dietaryPreferences'] is List) {
      _dietaryPreferences = {
        for (final name in (decoded['dietaryPreferences'] as List))
          if (DietaryPreference.fromName(name.toString()) != null)
            DietaryPreference.fromName(name.toString())!,
      };
      await _storage.saveDietaryPreferences(_dietaryPreferences);
    }

    if (decoded['customRecipes'] is List) {
      final custom = (decoded['customRecipes'] as List)
          .whereType<Map<String, dynamic>>()
          .map(Recipe.fromJson)
          .toList();
      if (custom.isNotEmpty) {
        await _recipeRepo.upsertRecipesBatch(custom);
        _cacheRecipes(custom);
        _totalRecipeCount = await _recipeRepo.countRecipes();
        restoredCount += custom.length;
      }
    }

    await _hydrateReferencedRecipes();
    await _refreshVisibleRecipes(reset: true);
    await _recomputeSuggestions();
    notifyListeners();
    return restoredCount;
  }
}
