import '../data/ingredient_micronutrients.dart';
import '../data/substitution_engine.dart';
import '../models/models.dart';

/// Ranks recipes per meal slot (Breakfast, Lunch, Dinner, Snacks) based on:
/// 1. Dated pantry inventory (with priority bonus for expiring-soon items)
/// 2. Intelligent offline substitutions when an ingredient is missing
/// 3. Owned cooking equipment
/// 4. Remaining daily macro targets
class MealSuggestionEngine {
  static MealSuggestion evaluateRecipe({
    required Recipe recipe,
    required MealSlot slot,
    required List<PantryItem> pantry,
    required List<EquipmentItem> equipment,
    required NutritionInfo consumedToday,
    required DailyMacroTargets targets,
    DateTime? now,
  }) {
    final ownedEquipmentIds = {
      for (final item in equipment)
        if (item.isOwned) item.id,
    };

    final activePantryByKey = <String, PantryItem>{};
    for (final item in pantry) {
      if (!item.isExpired(now) && item.quantity > 0) {
        final existing = activePantryByKey[item.ingredientKey];
        if (existing == null ||
            item.expirationDate.isBefore(existing.expirationDate)) {
          activePantryByKey[item.ingredientKey] = item;
        }
      }
    }

    int matchedCount = 0;
    int substitutedCount = 0;
    int missingCount = 0;
    final expiringSoonMatches = <String>[];
    final recommendedSubstitutions = <String, SubstitutionOption>{};

    final requiredIngredients =
        recipe.ingredients.where((i) => !i.optional).toList();

    for (final ingredient in requiredIngredients) {
      final pantryItem = activePantryByKey[ingredient.ingredientKey];
      if (pantryItem != null) {
        matchedCount++;
        if (pantryItem.isExpiringSoon(now)) {
          expiringSoonMatches.add(pantryItem.name);
        }
      } else {
        final sub = SubstitutionEngine.bestInPantrySubstitution(
          ingredientKey: ingredient.ingredientKey,
          pantry: pantry,
          now: now,
        );
        if (sub != null) {
          substitutedCount++;
          recommendedSubstitutions[ingredient.ingredientKey] = sub;
          if (sub.expiringSoon) {
            expiringSoonMatches.add('${sub.substituteName} (substitution)');
          }
        } else {
          missingCount++;
        }
      }
    }

    final missingEquipment = recipe.requiredEquipmentIds
        .where((id) => !ownedEquipmentIds.contains(id))
        .toList();

    final totalRequired = requiredIngredients.isEmpty
        ? 1
        : requiredIngredients.length;

    // Weighted ingredient readiness score (0..100)
    final ingredientCoverage =
        (matchedCount + (substitutedCount * 0.85)) / totalRequired;
    double score = ingredientCoverage * 70.0;

    // Equipment fit (up to +15, or penalty if missing gear)
    if (missingEquipment.isEmpty) {
      score += 15.0;
    } else {
      score -= missingEquipment.length * 14.0;
    }

    // Expiring-soon bonus to prevent food waste (up to +10)
    if (expiringSoonMatches.isNotEmpty) {
      score += (expiringSoonMatches.length * 4.5).clamp(0.0, 10.0);
    }

    // Remaining macro alignment (up to +5)
    final remainingCals = (targets.calories - consumedToday.calories).clamp(0, 5000);
    final remainingProtein =
        (targets.proteinGrams - consumedToday.proteinGrams).clamp(0, 400);
    final recipeNutrition =
        HealthConnectNutrientEnricher.enrichRecipeNutrition(recipe);
    final recipeCals = recipeNutrition.calories;
    final fitsRemaining =
        remainingCals <= 0 ? recipeCals <= 350 : recipeCals <= remainingCals + 120;

    if (fitsRemaining) {
      score += 3.5;
      if (remainingProtein >= 20 && recipeNutrition.proteinGrams >= 18) {
        score += 1.5;
      }
    } else {
      score -= 6.0;
    }

    return MealSuggestion(
      recipe: recipe,
      slot: slot,
      matchScore: score.clamp(0.0, 100.0),
      matchedIngredientCount: matchedCount,
      substitutedIngredientCount: substitutedCount,
      missingIngredientCount: missingCount,
      expiringSoonMatches: expiringSoonMatches,
      missingEquipmentIds: missingEquipment,
      recommendedSubstitutions: recommendedSubstitutions,
      fitsRemainingMacros: fitsRemaining,
    );
  }

  static Map<MealSlot, List<MealSuggestion>> suggestDailyPlan({
    required List<Recipe> recipes,
    required List<PantryItem> pantry,
    required List<EquipmentItem> equipment,
    required NutritionInfo consumedToday,
    required DailyMacroTargets targets,
    DateTime? now,
  }) {
    final result = <MealSlot, List<MealSuggestion>>{};
    for (final slot in MealSlot.values) {
      final candidates = recipes
          .where((r) => r.mealSlots.contains(slot))
          .map(
            (recipe) => evaluateRecipe(
              recipe: recipe,
              slot: slot,
              pantry: pantry,
              equipment: equipment,
              consumedToday: consumedToday,
              targets: targets,
              now: now,
            ),
          )
          .toList()
        ..sort((a, b) => b.matchScore.compareTo(a.matchScore));
      result[slot] = candidates;
    }
    return result;
  }
}
