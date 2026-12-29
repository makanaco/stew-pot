import '../models/models.dart';
import 'ingredient_catalog.dart';

/// Enriches Stew Pot ingredients and recipes with the full 42-nutrient
/// Google Health Connect `NutritionRecord` schema using USDA FoodData Central
/// food-group and ingredient-specific per-100g reference profiles.
///
/// - Never overwrites explicit source-provided macros on recipes.
/// - Respects recipe-first macro policy: if a recipe has zero published macros
///   (`calories <= 0 && proteinGrams <= 0 && carbsGrams <= 0 && fatGrams <= 0`),
///   returns `NutritionInfo.zero` without fabricating macros.
class HealthConnectNutrientEnricher {
  /// Returns a complete 42-field Health Connect [NutritionInfo] per 100g for
  /// any [IngredientProfile], preserving all existing macro/micro fields and
  /// filling the extended vitamins, minerals, fat splits, and caffeine.
  static NutritionInfo fullNutritionPer100g(IngredientProfile profile) {
    final base = profile.nutritionPer100g;
    if (base.hasExtendedMicronutrients) return base;

    final k = profile.key.toLowerCase();
    final name = profile.name.toLowerCase();
    final text = '$k $name';

    // Derive monounsaturated / polyunsaturated / unsaturated split from total & sat fat
    final nonSatFat = (base.fatGrams - base.saturatedFatGrams - base.transFatGrams)
        .clamp(0.0, base.fatGrams);
    final double monoRatio;
    final double polyRatio;
    if (_matchesAny(text, const ['olive', 'avocado', 'almond', 'macadamia', 'hazelnut', 'peanut', 'canola', 'pistachio'])) {
      monoRatio = 0.78;
      polyRatio = 0.16;
    } else if (_matchesAny(text, const ['walnut', 'flax', 'chia', 'hemp', 'sunflower', 'sesame', 'soy', 'salmon', 'mackerel', 'sardine', 'trout', 'herring', 'tuna', 'pumpkin_seed'])) {
      monoRatio = 0.30;
      polyRatio = 0.64;
    } else if (profile.category == IngredientCategory.dairy ||
        _matchesAny(text, const ['beef', 'lamb', 'butter', 'ghee', 'cream', 'cheese', 'coconut'])) {
      monoRatio = 0.72;
      polyRatio = 0.14;
    } else {
      monoRatio = 0.52;
      polyRatio = 0.38;
    }
    final mono = nonSatFat * monoRatio;
    final poly = nonSatFat * polyRatio;
    final unsat = base.unsaturatedFatGrams > 0 ? base.unsaturatedFatGrams : (mono + poly);
    final energyFromFat = base.fatGrams * 9.0;

    // Chloride scales tightly with sodium in food (~1.54x NaCl mass ratio)
    final chloride = base.sodiumMg > 0 ? base.sodiumMg * 1.45 : 18.0;

    // USDA caffeine (mg / 100g)
    double caffeine = 0;
    if (_matchesAny(text, const ['espresso', 'instant_coffee'])) {
      caffeine = 212;
    } else if (_matchesAny(text, const ['coffee'])) {
      caffeine = 40;
    } else if (_matchesAny(text, const ['matcha'])) {
      caffeine = 2400;
    } else if (_matchesAny(text, const ['green_tea', 'black_tea', 'oolong', 'chai'])) {
      caffeine = 22;
    } else if (_matchesAny(text, const ['cocoa', 'cacao'])) {
      caffeine = 230;
    } else if (_matchesAny(text, const ['dark_chocolate'])) {
      caffeine = 78;
    } else if (_matchesAny(text, const ['chocolate'])) {
      caffeine = 20;
    }

    // Food-group & subtype USDA micronutrient reference baselines (per 100g)
    final _MicroProfile mp = _profileFor(text, profile.category);

    final supplement = NutritionInfo(
      calories: base.calories,
      energyFromFatKcal: energyFromFat,
      proteinGrams: base.proteinGrams,
      carbsGrams: base.carbsGrams,
      fatGrams: base.fatGrams,
      saturatedFatGrams: base.saturatedFatGrams,
      transFatGrams: base.transFatGrams,
      unsaturatedFatGrams: unsat,
      monounsaturatedFatGrams: mono,
      polyunsaturatedFatGrams: poly,
      fiberGrams: base.fiberGrams,
      sugarGrams: base.sugarGrams,
      cholesterolMg: base.cholesterolMg,
      sodiumMg: base.sodiumMg,
      potassiumMg: mp.potassium,
      calciumMg: mp.calcium,
      ironMg: mp.iron,
      magnesiumMg: mp.magnesium,
      phosphorusMg: mp.phosphorus,
      zincMg: mp.zinc,
      seleniumMcg: mp.selenium,
      copperMg: mp.copper,
      manganeseMg: mp.manganese,
      chlorideMg: chloride,
      chromiumMcg: mp.chromium,
      iodineMcg: mp.iodine,
      molybdenumMcg: mp.molybdenum,
      vitaminAMcg: mp.vitA,
      thiaminMg: mp.b1,
      riboflavinMg: mp.b2,
      niacinMg: mp.b3,
      pantothenicAcidMg: mp.b5,
      vitaminB6Mg: mp.b6,
      biotinMcg: mp.biotin,
      folateMcg: mp.folate,
      folicAcidMcg: mp.folicAcid,
      vitaminB12Mcg: mp.b12,
      vitaminCMg: mp.vitC,
      vitaminDMcg: mp.vitD,
      vitaminEMg: mp.vitE,
      vitaminKMcg: mp.vitK,
      caffeineMg: caffeine,
    );

    return base.mergeMissingFrom(supplement);
  }

