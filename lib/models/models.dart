import 'dart:convert';

enum MealSlot {
  breakfast('Breakfast', 'breakfast'),
  lunch('Lunch', 'lunch'),
  dinner('Dinner', 'dinner'),
  snack('Snacks', 'snack'),
  dessert('Dessert', 'dessert');

  const MealSlot(this.label, this.wireName);

  final String label;
  final String wireName;

  static MealSlot fromWire(String? value) {
    final normalized = value?.toLowerCase().trim();
    if (normalized == 'desert' ||
        normalized == 'desserts' ||
        normalized == 'sweets') {
      return MealSlot.dessert;
    }
    return MealSlot.values.firstWhere(
      (slot) => slot.wireName == normalized || slot.name == normalized,
      orElse: () => MealSlot.lunch,
    );
  }
}

enum IngredientCategory {
  fruit('Fruits', 'Produce Shelf'),
  vegetable('Vegetables', 'Crisper Shelf'),
  protein('Proteins', 'Chilled Shelf'),
  dairy('Dairy & Eggs', 'Dairy Shelf'),
  dryGoods('Dry Goods', 'Pantry Shelf'),
  spice('Spices', 'Spice Rack'),
  condiment('Oils & Condiments', 'Bottle Shelf'),
  liquid('Broths & Liquids', 'Pantry Shelf');

  const IngredientCategory(this.label, this.shelfName);

  final String label;
  final String shelfName;

  static IngredientCategory fromName(String? value) {
    switch (value) {
      case 'fruit':
        return IngredientCategory.fruit;
      case 'vegetable':
      case 'produce':
        return IngredientCategory.vegetable;
      case 'protein':
        return IngredientCategory.protein;
      case 'dairy':
        return IngredientCategory.dairy;
      case 'dryGoods':
      case 'grain':
      case 'pantry':
        return IngredientCategory.dryGoods;
      case 'spice':
        return IngredientCategory.spice;
      case 'condiment':
      case 'fat':
        return IngredientCategory.condiment;
      case 'liquid':
        return IngredientCategory.liquid;
      default:
        return IngredientCategory.dryGoods;
    }
  }
}

enum DietaryPreferenceGroup {
  medical('Medical & Allergens'),
  religious('Religious & Cultural'),
  lifestyle('Named & Lifestyle Diets');

  const DietaryPreferenceGroup(this.label);
  final String label;
}

/// Comprehensive dietary preferences covering medical/allergen needs,
/// religious & cultural rules, and named lifestyle diets.
enum DietaryPreference {
  // Medical & Allergens
  glutenFree(
    'Gluten-Free (Celiac)',
    DietaryPreferenceGroup.medical,
    'Excludes wheat, barley, rye, and gluten-containing sauces',
  ),
  dairyFree(
    'Dairy-Free / Lactose-Free',
    DietaryPreferenceGroup.medical,
    'Excludes milk, butter, cream, cheese, yogurt, and whey',
  ),
  nutFree(
    'Tree Nut-Free',
    DietaryPreferenceGroup.medical,
    'Excludes almonds, walnuts, cashews, pecans, pistachios, hazelnuts',
  ),
  peanutFree(
    'Peanut-Free',
    DietaryPreferenceGroup.medical,
    'Excludes peanuts and peanut butter',
  ),
  eggFree(
    'Egg-Free',
    DietaryPreferenceGroup.medical,
    'Excludes eggs and egg-based mayonnaise or dressings',
  ),
  soyFree(
    'Soy-Free',
    DietaryPreferenceGroup.medical,
    'Excludes tofu, tempeh, edamame, soy sauce, and miso',
  ),
  shellfishFree(
    'Shellfish-Free',
    DietaryPreferenceGroup.medical,
    'Excludes shrimp, crab, lobster, clams, mussels, oysters, scallops',
  ),
  fishFree(
    'Fish-Free',
    DietaryPreferenceGroup.medical,
    'Excludes finfish, anchovies, and fish sauce',
  ),
  sesameFree(
    'Sesame-Free',
    DietaryPreferenceGroup.medical,
    'Excludes sesame seeds, sesame oil, and tahini',
  ),
  lowSodium(
    'Low-Sodium',
    DietaryPreferenceGroup.medical,
    'Avoids high-sodium sauces/cured meats and caps sodium per serving',
  ),
  diabeticFriendly(
    'Diabetic-Friendly / Low-Sugar',
    DietaryPreferenceGroup.medical,
    'Avoids added sugars, syrups, and high-sugar desserts',
  ),
  lowFodmap(
    'Low-FODMAP',
    DietaryPreferenceGroup.medical,
    'Excludes onion, garlic, wheat, high-fructose fruits, and legumes',
  ),

  // Religious & Cultural
  halal(
    'Halal',
    DietaryPreferenceGroup.religious,
    'Excludes pork, bacon, ham, lard, gelatin, and alcohol',
  ),
  kosher(
    'Kosher',
    DietaryPreferenceGroup.religious,
    'Excludes pork and shellfish, and avoids mixing meat with dairy',
  ),
  hinduNoBeef(
    'Hindu (No Beef)',
    DietaryPreferenceGroup.religious,
    'Excludes beef, veal, and beef broths',
  ),
  jain(
    'Jain Vegetarian',
    DietaryPreferenceGroup.religious,
    'Excludes meat, fish, eggs, honey, and root vegetables (onion, garlic, potato)',
  ),
  buddhistVegetarian(
    'Buddhist Vegetarian',
    DietaryPreferenceGroup.religious,
    'Excludes meat, seafood, eggs, alcohol, and pungent alliums (onion, garlic)',
  ),

  // Named & Lifestyle Diets
  vegetarian(
    'Vegetarian',
    DietaryPreferenceGroup.lifestyle,
    'Excludes meat, poultry, seafood, and meat-based broths',
  ),
  vegan(
    'Vegan',
    DietaryPreferenceGroup.lifestyle,
    'Plant-based only: excludes meat, seafood, dairy, eggs, and honey',
  ),
  pescatarian(
    'Pescatarian',
    DietaryPreferenceGroup.lifestyle,
    'Excludes meat and poultry while allowing fish and shellfish',
  ),
  keto(
    'Keto / Low-Carb',
    DietaryPreferenceGroup.lifestyle,
    'Excludes grains, bread, pasta, rice, potatoes, and added sugars',
  ),
  paleo(
    'Paleo',
    DietaryPreferenceGroup.lifestyle,
    'Excludes grains, legumes, soy, dairy, and refined sugars',
  ),
  whole30(
    'Whole30',
    DietaryPreferenceGroup.lifestyle,
    'Excludes grains, legumes, soy, dairy, alcohol, and all sweeteners',
  ),
  mediterranean(
    'Mediterranean',
    DietaryPreferenceGroup.lifestyle,
    'Prioritizes plants, seafood & olive oil; avoids red & processed meats',
  );

  const DietaryPreference(this.label, this.group, this.description);

  final String label;
  final DietaryPreferenceGroup group;
  final String description;

  static DietaryPreference? fromName(String? raw) {
    if (raw == null) return null;
    for (final pref in DietaryPreference.values) {
      if (pref.name == raw) return pref;
    }
    return null;
  }
}

