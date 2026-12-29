import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

class StorageSnapshot {
  const StorageSnapshot({
    this.recipes,
    this.pantry,
    this.equipment,
    this.mealLogs,
    this.savedRecipeIds,
    this.plannedMeals,
    this.targets,
    this.autoSyncHealthConnect = true,
    this.dietaryPreferences = const {},
    this.hasCompletedTutorial = false,
  });

  final List<Recipe>? recipes;
  final List<PantryItem>? pantry;
  final List<EquipmentItem>? equipment;
  final List<MealLogEntry>? mealLogs;
  final List<String>? savedRecipeIds;
  final List<PlannedMeal>? plannedMeals;
  final DailyMacroTargets? targets;
  final bool autoSyncHealthConnect;
  final Set<DietaryPreference> dietaryPreferences;
  final bool hasCompletedTutorial;
}

/// Cross-platform local persistence layer (Android, iOS, Web).
class StorageService {
  static const _recipesKey = 'stew_pot_recipes_v1';
  static const _pantryKey = 'stew_pot_pantry_v1';
  static const _equipmentKey = 'stew_pot_equipment_v1';
  static const _mealLogsKey = 'stew_pot_meal_logs_v1';
  static const _savedIdsKey = 'stew_pot_saved_ids_v1';
  static const _plannedMealsKey = 'stew_pot_planned_meals_v1';
  static const _targetsKey = 'stew_pot_targets_v1';
  static const _autoSyncKey = 'stew_pot_hc_auto_sync_v1';
  static const _dietaryPrefsKey = 'stew_pot_dietary_prefs_v1';
  static const _tutorialCompletedKey = 'stew_pot_tutorial_completed_v1';

  Future<StorageSnapshot> load() async {
    final prefs = await SharedPreferences.getInstance();
    final rawDiets = prefs.getStringList(_dietaryPrefsKey) ?? const [];
    final diets = <DietaryPreference>{
      for (final name in rawDiets)
        if (DietaryPreference.fromName(name) != null)
          DietaryPreference.fromName(name)!,
    };
    return StorageSnapshot(
      recipes: _decodeList(prefs.getString(_recipesKey), Recipe.fromJson),
      pantry: _decodeList(prefs.getString(_pantryKey), PantryItem.fromJson),
      equipment:
          _decodeList(prefs.getString(_equipmentKey), EquipmentItem.fromJson),
      mealLogs:
          _decodeList(prefs.getString(_mealLogsKey), MealLogEntry.fromJson),
      savedRecipeIds: prefs.getStringList(_savedIdsKey),
      plannedMeals: _decodeList(
        prefs.getString(_plannedMealsKey),
        PlannedMeal.fromJson,
      ),
      targets: _decodeObject(
        prefs.getString(_targetsKey),
        DailyMacroTargets.fromJson,
      ),
      autoSyncHealthConnect: prefs.getBool(_autoSyncKey) ?? true,
      dietaryPreferences: diets,
      hasCompletedTutorial: prefs.getBool(_tutorialCompletedKey) ?? false,
    );
  }

  Future<void> saveRecipes(List<Recipe> recipes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _recipesKey,
      jsonEncode(recipes.map((r) => r.toJson()).toList()),
    );
  }

  Future<void> savePantry(List<PantryItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _pantryKey,
      jsonEncode(items.map((p) => p.toJson()).toList()),
    );
  }

  Future<void> saveEquipment(List<EquipmentItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _equipmentKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> saveMealLogs(List<MealLogEntry> logs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _mealLogsKey,
      jsonEncode(logs.map((l) => l.toJson()).toList()),
    );
  }

  Future<void> saveSavedRecipeIds(List<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_savedIdsKey, ids);
  }

  Future<void> savePlannedMeals(List<PlannedMeal> plans) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _plannedMealsKey,
      jsonEncode(plans.map((p) => p.toJson()).toList()),
    );
  }

  Future<void> saveTargets(DailyMacroTargets targets) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_targetsKey, jsonEncode(targets.toJson()));
  }

  Future<void> saveAutoSync(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoSyncKey, enabled);
  }

  Future<void> saveDietaryPreferences(Set<DietaryPreference> preferences) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _dietaryPrefsKey,
      preferences.map((p) => p.name).toList(),
    );
  }

  Future<void> saveTutorialCompleted(bool completed) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_tutorialCompletedKey, completed);
  }

  List<T>? _decodeList<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return null;
    }
  }

  T? _decodeObject<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