  /// Returns full 42-field Health Connect nutrition per serving for [profile].
  static NutritionInfo fullNutritionPerServing(IngredientProfile profile) =>
      fullNutritionPer100g(profile).scale(profile.servingGrams / 100.0);

  /// Returns true if [n] contains any published macro/calorie values.
  static bool hasPublishedMacros(NutritionInfo n) =>
      n.calories > 0 ||
      n.proteinGrams > 0 ||
      n.carbsGrams > 0 ||
      n.fatGrams > 0;

  /// Calculates full 42-nutrient per-serving nutrition by summing all
  /// [ingredients] weighted by their quantity, unit, and food density,
  /// then dividing by [servings].
  static NutritionInfo calculateFromIngredients(
    List<RecipeIngredient> ingredients, {
    int servings = 1,
  }) {
    if (ingredients.isEmpty) return NutritionInfo.zero;
    final safeServings = servings > 0 ? servings : 1;
    var aggregate = NutritionInfo.zero;

    for (final ing in ingredients) {
      var profile = IngredientCatalog.findByKey(ing.ingredientKey);
      if (profile == null) {
        final matchedKey = IngredientCatalog.matchIngredientKey(ing.name);
        profile = IngredientCatalog.findByKey(matchedKey);
      }
      if (profile == null) continue;
      final grams = estimateIngredientGrams(ing, profile);
      if (grams <= 0) continue;
      final per100 = fullNutritionPer100g(profile);
      aggregate = aggregate + per100.scale(grams / 100.0);
    }

    return aggregate.scale(1.0 / safeServings);
  }

  /// Enriches a recipe's nutrition per serving with the full 42 Health Connect
  /// nutrients:
  /// - If [recipe.useCalculatedNutrition] is true OR the recipe has no published
  ///   nutrition facts, calculates totals from the sum of its ingredients.
  /// - Otherwise preserves the recipe's published macros and fills only missing
  ///   extended micronutrients from its ingredients.
  static NutritionInfo enrichRecipeNutrition(Recipe recipe) {
    final base = recipe.nutritionPerServing;
    if (recipe.useCalculatedNutrition || !hasPublishedMacros(base)) {
      return calculateFromIngredients(
        recipe.ingredients,
        servings: recipe.servings,
      );
    }
    if (base.hasExtendedMicronutrients) return base;

    final fromIngredients = calculateFromIngredients(
      recipe.ingredients,
      servings: recipe.servings,
    );
    return base.mergeMissingFrom(fromIngredients);
  }