/// Complete 42-nutrient model aligned 1:1 with Android Google Health Connect
/// `androidx.health.connect.client.records.NutritionRecord`.
class NutritionInfo {
  const NutritionInfo({
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    this.energyFromFatKcal = 0,
    this.saturatedFatGrams = 0,
    this.transFatGrams = 0,
    this.unsaturatedFatGrams = 0,
    this.monounsaturatedFatGrams = 0,
    this.polyunsaturatedFatGrams = 0,
    this.fiberGrams = 0,
    this.sugarGrams = 0,
    this.cholesterolMg = 0,
    this.sodiumMg = 0,
    this.potassiumMg = 0,
    this.calciumMg = 0,
    this.ironMg = 0,
    this.magnesiumMg = 0,
    this.phosphorusMg = 0,
    this.zincMg = 0,
    this.seleniumMcg = 0,
    this.copperMg = 0,
    this.manganeseMg = 0,
    this.chlorideMg = 0,
    this.chromiumMcg = 0,
    this.iodineMcg = 0,
    this.molybdenumMcg = 0,
    this.vitaminAMcg = 0,
    this.thiaminMg = 0,
    this.riboflavinMg = 0,
    this.niacinMg = 0,
    this.pantothenicAcidMg = 0,
    this.vitaminB6Mg = 0,
    this.biotinMcg = 0,
    this.folateMcg = 0,
    this.folicAcidMcg = 0,
    this.vitaminB12Mcg = 0,
    this.vitaminCMg = 0,
    this.vitaminDMcg = 0,
    this.vitaminEMg = 0,
    this.vitaminKMcg = 0,
    this.caffeineMg = 0,
  });

  static const NutritionInfo zero = NutritionInfo(
    calories: 0,
    proteinGrams: 0,
    carbsGrams: 0,
    fatGrams: 0,
  );

  // Energy & Macros
  final double calories;
  final double energyFromFatKcal;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final double saturatedFatGrams;
  final double transFatGrams;
  final double unsaturatedFatGrams;
  final double monounsaturatedFatGrams;
  final double polyunsaturatedFatGrams;
  final double fiberGrams;
  final double sugarGrams;
  final double cholesterolMg;

  // Minerals (Health Connect)
  final double sodiumMg;
  final double potassiumMg;
  final double calciumMg;
  final double ironMg;
  final double magnesiumMg;
  final double phosphorusMg;
  final double zincMg;
  final double seleniumMcg;
  final double copperMg;
  final double manganeseMg;
  final double chlorideMg;
  final double chromiumMcg;
  final double iodineMcg;
  final double molybdenumMcg;

  // Vitamins (Health Connect)
  final double vitaminAMcg;
  final double thiaminMg; // B1
  final double riboflavinMg; // B2
  final double niacinMg; // B3
  final double pantothenicAcidMg; // B5
  final double vitaminB6Mg; // B6
  final double biotinMcg; // B7
  final double folateMcg; // B9
  final double folicAcidMcg;
  final double vitaminB12Mcg; // B12
  final double vitaminCMg;
  final double vitaminDMcg;
  final double vitaminEMg;
  final double vitaminKMcg;

  // Other
  final double caffeineMg;

  double get effectiveEnergyFromFatKcal =>
      energyFromFatKcal > 0 ? energyFromFatKcal : (fatGrams * 9.0);

  bool get hasExtendedMicronutrients =>
      magnesiumMg > 0 ||
      phosphorusMg > 0 ||
      zincMg > 0 ||
      vitaminB6Mg > 0 ||
      vitaminB12Mcg > 0 ||
      vitaminEMg > 0 ||
      vitaminKMcg > 0 ||
      folateMcg > 0 ||
      monounsaturatedFatGrams > 0 ||
      polyunsaturatedFatGrams > 0;

  NutritionInfo scale(double multiplier) {
    final factor = multiplier < 0 ? 0.0 : multiplier;
    return NutritionInfo(
      calories: calories * factor,
      energyFromFatKcal: energyFromFatKcal * factor,
      proteinGrams: proteinGrams * factor,
      carbsGrams: carbsGrams * factor,
      fatGrams: fatGrams * factor,
      saturatedFatGrams: saturatedFatGrams * factor,
      transFatGrams: transFatGrams * factor,
      unsaturatedFatGrams: unsaturatedFatGrams * factor,
      monounsaturatedFatGrams: monounsaturatedFatGrams * factor,
      polyunsaturatedFatGrams: polyunsaturatedFatGrams * factor,
      fiberGrams: fiberGrams * factor,
      sugarGrams: sugarGrams * factor,
      cholesterolMg: cholesterolMg * factor,
      sodiumMg: sodiumMg * factor,
      potassiumMg: potassiumMg * factor,
      calciumMg: calciumMg * factor,
      ironMg: ironMg * factor,
      magnesiumMg: magnesiumMg * factor,
      phosphorusMg: phosphorusMg * factor,
      zincMg: zincMg * factor,
      seleniumMcg: seleniumMcg * factor,
      copperMg: copperMg * factor,
      manganeseMg: manganeseMg * factor,
      chlorideMg: chlorideMg * factor,
      chromiumMcg: chromiumMcg * factor,
      iodineMcg: iodineMcg * factor,
      molybdenumMcg: molybdenumMcg * factor,
      vitaminAMcg: vitaminAMcg * factor,
      thiaminMg: thiaminMg * factor,
      riboflavinMg: riboflavinMg * factor,
      niacinMg: niacinMg * factor,
      pantothenicAcidMg: pantothenicAcidMg * factor,
      vitaminB6Mg: vitaminB6Mg * factor,
      biotinMcg: biotinMcg * factor,
      folateMcg: folateMcg * factor,
      folicAcidMcg: folicAcidMcg * factor,
      vitaminB12Mcg: vitaminB12Mcg * factor,
      vitaminCMg: vitaminCMg * factor,
      vitaminDMcg: vitaminDMcg * factor,
      vitaminEMg: vitaminEMg * factor,
      vitaminKMcg: vitaminKMcg * factor,
      caffeineMg: caffeineMg * factor,
    );
  }

  NutritionInfo operator +(NutritionInfo other) {
    return NutritionInfo(
      calories: calories + other.calories,
      energyFromFatKcal: energyFromFatKcal + other.energyFromFatKcal,
      proteinGrams: proteinGrams + other.proteinGrams,
      carbsGrams: carbsGrams + other.carbsGrams,
      fatGrams: fatGrams + other.fatGrams,
      saturatedFatGrams: saturatedFatGrams + other.saturatedFatGrams,
      transFatGrams: transFatGrams + other.transFatGrams,
      unsaturatedFatGrams: unsaturatedFatGrams + other.unsaturatedFatGrams,
      monounsaturatedFatGrams:
          monounsaturatedFatGrams + other.monounsaturatedFatGrams,
      polyunsaturatedFatGrams:
          polyunsaturatedFatGrams + other.polyunsaturatedFatGrams,
      fiberGrams: fiberGrams + other.fiberGrams,
      sugarGrams: sugarGrams + other.sugarGrams,
      cholesterolMg: cholesterolMg + other.cholesterolMg,
      sodiumMg: sodiumMg + other.sodiumMg,
      potassiumMg: potassiumMg + other.potassiumMg,
      calciumMg: calciumMg + other.calciumMg,
      ironMg: ironMg + other.ironMg,
      magnesiumMg: magnesiumMg + other.magnesiumMg,
      phosphorusMg: phosphorusMg + other.phosphorusMg,
      zincMg: zincMg + other.zincMg,
      seleniumMcg: seleniumMcg + other.seleniumMcg,
      copperMg: copperMg + other.copperMg,
      manganeseMg: manganeseMg + other.manganeseMg,
      chlorideMg: chlorideMg + other.chlorideMg,
      chromiumMcg: chromiumMcg + other.chromiumMcg,
      iodineMcg: iodineMcg + other.iodineMcg,
      molybdenumMcg: molybdenumMcg + other.molybdenumMcg,
      vitaminAMcg: vitaminAMcg + other.vitaminAMcg,
      thiaminMg: thiaminMg + other.thiaminMg,
      riboflavinMg: riboflavinMg + other.riboflavinMg,
      niacinMg: niacinMg + other.niacinMg,
      pantothenicAcidMg: pantothenicAcidMg + other.pantothenicAcidMg,
      vitaminB6Mg: vitaminB6Mg + other.vitaminB6Mg,
      biotinMcg: biotinMcg + other.biotinMcg,
      folateMcg: folateMcg + other.folateMcg,
      folicAcidMcg: folicAcidMcg + other.folicAcidMcg,
      vitaminB12Mcg: vitaminB12Mcg + other.vitaminB12Mcg,
      vitaminCMg: vitaminCMg + other.vitaminCMg,
      vitaminDMcg: vitaminDMcg + other.vitaminDMcg,
      vitaminEMg: vitaminEMg + other.vitaminEMg,
      vitaminKMcg: vitaminKMcg + other.vitaminKMcg,
      caffeineMg: caffeineMg + other.caffeineMg,
    );
  }

