import '../models/models.dart';
import 'ingredient_catalog.dart';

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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      note: 'High-protein substitution when fish is out of stock; add 1 tsp olive oil.',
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
      note: 'Fast-cooking green substitution for bowls, omelets, and stir-fries.',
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
      ratioText: '1:1 substitution',
      note: 'Great antioxidant-rich berry substitution for oats, parfaits, and smoothies.',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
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
      ratioText: '1:1 substitution',
      note: 'Great plant-based base for stews, soups, and grains.',
      caloriesDelta: -10,
      proteinDelta: -2,
      carbsDelta: 1,
      fatDelta: 0,
      compatibility: 0.96,
    ),
    // Expanded Everyday Staple Swaps
    _SubstitutionRule(
      fromKey: 'sourdough_bread',
      toKey: 'whole_wheat_bread',
      toName: 'Whole Grain Bread',
      ratioText: '1:1 slices',
      note: 'Higher dietary fiber and whole-grain nutrition for toast & croutons.',
      caloriesDelta: -10,
      proteinDelta: 1,
      carbsDelta: -3,
      fatDelta: 0,
      compatibility: 0.95,
    ),
    _SubstitutionRule(
      fromKey: 'whole_wheat_bread',
      toKey: 'sourdough_bread',
      toName: 'Sourdough Bread',
      ratioText: '1:1 slices',
      note: 'Crisper crust and tangy artisan flavor.',
      caloriesDelta: 10,
      proteinDelta: -1,
      carbsDelta: 3,
      fatDelta: 0,
      compatibility: 0.95,
    ),
    _SubstitutionRule(
      fromKey: 'brown_rice',
      toKey: 'rice',
      toName: 'Jasmine Rice',
      ratioText: '1:1 cooked (cooks faster)',
      note: 'Softer, fragrant grain with faster stovetop cook time.',
      caloriesDelta: 0,
      proteinDelta: 0,
      carbsDelta: 2,
      fatDelta: -1,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'rice',
      toKey: 'brown_rice',
      toName: 'Brown Rice',
      ratioText: '1:1 cooked',
      note: 'Whole-grain substitution adding extra fiber and nutty bite.',
      caloriesDelta: 0,
      proteinDelta: 0,
      carbsDelta: -2,
      fatDelta: 1,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'oat_milk',
      toKey: 'almond_milk',
      toName: 'Almond Milk (Unsweetened)',
      ratioText: '1:1 substitution',
      note: 'Lower calorie and lower carb dairy-free milk substitution.',
      caloriesDelta: -35,
      proteinDelta: 0,
      carbsDelta: -6,
      fatDelta: -1,
      compatibility: 0.95,
    ),
    _SubstitutionRule(
      fromKey: 'milk',
      toKey: 'oat_milk',
      toName: 'Oat Milk',
      ratioText: '1:1 substitution',
      note: 'Creamy dairy-free substitution great in oats, coffee, and pancakes.',
      caloriesDelta: 0,
      proteinDelta: -2,
      carbsDelta: 2,
      fatDelta: 0,
      compatibility: 0.93,
    ),
    _SubstitutionRule(
      fromKey: 'mozzarella',
      toKey: 'cheddar',
      toName: 'Cheddar Cheese',
      ratioText: '1:1 shredded',
      note: 'Sharper flavor with great melt.',
      caloriesDelta: 40,
      proteinDelta: 0,
      carbsDelta: 0,
      fatDelta: 5,
      compatibility: 0.88,
    ),
    _SubstitutionRule(
      fromKey: 'cheddar',
      toKey: 'mozzarella',
      toName: 'Part-Skim Mozzarella',
      ratioText: '1:1 shredded',
      note: 'Lighter, lower-fat stretchy melt with higher protein per calorie.',
      caloriesDelta: -40,
      proteinDelta: 1,
      carbsDelta: 0,
      fatDelta: -5,
      compatibility: 0.90,
    ),
    _SubstitutionRule(
      fromKey: 'russet_potato',
      toKey: 'sweet_potato',
      toName: 'Sweet Potato',
      ratioText: '1:1 by weight',
      note: 'Adds natural sweetness, beta-carotene, and extra fiber.',
      caloriesDelta: 10,
      proteinDelta: -1,
      carbsDelta: 3,
      fatDelta: 0,
      compatibility: 0.91,
    ),
    _SubstitutionRule(
      fromKey: 'sweet_potato',
      toKey: 'russet_potato',
      toName: 'Russet Potato',
      ratioText: '1:1 by weight',
      note: 'Crisps up even better in the oven or air fryer.',
      caloriesDelta: -10,
      proteinDelta: 1,
      carbsDelta: -3,
      fatDelta: 0,
      compatibility: 0.91,
    ),
    _SubstitutionRule(
      fromKey: 'romaine_lettuce',
      toKey: 'spinach',
      toName: 'Baby Spinach',
      ratioText: '1:1 greens',
      note: 'Iron-rich tender leaf substitution for salads and wraps.',
      caloriesDelta: 5,
      proteinDelta: 1,
      carbsDelta: 0,
      fatDelta: 0,
      compatibility: 0.92,
    ),
    _SubstitutionRule(
      fromKey: 'romaine_lettuce',
      toKey: 'kale',
      toName: 'Massaged Kale',
      ratioText: '1:1 thinly ribboned',
      note: 'Classic hearty upgrade for Caesar salads; massage with olive oil.',
      caloriesDelta: 10,
      proteinDelta: 1,
      carbsDelta: 1,
      fatDelta: 1,
      compatibility: 0.94,
    ),
    _SubstitutionRule(
      fromKey: 'red_onion',
      toKey: 'onion',
      toName: 'Yellow Onion',
      ratioText: '1:1 substitution',
      note: 'Milder and sweeter when sautéed; nearly identical nutrition.',
      caloriesDelta: 0,
      proteinDelta: 0,
      carbsDelta: 0,
      fatDelta: 0,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'onion',
      toKey: 'red_onion',
      toName: 'Red Onion',
      ratioText: '1:1 substitution',
      note: 'Vibrant color and crisp bite in salads, tacos, and bowls.',
      caloriesDelta: 0,
      proteinDelta: 0,
      carbsDelta: 0,
      fatDelta: 0,
      compatibility: 0.96,
    ),
    _SubstitutionRule(
      fromKey: 'cod',
      toKey: 'salmon',
      toName: 'Salmon Fillet',
      ratioText: '1:1 by weight',
      note: 'Richer omega-3 fatty acids with similar flaky cook time.',
      caloriesDelta: 120,
      proteinDelta: 3,
      carbsDelta: 0,
      fatDelta: 12,
      compatibility: 0.90,
    ),
    _SubstitutionRule(
      fromKey: 'pork_tenderloin',
      toKey: 'chicken_breast',
      toName: 'Chicken Breast',
      ratioText: '1:1 by weight',
      note: 'Nearly identical lean high-protein macro profile.',
      caloriesDelta: 10,
      proteinDelta: 2,
      carbsDelta: 0,
      fatDelta: 0,
      compatibility: 0.94,
    ),
    _SubstitutionRule(
      fromKey: 'chia_seeds',
      toKey: 'flax_seeds',
      toName: 'Ground Flaxseed',
      ratioText: '1:1 substitution',
      note: 'Comparable omega-3 and fiber boost for oats and smoothies.',
      caloriesDelta: 5,
      proteinDelta: 0,
      carbsDelta: -1,
      fatDelta: 1,
      compatibility: 0.95,
    ),
    _SubstitutionRule(
      fromKey: 'walnuts',
      toKey: 'almonds',
      toName: 'Almonds',
      ratioText: '1:1 substitution',
      note: 'Higher protein and vitamin E with crisp crunch.',
      caloriesDelta: -20,
      proteinDelta: 2,
      carbsDelta: 2,
      fatDelta: -4,
      compatibility: 0.94,
    ),
    _SubstitutionRule(
      fromKey: 'almonds',
      toKey: 'pumpkin_seeds',
      toName: 'Pumpkin Seeds (Pepitas)',
      ratioText: '1:1 nut-free substitution',
      note: 'Nut-free crunch packing extra protein, iron, and magnesium.',
      caloriesDelta: -5,
      proteinDelta: 3,
      carbsDelta: -3,
      fatDelta: 0,
      compatibility: 0.93,
    ),
    _SubstitutionRule(
      fromKey: 'tahini',
      toKey: 'peanut_butter',
      toName: 'Peanut Butter',
      ratioText: '1:1 substitution',
      note: 'Creamy nut-butter substitute for dressings and sauces.',
      caloriesDelta: 0,
      proteinDelta: 1,
      carbsDelta: 0,
      fatDelta: 0,
      compatibility: 0.87,
    ),
    _SubstitutionRule(
      fromKey: 'balsamic_vinegar',
      toKey: 'apple_cider_vinegar',
      toName: 'Apple Cider Vinegar',
      ratioText: '1:1 (add 1/2 tsp honey for sweetness)',
      note: 'Bright tangy acidity with fewer carbs.',
      caloriesDelta: -10,
      proteinDelta: 0,
      carbsDelta: -2,
      fatDelta: 0,
      compatibility: 0.90,
    ),
  ];

  /// High-frequency culinary swap pairs across the expanded 300-ingredient catalog.
  /// Macro deltas are computed dynamically from IngredientCatalog profiles ONLY when
  /// evaluating or applying substitutions (never during recipe import).
  static const Map<String, List<(String, String, String)>> _catalogSwapPairs = {
    'heavy_cream': [
      ('half_and_half', '1:1 substitution', 'Lighter richness with less saturated fat.'),
      ('coconut_cream', '1:1 dairy-free', 'Silky dairy-free richness for sauces and soups.'),
      ('greek_yogurt', '1:1 (off heat)', 'Higher protein and lower fat; stir in off heat.'),
    ],
    'half_and_half': [
      ('milk', '1:1 + 1 tsp butter', 'Lighter everyday substitution.'),
      ('heavy_cream', '1:1 diluted with milk', 'Richer creaminess.'),
    ],
    'buttermilk': [
      ('milk', '1 cup + 1 tbsp lemon/vinegar', 'Classic 5-minute homemade buttermilk substitution.'),
      ('greek_yogurt', '3/4 cup thinned with milk', 'Tangy baking & marinade substitute.'),
    ],
    'shallot': [
      ('red_onion', '1:1 finely minced', 'Mild sweet onion bite with a hint of garlic.'),
      ('onion', '1:1 + pinch of garlic', 'Great cooked aromatic base.'),
    ],
    'green_onion': [
      ('chives', '1:1 garnish', 'Fresh mild onion finish.'),
      ('shallot', '1:2 thinly sliced', 'Sweeter allium flavor for sautés.'),
    ],
    'cilantro': [
      ('parsley', '1:1 + squeeze of lime', 'Fresh herbal brightness for cilantro-free dishes.'),
      ('fresh_mint', '1:2 bright accent', 'Lively herbal note in bowls and salsas.'),
    ],
    'parsley': [
      ('cilantro', '1:1 substitution', 'Bright fresh green finish.'),
      ('fresh_basil', '1:1 substitution', 'Aromatic herbal lift in Italian dishes.'),
    ],
    'fresh_basil': [
      ('parsley', '1:1 substitution', 'Fresh green finish when basil is out.'),
      ('spinach', '1:1 + pinch oregano', 'Works great in pestos and warm pastas.'),
    ],
    'lemon_juice': [
      ('lime_juice', '1:1 substitution', 'Bright citrus acidity.'),
      ('white_wine_vinegar', '1:2 substitution', 'Crisp acidity for dressings and sauces.'),
    ],
    'lime_juice': [
      ('lemon_juice', '1:1 substitution', 'Bright citrus acidity.'),
      ('apple_cider_vinegar', '1:2 substitution', 'Tangy acid kick for marinades.'),
    ],
    'cherry_tomatoes': [
      ('tomato', '1:1 diced', 'Same juicy sweetness in salads or roasts.'),
      ('sun_dried_tomatoes', '1:3 chopped', 'Concentrated savory tomato depth.'),
    ],
    'yukon_potato': [
      ('russet_potato', '1:1 substitution', 'Fluffier potato texture.'),
      ('sweet_potato', '1:1 substitution', 'Extra fiber and gentle sweetness.'),
    ],
    'butternut_squash': [
      ('sweet_potato', '1:1 cubed', 'Nearly identical roast time and sweetness.'),
      ('carrot', '1:1 for soups', 'Naturally sweet velvety purée.'),
    ],
    'cabbage': [
      ('red_cabbage', '1:1 substitution', 'Extra crunch and antioxidants.'),
      ('bok_choy', '1:1 in stir-fries', 'Tender crisp leaves and stalks.'),
    ],
    'bok_choy': [
      ('spinach', '1:1 substitution', 'Quick-wilting stir-fry green.'),
      ('cabbage', '1:1 shredded', 'Crisp wok-friendly crunch.'),
    ],
    'white_beans': [
      ('chickpeas', '1:1 substitution', 'Creamy hearty legume substitution.'),
      ('pinto_beans', '1:1 substitution', 'Velvety texture in soups and stews.'),
    ],
    'pinto_beans': [
      ('black_beans', '1:1 substitution', 'Great in tacos, chilis, and bowls.'),
      ('kidney_beans', '1:1 substitution', 'Hearty chili & stew bean.'),
    ],
    'pecans': [
      ('walnuts', '1:1 substitution', 'Rich toasted crunch with omega-3s.'),
      ('almonds', '1:1 chopped', 'Crisp neutral nut crunch.'),
    ],
    'cashews': [
      ('almonds', '1:1 substitution', 'Crisp nut substitution or soaked for creamy sauces.'),
      ('peanuts', '1:1 in stir-fries', 'Savory crunchy stir-fry topping.'),
    ],
    'pine_nuts': [
      ('walnuts', '1:1 toasted', 'Classic budget-friendly pesto substitution.'),
      ('sunflower_seeds', '1:1 toasted', 'Nut-free buttery crunch.'),
    ],
    'sesame_oil': [
      ('olive_oil', '1:1 + toasted sesame seeds', 'Clean everyday cooking oil substitution.'),
      ('avocado_oil', '1:1 high-heat', 'Neutral high-heat stir-fry oil.'),
    ],
    'vegetable_oil': [
      ('avocado_oil', '1:1 substitution', 'Neutral high-smoke-point cooking oil.'),
      ('olive_oil', '1:1 substitution', 'Heart-healthy sauté & roasting oil.'),
    ],
    'red_wine_vinegar': [
      ('apple_cider_vinegar', '1:1 substitution', 'Balanced tangy vinaigrette acid.'),
      ('balsamic_vinegar', '1:1 substitution', 'Slightly sweeter rich acidity.'),
    ],
    'white_wine_vinegar': [
      ('apple_cider_vinegar', '1:1 substitution', 'Clean tangy dressing acid.'),
      ('rice_vinegar', '1:1 substitution', 'Mild crisp acidity.'),
    ],
    'rice_vinegar': [
      ('apple_cider_vinegar', '1:1 + pinch sugar', 'Mild tangy dressing acid.'),
      ('white_wine_vinegar', '1:1 substitution', 'Crisp light acidity.'),
    ],
    'white_wine': [
      ('chicken_broth', '1:1 + 1 tsp lemon', 'Alcohol-free savory deglazing substitution.'),
      ('vegetable_broth', '1:1 + 1 tsp vinegar', 'Alcohol-free plant-based substitution.'),
    ],
    'red_wine': [
      ('beef_broth', '1:1 + 1 tsp balsamic', 'Alcohol-free rich braising substitution.'),
      ('vegetable_broth', '1:1 + 1 tsp balsamic', 'Alcohol-free plant-based substitution.'),
    ],
    'fish_sauce': [
      ('soy_sauce', '1:1 + squeeze of lime', 'Deep umami salinity without seafood.'),
      ('worcestershire_sauce', '1:1 substitution', 'Fermented savory umami depth.'),
    ],
    'tamari': [
      ('soy_sauce', '1:1 substitution', 'Nearly identical savory umami.'),
    ],
    'gochujang': [
      ('sriracha', '1:1 + 1 tsp miso/honey', 'Spicy sweet-savory kick.'),
      ('miso_paste', '1:1 + red pepper flakes', 'Fermented umami heat.'),
    ],
    'miso_paste': [
      ('soy_sauce', '1:1 substitution', 'Savory fermented umami base.'),
      ('tahini', '1:1 + pinch salt', 'Creamy rich soup/dressing body.'),
    ],
    'mayonnaise': [
      ('greek_yogurt', '1:1 substitution', 'Higher protein, dramatically fewer calories.'),
      ('sour_cream', '1:1 substitution', 'Tangy creamy base for dips and slaws.'),
    ],
    'creme_fraiche': [
      ('sour_cream', '1:1 substitution', 'Tangy velvety spoon-over.'),
      ('greek_yogurt', '1:1 substitution', 'High-protein lighter substitution.'),
    ],
    'mascarpone': [
      ('cream_cheese', '1:1 + 1 tbsp cream', 'Rich creamy texture for desserts & sauces.'),
      ('ricotta', '1:1 whipped smooth', 'Lighter Italian cheese substitution.'),
    ],
    'goat_cheese': [
      ('feta', '1:1 crumbled', 'Tangy salty crumble for salads & bowls.'),
      ('cream_cheese', '1:1 creamy', 'Smooth tangy spread.'),
    ],
    'gruyere': [
      ('cheddar', '1:1 shredded', 'Rich nutty melt for gratins and sandwiches.'),
      ('mozzarella', '1:1 + parmesan', 'Smooth melt with savory depth.'),
    ],
    'bacon': [
      ('turkey_bacon', '1:1 substitution', 'Smoky crunch with far less saturated fat.'),
      ('prosciutto', '1:1 crisped', 'Lean savory crisp topping.'),
    ],
    'italian_sausage': [
      ('ground_turkey', '1:1 + fennel & paprika', 'Lean high-protein sausage alternative.'),
      ('ground_pork', '1:1 + Italian seasoning', 'Custom-seasoned fresh substitution.'),
    ],
    'panko': [
      ('oats', '1:1 pulsed fine', 'Whole-grain crunchy binder.'),
      ('almond_flour', '1:1 low-carb', 'Gluten-free nutty crust.'),
    ],
    'sugar': [
      ('brown_sugar', '1:1 substitution', 'Adds warm caramel depth.'),
      ('maple_syrup', '3/4:1 (reduce liquid slightly)', 'Natural liquid sweetener.'),
      ('honey', '3/4:1 substitution', 'Floral natural sweetness.'),
    ],
    'brown_sugar': [
      ('sugar', '1:1 + 1 tsp molasses/maple', 'Quick pantry replacement.'),
      ('maple_syrup', '3/4:1 substitution', 'Warm caramel-like sweetness.'),
    ],
    'arborio_rice': [
      ('rice', '1:1 substitution', 'Everyday rice substitute.'),
      ('orzo', '1:1 risotto-style', 'Creamy quick-cooking alternative.'),
    ],
    'couscous': [
      ('quinoa', '1:1 cooked', 'Higher protein gluten-free grain.'),
      ('orzo', '1:1 cooked', 'Tender pasta pearls.'),
    ],
    'farro': [
      ('brown_rice', '1:1 substitution', 'Chewy nutty whole grain.'),
      ('quinoa', '1:1 substitution', 'Faster-cooking protein-rich grain.'),
    ],
    'orzo': [
      ('pasta', '1:1 small shape', 'Same tender semolina texture.'),
      ('rice', '1:1 substitution', 'Gluten-free bowl base.'),
    ],
    'bone_broth': [
      ('chicken_broth', '1:1 substitution', 'Light everyday savory stock.'),
      ('vegetable_broth', '1:1 plant-based', 'Plant-based stock alternative.'),
    ],
    'coconut_cream': [
      ('coconut_milk', '1:1 (use thick top)', 'Lighter coconut richness.'),
      ('heavy_cream', '1:1 dairy substitution', 'Rich velvety creaminess.'),
    ],
    'ginger': [
      ('ground_ginger', '1/4 tsp per 1 tbsp fresh', 'Concentrated warm spice substitute.'),
    ],
    'ground_ginger': [
      ('ginger', '1 tbsp fresh per 1/4 tsp', 'Bright zesty fresh aroma.'),
    ],
  };

  /// Culinary cooking-role clusters ordered by proximity so virtually every
  /// ingredient in the 534-item library surfaces 1–5 practical cooking swaps,
  /// ranked strictly from most similar at the top to least similar at the bottom.
  static const List<({String ratio, String note, List<String> members})>
      _culinaryClusters = [
    // --- Dairy & Cheeses ---
    (
      ratio: '1:1 substitution',
      note: 'Similar melting cheese role for sauces, bakes, and sandwiches.',
      members: [
        'cheddar', 'colby_jack', 'monterey_jack', 'gouda', 'gruyere',
        'swiss_cheese', 'fontina', 'provolone', 'pepper_jack', 'mozzarella',
        'oaxaca_cheese', 'american_cheese',
      ],
    ),
    (
      ratio: '1:1 crumbled',
      note: 'Tangy, crumbly finishing cheese for salads, bowls, and pastas.',
      members: ['feta', 'goat_cheese', 'queso_fresco', 'ricotta_salata', 'blue_cheese', 'halloumi', 'paneer'],
    ),
    (
      ratio: '1:1 finely grated',
      note: 'Aged savory grating cheese for pastas, risottos, and dressings.',
      members: ['parmesan', 'pecorino', 'manchego', 'gruyere', 'cheddar'],
    ),
    (
      ratio: '1:1 creamy substitution',
      note: 'Rich cultured dairy for dips, soups, sauces, and toppings.',
      members: ['sour_cream', 'creme_fraiche', 'greek_yogurt', 'labneh', 'kefir', 'cottage_cheese', 'ricotta', 'cream_cheese', 'mascarpone', 'neufchatel', 'burrata'],
    ),
    (
      ratio: '1:1 liquid substitution',
      note: 'Interchangeable milk or cream base for baking, oats, and sauces.',
      members: ['milk', 'whole_milk', 'goat_milk', 'half_and_half', 'heavy_cream', 'buttermilk', 'evaporated_milk', 'oat_milk', 'soy_milk', 'almond_milk', 'rice_milk', 'coconut_milk', 'coconut_cream', 'cashew_cream'],
    ),

    // --- Fats & Oils ---
    (
      ratio: '1:1 substitution',
      note: 'Everyday cooking fat with compatible sauté, roast, or baking role.',
      members: ['olive_oil', 'avocado_oil', 'grapeseed_oil', 'vegetable_oil', 'peanut_oil', 'butter', 'ghee', 'vegan_butter', 'coconut_oil', 'duck_fat'],
    ),
    (
      ratio: '1:1 finishing drizzle',
      note: 'Aromatic finishing oil for dressings, bowls, and stir-fries.',
      members: ['sesame_oil', 'walnut_oil', 'olive_oil', 'avocado_oil'],
    ),

    // --- Proteins (Poultry, Meats, Seafood, Plant) ---
    (
      ratio: '1:1 substitution',
      note: 'Similar poultry cooking cut for roasting, pan-searing, or stewing.',
      members: ['chicken_breast', 'chicken_tenders', 'turkey_breast', 'chicken_thigh', 'chicken_drumsticks', 'cornish_hen', 'duck_breast', 'pork_tenderloin'],
    ),
    (
      ratio: '1:1 ground protein',
      note: 'Interchangeable ground meat or plant protein for tacos, sauces, and skillets.',
      members: ['ground_beef', 'bison', 'ground_turkey', 'ground_chicken', 'ground_pork', 'ground_veal', 'lamb', 'tvp', 'lentils'],
    ),
    (
      ratio: '1:1 searing cut',
      note: 'High-heat searing or grilling steak cut.',
      members: ['sirloin_steak', 'ribeye_steak', 'flank_steak', 'beef_tenderloin', 'pork_chop', 'lamb'],
    ),
    (
      ratio: '1:1 braising cut',
      note: 'Slow-braising meat ideal for stews, roasts, and pulled dishes.',
      members: ['beef_chuck', 'beef_brisket', 'pork_shoulder', 'pork_belly', 'lamb', 'chicken_thigh'],
    ),
    (
      ratio: '1:1 savory pork/sausage',
      note: 'Savory cured or seasoned protein for pastas, scrambles, and soups.',
      members: ['bacon', 'turkey_bacon', 'canadian_bacon', 'prosciutto', 'italian_sausage', 'breakfast_sausage', 'chorizo', 'andouille_sausage', 'bratwurst', 'pepperoni', 'corned_beef', 'deli_roast_beef'],
    ),
    (
      ratio: '1:1 fillet substitution',
      note: 'Flaky white fish fillet with similar bake, pan-sear, or taco cook time.',
      members: ['cod', 'halibut', 'sea_bass', 'red_snapper', 'tilapia', 'catfish', 'flounder', 'swordfish'],
    ),
    (
      ratio: '1:1 oily fish substitution',
      note: 'Rich omega-3 fish for roasting, bowls, or salads.',
      members: ['salmon', 'trout', 'mackerel', 'smoked_salmon', 'canned_salmon', 'tuna', 'sardines'],
    ),
    (
      ratio: '1:1 seafood substitution',
      note: 'Quick-cooking shellfish for pastas, curries, and sautés.',
      members: ['shrimp', 'prawn', 'scallops', 'lobster', 'crab', 'crawfish', 'clams', 'mussels', 'calamari', 'oysters', 'octopus'],
    ),
    (
      ratio: '1:1 plant protein',
      note: 'Hearty plant-based protein for stir-fries, bowls, and curries.',
      members: ['tofu', 'tempeh', 'seitan', 'edamame', 'tvp', 'chickpeas', 'lentils', 'paneer'],
    ),

    // --- Leafy Greens & Herbs ---
    (
      ratio: '1:1 substitution',
      note: 'Tender cooking green that wilts cleanly into soups, pastas, and sautés.',
      members: ['spinach', 'swiss_chard', 'kale', 'bok_choy', 'collard_greens', 'arugula'],
    ),
    (
      ratio: '1:1 salad base',
      note: 'Crisp fresh salad green with similar raw crunch.',
      members: ['romaine_lettuce', 'butter_lettuce', 'iceberg_lettuce', 'arugula', 'radicchio', 'spinach', 'microgreens'],
    ),
    (
      ratio: '1:1 fresh herb',
      note: 'Bright tender culinary herb for garnishing, dressings, and sauces.',
      members: ['parsley', 'cilantro', 'fresh_basil', 'thai_basil', 'fresh_mint', 'fresh_dill', 'fresh_tarragon', 'chives'],
    ),
    (
      ratio: '1:1 woody herb',
      note: 'Aromatic woody herb for roasting, braising, and pan sauces.',
      members: ['fresh_thyme', 'fresh_rosemary', 'fresh_oregano', 'fresh_sage', 'thyme', 'oregano', 'dried_rosemary', 'dried_sage'],
    ),

    // --- Vegetables ---
    (
      ratio: '1:1 aromatic base',
      note: 'Savory allium base for sautés, stocks, and dressings.',
      members: ['onion', 'pearl_onion', 'red_onion', 'shallot', 'leek', 'green_onion', 'chives', 'garlic_scapes', 'fennel'],
    ),
    (
      ratio: '1:1 substitution',
      note: 'Crisp-tender cruciferous veg for roasting, steaming, or stir-fries.',
      members: ['broccoli', 'broccolini', 'cauliflower', 'brussels_sprouts', 'cabbage', 'napa_cabbage', 'red_cabbage'],
    ),
    (
      ratio: '1:1 substitution',
      note: 'Tender sauté or roasting summer vegetable.',
      members: ['zucchini', 'yellow_squash', 'eggplant', 'bell_pepper', 'cucumber', 'asparagus', 'green_beans', 'snap_peas', 'okra'],
    ),
    (
      ratio: '1:1 mushroom substitution',
      note: 'Earthy umami mushroom for sautés, pastas, and risottos.',
      members: ['mushroom', 'portobello_mushroom', 'shiitake_mushroom', 'dried_porcini'],
    ),
    (
      ratio: '1:1 starchy veg',
      note: 'Hearty roasting, mashing, or soup root/squash.',
      members: ['russet_potato', 'yukon_potato', 'sweet_potato', 'butternut_squash', 'acorn_squash', 'spaghetti_squash', 'pumpkin_puree', 'carrot', 'parsnip', 'turnip', 'beet', 'taro', 'kohlrabi'],
    ),
    (
      ratio: '1:1 tomato substitution',
      note: 'Juicy fresh or concentrated tomato base.',
      members: ['tomato', 'roma_tomato', 'cherry_tomatoes', 'sun_dried_tomatoes', 'tomatillo', 'crushed_tomatoes', 'tomato_sauce', 'roasted_red_pepper'],
    ),
    (
      ratio: '1:1 chili heat',
      note: 'Fresh chili pepper for adjustable heat in salsas, curries, and stir-fries.',
      members: ['jalapeno', 'serrano_pepper', 'poblano_pepper', 'anaheim_pepper', 'bell_pepper'],
    ),
    (
      ratio: '1:1 crunchy veg',
      note: 'Crisp texture addition for stir-fries, slaws, and salads.',
      members: ['celery', 'radish', 'cucumber', 'jicama', 'water_chestnuts', 'bamboo_shoots', 'bean_sprouts', 'hearts_of_palm', 'fennel'],
    ),

    // --- Fruits ---
    (
      ratio: '1:1 citrus substitution',
      note: 'Bright fresh citrus juice or zest.',
      members: ['lemon', 'meyer_lemon', 'lime', 'key_lime', 'orange', 'blood_orange', 'clementine', 'grapefruit', 'kumquat'],
    ),
    (
      ratio: '1:1 citrus juice',
      note: 'Acidic citrus juice for dressings, marinades, and baking.',
      members: ['lemon_juice', 'lime_juice', 'orange_juice', 'white_wine_vinegar', 'apple_cider_vinegar'],
    ),
    (
      ratio: '1:1 berry substitution',
      note: 'Juicy berries for oats, smoothies, salads, and baking.',
      members: ['blueberries', 'blackberries', 'raspberries', 'strawberries', 'frozen_mixed_berries', 'cherries', 'pomegranate', 'grapes'],
    ),
    (
      ratio: '1:1 orchard/stone fruit',
      note: 'Sweet crisp or juicy fruit for baking, salads, and bowls.',
      members: ['apple', 'pear', 'peach', 'nectarine', 'apricot', 'plum', 'fig', 'persimmon', 'quince', 'canned_peaches'],
    ),
    (
      ratio: '1:1 tropical fruit',
      note: 'Sweet tropical fruit for smoothies, salsas, and desserts.',
      members: ['mango', 'pineapple', 'canned_pineapple', 'papaya', 'guava', 'kiwi', 'passion_fruit', 'dragon_fruit', 'lychee', 'banana', 'plantain'],
    ),
    (
      ratio: '1:1 dried fruit',
      note: 'Chewy sweet dried fruit for baking, salads, and tagines.',
      members: ['raisins', 'dried_cranberries', 'dates', 'dried_apricots', 'dried_figs', 'prunes', 'dried_mango'],
    ),
    (
      ratio: '1:1 melon substitution',
      note: 'Refreshing sweet melon for fruit salads and snacks.',
      members: ['watermelon', 'cantaloupe', 'honeydew_melon'],
    ),

    // --- Grains, Pastas, Flours, Breads & Legumes ---
    (
      ratio: '1:1 pasta shape',
      note: 'Interchangeable dried pasta or noodle for sauces, soups, and bakes.',
      members: ['pasta', 'spaghetti', 'penne', 'orzo', 'lasagna_sheets', 'gnocchi', 'ravioli', 'egg_noodles', 'ramen_noodles', 'udon_noodles', 'soba_noodles', 'rice_noodles'],
    ),
    (
      ratio: '1:1 grain base',
      note: 'Hearty cooked grain for bowls, pilafs, and sides.',
      members: ['rice', 'jasmine_rice', 'brown_rice', 'arborio_rice', 'sushi_rice', 'wild_rice', 'quinoa', 'couscous', 'farro', 'barley', 'bulgur_wheat', 'buckwheat_groats', 'cornmeal'],
    ),
    (
      ratio: '1:1 flour substitution',
      note: 'Baking or thickening flour with similar structure.',
      members: ['all_purpose_flour', 'bread_flour', 'cake_flour', 'whole_wheat_flour', 'rye_flour', 'semolina_flour', 'rice_flour', 'almond_flour', 'coconut_flour'],
    ),
    (
      ratio: '1:1 thickener',
      note: 'Smooth starch thickener for sauces, gravies, and stir-fries.',
      members: ['cornstarch', 'tapioca_starch', 'all_purpose_flour', 'rice_flour'],
    ),
    (
      ratio: '1:1 bread/wrap',
      note: 'Everyday bread, flatbread, or wrap base.',
      members: ['sourdough_bread', 'whole_wheat_bread', 'baguette', 'brioche', 'english_muffin', 'pita_bread', 'naan', 'tortilla', 'corn_tortilla'],
    ),
    (
      ratio: '1:1 legume substitution',
      note: 'Creamy protein-rich bean or lentil for soups, chilis, and bowls.',
      members: ['chickpeas', 'white_beans', 'navy_beans', 'pinto_beans', 'black_beans', 'kidney_beans', 'lentils', 'red_lentils', 'black_lentils', 'split_peas', 'refried_beans'],
    ),
    (
      ratio: '1:1 crunchy nut',
      note: 'Toasted nut substitution for salads, pestos, stir-fries, and baking.',
      members: ['almonds', 'walnuts', 'pecans', 'cashews', 'hazelnuts', 'pistachios', 'pine_nuts', 'peanuts', 'macadamia_nuts'],
    ),
    (
      ratio: '1:1 seed substitution',
      note: 'Nut-free seed crunch for bowls, smoothies, and breads.',
      members: ['pumpkin_seeds', 'sunflower_seeds', 'sesame_seeds', 'hemp_hearts', 'chia_seeds', 'flax_seeds', 'poppy_seeds'],
    ),
    (
      ratio: '1:1 oat/breakfast grain',
      note: 'Hearty breakfast grain or crunchy topping.',
      members: ['oats', 'steel_cut_oats', 'granola', 'quinoa'],
    ),

    // --- Sweeteners & Chocolate ---
    (
      ratio: '1:1 sweetener',
      note: 'Dry or liquid sweetener with similar baking/glazing role.',
      members: ['sugar', 'turbinado_sugar', 'brown_sugar', 'powdered_sugar', 'honey', 'maple_syrup', 'agave_nectar', 'molasses'],
    ),
    (
      ratio: '1:1 chocolate',
      note: 'Rich chocolate substitution for baking and desserts.',
      members: ['dark_chocolate', 'chocolate_chips', 'white_chocolate', 'cocoa_powder', 'cacao_nibs'],
    ),

    // --- Vinegars, Sauces, Nut Butters & Condiments ---
    (
      ratio: '1:1 acid substitution',
      note: 'Crisp culinary vinegar for vinaigrettes, glazes, and braises.',
      members: ['apple_cider_vinegar', 'white_wine_vinegar', 'red_wine_vinegar', 'sherry_vinegar', 'rice_vinegar', 'balsamic_vinegar', 'balsamic_glaze', 'pomegranate_molasses'],
    ),
    (
      ratio: '1:1 umami sauce',
      note: 'Savory Asian/fermented umami sauce for marinades and stir-fries.',
      members: ['soy_sauce', 'tamari', 'teriyaki_sauce', 'worcestershire_sauce', 'fish_sauce', 'oyster_sauce', 'hoisin_sauce', 'miso_paste', 'black_bean_sauce', 'liquid_smoke'],
    ),
    (
      ratio: '1:1 spicy condiment',
      note: 'Chili-forward condiment for heat and depth.',
      members: ['hot_sauce', 'sriracha', 'buffalo_sauce', 'sambal_oelek', 'chili_crisp', 'gochujang', 'harissa_paste', 'sweet_chili_sauce', 'salsa'],
    ),
    (
      ratio: '1:1 nut/seed butter',
      note: 'Creamy spread or sauce thickener.',
      members: ['peanut_butter', 'almond_butter', 'cashew_butter', 'tahini'],
    ),
    (
      ratio: '1:1 mustard/spread',
      note: 'Tangy emulsion for sandwiches, glazes, and dressings.',
      members: ['dijon_mustard', 'yellow_mustard', 'mayonnaise', 'hummus', 'pesto', 'chimichurri', 'caesar_dressing', 'ranch_dressing'],
    ),
    (
      ratio: '1:1 briny/fermented accent',
      note: 'Tangy salty pop for salads, bowls, and sandwiches.',
      members: ['olives', 'capers', 'pickles', 'pickled_red_onion', 'kimchi', 'sauerkraut'],
    ),

    // --- Spices & Seasonings ---
    (
      ratio: '1:1 warm baking spice',
      note: 'Warm aromatic spice for baking, oats, and stews.',
      members: ['cinnamon', 'cinnamon_stick', 'nutmeg', 'allspice', 'pumpkin_pie_spice', 'cloves', 'cardamom', 'ground_ginger', 'star_anise', 'chinese_five_spice'],
    ),
    (
      ratio: '1:1 chili/smoky spice',
      note: 'Warm smoky or spicy dried pepper.',
      members: ['smoked_paprika', 'sweet_paprika', 'chili_powder', 'chipotle_powder', 'gochugaru', 'cayenne_pepper', 'red_pepper_flakes', 'ancho_chili'],
    ),
    (
      ratio: '1:1 savory spice blend',
      note: 'Aromatic savory spice for curries, roasts, and bowls.',
      members: ['cumin', 'ground_coriander', 'turmeric', 'curry_powder', 'garam_masala', 'ras_el_hanout', 'zaatar', 'sumac', 'fenugreek', 'taco_seasoning', 'cajun_seasoning', 'old_bay'],
    ),
    (
      ratio: '1:1 dried herb',
      note: 'Everyday dried Mediterranean culinary herb.',
      members: ['oregano', 'italian_seasoning', 'herbes_de_provence', 'basil_dried', 'thyme', 'dried_thyme', 'dried_rosemary', 'dried_sage', 'dried_parsley', 'dried_dill', 'bay_leaf'],
    ),
    (
      ratio: '1:1 seasoning salt/pepper',
      note: 'Core pantry seasoning.',
      members: ['kosher_salt', 'sea_salt', 'celery_salt', 'black_pepper', 'white_pepper', 'sichuan_peppercorns', 'garlic_powder', 'onion_powder'],
    ),

    // --- Broths, Stocks & Cooking Liquids ---
    (
      ratio: '1:1 liquid substitution',
      note: 'Savory broth or stock base for soups, grains, and braises.',
      members: ['chicken_broth', 'bone_broth', 'vegetable_broth', 'mushroom_broth', 'beef_broth', 'fish_stock', 'clam_juice', 'bouillon', 'water'],
    ),
    (
      ratio: '1:1 cooking wine',
      note: 'Deglazing wine or aromatic spirit for pan sauces and stews.',
      members: ['white_wine', 'dry_sherry', 'shaoxing_wine', 'mirin', 'red_wine', 'beer', 'stout_beer', 'brandy', 'chicken_broth', 'vegetable_broth'],
    ),
    (
      ratio: '1:1 fruit juice',
      note: 'Bright juice base for marinades, glazes, and smoothies.',
      members: ['orange_juice', 'apple_cider', 'pineapple_juice', 'cranberry_juice', 'tomato_juice', 'coconut_water'],
    ),
  ];

  /// Returns 1–5 ranked substitution options for [ingredientKey], ordered strictly
  /// from most culinarily similar at the top to least similar at the bottom.
  /// Macro deltas are computed dynamically from IngredientCatalog ONLY during swaps.
  static List<SubstitutionOption> findSubstitutions({
    required String ingredientKey,
    required List<PantryItem> pantry,
    DateTime? now,
    int maxResults = 5,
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

    final matches = <SubstitutionOption>[];
    final seenTargets = <String>{ingredientKey};
    final origProfile = IngredientCatalog.findByKey(ingredientKey);
    final origServing = origProfile?.nutritionPerServing ?? NutritionInfo.zero;

    // 1. Hand-curated high-precision rules
    for (final rule in _rules.where((r) => r.fromKey == ingredientKey)) {
      if (!seenTargets.add(rule.toKey)) continue;
      final pantryMatch = activePantry[rule.toKey];
      matches.add(
        SubstitutionOption(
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
        ),
      );
    }

    // 2. Curated catalog swap pairs (macro deltas computed strictly at swap time)
    final pairs = _catalogSwapPairs[ingredientKey];
    if (pairs != null) {
      for (int i = 0; i < pairs.length; i++) {
        final (toKey, ratio, note) = pairs[i];
        if (!seenTargets.add(toKey)) continue;
        final subProfile = IngredientCatalog.findByKey(toKey);
        if (subProfile == null) continue;
        final subServing = subProfile.nutritionPerServing;
        final pantryMatch = activePantry[toKey];

        matches.add(
          SubstitutionOption(
            originalKey: ingredientKey,
            substituteKey: toKey,
            substituteName: subProfile.name,
            ratioText: ratio,
            culinaryNote: note,
            caloriesDelta:
                (subServing.calories - origServing.calories).roundToDouble(),
            proteinDelta: (subServing.proteinGrams - origServing.proteinGrams)
                .roundToDouble(),
            carbsDelta: (subServing.carbsGrams - origServing.carbsGrams)
                .roundToDouble(),
            fatDelta:
                (subServing.fatGrams - origServing.fatGrams).roundToDouble(),
            compatibilityScore: (0.93 - (i * 0.04)).clamp(0.75, 0.95),
            inPantry: pantryMatch != null,
            expiringSoon: pantryMatch?.isExpiringSoon(now) ?? false,
          ),
        );
      }
    }

    // 3. Culinary cooking-role cluster neighbors (scored by proximity in cluster!)
    for (final cluster in _culinaryClusters) {
      final idx = cluster.members.indexOf(ingredientKey);
      if (idx == -1) continue;

      final neighbors = <(String key, int distance)>[];
      for (int j = 0; j < cluster.members.length; j++) {
        if (j == idx) continue;
        neighbors.add((cluster.members[j], (j - idx).abs()));
      }
      neighbors.sort((a, b) => a.$2.compareTo(b.$2));

      for (final (toKey, dist) in neighbors) {
        if (!seenTargets.add(toKey)) continue;
        final subProfile = IngredientCatalog.findByKey(toKey);
        if (subProfile == null) continue;
        final subServing = subProfile.nutritionPerServing;
        final pantryMatch = activePantry[toKey];
        final similarity = (0.91 - ((dist - 1) * 0.055)).clamp(0.62, 0.91);

        matches.add(
          SubstitutionOption(
            originalKey: ingredientKey,
            substituteKey: toKey,
            substituteName: subProfile.name,
            ratioText: cluster.ratio,
            culinaryNote: cluster.note,
            caloriesDelta:
                (subServing.calories - origServing.calories).roundToDouble(),
            proteinDelta: (subServing.proteinGrams - origServing.proteinGrams)
                .roundToDouble(),
            carbsDelta: (subServing.carbsGrams - origServing.carbsGrams)
                .roundToDouble(),
            fatDelta:
                (subServing.fatGrams - origServing.fatGrams).roundToDouble(),
            compatibilityScore: similarity,
            inPantry: pantryMatch != null,
            expiringSoon: pantryMatch?.isExpiringSoon(now) ?? false,
          ),
        );
      }
    }

    // Strictly rank by culinary similarity FIRST (most similar at top -> least similar at bottom)
    matches.sort((a, b) {
      final simCmp = b.compatibilityScore.compareTo(a.compatibilityScore);
      if (simCmp != 0) return simCmp;
      if (a.inPantry != b.inPantry) return a.inPantry ? -1 : 1;
      if (a.expiringSoon != b.expiringSoon) return a.expiringSoon ? -1 : 1;
      return a.substituteName.compareTo(b.substituteName);
    });

    return matches.take(maxResults).toList();
  }

  /// Picks the highest-similarity substitution currently available in the user's pantry.
  static SubstitutionOption? bestInPantrySubstitution({
    required String ingredientKey,
    required List<PantryItem> pantry,
    DateTime? now,
  }) {
    final options = findSubstitutions(
      ingredientKey: ingredientKey,
      pantry: pantry,
      now: now,
      maxResults: 5,
    );
    for (final option in options) {
      if (option.inPantry) return option;
    }
    return null;
  }
}