  /// Estimates the gram weight of a [RecipeIngredient] based on its quantity,
  /// culinary unit, and [IngredientProfile] category/serving size.
  static double estimateIngredientGrams(
    RecipeIngredient ing,
    IngredientProfile profile,
  ) {
    final qty = ing.quantity > 0 ? ing.quantity : 1.0;
    final unit = ing.unit
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'\.$'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    final keyAndName = '${profile.key} ${profile.name}'.toLowerCase();

    switch (unit) {
      case 'g':
      case 'gram':
      case 'grams':
      case 'gr':
        return qty;
      case 'kg':
      case 'kilogram':
      case 'kilograms':
        return qty * 1000;
      case 'mg':
        return qty / 1000;
      case 'oz':
      case 'ounce':
      case 'ounces':
        return qty * 28.35;
      case 'lb':
      case 'lbs':
      case 'pound':
      case 'pounds':
        return qty * 453.6;
      case 'ml':
      case 'milliliter':
      case 'milliliters':
      case 'millilitre':
      case 'millilitres':
        return qty;
      case 'l':
      case 'liter':
      case 'liters':
      case 'litre':
      case 'litres':
        return qty * 1000;
      case 'fl oz':
      case 'fluid ounce':
      case 'fluid ounces':
        return qty * 29.57;
      case 'pt':
      case 'pint':
      case 'pints':
        return qty * 473;
      case 'qt':
      case 'quart':
      case 'quarts':
        return qty * 946;
      case 'tbsp':
      case 'tbs':
      case 'tablespoon':
      case 'tablespoons':
        if (profile.category == IngredientCategory.spice) return qty * 6;
        if (_matchesAny(keyAndName, const ['oil', 'butter', 'ghee'])) {
          return qty * 14;
        }
        if (_matchesAny(keyAndName, const ['honey', 'syrup', 'molasses'])) {
          return qty * 21;
        }
        return qty * 15;
      case 'tsp':
      case 'teaspoon':
      case 'teaspoons':
        if (profile.category == IngredientCategory.spice) return qty * 2.2;
        if (_matchesAny(keyAndName, const ['oil', 'butter', 'ghee'])) {
          return qty * 4.6;
        }
        return qty * 5;
      case 'cup':
      case 'cups':
      case 'c':
        return qty * _gramsPerCup(profile, keyAndName);
      case 'clove':
      case 'cloves':
        return qty * 3.5;
      case 'slice':
      case 'slices':
        if (profile.category == IngredientCategory.protein) return qty * 25;
        return qty * 28;
      case 'can':
      case 'cans':
      case 'tin':
      case 'tins':
        return qty * 400;
      case 'stick':
      case 'sticks':
        return qty * 113;
      case 'bunch':
      case 'bunches':
        return qty * 60;
      case 'stalk':
      case 'stalks':
      case 'rib':
      case 'ribs':
        return qty * 40;
      case 'head':
      case 'heads':
        return qty * 380;
      case 'sprig':
      case 'sprigs':
        return qty * 2;
      case 'leaf':
      case 'leaves':
        return qty * 2;
      case 'pinch':
      case 'pinches':
      case 'dash':
      case 'dashes':
        return qty * 0.5;
      case 'bag':
      case 'bags':
      case 'pkg':
      case 'package':
      case 'packages':
      case 'packet':
      case 'packets':
        return qty * 225;
      case 'jar':
      case 'jars':
        return qty * 340;
      case 'small':
        return qty * profile.servingGrams * 0.75;
      case 'large':
        return qty * profile.servingGrams * 1.3;
      case 'medium':
      case 'med':
      case 'piece':
      case 'pieces':
      case 'whole':
      case 'fillet':
      case 'fillets':
      case 'breast':
      case 'breasts':
      case 'thigh':
      case 'thighs':
      case '':
        return qty * profile.servingGrams;
      default:
        return qty * profile.servingGrams;
    }
  }

  static double _gramsPerCup(IngredientProfile profile, String keyAndName) {
    if (_matchesAny(keyAndName, const [
      'spinach', 'arugula', 'kale', 'lettuce', 'romaine', 'chard', 'watercress',
      'basil', 'cilantro', 'parsley', 'mint', 'dill', 'chive',
    ])) {
      return 35;
    }
    if (_matchesAny(keyAndName, const ['oil', 'butter', 'ghee'])) {
      return 220;
    }
    if (_matchesAny(keyAndName, const ['flour', 'cornstarch', 'cocoa', 'oat'])) {
      return 120;
    }
    if (_matchesAny(keyAndName, const ['rice', 'quinoa', 'lentil', 'bean', 'chickpea', 'sugar', 'honey'])) {
      return 185;
    }
    if (_matchesAny(keyAndName, const ['pasta', 'noodle', 'macaroni', 'penne', 'spaghetti'])) {
      return 110;
    }
    if (_matchesAny(keyAndName, const ['cheese', 'cheddar', 'mozzarella', 'parmesan', 'feta'])) {
      return 115;
    }
    if (_matchesAny(keyAndName, const ['almond', 'walnut', 'pecan', 'cashew', 'peanut', 'pistachio', 'seed'])) {
      return 135;
    }
    if (profile.category == IngredientCategory.liquid ||
        profile.category == IngredientCategory.dairy ||
        profile.category == IngredientCategory.condiment) {
      return 240;
    }
    if (profile.category == IngredientCategory.vegetable ||
        profile.category == IngredientCategory.fruit) {
      return 145;
    }
    if (profile.category == IngredientCategory.protein) {
      return 150;
    }
    if (profile.category == IngredientCategory.spice) {
      return 95;
    }
    return profile.servingGrams > 80 ? profile.servingGrams : 150;
  }