  NutritionInfo applyDelta({
    double caloriesDelta = 0,
    double proteinDelta = 0,
    double carbsDelta = 0,
    double fatDelta = 0,
  }) {
    final newFat = (fatGrams + fatDelta).clamp(0.0, 1000.0);
    return NutritionInfo(
      calories: (calories + caloriesDelta).clamp(0, 10000),
      energyFromFatKcal: energyFromFatKcal > 0
          ? (energyFromFatKcal + fatDelta * 9).clamp(0, 9000)
          : (newFat * 9),
      proteinGrams: (proteinGrams + proteinDelta).clamp(0, 1000),
      carbsGrams: (carbsGrams + carbsDelta).clamp(0, 1000),
      fatGrams: newFat,
      saturatedFatGrams: saturatedFatGrams,
      transFatGrams: transFatGrams,
      unsaturatedFatGrams: unsaturatedFatGrams,
      monounsaturatedFatGrams: monounsaturatedFatGrams,
      polyunsaturatedFatGrams: polyunsaturatedFatGrams,
      fiberGrams: fiberGrams,
      sugarGrams: sugarGrams,
      cholesterolMg: cholesterolMg,
      sodiumMg: sodiumMg,
      potassiumMg: potassiumMg,
      calciumMg: calciumMg,
      ironMg: ironMg,
      magnesiumMg: magnesiumMg,
      phosphorusMg: phosphorusMg,
      zincMg: zincMg,
      seleniumMcg: seleniumMcg,
      copperMg: copperMg,
      manganeseMg: manganeseMg,
      chlorideMg: chlorideMg,
      chromiumMcg: chromiumMcg,
      iodineMcg: iodineMcg,
      molybdenumMcg: molybdenumMcg,
      vitaminAMcg: vitaminAMcg,
      thiaminMg: thiaminMg,
      riboflavinMg: riboflavinMg,
      niacinMg: niacinMg,
      pantothenicAcidMg: pantothenicAcidMg,
      vitaminB6Mg: vitaminB6Mg,
      biotinMcg: biotinMcg,
      folateMcg: folateMcg,
      folicAcidMcg: folicAcidMcg,
      vitaminB12Mcg: vitaminB12Mcg,
      vitaminCMg: vitaminCMg,
      vitaminDMcg: vitaminDMcg,
      vitaminEMg: vitaminEMg,
      vitaminKMcg: vitaminKMcg,
      caffeineMg: caffeineMg,
    );
  }

  /// Fills only missing (== 0) micronutrient fields from [supplement] without
  /// ever modifying explicitly provided source macros.
  NutritionInfo mergeMissingFrom(NutritionInfo supplement) {
    double pick(double primary, double fallback) =>
        primary > 0 ? primary : fallback;
    return NutritionInfo(
      calories: calories,
      energyFromFatKcal: pick(energyFromFatKcal, supplement.effectiveEnergyFromFatKcal),
      proteinGrams: proteinGrams,
      carbsGrams: carbsGrams,
      fatGrams: fatGrams,
      saturatedFatGrams: pick(saturatedFatGrams, supplement.saturatedFatGrams),
      transFatGrams: pick(transFatGrams, supplement.transFatGrams),
      unsaturatedFatGrams:
          pick(unsaturatedFatGrams, supplement.unsaturatedFatGrams),
      monounsaturatedFatGrams:
          pick(monounsaturatedFatGrams, supplement.monounsaturatedFatGrams),
      polyunsaturatedFatGrams:
          pick(polyunsaturatedFatGrams, supplement.polyunsaturatedFatGrams),
      fiberGrams: pick(fiberGrams, supplement.fiberGrams),
      sugarGrams: pick(sugarGrams, supplement.sugarGrams),
      cholesterolMg: pick(cholesterolMg, supplement.cholesterolMg),
      sodiumMg: pick(sodiumMg, supplement.sodiumMg),
      potassiumMg: pick(potassiumMg, supplement.potassiumMg),
      calciumMg: pick(calciumMg, supplement.calciumMg),
      ironMg: pick(ironMg, supplement.ironMg),
      magnesiumMg: pick(magnesiumMg, supplement.magnesiumMg),
      phosphorusMg: pick(phosphorusMg, supplement.phosphorusMg),
      zincMg: pick(zincMg, supplement.zincMg),
      seleniumMcg: pick(seleniumMcg, supplement.seleniumMcg),
      copperMg: pick(copperMg, supplement.copperMg),
      manganeseMg: pick(manganeseMg, supplement.manganeseMg),
      chlorideMg: pick(chlorideMg, supplement.chlorideMg),
      chromiumMcg: pick(chromiumMcg, supplement.chromiumMcg),
      iodineMcg: pick(iodineMcg, supplement.iodineMcg),
      molybdenumMcg: pick(molybdenumMcg, supplement.molybdenumMcg),
      vitaminAMcg: pick(vitaminAMcg, supplement.vitaminAMcg),
      thiaminMg: pick(thiaminMg, supplement.thiaminMg),
      riboflavinMg: pick(riboflavinMg, supplement.riboflavinMg),
      niacinMg: pick(niacinMg, supplement.niacinMg),
      pantothenicAcidMg: pick(pantothenicAcidMg, supplement.pantothenicAcidMg),
      vitaminB6Mg: pick(vitaminB6Mg, supplement.vitaminB6Mg),
      biotinMcg: pick(biotinMcg, supplement.biotinMcg),
      folateMcg: pick(folateMcg, supplement.folateMcg),
      folicAcidMcg: pick(folicAcidMcg, supplement.folicAcidMcg),
      vitaminB12Mcg: pick(vitaminB12Mcg, supplement.vitaminB12Mcg),
      vitaminCMg: pick(vitaminCMg, supplement.vitaminCMg),
      vitaminDMcg: pick(vitaminDMcg, supplement.vitaminDMcg),
      vitaminEMg: pick(vitaminEMg, supplement.vitaminEMg),
      vitaminKMcg: pick(vitaminKMcg, supplement.vitaminKMcg),
      caffeineMg: pick(caffeineMg, supplement.caffeineMg),
    );
  }

  Map<String, dynamic> toJson() => {
        'calories': calories,
        'energyFromFatKcal': energyFromFatKcal,
        'proteinGrams': proteinGrams,
        'carbsGrams': carbsGrams,
        'fatGrams': fatGrams,
        'saturatedFatGrams': saturatedFatGrams,
        'transFatGrams': transFatGrams,
        'unsaturatedFatGrams': unsaturatedFatGrams,
        'monounsaturatedFatGrams': monounsaturatedFatGrams,
        'polyunsaturatedFatGrams': polyunsaturatedFatGrams,
        'fiberGrams': fiberGrams,
        'sugarGrams': sugarGrams,
        'cholesterolMg': cholesterolMg,
        'sodiumMg': sodiumMg,
        'potassiumMg': potassiumMg,
        'calciumMg': calciumMg,
        'ironMg': ironMg,
        'magnesiumMg': magnesiumMg,
        'phosphorusMg': phosphorusMg,
        'zincMg': zincMg,
        'seleniumMcg': seleniumMcg,
        'copperMg': copperMg,
        'manganeseMg': manganeseMg,
        'chlorideMg': chlorideMg,
        'chromiumMcg': chromiumMcg,
        'iodineMcg': iodineMcg,
        'molybdenumMcg': molybdenumMcg,
        'vitaminAMcg': vitaminAMcg,
        'thiaminMg': thiaminMg,
        'riboflavinMg': riboflavinMg,
        'niacinMg': niacinMg,
        'pantothenicAcidMg': pantothenicAcidMg,
        'vitaminB6Mg': vitaminB6Mg,
        'biotinMcg': biotinMcg,
        'folateMcg': folateMcg,
        'folicAcidMcg': folicAcidMcg,
        'vitaminB12Mcg': vitaminB12Mcg,
        'vitaminCMg': vitaminCMg,
        'vitaminDMcg': vitaminDMcg,
        'vitaminEMg': vitaminEMg,
        'vitaminKMcg': vitaminKMcg,
        'caffeineMg': caffeineMg,
      };

