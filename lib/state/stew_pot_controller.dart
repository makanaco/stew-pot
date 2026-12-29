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

  // --- Daily Nutrition & Suggestions ---

  List<MealLogEntry> get todayMealLogs {
    final now = DateTime.now();
    return _mealLogs.where((entry) {
      return entry.loggedAt.year == now.year &&
          entry.loggedAt.month == now.month &&
          entry.loggedAt.day == now.day;
    }).toList()
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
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
      slot: slot ?? (recipe.mealSlots.isNotEmpty ? recipe.mealSlots.first : MealSlot.lunch),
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
      id: 'meal_${DateTime.now().millisecondsSinceEpoch}',
      recipeId: recipe.id,
      recipeTitle: recipe.title,
      slot: slot,
      servings: servings,
      loggedAt: DateTime.now(),
      nutrition: scaledNutrition,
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

  Future<void> addRecipe(Recipe recipe) async {
    _recipes = [recipe, ..._recipes];
    notifyListeners();
    await _storage.saveRecipes(_recipes);
  }

  Future<void> deleteRecipe(String id) async {
    _recipes = _recipes.where((r) => r.id != id).toList();
    notifyListeners();
    await _storage.saveRecipes(_recipes);
  }

  Future<Recipe> importRecipeFromUrl(String url) async {
    final recipe = await RecipeUrlImporter.importFromUrl(url);
    await addRecipe(recipe);
    return recipe;
  }

  Future<Recipe> importSharedRecipeText(String rawText) async {
    final recipe = RecipeUrlImporter.parseSharedRecipeText(rawText);
    await addRecipe(recipe);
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