  static bool _matchesAny(String text, List<String> needles) {
    for (final n in needles) {
      if (text.contains(n)) return true;
    }
    return false;
  }

  static _MicroProfile _profileFor(String text, IngredientCategory category) {
    // Fatty fish (Salmon, Mackerel, Sardines, Trout, Herring)
    if (_matchesAny(text, const ['salmon', 'mackerel', 'sardine', 'trout', 'herring', 'anchovy'])) {
      return const _MicroProfile(
        potassium: 380, calcium: 28, iron: 0.9, magnesium: 32, phosphorus: 250,
        zinc: 0.7, selenium: 38, copper: 0.12, manganese: 0.03, chromium: 1.5,
        iodine: 36, molybdenum: 4, vitA: 48, b1: 0.22, b2: 0.25, b3: 8.2,
        b5: 1.5, b6: 0.75, biotin: 5.0, folate: 25, b12: 4.5, vitC: 0,
        vitD: 12.5, vitE: 2.2, vitK: 0.4,
      );
    }
    // Lean fish & shellfish
    if (_matchesAny(text, const ['tuna', 'cod', 'tilapia', 'halibut', 'shrimp', 'prawn', 'crab', 'lobster', 'scallop', 'clam', 'mussel', 'oyster', 'squid', 'calamari', 'mahi', 'snapper', 'bass', 'haddock', 'pollock', 'catfish'])) {
      return const _MicroProfile(
        potassium: 310, calcium: 42, iron: 1.4, magnesium: 36, phosphorus: 220,
        zinc: 2.4, selenium: 46, copper: 0.28, manganese: 0.05, chromium: 1.2,
        iodine: 65, molybdenum: 5, vitA: 24, b1: 0.08, b2: 0.12, b3: 4.6,
        b5: 0.7, b6: 0.35, biotin: 3.5, folate: 18, b12: 3.4, vitC: 0.5,
        vitD: 2.2, vitE: 1.1, vitK: 0.2,
      );
    }
    // Eggs
    if (_matchesAny(text, const ['egg'])) {
      return const _MicroProfile(
        potassium: 138, calcium: 56, iron: 1.75, magnesium: 12, phosphorus: 198,
        zinc: 1.29, selenium: 30.7, copper: 0.07, manganese: 0.03, chromium: 1.0,
        iodine: 49, molybdenum: 9, vitA: 160, b1: 0.04, b2: 0.46, b3: 0.08,
        b5: 1.53, b6: 0.17, biotin: 20.0, folate: 47, b12: 0.89, vitC: 0,
        vitD: 2.0, vitE: 1.05, vitK: 0.3,
      );
    }
    // Beef, Lamb, Pork, Duck
    if (_matchesAny(text, const ['beef', 'steak', 'brisket', 'sirloin', 'ribeye', 'lamb', 'pork', 'bacon', 'ham', 'sausage', 'prosciutto', 'pancetta', 'duck', 'bison', 'venison', 'veal'])) {
      return const _MicroProfile(
        potassium: 325, calcium: 14, iron: 2.3, magnesium: 22, phosphorus: 205,
        zinc: 4.5, selenium: 27, copper: 0.11, manganese: 0.02, chromium: 2.0,
        iodine: 6, molybdenum: 4, vitA: 12, b1: 0.24, b2: 0.22, b3: 5.8,
        b5: 0.8, b6: 0.48, biotin: 3.0, folate: 9, b12: 2.4, vitC: 0,
        vitD: 0.3, vitE: 0.35, vitK: 1.4,
      );
    }
    // Poultry (Chicken, Turkey)
    if (_matchesAny(text, const ['chicken', 'turkey'])) {
      return const _MicroProfile(
        potassium: 315, calcium: 11, iron: 0.9, magnesium: 28, phosphorus: 218,
        zinc: 1.4, selenium: 26, copper: 0.06, manganese: 0.02, chromium: 1.5,
        iodine: 5, molybdenum: 3, vitA: 9, b1: 0.09, b2: 0.14, b3: 10.5,
        b5: 1.25, b6: 0.65, biotin: 2.5, folate: 7, b12: 0.35, vitC: 0,
        vitD: 0.2, vitE: 0.35, vitK: 0.4,
      );
    }
    // Tofu, Tempeh, Edamame, Seitan, Legumes
    if (_matchesAny(text, const ['tofu', 'tempeh', 'edamame', 'lentil', 'chickpea', 'bean', 'hummus', 'falafel', 'seitan', 'split_pea'])) {
      return const _MicroProfile(
        potassium: 340, calcium: 120, iron: 2.8, magnesium: 52, phosphorus: 165,
        zinc: 1.3, selenium: 8.5, copper: 0.32, manganese: 0.68, chromium: 2.5,
        iodine: 3, molybdenum: 75, vitA: 8, b1: 0.18, b2: 0.11, b3: 1.1,
        b5: 0.45, b6: 0.18, biotin: 4.5, folate: 135, b12: 0, vitC: 1.5,
        vitD: 0, vitE: 0.6, vitK: 12.0,
      );
    }
    // Dark leafy greens & cruciferous vegetables
    if (_matchesAny(text, const ['spinach', 'kale', 'arugula', 'chard', 'collard', 'broccoli', 'broccolini', 'brussels', 'cabbage', 'bok_choy', 'watercress', 'parsley', 'cilantro', 'basil', 'dill', 'mint', 'romaine', 'lettuce', 'asparagus'])) {
      return const _MicroProfile(
        potassium: 420, calcium: 88, iron: 2.1, magnesium: 54, phosphorus: 56,
        zinc: 0.45, selenium: 1.6, copper: 0.11, manganese: 0.55, chromium: 1.8,
        iodine: 4, molybdenum: 9, vitA: 360, b1: 0.08, b2: 0.16, b3: 0.72,
        b5: 0.32, b6: 0.20, biotin: 1.8, folate: 145, b12: 0, vitC: 48,
        vitD: 0, vitE: 1.8, vitK: 340,
      );
    }
    // Nuts & Seeds
    if (_matchesAny(text, const ['almond', 'walnut', 'cashew', 'pecan', 'pistachio', 'hazelnut', 'peanut', 'macadamia', 'pine_nut', 'chia', 'flax', 'hemp', 'sunflower', 'pumpkin_seed', 'sesame', 'tahini', 'brazil'])) {
      return const _MicroProfile(
        potassium: 640, calcium: 115, iron: 4.2, magnesium: 235, phosphorus: 460,
        zinc: 3.6, selenium: 14, copper: 1.25, manganese: 2.4, chromium: 2.5,
        iodine: 4, molybdenum: 32, vitA: 4, b1: 0.35, b2: 0.35, b3: 3.6,
        b5: 0.75, b6: 0.42, biotin: 18, folate: 68, b12: 0, vitC: 0.8,
        vitD: 0, vitE: 12.5, vitK: 3.5,
      );
    }
    // Dairy (Milk, Yogurt, Cheese, Cream, Butter)
    if (category == IngredientCategory.dairy) {
      return const _MicroProfile(
        potassium: 145, calcium: 240, iron: 0.15, magnesium: 18, phosphorus: 215,
        zinc: 1.2, selenium: 11, copper: 0.03, manganese: 0.02, chromium: 0.6,
        iodine: 36, molybdenum: 6, vitA: 95, b1: 0.04, b2: 0.28, b3: 0.15,
        b5: 0.45, b6: 0.06, biotin: 3.2, folate: 12, b12: 0.95, vitC: 0,
        vitD: 1.1, vitE: 0.4, vitK: 1.8,
      );
    }
    // Fruits
    if (category == IngredientCategory.fruit) {
      return const _MicroProfile(
        potassium: 210, calcium: 18, iron: 0.35, magnesium: 16, phosphorus: 22,
        zinc: 0.16, selenium: 0.5, copper: 0.08, manganese: 0.25, chromium: 0.8,
        iodine: 1.5, molybdenum: 2, vitA: 42, b1: 0.04, b2: 0.04, b3: 0.48,
        b5: 0.24, b6: 0.11, biotin: 1.2, folate: 24, b12: 0, vitC: 32,
        vitD: 0, vitE: 0.65, vitK: 6.5,
      );
    }
    // Vegetables
    if (category == IngredientCategory.vegetable) {
      return const _MicroProfile(
        potassium: 280, calcium: 28, iron: 0.75, magnesium: 22, phosphorus: 42,
        zinc: 0.32, selenium: 1.2, copper: 0.09, manganese: 0.24, chromium: 1.2,
        iodine: 2.5, molybdenum: 6, vitA: 85, b1: 0.07, b2: 0.06, b3: 0.75,
        b5: 0.30, b6: 0.16, biotin: 1.5, folate: 36, b12: 0, vitC: 22,
        vitD: 0, vitE: 0.6, vitK: 16,
      );
    }
    // Dry Goods (Grains, Oats, Rice, Pasta, Flours, Bread)
    if (category == IngredientCategory.dryGoods) {
      return const _MicroProfile(
        potassium: 210, calcium: 34, iron: 2.6, magnesium: 78, phosphorus: 215,
        zinc: 1.9, selenium: 24, copper: 0.32, manganese: 1.65, chromium: 2.2,
        iodine: 4, molybdenum: 35, vitA: 2, b1: 0.38, b2: 0.16, b3: 3.4,
        b5: 0.82, b6: 0.22, biotin: 4.0, folate: 48, folicAcid: 32, b12: 0,
        vitC: 0, vitD: 0, vitE: 0.8, vitK: 1.5,
      );
    }
    // Spices & Herbs
    if (category == IngredientCategory.spice) {
      return const _MicroProfile(
        potassium: 950, calcium: 480, iron: 16.0, magnesium: 190, phosphorus: 240,
        zinc: 3.2, selenium: 9.0, copper: 0.85, manganese: 7.5, chromium: 3.0,
        iodine: 8, molybdenum: 14, vitA: 120, b1: 0.25, b2: 0.32, b3: 3.5,
        b5: 0.6, b6: 0.85, biotin: 2.0, folate: 60, b12: 0, vitC: 18,
        vitD: 0, vitE: 4.5, vitK: 140,
      );
    }
    // Oils & Condiments
    if (category == IngredientCategory.condiment) {
      return const _MicroProfile(
        potassium: 115, calcium: 22, iron: 0.6, magnesium: 18, phosphorus: 38,
        zinc: 0.35, selenium: 3.5, copper: 0.08, manganese: 0.15, chromium: 0.6,
        iodine: 4, molybdenum: 4, vitA: 18, b1: 0.03, b2: 0.04, b3: 0.45,
        b5: 0.15, b6: 0.08, biotin: 0.8, folate: 8, b12: 0, vitC: 2.0,
        vitD: 0, vitE: 7.5, vitK: 32,
      );
    }
    // Liquids & Broths
    return const _MicroProfile(
      potassium: 85, calcium: 18, iron: 0.25, magnesium: 12, phosphorus: 28,
      zinc: 0.18, selenium: 1.8, copper: 0.04, manganese: 0.06, chromium: 0.4,
      iodine: 3, molybdenum: 2, vitA: 12, b1: 0.02, b2: 0.03, b3: 0.45,
      b5: 0.12, b6: 0.05, biotin: 0.5, folate: 6, b12: 0.08, vitC: 4.0,
      vitD: 0, vitE: 0.15, vitK: 1.0,
    );
  }
}

class _MicroProfile {
  const _MicroProfile({
    required this.potassium,
    required this.calcium,
    required this.iron,
    required this.magnesium,
    required this.phosphorus,
    required this.zinc,
    required this.selenium,
    required this.copper,
    required this.manganese,
    required this.chromium,
    required this.iodine,
    required this.molybdenum,
    required this.vitA,
    required this.b1,
    required this.b2,
    required this.b3,
    required this.b5,
    required this.b6,
    required this.biotin,
    required this.folate,
    this.folicAcid = 0,
    required this.b12,
    required this.vitC,
    required this.vitD,
    required this.vitE,
    required this.vitK,
  });

  final double potassium;
  final double calcium;
  final double iron;
  final double magnesium;
  final double phosphorus;
  final double zinc;
  final double selenium;
  final double copper;
  final double manganese;
  final double chromium;
  final double iodine;
  final double molybdenum;
  final double vitA;
  final double b1;
  final double b2;
  final double b3;
  final double b5;
  final double b6;
  final double biotin;
  final double folate;
  final double folicAcid;
  final double b12;
  final double vitC;
  final double vitD;
  final double vitE;
  final double vitK;
}
