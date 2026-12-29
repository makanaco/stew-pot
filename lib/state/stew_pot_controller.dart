import 'package:flutter/foundation.dart';

import '../data/ingredient_catalog.dart';
import '../data/starter_recipes.dart';
import '../models/models.dart';
import '../services/health_connect_service.dart';
import '../services/meal_suggestion_engine.dart';
import '../services/recipe_url_importer.dart';
import '../services/storage_service.dart';

class StewPotController extends ChangeNotifier {
  StewPotController({
    StorageService? storage,
    HealthSyncService? healthService,
  })  : _storage = storage ?? StorageService(),
        _healthService = healthService ?? AndroidHealthConnectService();

  static const int maxPlannerDays = 14;

  final StorageService _storage;
  final HealthSyncService _healthService;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  List<Recipe> _recipes = [];
  List<Recipe> get recipes => List.unmodifiable(_recipes);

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

  Future<void> initialize() async {
    final snapshot = await _storage.load();
    _recipes = snapshot.recipes ?? StarterRecipes.initialLibrary();
    _pantry = snapshot.pantry ?? IngredientCatalog.starterPantry();
    _equipment = snapshot.equipment ?? IngredientCatalog.defaultEquipment();
    _mealLogs = snapshot.mealLogs ?? [];
    _savedRecipeIds = snapshot.savedRecipeIds ??
        const [
          'rec_golden_chicken_stew',
          'rec_berry_protein_oats',
          'rec_med_chickpea_bowl',
        ];
    _plannedMeals = snapshot.plannedMeals ?? [];
    _targets = snapshot.targets ?? const DailyMacroTargets();
    _autoSyncHealthConnect = snapshot.autoSyncHealthConnect;

    _sortPantryByExpiration();
    await refreshHealthConnectStatus();

    _isInitialized = true;
    notifyListeners();
  }

  Future<void> refreshHealthConnectStatus() async {
    _healthAvailability = await _healthService.getAvailability();
    if (_healthAvailability == HealthConnectAvailability.available) {
      _hasHealthWritePermission = await _healthService.hasWritePermission();
    } else {
      _hasHealthWritePermission = false;
    }
    notifyListeners();
  }