  factory NutritionInfo.fromJson(Map<String, dynamic> json) {
    double read(String key) => (json[key] as num?)?.toDouble() ?? 0.0;
    return NutritionInfo(
      calories: read('calories'),
      energyFromFatKcal: read('energyFromFatKcal'),
      proteinGrams: read('proteinGrams'),
      carbsGrams: read('carbsGrams'),
      fatGrams: read('fatGrams'),
      saturatedFatGrams: read('saturatedFatGrams'),
      transFatGrams: read('transFatGrams'),
      unsaturatedFatGrams: read('unsaturatedFatGrams'),
      monounsaturatedFatGrams: read('monounsaturatedFatGrams'),
      polyunsaturatedFatGrams: read('polyunsaturatedFatGrams'),
      fiberGrams: read('fiberGrams'),
      sugarGrams: read('sugarGrams'),
      cholesterolMg: read('cholesterolMg'),
      sodiumMg: read('sodiumMg'),
      potassiumMg: read('potassiumMg'),
      calciumMg: read('calciumMg'),
      ironMg: read('ironMg'),
      magnesiumMg: read('magnesiumMg'),
      phosphorusMg: read('phosphorusMg'),
      zincMg: read('zincMg'),
      seleniumMcg: read('seleniumMcg'),
      copperMg: read('copperMg'),
      manganeseMg: read('manganeseMg'),
      chlorideMg: read('chlorideMg'),
      chromiumMcg: read('chromiumMcg'),
      iodineMcg: read('iodineMcg'),
      molybdenumMcg: read('molybdenumMcg'),
      vitaminAMcg: read('vitaminAMcg'),
      thiaminMg: read('thiaminMg'),
      riboflavinMg: read('riboflavinMg'),
      niacinMg: read('niacinMg'),
      pantothenicAcidMg: read('pantothenicAcidMg'),
      vitaminB6Mg: read('vitaminB6Mg'),
      biotinMcg: read('biotinMcg'),
      folateMcg: read('folateMcg'),
      folicAcidMcg: read('folicAcidMcg'),
      vitaminB12Mcg: read('vitaminB12Mcg'),
      vitaminCMg: read('vitaminCMg'),
      vitaminDMcg: read('vitaminDMcg'),
      vitaminEMg: read('vitaminEMg'),
      vitaminKMcg: read('vitaminKMcg'),
      caffeineMg: read('caffeineMg'),
    );
  }
}

class IngredientProfile {
  const IngredientProfile({
    required this.key,
    required this.name,
    required this.category,
    required this.defaultUnit,
    required this.typicalShelfLifeDays,
    required this.nutritionPer100g,
    this.servingGrams = 100,
    this.servingLabel = '100 g',
    this.aliases = const [],
  });

  final String key;
  final String name;
  final IngredientCategory category;
  final String defaultUnit;
  final int typicalShelfLifeDays;
  final NutritionInfo nutritionPer100g;
  final double servingGrams;
  final String servingLabel;
  final List<String> aliases;

  NutritionInfo get nutritionPerServing =>
      nutritionPer100g.scale(servingGrams / 100.0);

  Map<String, dynamic> toJson() => {
        'key': key,
        'name': name,
        'category': category.name,
        'defaultUnit': defaultUnit,
        'typicalShelfLifeDays': typicalShelfLifeDays,
        'nutritionPer100g': nutritionPer100g.toJson(),
        'servingGrams': servingGrams,
        'servingLabel': servingLabel,
        'aliases': aliases,
      };

  factory IngredientProfile.fromJson(Map<String, dynamic> json) =>
      IngredientProfile(
        key: json['key'] as String,
        name: json['name'] as String,
        category: IngredientCategory.values.firstWhere(
          (c) => c.name == json['category'],
          orElse: () => IngredientCategory.vegetable,
        ),
        defaultUnit: (json['defaultUnit'] as String?) ?? 'item',
        typicalShelfLifeDays: (json['typicalShelfLifeDays'] as num?)?.toInt() ?? 7,
        nutritionPer100g: NutritionInfo.fromJson(
          (json['nutritionPer100g'] as Map<String, dynamic>?) ?? const {},
        ),
        servingGrams: (json['servingGrams'] as num?)?.toDouble() ?? 100,
        servingLabel: (json['servingLabel'] as String?) ?? '100 g',
        aliases: (json['aliases'] as List<dynamic>?)?.cast<String>() ?? const [],
      );
}

class PantryItem {
  const PantryItem({
    required this.id,
    required this.ingredientKey,
    required this.name,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.addedDate,
    required this.expirationDate,
    this.notes = '',
  });

  final String id;
  final String ingredientKey;
  final String name;
  final IngredientCategory category;
  final double quantity;
  final String unit;
  final DateTime addedDate;
  final DateTime expirationDate;
  final String notes;

