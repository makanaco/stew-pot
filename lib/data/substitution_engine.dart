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
      note: 'Whole-grain swap adding extra fiber and nutty bite.',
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
      ratioText: '1:1 swap',
      note: 'Lower calorie and lower carb dairy-free milk swap.',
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
      ratioText: '1:1 swap',
      note: 'Creamy dairy-free swap great in oats, coffee, and pancakes.',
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
      note: 'Iron-rich tender leaf swap for salads and wraps.',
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
      ratioText: '1:1 swap',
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
      ratioText: '1:1 swap',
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
      ratioText: '1:1 swap',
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
      ratioText: '1:1 swap',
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
      ratioText: '1:1 nut-free swap',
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
      ratioText: '1:1 swap',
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
      ('half_and_half', '1:1 swap', 'Lighter richness with less saturated fat.'),
      ('coconut_cream', '1:1 dairy-free', 'Silky dairy-free richness for sauces and soups.'),
      ('greek_yogurt', '1:1 (off heat)', 'Higher protein and lower fat; stir in off heat.'),
    ],
    'half_and_half': [
      ('milk', '1:1 + 1 tsp butter', 'Lighter everyday swap.'),
      ('heavy_cream', '1:1 diluted with milk', 'Richer creaminess.'),
    ],
    'buttermilk': [
      ('milk', '1 cup + 1 tbsp lemon/vinegar', 'Classic 5-minute homemade buttermilk swap.'),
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
      ('cilantro', '1:1 swap', 'Bright fresh green finish.'),
      ('fresh_basil', '1:1 swap', 'Aromatic herbal lift in Italian dishes.'),
    ],
    'fresh_basil': [
      ('parsley', '1:1 swap', 'Fresh green finish when basil is out.'),
      ('spinach', '1:1 + pinch oregano', 'Works great in pestos and warm pastas.'),
    ],
    'lemon_juice': [
      ('lime_juice', '1:1 swap', 'Bright citrus acidity.'),
      ('white_wine_vinegar', '1:2 swap', 'Crisp acidity for dressings and sauces.'),
    ],
    'lime_juice': [
      ('lemon_juice', '1:1 swap', 'Bright citrus acidity.'),
      ('apple_cider_vinegar', '1:2 swap', 'Tangy acid kick for marinades.'),
    ],
    'cherry_tomatoes': [
      ('tomato', '1:1 diced', 'Same juicy sweetness in salads or roasts.'),
      ('sun_dried_tomatoes', '1:3 chopped', 'Concentrated savory tomato depth.'),
    ],
    'yukon_potato': [
      ('russet_potato', '1:1 swap', 'Fluffier potato texture.'),
      ('sweet_potato', '1:1 swap', 'Extra fiber and gentle sweetness.'),
    ],
    'butternut_squash': [
      ('sweet_potato', '1:1 cubed', 'Nearly identical roast time and sweetness.'),
      ('carrot', '1:1 for soups', 'Naturally sweet velvety purée.'),
    ],
    'cabbage': [
      ('red_cabbage', '1:1 swap', 'Extra crunch and antioxidants.'),
      ('bok_choy', '1:1 in stir-fries', 'Tender crisp leaves and stalks.'),
    ],
    'bok_choy': [
      ('spinach', '1:1 swap', 'Quick-wilting stir-fry green.'),
      ('cabbage', '1:1 shredded', 'Crisp wok-friendly crunch.'),
    ],
    'white_beans': [
      ('chickpeas', '1:1 swap', 'Creamy hearty legume swap.'),
      ('pinto_beans', '1:1 swap', 'Velvety texture in soups and stews.'),
    ],
    'pinto_beans': [
      ('black_beans', '1:1 swap', 'Great in tacos, chilis, and bowls.'),
      ('kidney_beans', '1:1 swap', 'Hearty chili & stew bean.'),
    ],
    'pecans': [
      ('walnuts', '1:1 swap', 'Rich toasted crunch with omega-3s.'),
      ('almonds', '1:1 chopped', 'Crisp neutral nut crunch.'),
    ],
    'cashews': [
      ('almonds', '1:1 swap', 'Crisp nut swap or soaked for creamy sauces.'),
      ('peanuts', '1:1 in stir-fries', 'Savory crunchy stir-fry topping.'),
    ],
    'pine_nuts': [
      ('walnuts', '1:1 toasted', 'Classic budget-friendly pesto swap.'),
      ('sunflower_seeds', '1:1 toasted', 'Nut-free buttery crunch.'),
    ],
    'sesame_oil': [
      ('olive_oil', '1:1 + toasted sesame seeds', 'Clean everyday cooking oil swap.'),
      ('avocado_oil', '1:1 high-heat', 'Neutral high-heat stir-fry oil.'),
    ],
    'vegetable_oil': [
      ('avocado_oil', '1:1 swap', 'Neutral high-smoke-point cooking oil.'),
      ('olive_oil', '1:1 swap', 'Heart-healthy sauté & roasting oil.'),
    ],
    'red_wine_vinegar': [
      ('apple_cider_vinegar', '1:1 swap', 'Balanced tangy vinaigrette acid.'),
      ('balsamic_vinegar', '1:1 swap', 'Slightly sweeter rich acidity.'),
    ],
    'white_wine_vinegar': [
      ('apple_cider_vinegar', '1:1 swap', 'Clean tangy dressing acid.'),
      ('rice_vinegar', '1:1 swap', 'Mild crisp acidity.'),
    ],
    'rice_vinegar': [
      ('apple_cider_vinegar', '1:1 + pinch sugar', 'Mild tangy dressing acid.'),
      ('white_wine_vinegar', '1:1 swap', 'Crisp light acidity.'),
    ],
    'white_wine': [
      ('chicken_broth', '1:1 + 1 tsp lemon', 'Alcohol-free savory deglazing swap.'),
      ('vegetable_broth', '1:1 + 1 tsp vinegar', 'Alcohol-free plant-based swap.'),
    ],
    'red_wine': [
      ('beef_broth', '1:1 + 1 tsp balsamic', 'Alcohol-free rich braising swap.'),
      ('vegetable_broth', '1:1 + 1 tsp balsamic', 'Alcohol-free plant-based swap.'),
    ],
    'fish_sauce': [
      ('soy_sauce', '1:1 + squeeze of lime', 'Deep umami salinity without seafood.'),
      ('worcestershire_sauce', '1:1 swap', 'Fermented savory umami depth.'),
    ],
    'tamari': [
      ('soy_sauce', '1:1 swap', 'Nearly identical savory umami.'),
    ],
    'gochujang': [
      ('sriracha', '1:1 + 1 tsp miso/honey', 'Spicy sweet-savory kick.'),
      ('miso_paste', '1:1 + red pepper flakes', 'Fermented umami heat.'),
    ],
    'miso_paste': [
      ('soy_sauce', '1:1 swap', 'Savory fermented umami base.'),
      ('tahini', '1:1 + pinch salt', 'Creamy rich soup/dressing body.'),
    ],
    'mayonnaise': [
      ('greek_yogurt', '1:1 swap', 'Higher protein, dramatically fewer calories.'),
      ('sour_cream', '1:1 swap', 'Tangy creamy base for dips and slaws.'),
    ],
    'creme_fraiche': [
      ('sour_cream', '1:1 swap', 'Tangy velvety spoon-over.'),
      ('greek_yogurt', '1:1 swap', 'High-protein lighter swap.'),
    ],
    'mascarpone': [
      ('cream_cheese', '1:1 + 1 tbsp cream', 'Rich creamy texture for desserts & sauces.'),
      ('ricotta', '1:1 whipped smooth', 'Lighter Italian cheese swap.'),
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
      ('turkey_bacon', '1:1 swap', 'Smoky crunch with far less saturated fat.'),
      ('prosciutto', '1:1 crisped', 'Lean savory crisp topping.'),
    ],
    'italian_sausage': [
      ('ground_turkey', '1:1 + fennel & paprika', 'Lean high-protein sausage alternative.'),
      ('ground_pork', '1:1 + Italian seasoning', 'Custom-seasoned fresh swap.'),
    ],
    'panko': [
      ('oats', '1:1 pulsed fine', 'Whole-grain crunchy binder.'),
      ('almond_flour', '1:1 low-carb', 'Gluten-free nutty crust.'),
    ],
    'sugar': [
      ('brown_sugar', '1:1 swap', 'Adds warm caramel depth.'),
      ('maple_syrup', '3/4:1 (reduce liquid slightly)', 'Natural liquid sweetener.'),
      ('honey', '3/4:1 swap', 'Floral natural sweetness.'),
    ],
    'brown_sugar': [
      ('sugar', '1:1 + 1 tsp molasses/maple', 'Quick pantry replacement.'),
      ('maple_syrup', '3/4:1 swap', 'Warm caramel-like sweetness.'),
    ],
    'arborio_rice': [
      ('rice', '1:1 swap', 'Everyday rice substitute.'),
      ('orzo', '1:1 risotto-style', 'Creamy quick-cooking alternative.'),
    ],
    'couscous': [
      ('quinoa', '1:1 cooked', 'Higher protein gluten-free grain.'),
      ('orzo', '1:1 cooked', 'Tender pasta pearls.'),
    ],
    'farro': [
      ('brown_rice', '1:1 swap', 'Chewy nutty whole grain.'),
      ('quinoa', '1:1 swap', 'Faster-cooking protein-rich grain.'),
    ],
    'orzo': [
      ('pasta', '1:1 small shape', 'Same tender semolina texture.'),
      ('rice', '1:1 swap', 'Gluten-free bowl base.'),
    ],
    'bone_broth': [
      ('chicken_broth', '1:1 swap', 'Light everyday savory stock.'),
      ('vegetable_broth', '1:1 plant-based', 'Plant-based stock alternative.'),
    ],
    'coconut_cream': [
      ('coconut_milk', '1:1 (use thick top)', 'Lighter coconut richness.'),
      ('heavy_cream', '1:1 dairy swap', 'Rich velvety creaminess.'),
    ],
    'ginger': [
      ('ground_ginger', '1/4 tsp per 1 tbsp fresh', 'Concentrated warm spice substitute.'),
    ],
    'ground_ginger': [
      ('ginger', '1 tbsp fresh per 1/4 tsp', 'Bright zesty fresh aroma.'),
    ],
  };

  /// Returns ranked substitution options for [ingredientKey], putting options
  /// currently available in the user's non-expired pantry (and expiring soon!) first.
  /// Computes macro deltas strictly at substitution time from rules or IngredientCatalog.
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

    final matches = <SubstitutionOption>[];
    final seenTargets = <String>{};

    for (final rule in _rules.where((r) => r.fromKey == ingredientKey)) {
      seenTargets.add(rule.toKey);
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

    // Dynamic swap-time macro delta calculation for extended catalog pairs
    final pairs = _catalogSwapPairs[ingredientKey];
    if (pairs != null) {
      final origProfile = IngredientCatalog.findByKey(ingredientKey);
      for (final (toKey, ratio, note) in pairs) {
        if (seenTargets.contains(toKey)) continue;
        final subProfile = IngredientCatalog.findByKey(toKey);
        if (subProfile == null) continue;
        seenTargets.add(toKey);

        final origServing = origProfile?.nutritionPerServing ?? NutritionInfo.zero;
        final subServing = subProfile.nutritionPerServing;
        final pantryMatch = activePantry[toKey];

        matches.add(
          SubstitutionOption(
            originalKey: ingredientKey,
            substituteKey: toKey,
            substituteName: subProfile.name,
            ratioText: ratio,
            culinaryNote: note,
            caloriesDelta: (subServing.calories - origServing.calories).roundToDouble(),
            proteinDelta: (subServing.proteinGrams - origServing.proteinGrams).roundToDouble(),
            carbsDelta: (subServing.carbsGrams - origServing.carbsGrams).roundToDouble(),
            fatDelta: (subServing.fatGrams - origServing.fatGrams).roundToDouble(),
            compatibilityScore: 0.88,
            inPantry: pantryMatch != null,
            expiringSoon: pantryMatch?.isExpiringSoon(now) ?? false,
          ),
        );
      }
    }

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