  Future<bool> requestHealthConnectWritePermission() async {
    final granted = await _healthService.requestWritePermission();
    _hasHealthWritePermission = granted;
    notifyListeners();
    return granted;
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

  List<Recipe> get savedRecipes {
    final byId = {for (final r in _recipes) r.id: r};
    return [
      for (final id in _savedRecipeIds)
        if (byId.containsKey(id)) byId[id]!,
    ];
  }

  Recipe? findRecipeById(String id) {
    for (final r in _recipes) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<void> toggleSavedRecipe(String recipeId) async {
    if (_savedRecipeIds.contains(recipeId)) {
      _savedRecipeIds = _savedRecipeIds.where((id) => id != recipeId).toList();
    } else {
      _savedRecipeIds = [recipeId, ..._savedRecipeIds];
    }
    notifyListeners();
    await _storage.saveSavedRecipeIds(_savedRecipeIds);
  }

  // --- 2-Week Meal Planner ---

  DateTime get _todayDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Returns 14 consecutive calendar dates starting today (up to 2 weeks ahead).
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
        total = total + recipe.nutritionPerServing.scale(planned.servings);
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

  /// Marks a planned meal as made, records it in Meal History with the current timestamp,
  /// and sends its nutrition to Health Connect (write-only) if enabled.
  Future<HealthConnectWriteResult?> completePlannedMeal(
    String plannedMealId,
  ) async {
    final idx = _plannedMeals.indexWhere((p) => p.id == plannedMealId);
    if (idx == -1) return null;
    final planned = _plannedMeals[idx];
    final recipe = findRecipeById(planned.recipeId);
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

  /// Automatically fills empty meal slots for [date] using top pantry-matched suggestions.
  Future<void> autoFillDayPlan(DateTime date) async {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized.isBefore(_todayDate) || normalized.isAfter(maxPlannerDate)) {
      return;
    }

    final existingSlots =
        plannedMealsForDate(normalized).map((p) => p.slot).toSet();
    final suggestions = dailySuggestions;
    final additions = <PlannedMeal>[];

    for (final slot in MealSlot.values) {
      if (existingSlots.contains(slot)) continue;
      final candidates = suggestions[slot];
      if (candidates != null && candidates.isNotEmpty) {
        additions.add(
          PlannedMeal(
            id: 'plan_${DateTime.now().microsecondsSinceEpoch}_${slot.name}',
            recipeId: candidates.first.recipe.id,
            date: normalized,
            slot: slot,
            servings: 1.0,
          ),
        );
      }
    }

    if (additions.isNotEmpty) {
      _plannedMeals = [..._plannedMeals, ...additions];
      notifyListeners();
      await _storage.savePlannedMeals(_plannedMeals);
    }
  }

  // --- Daily Nutrition, History & Suggestions ---

  List<MealLogEntry> get todayMealLogs {
    final now = DateTime.now();
    return _mealLogs.where((entry) {
      return entry.loggedAt.year == now.year &&
          entry.loggedAt.month == now.month &&
          entry.loggedAt.day == now.day;
    }).toList()
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
  }

  /// Full meal history sorted newest-first, grouped by calendar date.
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

  Map<MealSlot, List<MealSuggestion>> get dailySuggestions {
    return MealSuggestionEngine.suggestDailyPlan(
      recipes: _recipes,
      pantry: _pantry,
      equipment: _equipment,
      consumedToday: consumedToday,
      targets: _targets,
    );
  }

  MealSuggestion evaluateRecipe(Recipe recipe, [MealSlot? slot]) {
    return MealSuggestionEngine.evaluateRecipe(
      recipe: recipe,
      slot: slot ??
          (recipe.mealSlots.isNotEmpty
              ? recipe.mealSlots.first
              : MealSlot.lunch),
      pantry: _pantry,
      equipment: _equipment,
      consumedToday: consumedToday,
      targets: _targets,
    );
  }

  List<PantryItem> get expiringSoonPantryItems =>
      _pantry.where((i) => i.isExpiringSoon() || i.isExpired()).toList();

  // --- Meal Logging & Health Connect Write-Only Sync ---

  Future<HealthConnectWriteResult?> logMeal({
    required Recipe recipe,
    required MealSlot slot,
    double servings = 1.0,
    Map<String, SubstitutionOption> appliedSubstitutions = const {},
    bool syncToHealthConnect = true,
    DateTime? loggedAt,
  }) async {
    var nutrition = recipe.nutritionPerServing;
    final subLabels = <String>[];
    for (final entry in appliedSubstitutions.entries) {
      final sub = entry.value;
      nutrition = nutrition.applyDelta(
        caloriesDelta: sub.caloriesDelta,
        proteinDelta: sub.proteinDelta,
        carbsDelta: sub.carbsDelta,
        fatDelta: sub.fatDelta,
      );
      subLabels.add('${sub.originalKey} → ${sub.substituteName}');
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
    notifyListeners();
    await _storage.saveMealLogs(_mealLogs);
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
    _mealLogs = _mealLogs.where((m) => m.id != id).toList();
    notifyListeners();
    await _storage.saveMealLogs(_mealLogs);
  }

  Future<void> updateMacroTargets(DailyMacroTargets newTargets) async {
    _targets = newTargets;
    notifyListeners();
    await _storage.saveTargets(newTargets);
  }

  // --- Recipe Library ---

  Future<void> addRecipe(Recipe recipe, {bool saveToFavorites = false}) async {
    _recipes = [recipe, ..._recipes];
    if (saveToFavorites && !_savedRecipeIds.contains(recipe.id)) {
      _savedRecipeIds = [recipe.id, ..._savedRecipeIds];
      await _storage.saveSavedRecipeIds(_savedRecipeIds);
    }
    notifyListeners();
    await _storage.saveRecipes(_recipes);
  }

  Future<void> deleteRecipe(String id) async {
    _recipes = _recipes.where((r) => r.id != id).toList();
    _savedRecipeIds = _savedRecipeIds.where((sid) => sid != id).toList();
    _plannedMeals = _plannedMeals.where((p) => p.recipeId != id).toList();
    notifyListeners();
    await Future.wait([
      _storage.saveRecipes(_recipes),
      _storage.saveSavedRecipeIds(_savedRecipeIds),
      _storage.savePlannedMeals(_plannedMeals),
    ]);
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

  // --- Dated Pantry Inventory ---

  Future<void> addPantryItem(PantryItem item) async {
    _pantry = [..._pantry, item];
    _sortPantryByExpiration();
    notifyListeners();
    await _storage.savePantry(_pantry);
  }

  Future<void> updatePantryItem(PantryItem item) async {
    _pantry = _pantry.map((p) => p.id == item.id ? item : p).toList();
    _sortPantryByExpiration();
    notifyListeners();
    await _storage.savePantry(_pantry);
  }

  Future<void> adjustPantryQuantity(String id, double delta) async {
    final updated = <PantryItem>[];
    for (final item in _pantry) {
      if (item.id == id) {
        final nextQty = item.quantity + delta;
        if (nextQty > 0) {
          updated.add(item.copyWith(quantity: nextQty));
        }
      } else {
        updated.add(item);
      }
    }
    _pantry = updated;
    notifyListeners();
    await _storage.savePantry(_pantry);
  }

  Future<void> removePantryItem(String id) async {
    _pantry = _pantry.where((p) => p.id != id).toList();
    notifyListeners();
    await _storage.savePantry(_pantry);
  }

  void _sortPantryByExpiration() {
    _pantry.sort((a, b) => a.expirationDate.compareTo(b.expirationDate));
  }

  // --- Cooking Equipment ---

  Future<void> toggleEquipment(String id) async {
    _equipment = _equipment
        .map((e) => e.id == id ? e.copyWith(isOwned: !e.isOwned) : e)
        .toList();
    notifyListeners();
    await _storage.saveEquipment(_equipment);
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
    notifyListeners();
    await _storage.saveEquipment(_equipment);
  }
}