  int daysUntilExpiration([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(
      expirationDate.year,
      expirationDate.month,
      expirationDate.day,
    );
    return expiry.difference(today).inDays;
  }

  bool isExpired([DateTime? reference]) => daysUntilExpiration(reference) < 0;

  bool isExpiringSoon([DateTime? reference]) {
    final days = daysUntilExpiration(reference);
    return days >= 0 && days <= 3;
  }

  PantryItem copyWith({
    String? id,
    String? ingredientKey,
    String? name,
    IngredientCategory? category,
    double? quantity,
    String? unit,
    DateTime? addedDate,
    DateTime? expirationDate,
    String? notes,
  }) {
    return PantryItem(
      id: id ?? this.id,
      ingredientKey: ingredientKey ?? this.ingredientKey,
      name: name ?? this.name,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      addedDate: addedDate ?? this.addedDate,
      expirationDate: expirationDate ?? this.expirationDate,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'ingredientKey': ingredientKey,
        'name': name,
        'category': category.name,
        'quantity': quantity,
        'unit': unit,
        'addedDate': addedDate.toIso8601String(),
        'expirationDate': expirationDate.toIso8601String(),
        'notes': notes,
      };

  factory PantryItem.fromJson(Map<String, dynamic> json) {
    return PantryItem(
      id: json['id'] as String,
      ingredientKey: json['ingredientKey'] as String,
      name: json['name'] as String,
      category: IngredientCategory.fromName(json['category'] as String?),
      quantity: (json['quantity'] as num).toDouble(),
      unit: json['unit'] as String,
      addedDate: DateTime.parse(json['addedDate'] as String),
      expirationDate: DateTime.parse(json['expirationDate'] as String),
      notes: (json['notes'] as String?) ?? '',
    );
  }
}

class EquipmentItem {
  const EquipmentItem({
    required this.id,
    required this.name,
    required this.category,
    required this.isOwned,
  });

  final String id;
  final String name;
  final String category;
  final bool isOwned;

  EquipmentItem copyWith({
    String? id,
    String? name,
    String? category,
    bool? isOwned,
  }) {
    return EquipmentItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      isOwned: isOwned ?? this.isOwned,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'isOwned': isOwned,
      };

  factory EquipmentItem.fromJson(Map<String, dynamic> json) {
    return EquipmentItem(
      id: json['id'] as String,
      name: json['name'] as String,
      category: (json['category'] as String?) ?? 'Kitchen',
      isOwned: (json['isOwned'] as bool?) ?? true,
    );
  }
}

class RecipeIngredient {
  const RecipeIngredient({
    required this.ingredientKey,
    required this.name,
    required this.quantity,
    required this.unit,
    this.note = '',
    this.optional = false,
  });

  final String ingredientKey;
  final String name;
  final double quantity;
  final String unit;
  final String note;
  final bool optional;

  String get formattedAmount => formattedAmountForScale(1.0);

  /// Intelligently scales ingredient measurements using kitchen-friendly fractions
  /// (`1/4`, `1/3`, `1/2`, `2/3`, `3/4`, `1 1/2`) and clean singular/plural units.
  String formattedAmountForScale(double scale) {
    final scaled = quantity * scale;
    if (scaled <= 0) return unit;

    final qtyText = _formatKitchenQuantity(scaled);
    if (unit.isEmpty) return qtyText;
    final formattedUnit = _pluralizeKitchenUnit(unit, scaled);
    return '$qtyText $formattedUnit';
  }

  static String _formatKitchenQuantity(double value) {
    final whole = value.floor();
    final frac = value - whole;

    // Snap close to standard kitchen fractions
    const fractions = [
      (0.0, ''),
      (0.125, '1/8'),
      (0.25, '1/4'),
      (1 / 3, '1/3'),
      (0.5, '1/2'),
      (2 / 3, '2/3'),
      (0.75, '3/4'),
      (1.0, 'WHOLE'),
    ];

    String? bestFrac;
    double bestDiff = 0.045;
    for (final (target, label) in fractions) {
      final diff = (frac - target).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        bestFrac = label;
      }
    }

    if (bestFrac != null) {
      if (bestFrac == 'WHOLE') return '${whole + 1}';
      if (bestFrac.isEmpty) return whole == 0 ? '1/8' : '$whole';
      return whole == 0 ? bestFrac : '$whole $bestFrac';
    }

    final rounded = (value * 10).round() / 10.0;
    return rounded == rounded.roundToDouble()
        ? rounded.toInt().toString()
        : rounded.toStringAsFixed(1);
  }

  static String _pluralizeKitchenUnit(String rawUnit, double qty) {
    final trimmed = rawUnit.trim();
    final lower = trimmed.toLowerCase();
    final plural = qty > 1.001;
    const countable = {
      'cup': 'cups',
      'cups': 'cups',
      'clove': 'cloves',
      'cloves': 'cloves',
      'slice': 'slices',
      'slices': 'slices',
      'can': 'cans',
      'cans': 'cans',
      'stalk': 'stalks',
      'stalks': 'stalks',
      'sprig': 'sprigs',
      'sprigs': 'sprigs',
      'leaf': 'leaves',
      'leaves': 'leaves',
      'fillet': 'fillets',
      'fillets': 'fillets',
      'sheet': 'sheets',
      'sheets': 'sheets',
    };
    const singularOf = {
      'cups': 'cup',
      'cloves': 'clove',
      'slices': 'slice',
      'cans': 'can',
      'stalks': 'stalk',
      'sprigs': 'sprig',
      'leaves': 'leaf',
      'fillets': 'fillet',
      'sheets': 'sheet',
    };
    if (plural && countable.containsKey(lower)) {
      return countable[lower]!;
    }
    if (!plural && singularOf.containsKey(lower)) {
      return singularOf[lower]!;
    }
    return trimmed;
  }

  Map<String, dynamic> toJson() => {
        'ingredientKey': ingredientKey,
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'note': note,
        'optional': optional,
      };

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      ingredientKey: json['ingredientKey'] as String,
      name: json['name'] as String,
      quantity: (json['quantity'] as num).toDouble(),
      unit: (json['unit'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      optional: (json['optional'] as bool?) ?? false,
    );
  }
}

class CookingStep {
  const CookingStep({
    required this.stepNumber,
    required this.title,
    required this.instruction,
    this.durationMinutes,
  });

  final int stepNumber;
  final String title;
  final String instruction;
  final int? durationMinutes;

  Map<String, dynamic> toJson() => {
        'stepNumber': stepNumber,
        'title': title,
        'instruction': instruction,
        'durationMinutes': durationMinutes,
      };

  factory CookingStep.fromJson(Map<String, dynamic> json) {
    return CookingStep(
      stepNumber: (json['stepNumber'] as num).toInt(),
      title: (json['title'] as String?) ?? 'Step',
      instruction: json['instruction'] as String,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt(),
    );
  }
}

class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.description,
    required this.mealSlots,
    required this.servings,
    required this.prepMinutes,
    required this.cookMinutes,
    required this.ingredients,
    required this.requiredEquipmentIds,
    required this.steps,
    required this.nutritionPerServing,
    required this.sourceName,
    this.sourceUrl,
    this.imageUrl,
    this.tags = const [],
    this.isUserCreated = false,
    this.useCalculatedNutrition = false,
    this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final List<MealSlot> mealSlots;
  final int servings;
  final int prepMinutes;
  final int cookMinutes;
  final List<RecipeIngredient> ingredients;
  final List<String> requiredEquipmentIds;
  final List<CookingStep> steps;
  final NutritionInfo nutritionPerServing;
  final String sourceName;
  final String? sourceUrl;
  final String? imageUrl;
  final List<String> tags;
  final bool isUserCreated;
  final bool useCalculatedNutrition;
  final DateTime? createdAt;

  int get totalMinutes => prepMinutes + cookMinutes;

  /// Every recipe is guaranteed to have a primary default meal type
  /// (Breakfast, Lunch, Dinner, Snacks, or Dessert).
  MealSlot get defaultMealSlot =>
      mealSlots.isNotEmpty ? mealSlots.first : MealSlot.dinner;

