import '../models/models.dart';

class _SubstitutionRule {
  const _SubstitutionRule({
    required this.fromKey,
    required this.toKey,
    required this.toName,
    required this.ratioText,
    required this.note,
    required this.caloriesDelta,
    required this.proteinDelta,
    required this.carbsDelta,
    required this.fatDelta,
    this.compatibility = 0.9,
  });

  final String fromKey;
  final String toKey;
  final String toName;
  final String ratioText;
  final String note;
  final double caloriesDelta;
  final double proteinDelta;
  final double carbsDelta;
  final double fatDelta;
  final double compatibility;
}

/// Offline culinary & macro-aware ingredient substitution engine.
/// Evaluates both pantry availability and ingredient freshness (expiring soon).
class SubstitutionEngine {
  static const List<_SubstitutionRule> _rules = [
    // Dairy & Creamy Swaps
    _SubstitutionRule(
      fromKey: 'sour_cream',
      toKey: 'greek_yogurt',
      toName: 'Plain Greek Yogurt',
      ratioText: '1:1 swap',
      note: 'Same tangy creaminess with higher protein and less saturated fat.',
      caloriesDelta: -25,
      proteinDelta: 3,
      carbsDelta: 0,
      fatDelta: -4,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'greek_yogurt',
      toKey: 'cottage_cheese',
      toName: 'Cottage Cheese (blended)',
      ratioText: '1:1 blended smooth',
      note: 'Comparable protein; blend 15 seconds for a smooth yogurt texture.',
      caloriesDelta: 10,
      proteinDelta: 2,
      carbsDelta: -1,
      fatDelta: 1,
      compatibility: 0.88,
    ),
    _SubstitutionRule(
      fromKey: 'milk',
      toKey: 'almond_milk',
      toName: 'Almond Milk',
      ratioText: '1:1 swap',
      note: 'Lighter dairy-free alternative; works in oats, smoothies, and sauces.',
      caloriesDelta: -60,
      proteinDelta: -6,
      carbsDelta: -9,
      fatDelta: 0,
      compatibility: 0.94,
    ),
    _SubstitutionRule(
      fromKey: 'almond_milk',
      toKey: 'milk',
      toName: 'Milk',
      ratioText: '1:1 swap',
      note: 'Adds extra protein and creaminess.',
      caloriesDelta: 60,
      proteinDelta: 6,
      carbsDelta: 9,
      fatDelta: 0,
      compatibility: 0.94,
    ),
    _SubstitutionRule(
      fromKey: 'feta',
      toKey: 'cheddar',
      toName: 'Cheddar Cheese',
      ratioText: '1:1 swap',
      note: 'Richer and meltier; add a squeeze of lemon to mimic feta tang.',
      caloriesDelta: 35,
      proteinDelta: 2,
      carbsDelta: 0,
      fatDelta: 3,
      compatibility: 0.82,
    ),
    _SubstitutionRule(
      fromKey: 'parmesan',
      toKey: 'cheddar',
      toName: 'Cheddar Cheese',
      ratioText: '1:1 finely grated',
      note: 'Melts smoothly; add a pinch of salt for savory depth.',
      caloriesDelta: 10,
      proteinDelta: -1,
      carbsDelta: 0,
      fatDelta: 1,
      compatibility: 0.80,
    ),
    _SubstitutionRule(
      fromKey: 'cottage_cheese',
      toKey: 'greek_yogurt',
      toName: 'Plain Greek Yogurt',
      ratioText: '1:1 swap',
      note: 'Smoother texture with nearly identical protein and lower sodium.',
      caloriesDelta: -15,
      proteinDelta: 0,
      carbsDelta: 1,
      fatDelta: -2,
      compatibility: 0.92,
    ),

    // Oils & Fats
    _SubstitutionRule(
      fromKey: 'butter',
      toKey: 'olive_oil',
      toName: 'Extra Virgin Olive Oil',
      ratioText: '3/4 tbsp oil per 1 tbsp butter',
      note: 'Heart-healthy monounsaturated fats; ideal for sautéing and roasting.',
      caloriesDelta: -12,
      proteinDelta: 0,
      carbsDelta: 0,
      fatDelta: -1,
      compatibility: 0.95,
    ),
    _SubstitutionRule(
      fromKey: 'avocado_oil',
      toKey: 'olive_oil',
      toName: 'Extra Virgin Olive Oil',
      ratioText: '1:1 swap',
      note: 'Nearly identical macros; best under 400°F.',
      caloriesDelta: 0,
      proteinDelta: 0,
      carbsDelta: 0,
      fatDelta: 0,
      compatibility: 0.97,
    ),
    _SubstitutionRule(
      fromKey: 'olive_oil',
      toKey: 'avocado_oil',
      toName: 'Avocado Oil',
      ratioText: '1:1 swap',
      note: 'Neutral flavor and higher smoke point for searing or air frying.',
      caloriesDelta: 0,
      proteinDelta: 0,
      carbsDelta: 0,
      fatDelta: 0,
      compatibility: 0.97,
    ),

    // Proteins
    _SubstitutionRule(
      fromKey: 'chicken_thigh',
      toKey: 'chicken_breast',
      toName: 'Chicken Breast',
      ratioText: '1:1 by weight (cook 2 min less)',
      note: 'Leaner cut with higher protein and lower fat; avoid overcooking.',
      caloriesDelta: -55,
      proteinDelta: 5,
      carbsDelta: 0,
      fatDelta: -7,
      compatibility: 0.95,
    ),
    _SubstitutionRule(
      fromKey: 'chicken_breast',
      toKey: 'chicken_thigh',
      toName: 'Chicken Thigh',
      ratioText: '1:1 by weight',
      note: 'Juicier and more forgiving in stews, bowls, and stir-fries.',
      caloriesDelta: 55,
      proteinDelta: -5,
      carbsDelta: 0,
      fatDelta: 7,
      compatibility: 0.95,
    ),
    _SubstitutionRule(
      fromKey: 'ground_turkey',
      toKey: 'chicken_breast',
      toName: 'Finely Diced Chicken Breast',
      ratioText: '1:1 by weight',
      note: 'Similar lean macro profile; dice small for quick browning.',
      caloriesDelta: -15,
      proteinDelta: 4,
      carbsDelta: 0,
      fatDelta: -3,
      compatibility: 0.90,
    ),
    _SubstitutionRule(
      fromKey: 'ground_beef',
      toKey: 'ground_turkey',
      toName: 'Ground Turkey',
      ratioText: '1:1 by weight',
      note: 'Leaner protein with less saturated fat; boost umami with soy sauce.',
      caloriesDelta: -65,
      proteinDelta: 2,
      carbsDelta: 0,
      fatDelta: -8,
      compatibility: 0.92,
    ),
    _SubstitutionRule(
      fromKey: 'salmon',
      toKey: 'chicken_breast',
      toName: 'Chicken Breast',
      ratioText: '1:1 by weight',
      note: 'High-protein swap when fish is out of stock; add 1 tsp olive oil.',
      caloriesDelta: -45,
      proteinDelta: 6,
      carbsDelta: 0,
      fatDelta: -7,
      compatibility: 0.84,
    ),
    _SubstitutionRule(
      fromKey: 'tofu',
      toKey: 'chickpeas',
      toName: 'Chickpeas',
      ratioText: '1 cup chickpeas per 6 oz tofu',
      note: 'Plant-based protein with extra fiber; roast or simmer directly.',
      caloriesDelta: 35,
      proteinDelta: -2,
      carbsDelta: 18,
      fatDelta: -4,
      compatibility: 0.87,
    ),
    _SubstitutionRule(
      fromKey: 'black_beans',
      toKey: 'chickpeas',
      toName: 'Chickpeas',
      ratioText: '1:1 drained & rinsed',
      note: 'Comparable plant protein and fiber with a slightly nuttier bite.',
      caloriesDelta: 15,
      proteinDelta: 0,
      carbsDelta: 2,
      fatDelta: 1,
      compatibility: 0.93,
    ),
    _SubstitutionRule(
      fromKey: 'lentils',
      toKey: 'chickpeas',
      toName: 'Chickpeas (lightly mashed)',
      ratioText: '1.5 cups cooked chickpeas per 1 cup dry lentils',
      note: 'Lightly mash a third of the chickpeas to thicken stews.',
      caloriesDelta: 20,
      proteinDelta: -2,
      carbsDelta: 3,
      fatDelta: 2,
      compatibility: 0.86,
    ),
    _SubstitutionRule(
      fromKey: 'egg_whites',
      toKey: 'eggs',
      toName: 'Whole Eggs',
      ratioText: '2 whole eggs per 1/2 cup egg whites',
      note: 'Richer flavor and extra micronutrients (choline, vitamin D).',
      caloriesDelta: 75,
      proteinDelta: -1,
      carbsDelta: 0,
      fatDelta: 9,
      compatibility: 0.92,
    ),
    _SubstitutionRule(
      fromKey: 'tuna',
      toKey: 'chicken_breast',
      toName: 'Shredded Chicken Breast',
      ratioText: '1:1 by weight',
      note: 'Great in salads, melts, and grain bowls with similar lean protein.',
      caloriesDelta: 15,
      proteinDelta: 1,
      carbsDelta: 0,
      fatDelta: 1,
      compatibility: 0.91,
    ),

    // Grains & Carbs
    _SubstitutionRule(
      fromKey: 'quinoa',
      toKey: 'rice',
      toName: 'Jasmine Rice',
      ratioText: '1:1 cooked',
      note: 'Classic grain base; slightly lower protein/fiber than quinoa.',
      caloriesDelta: 10,
      proteinDelta: -3,
      carbsDelta: 6,
      fatDelta: -2,
      compatibility: 0.94,
    ),
    _SubstitutionRule(
      fromKey: 'rice',
      toKey: 'quinoa',
      toName: 'Quinoa',
      ratioText: '1:1 cooked',
      note: 'Boosts complete plant protein and dietary fiber.',
      caloriesDelta: -10,
      proteinDelta: 3,
      carbsDelta: -6,
      fatDelta: 2,
      compatibility: 0.94,
    ),
    _SubstitutionRule(
      fromKey: 'tortilla',
      toKey: 'whole_wheat_bread',
      toName: 'Whole Grain Bread',
      ratioText: '2 slices per large wrap',
      note: 'Turns wraps or quesadillas into crisp toasted sandwiches.',
      caloriesDelta: 15,
      proteinDelta: 2,
      carbsDelta: 2,
      fatDelta: -1,
      compatibility: 0.88,
    ),
    _SubstitutionRule(
      fromKey: 'pasta',
      toKey: 'rice',
      toName: 'Jasmine Rice',
      ratioText: '1 cup cooked rice per 2 oz dry pasta',
      note: 'Serve the sauce over warm rice for an easy bowl conversion.',
      caloriesDelta: -10,
      proteinDelta: -3,
      carbsDelta: 2,
      fatDelta: -1,
      compatibility: 0.84,
    ),

    // Produce & Aromatics
    _SubstitutionRule(
      fromKey: 'kale',
      toKey: 'spinach',
      toName: 'Baby Spinach',
      ratioText: '1:1 (add at the very end)',
      note: 'Wilts faster and milder than kale; stir in off heat.',
      caloriesDelta: -10,
      proteinDelta: 0,
      carbsDelta: -2,
      fatDelta: 0,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'spinach',
      toKey: 'kale',
      toName: 'Kale',
      ratioText: '1:1 chopped (simmer 2 min longer)',
      note: 'Sturdier green rich in vitamin K and C.',
      caloriesDelta: 10,
      proteinDelta: 0,
      carbsDelta: 2,
      fatDelta: 0,
      compatibility: 0.95,
    ),
    _SubstitutionRule(
      fromKey: 'broccoli',
      toKey: 'spinach',
      toName: 'Baby Spinach',
      ratioText: '2 cups raw spinach per 1 cup broccoli',
      note: 'Fast-cooking green swap for bowls, omelets, and stir-fries.',
      caloriesDelta: -15,
      proteinDelta: 0,
      carbsDelta: -3,
      fatDelta: 0,
      compatibility: 0.85,
    ),
    _SubstitutionRule(
      fromKey: 'lime',
      toKey: 'lemon',
      toName: 'Lemon',
      ratioText: '1:1 juice and zest',
      note: 'Bright acidic balance with virtually identical nutrition.',
      caloriesDelta: 0,
      proteinDelta: 0,
      carbsDelta: 0,
      fatDelta: 0,
      compatibility: 0.97,
    ),
    _SubstitutionRule(
      fromKey: 'lemon',
      toKey: 'lime',
      toName: 'Lime',
      ratioText: '1:1 juice and zest',
      note: 'Crisp citrus acidity; pairs especially well with bowls and fish.',
      caloriesDelta: 0,
      proteinDelta: 0,
      carbsDelta: 0,
      fatDelta: 0,
      compatibility: 0.97,
    ),
    _SubstitutionRule(
      fromKey: 'strawberries',
      toKey: 'blueberries',
      toName: 'Blueberries',
      ratioText: '1:1 swap',
      note: 'Great antioxidant-rich berry swap for oats, parfaits, and smoothies.',
      caloriesDelta: 15,
      proteinDelta: 0,
      carbsDelta: 4,
      fatDelta: 0,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'blueberries',
      toKey: 'banana',
      toName: 'Sliced Banana',
      ratioText: '1/2 banana per 1/2 cup berries',
      note: 'Naturally sweeter and adds potassium.',
      caloriesDelta: 15,
      proteinDelta: 0,
      carbsDelta: 4,
      fatDelta: 0,
      compatibility: 0.88,
    ),
    _SubstitutionRule(
      fromKey: 'bell_pepper',
      toKey: 'carrot',
      toName: 'Thinly Sliced Carrots',
      ratioText: '1:1 thinly sliced',
      note: 'Adds sweet crunch and beta-carotene in stir-fries and stews.',
      caloriesDelta: 5,
      proteinDelta: 0,
      carbsDelta: 2,
      fatDelta: 0,
      compatibility: 0.84,
    ),
    _SubstitutionRule(
      fromKey: 'sweet_potato',
      toKey: 'carrot',
      toName: 'Roasted Carrots',
      ratioText: '1.5 cups carrots per 1 medium sweet potato',
      note: 'Lower carb root vegetable with similar roasted sweetness.',
      caloriesDelta: -45,
      proteinDelta: -1,
      carbsDelta: -10,
      fatDelta: 0,
      compatibility: 0.82,
    ),
    _SubstitutionRule(
      fromKey: 'cucumber',
      toKey: 'tomato',
      toName: 'Diced Tomatoes',
      ratioText: '1:1 diced',
      note: 'Fresh juicy crunch for salads and grain bowls.',
      caloriesDelta: 5,
      proteinDelta: 0,
      carbsDelta: 1,
      fatDelta: 0,
      compatibility: 0.83,
    ),

    // Nut Butters, Sweeteners, Broths
    _SubstitutionRule(
      fromKey: 'almond_butter',
      toKey: 'peanut_butter',
      toName: 'Peanut Butter',
      ratioText: '1:1 swap',
      note: 'Slightly higher protein and richer roasted flavor.',
      caloriesDelta: -5,
      proteinDelta: 1,
      carbsDelta: 0,
      fatDelta: -1,
      compatibility: 0.98,
    ),
    _SubstitutionRule(
      fromKey: 'peanut_butter',
      toKey: 'almond_butter',
      toName: 'Almond Butter',
      ratioText: '1:1 swap',
      note: 'Subtle nutty sweetness with extra vitamin E.',
      caloriesDelta: 5,
      proteinDelta: -1,
      carbsDelta: 0,
      fatDelta: 1,
      compatibility: 0.98,
    ),
    _SubstitutionRule(
      fromKey: 'maple_syrup',
      toKey: 'honey',
      toName: 'Honey',
      ratioText: '1:1 swap',
      note: 'Floral natural sweetener with nearly identical carbs.',
      caloriesDelta: 10,
      proteinDelta: 0,
      carbsDelta: 3,
      fatDelta: 0,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'honey',
      toKey: 'maple_syrup',
      toName: 'Maple Syrup',
      ratioText: '1:1 swap',
      note: 'Plant-based sweetener with warm caramel notes.',
      caloriesDelta: -10,
      proteinDelta: 0,
      carbsDelta: -3,
      fatDelta: 0,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'vegetable_broth',
      toKey: 'chicken_broth',
      toName: 'Chicken Broth',
      ratioText: '1:1 swap',
      note: 'Adds savory body and a small protein boost (non-vegetarian).',
      caloriesDelta: 10,
      proteinDelta: 2,
      carbsDelta: -1,
      fatDelta: 0,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'chicken_broth',
      toKey: 'vegetable_broth',
      toName: 'Vegetable Broth',
      ratioText: '1:1 swap',
      note: 'Great plant-based base for stews, soups, and grains.',
      caloriesDelta: -10,
      proteinDelta: -2,
      carbsDelta: 1,
      fatDelta: 0,
      compatibility: 0.96,
    ),
  ];