  Recipe copyWith({
    String? id,
    String? title,
    String? description,
    List<MealSlot>? mealSlots,
    int? servings,
    int? prepMinutes,
    int? cookMinutes,
    List<RecipeIngredient>? ingredients,
    List<String>? requiredEquipmentIds,
    List<CookingStep>? steps,
    NutritionInfo? nutritionPerServing,
    String? sourceName,
    String? sourceUrl,
    bool clearSourceUrl = false,
    String? imageUrl,
    bool clearImageUrl = false,
    List<String>? tags,
    bool? isUserCreated,
    bool? useCalculatedNutrition,
    DateTime? createdAt,
  }) {
    return Recipe(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      mealSlots: mealSlots ?? this.mealSlots,
      servings: servings ?? this.servings,
      prepMinutes: prepMinutes ?? this.prepMinutes,
      cookMinutes: cookMinutes ?? this.cookMinutes,
      ingredients: ingredients ?? this.ingredients,
      requiredEquipmentIds: requiredEquipmentIds ?? this.requiredEquipmentIds,
      steps: steps ?? this.steps,
      nutritionPerServing: nutritionPerServing ?? this.nutritionPerServing,
      sourceName: sourceName ?? this.sourceName,
      sourceUrl: clearSourceUrl ? null : (sourceUrl ?? this.sourceUrl),
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      tags: tags ?? this.tags,
      isUserCreated: isUserCreated ?? this.isUserCreated,
      useCalculatedNutrition:
          useCalculatedNutrition ?? this.useCalculatedNutrition,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static final RegExp _explicitDessertTagRe = RegExp(
    r'\b(dessert|desserts|desert|dessert\s*&\s*sweet|pastry|pastries|confectionery|baking\s+sweet)\b',
    caseSensitive: false,
  );
  static final RegExp _strongDessertRe = RegExp(
    r'\b(dessert|desserts|desert|cake|cakes|cupcake|cupcakes|cookie|cookies|brownie|brownies|blondie|blondies|cheesecake|cheesecakes|ice\s+cream|sorbet|gelato|froyo|fudge|truffle|truffles|cobbler|crumble|tiramisu|flan|panna\s+cotta|macaron|macarons|macaroon|macaroons|donut|donuts|doughnut|doughnuts|eclair|eclairs|cannoli|baklava|churro|churros|shortbread|biscotti|meringue|pavlova|souffle|sundae|milkshake|toffee|brittle|praline|gateau|torte|strudel|profiterole|profiteroles|creme\s+brulee|beignet|beignets|bundt|clafoutis|madeleine|madeleines|affogato|granita|zabaglione|semifreddo|tres\s+leches|gulab\s+jamun|halwa|kulfi|mochi|smores|mousse|tart|tarts|tartlet|tartlets|galette|banana\s+bread|pumpkin\s+bread|zucchini\s+bread|gingerbread|cinnamon\s+roll|cinnamon\s+rolls|sweet\s+bread|apple\s+crisp|berry\s+crisp|peach\s+crisp|pear\s+crisp|fruit\s+crisp|rhubarb\s+crisp|pie|pies|pudding|puddings|custard|kransekake|alfajores|anzac\s+biscuits|beavertails|apam\s+balik|arnhemse\s+meisjes|baghlaw|arroz\s+con\s+leche|turkish\s+delight|sticky\s+toffee|treacle|banoffee|boterkoek|budino)\b',
    caseSensitive: false,
  );
  static final RegExp _savoryOverrideRe = RegExp(
    r'\b(beef|chicken|pork|lamb|steak|kidney|fish|salmon|tuna|cod|haddock|shrimp|prawn|crab|lobster|turkey|ham|bacon|sausage|meat|mutton|venison|shepherd|shepherds|cottage\s+pie|cumberland|scotch\s+pie|summer\s+squash|squash\s+pie|(?<!sweet )potato|vegetable|spinach|leek|onion|mushroom|macaroni|cheese\s+pie|corn\s+pie|crab\s+cake|crab\s+cakes|fish\s+cake|fish\s+cakes|potato\s+cake|rice\s+cake|yorkshire|black\s+pudding|chilli|chili|curry|mustard|oyster|rappie|prosciutto|brie|savory|savoury|tamale|oat|oats|oatmeal|protein\s+shake|protein\s+oat|smoothie|pancake|pancakes|waffle|waffles|frittata|omelet)\b',
    caseSensitive: false,
  );
  static final RegExp _sweetWordRe = RegExp(
    r'\b(apple|blackberry|blueberry|strawberry|raspberry|cherry|peach|pear|plum|lemon|lime|orange|banana|chocolate|cocoa|vanilla|caramel|butterscotch|toffee|cinnamon|pumpkin|pecan|sugar|honey|maple|coconut|mango|pineapple|rhubarb|fig|date|nutella|oreo|fudge|sweet|berry|berries|apricot|almond|hazelnut)\b',
    caseSensitive: false,
  );
  static final RegExp _breakfastRe = RegExp(
    r'\b(breakfast|brunch|oat|oats|oatmeal|pancake|pancakes|waffle|waffles|omelet|omelette|frittata|smoothie|granola|muffin|muffins|porridge|hash|scramble|french\s+toast|avocado\s+toast|eggs?\s+benedict|shakshuka)\b',
    caseSensitive: false,
  );
  static final RegExp _lunchRe = RegExp(
    r'\b(salad|sandwich|sandwiches|wrap|wraps|panini|lunch|bowl|bowls|quesadilla|burger|burgers|taco|tacos|burrito|pita|tartine|melt|club|blt)\b',
    caseSensitive: false,
  );
  static final RegExp _dinnerRe = RegExp(
    r'\b(dinner|main|entree|stew|curry|roast|roasted|pasta|spaghetti|noodle|noodles|risotto|stir[- ]?fry|casserole|chili|chilli|steak|salmon|fish|chicken|beef|pork|lamb|shrimp|prawn|seafood|soup|lasagna|goulash|shepherd|shepherds|pilaf|paella|ramen|pho|tagine|braise|braised|skillet)\b',
    caseSensitive: false,
  );
  static final RegExp _snackRe = RegExp(
    r'\b(snack|snacks|bites|dip|hummus|guacamole|energy\s+ball|energy\s+balls|appetizer|starter|side|sidedish|trail\s+mix|popcorn|nuts|edamame|crackers|chips|salsa|bruschetta|crostini)\b',
    caseSensitive: false,
  );

  /// Returns true when the recipe title/tags indicate a true dessert (excluding
  /// savory pies/puddings/cakes and breakfast oats/shakes).
  static bool isLikelyDessert({
    required String title,
    List<String> tags = const [],
  }) {
    final lowerTitle = title.toLowerCase();
    final lowerTags = tags.join(' ').toLowerCase();
    final hasExplicitTag = _explicitDessertTagRe.hasMatch(lowerTags);
    final isSavoryTitle = _savoryOverrideRe.hasMatch(lowerTitle);
    final hasBreakfastTitle = _breakfastRe.hasMatch(lowerTitle);
    final isProteinShake = lowerTitle.contains('protein shake') ||
        lowerTitle.contains('protein oats');

    if (hasBreakfastTitle || isProteinShake) {
      return false;
    }
    if (isSavoryTitle && !hasExplicitTag) {
      return false;
    }
    // Even if a noisy upstream source tagged "Beef and Mustard Pie" as dessert,
    // check explicit savory meats/fish/cheese pies first.
    if (RegExp(
      r'\b(beef|chicken|pork|lamb|steak|kidney|fish|salmon|tuna|shrimp|prawn|crab|turkey|ham|bacon|sausage|meat|shepherd|shepherds|oyster|yorkshire|black\s+pudding|prosciutto|brie|chilli|chili|curry|mustard|macaroni|squash|(?<!sweet )potato|vegetable|spinach|leek|mushroom)\b',
      caseSensitive: false,
    ).hasMatch(lowerTitle)) {
      return false;
    }
    if (hasExplicitTag) {
      return true;
    }
    if (_strongDessertRe.hasMatch(lowerTitle)) {
      // Bare "cake" / "pie" / "tart" / "pudding" with sweet cues or no savory words
      if (RegExp(r'\b(pie|pies|pudding|puddings|tart|tarts|cake|cakes|galette)\b',
              caseSensitive: false)
          .hasMatch(lowerTitle)) {
        return !isSavoryTitle || _sweetWordRe.hasMatch(lowerTitle);
      }
      return true;
    }
    return false;
  }

  /// Classifies a recipe into one or more accurate [MealSlot]s using title,
  /// tags, and calories with Dessert detection and savory-pie protection.
  static List<MealSlot> classifyMealSlots({
    String title = '',
    List<String> tags = const [],
    double calories = 0,
  }) {
    final lowerTitle = title.toLowerCase();
    final blob = '$title ${tags.join(' ')}'.toLowerCase();

    if (isLikelyDessert(title: title, tags: tags)) {
      return const [MealSlot.dessert];
    }

    final slots = <MealSlot>[];
    if (_breakfastRe.hasMatch(blob)) {
      slots.add(MealSlot.breakfast);
    }
    if (_lunchRe.hasMatch(blob)) {
      slots.add(MealSlot.lunch);
    }
    if (_dinnerRe.hasMatch(blob)) {
      slots.add(MealSlot.dinner);
    }
    if (_snackRe.hasMatch(blob) ||
        (slots.isEmpty && calories > 0 && calories <= 250)) {
      slots.add(MealSlot.snack);
    }

    // Special guard: savory toast (e.g. avocado/egg/ricotta toast) shouldn't be dessert or empty
    if (slots.isEmpty && lowerTitle.contains('toast')) {
      slots.add(MealSlot.breakfast);
    }
    if (slots.isEmpty) {
      slots.add(MealSlot.dinner);
    }
    return slots;
  }

  /// Guarantees a non-empty list of [MealSlot]s by inferring a sensible default
  /// from recipe title, tags, and calories if none were explicitly provided.
  static List<MealSlot> ensureDefaultMealSlots(
    List<MealSlot> rawSlots, {
    String title = '',
    List<String> tags = const [],
    double calories = 0,
  }) {
    if (rawSlots.isNotEmpty) return rawSlots;
    return classifyMealSlots(
      title: title,
      tags: tags,
      calories: calories,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'mealSlots': ensureDefaultMealSlots(
          mealSlots,
          title: title,
          tags: tags,
          calories: nutritionPerServing.calories,
        ).map((m) => m.wireName).toList(),
        'servings': servings,
        'prepMinutes': prepMinutes,
        'cookMinutes': cookMinutes,
        'ingredients': ingredients.map((i) => i.toJson()).toList(),
        'requiredEquipmentIds': requiredEquipmentIds,
        'steps': steps.map((s) => s.toJson()).toList(),
        'nutritionPerServing': nutritionPerServing.toJson(),
        'sourceName': sourceName,
        'sourceUrl': sourceUrl,
        'imageUrl': imageUrl,
        'tags': tags,
        'isUserCreated': isUserCreated,
        'useCalculatedNutrition': useCalculatedNutrition,
        'createdAt': createdAt?.toIso8601String(),
      };

  String toShareJson() => const JsonEncoder.withIndent('  ').convert({
        'format': 'stew_pot_recipe_v1',
        'recipe': toJson(),
      });

  factory Recipe.fromJson(Map<String, dynamic> json) {
    final title = json['title'] as String;
    final tags =
        ((json['tags'] as List?) ?? []).map((e) => e.toString()).toList();
    final nutrition = NutritionInfo.fromJson(
      (json['nutritionPerServing'] as Map<String, dynamic>?) ?? {},
    );
    final rawSlots = ((json['mealSlots'] as List?) ?? const [])
        .map((e) => MealSlot.fromWire(e as String?))
        .toList();
    return Recipe(
      id: json['id'] as String,
      title: title,
      description: (json['description'] as String?) ?? '',
      mealSlots: ensureDefaultMealSlots(
        rawSlots,
        title: title,
        tags: tags,
        calories: nutrition.calories,
      ),
      servings: (json['servings'] as num?)?.toInt() ?? 1,
      prepMinutes: (json['prepMinutes'] as num?)?.toInt() ?? 10,
      cookMinutes: (json['cookMinutes'] as num?)?.toInt() ?? 15,
      ingredients: ((json['ingredients'] as List?) ?? [])
          .map((e) => RecipeIngredient.fromJson(e as Map<String, dynamic>))
          .toList(),
      requiredEquipmentIds: ((json['requiredEquipmentIds'] as List?) ?? [])
          .map((e) => e.toString())
          .toList(),
      steps: ((json['steps'] as List?) ?? [])
          .map((e) => CookingStep.fromJson(e as Map<String, dynamic>))
          .toList(),
      nutritionPerServing: nutrition,
      sourceName: (json['sourceName'] as String?) ?? 'Stew Pot Community',
      sourceUrl: json['sourceUrl'] as String?,
      imageUrl: json['imageUrl'] as String?,
      tags: tags,
      isUserCreated: (json['isUserCreated'] as bool?) ?? false,
      useCalculatedNutrition:
          (json['useCalculatedNutrition'] as bool?) ?? false,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }
}

class PlannedMeal {
  const PlannedMeal({
    required this.id,
    required this.recipeId,
    required this.date,
    required this.slot,
    this.servings = 1.0,
    this.notes = '',
    this.isCompleted = false,
  });

  final String id;
  final String recipeId;
  final DateTime date;
  final MealSlot slot;
  final double servings;
  final String notes;
  final bool isCompleted;

  DateTime get normalizedDate => DateTime(date.year, date.month, date.day);

  PlannedMeal copyWith({
    String? id,
    String? recipeId,
    DateTime? date,
    MealSlot? slot,
    double? servings,
    String? notes,
    bool? isCompleted,
  }) {
    return PlannedMeal(
      id: id ?? this.id,
      recipeId: recipeId ?? this.recipeId,
      date: date ?? this.date,
      slot: slot ?? this.slot,
      servings: servings ?? this.servings,
      notes: notes ?? this.notes,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'recipeId': recipeId,
        'date': normalizedDate.toIso8601String(),
        'slot': slot.wireName,
        'servings': servings,
        'notes': notes,
        'isCompleted': isCompleted,
      };

  factory PlannedMeal.fromJson(Map<String, dynamic> json) {
    final parsed = DateTime.parse(json['date'] as String);
    return PlannedMeal(
      id: json['id'] as String,
      recipeId: json['recipeId'] as String,
      date: DateTime(parsed.year, parsed.month, parsed.day),
      slot: MealSlot.fromWire(json['slot'] as String?),
      servings: (json['servings'] as num?)?.toDouble() ?? 1.0,
      notes: (json['notes'] as String?) ?? '',
      isCompleted: (json['isCompleted'] as bool?) ?? false,
    );
  }
}

class SubstitutionOption {
  const SubstitutionOption({
    required this.originalKey,
    required this.substituteKey,
    required this.substituteName,
    required this.ratioText,
    required this.culinaryNote,
    required this.caloriesDelta,
    required this.proteinDelta,
    required this.carbsDelta,
    required this.fatDelta,
    required this.compatibilityScore,
    this.inPantry = false,
    this.expiringSoon = false,
  });

  final String originalKey;
  final String substituteKey;
  final String substituteName;
  final String ratioText;
  final String culinaryNote;
  final double caloriesDelta;
  final double proteinDelta;
  final double carbsDelta;
  final double fatDelta;
  final double compatibilityScore;
  final bool inPantry;
  final bool expiringSoon;

  String get macroDeltaLabel {
    final parts = <String>[];
    void addPart(double delta, String suffix) {
      if (delta.abs() >= 1) {
        final sign = delta > 0 ? '+' : '';
        parts.add('$sign${delta.round()}$suffix');
      }
    }

    addPart(caloriesDelta, ' kcal');
    addPart(proteinDelta, 'g P');
    addPart(carbsDelta, 'g C');
    addPart(fatDelta, 'g F');
    return parts.isEmpty ? 'Similar macros' : parts.join(' • ');
  }

  SubstitutionOption copyWith({bool? inPantry, bool? expiringSoon}) {
    return SubstitutionOption(
      originalKey: originalKey,
      substituteKey: substituteKey,
      substituteName: substituteName,
      ratioText: ratioText,
      culinaryNote: culinaryNote,
      caloriesDelta: caloriesDelta,
      proteinDelta: proteinDelta,
      carbsDelta: carbsDelta,
      fatDelta: fatDelta,
      compatibilityScore: compatibilityScore,
      inPantry: inPantry ?? this.inPantry,
      expiringSoon: expiringSoon ?? this.expiringSoon,
    );
  }
}

class MealSuggestion {
  const MealSuggestion({
    required this.recipe,
    required this.slot,
    required this.matchScore,
    required this.matchedIngredientCount,
    required this.substitutedIngredientCount,
    required this.missingIngredientCount,
    required this.expiringSoonMatches,
    required this.missingEquipmentIds,
    required this.recommendedSubstitutions,
    required this.fitsRemainingMacros,
  });

  final Recipe recipe;
  final MealSlot slot;
  final double matchScore;
  final int matchedIngredientCount;
  final int substitutedIngredientCount;
  final int missingIngredientCount;
  final List<String> expiringSoonMatches;
  final List<String> missingEquipmentIds;
  final Map<String, SubstitutionOption> recommendedSubstitutions;
  final bool fitsRemainingMacros;

  int get totalRequiredIngredients =>
      matchedIngredientCount +
      substitutedIngredientCount +
      missingIngredientCount;

  bool get isReadyToCook =>
      missingIngredientCount == 0 && missingEquipmentIds.isEmpty;

  String get readinessLabel {
    if (missingEquipmentIds.isNotEmpty) {
      return 'Needs ${missingEquipmentIds.length} gear item';
    }
    if (missingIngredientCount == 0 && substitutedIngredientCount == 0) {
      return 'All ingredients on hand';
    }
    if (missingIngredientCount == 0 && substitutedIngredientCount > 0) {
      return 'Ready with $substitutedIngredientCount substitution${substitutedIngredientCount > 1 ? 's' : ''}';
    }
    return 'Missing $missingIngredientCount item${missingIngredientCount > 1 ? 's' : ''}';
  }
}

class MealLogEntry {
  const MealLogEntry({
    required this.id,
    required this.recipeId,
    required this.recipeTitle,
    required this.slot,
    required this.servings,
    required this.loggedAt,
    required this.nutrition,
    this.imageUrl,
    this.appliedSubstitutions = const [],
    this.healthConnectSynced = false,
    this.healthConnectRecordId,
  });

  final String id;
  final String recipeId;
  final String recipeTitle;
  final MealSlot slot;
  final double servings;
  final DateTime loggedAt;
  final NutritionInfo nutrition;
  final String? imageUrl;
  final List<String> appliedSubstitutions;
  final bool healthConnectSynced;
  final String? healthConnectRecordId;

  MealLogEntry copyWith({
    MealSlot? slot,
    DateTime? loggedAt,
    bool? healthConnectSynced,
    String? healthConnectRecordId,
  }) {
    return MealLogEntry(
      id: id,
      recipeId: recipeId,
      recipeTitle: recipeTitle,
      slot: slot ?? this.slot,
      servings: servings,
      loggedAt: loggedAt ?? this.loggedAt,
      nutrition: nutrition,
      imageUrl: imageUrl,
      appliedSubstitutions: appliedSubstitutions,
      healthConnectSynced: healthConnectSynced ?? this.healthConnectSynced,
      healthConnectRecordId:
          healthConnectRecordId ?? this.healthConnectRecordId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'recipeId': recipeId,
        'recipeTitle': recipeTitle,
        'slot': slot.wireName,
        'servings': servings,
        'loggedAt': loggedAt.toIso8601String(),
        'nutrition': nutrition.toJson(),
        'imageUrl': imageUrl,
        'appliedSubstitutions': appliedSubstitutions,
        'healthConnectSynced': healthConnectSynced,
        'healthConnectRecordId': healthConnectRecordId,
      };

  factory MealLogEntry.fromJson(Map<String, dynamic> json) {
    return MealLogEntry(
      id: json['id'] as String,
      recipeId: json['recipeId'] as String,
      recipeTitle: json['recipeTitle'] as String,
      slot: MealSlot.fromWire(json['slot'] as String?),
      servings: (json['servings'] as num).toDouble(),
      loggedAt: DateTime.parse(json['loggedAt'] as String),
      nutrition:
          NutritionInfo.fromJson(json['nutrition'] as Map<String, dynamic>),
      imageUrl: json['imageUrl'] as String?,
      appliedSubstitutions: ((json['appliedSubstitutions'] as List?) ?? [])
          .map((e) => e.toString())
          .toList(),
      healthConnectSynced: (json['healthConnectSynced'] as bool?) ?? false,
      healthConnectRecordId: json['healthConnectRecordId'] as String?,
    );
  }
}

class DailyMacroTargets {
  const DailyMacroTargets({
    this.calories = 2100,
    this.proteinGrams = 150,
    this.carbsGrams = 210,
    this.fatGrams = 70,
    this.fiberGrams = 30,
    this.sodiumMg = 2300,
  });

  final double calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final double fiberGrams;
  final double sodiumMg;

  DailyMacroTargets copyWith({
    double? calories,
    double? proteinGrams,
    double? carbsGrams,
    double? fatGrams,
    double? fiberGrams,
    double? sodiumMg,
  }) {
    return DailyMacroTargets(
      calories: calories ?? this.calories,
      proteinGrams: proteinGrams ?? this.proteinGrams,
      carbsGrams: carbsGrams ?? this.carbsGrams,
      fatGrams: fatGrams ?? this.fatGrams,
      fiberGrams: fiberGrams ?? this.fiberGrams,
      sodiumMg: sodiumMg ?? this.sodiumMg,
    );
  }

  Map<String, dynamic> toJson() => {
        'calories': calories,
        'proteinGrams': proteinGrams,
        'carbsGrams': carbsGrams,
        'fatGrams': fatGrams,
        'fiberGrams': fiberGrams,
        'sodiumMg': sodiumMg,
      };

  factory DailyMacroTargets.fromJson(Map<String, dynamic> json) {
    double read(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    return DailyMacroTargets(
      calories: read('calories', 2100),
      proteinGrams: read('proteinGrams', 150),
      carbsGrams: read('carbsGrams', 210),
      fatGrams: read('fatGrams', 70),
      fiberGrams: read('fiberGrams', 30),
      sodiumMg: read('sodiumMg', 2300),
    );
  }
}

class RecipeFeed {
  const RecipeFeed({
    required this.id,
    required this.name,
    required this.feedUrl,
    this.siteUrl = '',
    this.sourceType = 'rss',
    this.category = 'Everyday',
    this.enabled = true,
    this.isBuiltIn = false,
    this.lastSyncedAt,
    this.importedCount = 0,
    this.lastError,
  });

  final String id;
  final String name;
  final String feedUrl;
  final String siteUrl;

  /// Supported source adapters: `'rss'`, `'sitemap'`, `'themealdb'`.
  final String sourceType;
  final String category;
  final bool enabled;
  final bool isBuiltIn;
  final DateTime? lastSyncedAt;
  final int importedCount;
  final String? lastError;

  RecipeFeed copyWith({
    String? name,
    String? feedUrl,
    String? siteUrl,
    String? sourceType,
    String? category,
    bool? enabled,
    DateTime? lastSyncedAt,
    int? importedCount,
    String? lastError,
    bool clearError = false,
  }) {
    return RecipeFeed(
      id: id,
      name: name ?? this.name,
      feedUrl: feedUrl ?? this.feedUrl,
      siteUrl: siteUrl ?? this.siteUrl,
      sourceType: sourceType ?? this.sourceType,
      category: category ?? this.category,
      enabled: enabled ?? this.enabled,
      isBuiltIn: isBuiltIn,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      importedCount: importedCount ?? this.importedCount,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'feed_url': feedUrl,
        'site_url': siteUrl,
        'source_type': sourceType,
        'category': category,
        'enabled': enabled ? 1 : 0,
        'is_built_in': isBuiltIn ? 1 : 0,
        'last_synced_at': lastSyncedAt?.toIso8601String(),
        'imported_count': importedCount,
        'last_error': lastError,
      };

  factory RecipeFeed.fromMap(Map<String, dynamic> map) {
    return RecipeFeed(
      id: map['id'] as String,
      name: map['name'] as String,
      feedUrl: map['feed_url'] as String,
      siteUrl: (map['site_url'] as String?) ?? '',
      sourceType: (map['source_type'] as String?) ?? 'rss',
      category: (map['category'] as String?) ?? 'Everyday',
      enabled: (map['enabled'] as num?)?.toInt() != 0,
      isBuiltIn: (map['is_built_in'] as num?)?.toInt() == 1,
      lastSyncedAt: map['last_synced_at'] != null
          ? DateTime.tryParse(map['last_synced_at'] as String)
          : null,
      importedCount: (map['imported_count'] as num?)?.toInt() ?? 0,
      lastError: map['last_error'] as String?,
    );
  }
}