  /// Returns ranked substitution options for [ingredientKey], putting options
  /// currently available in the user's non-expired pantry (and expiring soon!) first.
  static List<SubstitutionOption> findSubstitutions({
    required String ingredientKey,
    required List<PantryItem> pantry,
    DateTime? now,
  }) {
    final activePantry = <String, PantryItem>{};
    for (final item in pantry) {
      if (!item.isExpired(now) && item.quantity > 0) {
        final existing = activePantry[item.ingredientKey];
        if (existing == null ||
            item.expirationDate.isBefore(existing.expirationDate)) {
          activePantry[item.ingredientKey] = item;
        }
      }
    }

    final matches = _rules
        .where((r) => r.fromKey == ingredientKey)
        .map((rule) {
          final pantryMatch = activePantry[rule.toKey];
          return SubstitutionOption(
            originalKey: rule.fromKey,
            substituteKey: rule.toKey,
            substituteName: rule.toName,
            ratioText: rule.ratioText,
            culinaryNote: rule.note,
            caloriesDelta: rule.caloriesDelta,
            proteinDelta: rule.proteinDelta,
            carbsDelta: rule.carbsDelta,
            fatDelta: rule.fatDelta,
            compatibilityScore: rule.compatibility,
            inPantry: pantryMatch != null,
            expiringSoon: pantryMatch?.isExpiringSoon(now) ?? false,
          );
        })
        .toList();

    matches.sort((a, b) {
      if (a.inPantry != b.inPantry) return a.inPantry ? -1 : 1;
      if (a.expiringSoon != b.expiringSoon) return a.expiringSoon ? -1 : 1;
      return b.compatibilityScore.compareTo(a.compatibilityScore);
    });

    return matches;
  }

  /// Picks the single best in-pantry substitution for a missing ingredient, if available.
  static SubstitutionOption? bestInPantrySubstitution({
    required String ingredientKey,
    required List<PantryItem> pantry,
    DateTime? now,
  }) {
    final options = findSubstitutions(
      ingredientKey: ingredientKey,
      pantry: pantry,
      now: now,
    );
    for (final option in options) {
      if (option.inPantry) return option;
    }
    return null;
  }
}
