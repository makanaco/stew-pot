import '../data/ingredient_catalog.dart';
import '../data/ingredient_micronutrients.dart';
import '../data/substitution_engine.dart';
import '../models/models.dart';

/// Culinary, medical allergen, and religious dietary attributes for an ingredient.
class IngredientDietaryAttributes {
  const IngredientDietaryAttributes({
    this.isMeat = false,
    this.isPoultry = false,
    this.isPork = false,
    this.isBeef = false,
    this.isRedOrProcessedMeat = false,
    this.isFish = false,
    this.isShellfish = false,
    this.isDairy = false,
    this.isEgg = false,
    this.isHoney = false,
    this.isGluten = false,
    this.isTreeNut = false,
    this.isPeanut = false,
    this.isSoy = false,
    this.isSesame = false,
    this.isAlcohol = false,
    this.isAllium = false,
    this.isRootVegetable = false,
    this.isGrain = false,
    this.isLegume = false,
    this.isAddedSugar = false,
    this.isHighSodium = false,
    this.isHighFodmap = false,
    this.isStarchyCarb = false,
  });

  final bool isMeat;
  final bool isPoultry;
  final bool isPork;
  final bool isBeef;
  final bool isRedOrProcessedMeat;
  final bool isFish;
  final bool isShellfish;
  final bool isDairy;
  final bool isEgg;
  final bool isHoney;
  final bool isGluten;
  final bool isTreeNut;
  final bool isPeanut;
  final bool isSoy;
  final bool isSesame;
  final bool isAlcohol;
  final bool isAllium;
  final bool isRootVegetable;
  final bool isGrain;
  final bool isLegume;
  final bool isAddedSugar;
  final bool isHighSodium;
  final bool isHighFodmap;
  final bool isStarchyCarb;

  bool get isAnimalFlesh => isMeat || isPoultry || isFish || isShellfish;
  bool get isAnimalDerived => isAnimalFlesh || isDairy || isEgg || isHoney;
}

/// Evaluation of a recipe against the user's active [DietaryPreference]s,
/// including automatic smart-swap rescues when a compliant substitute exists.
class DietaryRecipeEvaluation {
  const DietaryRecipeEvaluation({
    required this.isCompatible,
    this.requiredSwaps = const {},
    this.unresolvedIngredients = const [],
  });

  static const DietaryRecipeEvaluation compatibleDirect =
      DietaryRecipeEvaluation(isCompatible: true);

  final bool isCompatible;
  final Map<String, SubstitutionOption> requiredSwaps;
  final List<String> unresolvedIngredients;

  bool get requiresSwaps => requiredSwaps.isNotEmpty;
}

/// Classifies all 534+ ingredients (and dynamically discovered ingredients)
/// across medical, religious, and lifestyle dietary rules, and evaluates/rescues
/// recipes using Stew Pot's [SubstitutionEngine].
class DietaryEngine {
  static final Map<String, IngredientDietaryAttributes> _cache = {};

  static IngredientDietaryAttributes attributesFor(
    String ingredientKey, {
    String? nameOverride,
    IngredientCategory? categoryOverride,
  }) {
    final cleanKey = ingredientKey.trim().toLowerCase();
    final cached = _cache[cleanKey];
    if (cached != null && nameOverride == null && categoryOverride == null) {
      return cached;
    }

    final profile = IngredientCatalog.findByKey(cleanKey);
    final category = categoryOverride ??
        profile?.category ??
        IngredientCatalog.inferCategory(cleanKey);
    final text =
        ' $cleanKey ${(nameOverride ?? profile?.name ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ')} ';

    bool has(List<String> needles) {
      for (final n in needles) {
        if (text.contains(n)) return true;
      }
      return false;
    }

    final isPlantMilkOrButter = has(const [
      'almond_milk', 'almond milk', 'oat_milk', 'oat milk', 'soy_milk',
      'soy milk', 'coconut_milk', 'coconut milk', 'coconut_cream',
      'coconut cream', 'cashew_milk', 'cashew milk', 'rice_milk', 'rice milk',
      'hemp_milk', 'hemp milk', 'peanut_butter', 'peanut butter',
      'almond_butter', 'almond butter', 'cashew_butter', 'cashew butter',
      'sunflower_butter', 'apple_butter', 'cocoa_butter', 'vegan_butter',
      'nutritional_yeast', 'coconut_yogurt', 'coconut yogurt', 'soy_yogurt',
    ]);

    final isPork = has(const [
      'pork', 'bacon', 'ham', 'prosciutto', 'pancetta', 'salami', 'pepperoni',
      'chorizo', 'sausage', 'lard', 'gelatin', 'guanciale', 'mortadella',
      'bratwurst', 'kielbasa', 'andouille', 'pork_belly', 'carnitas',
    ]);
    final isBeef = has(const [
      'beef', 'steak', 'brisket', 'sirloin', 'ribeye', 'veal', 'bison',
      'filet_mignon', 'chuck_roast', 'flank_steak', 'skirt_steak', 'short_rib',
      'oxtail', 'corned_beef', 'pastrami', 'roast_beef', 'meatball',
    ]);
    final isOtherRedMeat = has(const ['lamb', 'venison', 'elk', 'goat', 'mutton', 'bone_broth']);
    final isMeat = isPork || isBeef || isOtherRedMeat;
    final isRedOrProcessedMeat = isPork || isBeef || isOtherRedMeat;

    final isPoultry = has(const [
      'chicken', 'turkey', 'duck', 'quail', 'goose', 'cornish_hen',
    ]);

    final isShellfish = has(const [
      'shrimp', 'prawn', 'crab', 'lobster', 'clam', 'mussel', 'oyster',
      'scallop', 'squid', 'calamari', 'crawfish', 'crayfish', 'langoustine',
      'octopus', 'abalone',
    ]);

    final isFish = has(const [
      'salmon', 'tuna', 'cod', 'tilapia', 'halibut', 'trout', 'mackerel',
      'sardine', 'anchovy', 'herring', 'haddock', 'pollock', 'catfish',
      'snapper', 'sea_bass', 'bass', 'mahi', 'swordfish', 'flounder', 'sole',
      'perch', 'barramundi', 'branzino', 'arctic_char', 'fish_sauce',
      'fish sauce', 'worcestershire', 'bonito', 'dashi', 'caviar', 'roe',
      'smoked_salmon', 'lox', 'kipper', 'grouper', 'walleye',
    ]);

    final isEgg = has(const [
      'egg', 'mayonnaise', 'mayo', 'aioli', 'hollandaise', 'meringue',
      'custard', 'caesar_dressing', 'caesar dressing', 'brioche',
    ]) && !has(const ['eggplant', 'nutmeg', 'veggie', 'vegan_mayo']);

    final isDairy = !isPlantMilkOrButter &&
        !isEgg &&
        (category == IngredientCategory.dairy ||
            has(const [
              'butter', 'ghee', 'milk', 'cream', 'half_and_half', 'buttermilk',
              'sour_cream', 'creme_fraiche', 'yogurt', 'kefir', 'cheese',
              'cheddar', 'mozzarella', 'parmesan', 'pecorino', 'feta',
              'ricotta', 'cottage_cheese', 'cream_cheese', 'goat_cheese',
              'brie', 'gruyere', 'swiss', 'provolone', 'gouda', 'mascarpone',
              'halloumi', 'paneer', 'queso', 'gorgonzola', 'monterey_jack',
              'fontina', 'asiago', 'manchego', 'burrata', 'camembert',
              'havarti', 'muenster', 'whey', 'casein', 'ranch', 'alfredo',
              'tzatziki', 'bechamel', 'condensed_milk', 'evaporated_milk',
            ]));

    final isHoney = has(const ['honey']) && !has(const ['honeydew']);

    final isGlutenFreeExplicit = has(const [
      'gluten_free', 'gluten free', 'rice_noodle', 'rice noodle', 'glass_noodle',
      'corn_tortilla', 'corn tortilla', 'almond_flour', 'coconut_flour',
      'chickpea_flour', 'rice_flour', 'oat_flour', 'tapioca', 'cornstarch',
      'arrowroot', 'buckwheat', 'quinoa', 'tamari', 'coconut_aminos',
      'polenta', 'cornmeal', 'grits', 'rice', 'oats', 'millet', 'sorghum',
      'amaranth', 'teff', 'cassava',
    ]);

    final isGluten = !isGlutenFreeExplicit &&
        has(const [
          'wheat', 'flour', 'bread', 'sourdough', 'baguette', 'pita', 'naan',
          'tortilla', 'pasta', 'spaghetti', 'penne', 'fettuccine', 'macaroni',
          'lasagna', 'linguine', 'rigatoni', 'fusilli', 'farfalle', 'ravioli',
          'tortellini', 'orzo', 'couscous', 'farro', 'barley', 'rye', 'bulgur',
          'seitan', 'panko', 'breadcrumb', 'cracker', 'soy_sauce', 'soy sauce',
          'hoisin', 'teriyaki', 'udon', 'ramen', 'gnocchi', 'dumpling',
          'wonton', 'croissant', 'bagel', 'biscuit', 'muffin', 'pretzel',
          'beer', 'ale', 'stout', 'malt', 'spelt', 'kamut', 'freekeh',
          'semolina', 'matzo', 'phyllo', 'puff_pastry', 'pie_crust', 'brioche',
          'ciabatta', 'focaccia', 'english_muffin', 'flatbread', 'wrap',
          'egg_noodle', 'soba', 'lo_mein', 'chow_mein', 'crouton', 'oyster_sauce',
        ]);

    final isTreeNut = has(const [
      'almond', 'walnut', 'cashew', 'pecan', 'pistachio', 'hazelnut',
      'macadamia', 'brazil_nut', 'pine_nut', 'chestnut', 'marzipan', 'praline',
      'pesto', 'nutella', 'frangipane',
    ]);

    final isPeanut = has(const ['peanut']);

    final isSoy = has(const [
      'soy', 'tofu', 'tempeh', 'edamame', 'miso', 'tamari', 'teriyaki',
      'hoisin', 'tvp', 'natto',
    ]);

    final isSesame = has(const ['sesame', 'tahini', 'halvah', 'gomashio', 'zaatar']);

    final isAlcohol = has(const [
      'wine', 'beer', 'ale', 'stout', 'rum', 'vodka', 'brandy', 'bourbon',
      'whiskey', 'whisky', 'sake', 'mirin', 'sherry', 'marsala', 'champagne',
      'prosecco', 'liqueur', 'tequila', 'gin', 'cognac', 'vermouth', 'amaretto',
      'kahlua', 'grand_marnier', 'shaoxing',
    ]) && !has(const ['vinegar', 'root_beer', 'ginger_beer', 'ginger_ale']);

    final isAllium = has(const [
      'onion', 'scallion', 'shallot', 'leek', 'chive', 'garlic', 'asafoetida',
    ]);

    final isRootVegetable = isAllium ||
        has(const [
          'potato', 'sweet_potato', 'yam', 'carrot', 'beet', 'radish',
          'turnip', 'parsnip', 'rutabaga', 'ginger', 'turmeric', 'daikon',
          'jicama', 'celeriac', 'cassava', 'yuca', 'taro', 'horseradish',
          'wasabi', 'lotus_root', 'sunchoke', 'jerusalem_artichoke', 'galangal',
        ]);

    final isGrain = isGluten ||
        has(const [
          'rice', 'oat', 'quinoa', 'corn', 'cornmeal', 'polenta', 'grits',
          'millet', 'sorghum', 'buckwheat', 'amaranth', 'teff', 'popcorn',
          'granola', 'cereal', 'rice_cake', 'rice_noodle', 'tapioca',
        ]);

    final isLegume = isPeanut ||
        isSoy ||
        has(const [
          'bean', 'chickpea', 'garbanzo', 'lentil', 'split_pea', 'green_pea',
          'peas', 'hummus', 'falafel', 'black_eyed_pea', 'fava', 'lupini',
        ]) && !has(const ['green_bean', 'vanilla_bean', 'coffee_bean', 'cocoa_bean']);

    final isAddedSugar = has(const [
      'sugar', 'honey', 'maple_syrup', 'agave', 'molasses', 'corn_syrup',
      'jam', 'jelly', 'marmalade', 'preserves', 'chocolate', 'caramel',
      'frosting', 'marshmallow', 'ketchup', 'barbecue_sauce', 'bbq_sauce',
      'teriyaki', 'hoisin', 'sweet_chili', 'chutney', 'condensed_milk',
      'date_syrup', 'granola', 'nutella',
    ]) && !has(const ['sugar_snap', 'unsweetened']);

    final isHighSodium = (profile != null && profile.nutritionPer100g.sodiumMg >= 900) ||
        has(const [
          'soy_sauce', 'tamari', 'fish_sauce', 'oyster_sauce', 'miso',
          'anchovy', 'caper', 'olive', 'pickle', 'sauerkraut', 'kimchi',
          'bacon', 'ham', 'prosciutto', 'pancetta', 'salami', 'pepperoni',
          'sausage', 'bouillon', 'kosher_salt', 'sea_salt', 'table_salt',
          'salt', 'worcestershire', 'teriyaki', 'hoisin', 'gochujang',
        ]) && !has(const ['unsalted', 'low_sodium']);

    final isHighFodmap = isAllium ||
        isGluten ||
        isLegume ||
        has(const [
          'apple', 'pear', 'mango', 'watermelon', 'cherry', 'peach', 'plum',
          'apricot', 'nectarine', 'blackberry', 'raisin', 'date', 'fig',
          'prune', 'honey', 'agave', 'cauliflower', 'mushroom', 'asparagus',
          'artichoke', 'pistachio', 'cashew', 'milk', 'cream', 'yogurt',
          'ricotta', 'cottage_cheese', 'cream_cheese', 'buttermilk',
        ]);

    final isStarchyCarb = isGrain ||
        isLegume ||
        isAddedSugar ||
        has(const [
          'potato', 'sweet_potato', 'yam', 'banana', 'mango', 'pineapple',
          'grape', 'raisin', 'date', 'fig', 'prune', 'cassava', 'taro',
          'plantain', 'dried_cranberr', 'dried_apricot', 'corn',
        ]);

    final attrs = IngredientDietaryAttributes(
      isMeat: isMeat,
      isPoultry: isPoultry,
      isPork: isPork,
      isBeef: isBeef,
      isRedOrProcessedMeat: isRedOrProcessedMeat,
      isFish: isFish,
      isShellfish: isShellfish,
      isDairy: isDairy,
      isEgg: isEgg,
      isHoney: isHoney,
      isGluten: isGluten,
      isTreeNut: isTreeNut,
      isPeanut: isPeanut,
      isSoy: isSoy,
      isSesame: isSesame,
      isAlcohol: isAlcohol,
      isAllium: isAllium,
      isRootVegetable: isRootVegetable,
      isGrain: isGrain,
      isLegume: isLegume,
      isAddedSugar: isAddedSugar,
      isHighSodium: isHighSodium,
      isHighFodmap: isHighFodmap,
      isStarchyCarb: isStarchyCarb,
    );

    if (nameOverride == null && categoryOverride == null) {
      _cache[cleanKey] = attrs;
    }
    return attrs;
  }

  /// Returns `true` if [ingredientKey] complies with every active preference in [preferences].
  static bool isIngredientAllowed(
    String ingredientKey,
    Set<DietaryPreference> preferences, {
    String? nameOverride,
    IngredientCategory? categoryOverride,
  }) {
    if (preferences.isEmpty) return true;
    final a = attributesFor(
      ingredientKey,
      nameOverride: nameOverride,
      categoryOverride: categoryOverride,
    );

    for (final pref in preferences) {
      switch (pref) {
        case DietaryPreference.glutenFree:
          if (a.isGluten) return false;
        case DietaryPreference.dairyFree:
          if (a.isDairy) return false;
        case DietaryPreference.nutFree:
          if (a.isTreeNut) return false;
        case DietaryPreference.peanutFree:
          if (a.isPeanut) return false;
        case DietaryPreference.eggFree:
          if (a.isEgg) return false;
        case DietaryPreference.soyFree:
          if (a.isSoy) return false;
        case DietaryPreference.shellfishFree:
          if (a.isShellfish) return false;
        case DietaryPreference.fishFree:
          if (a.isFish) return false;
        case DietaryPreference.sesameFree:
          if (a.isSesame) return false;
        case DietaryPreference.lowSodium:
          if (a.isHighSodium) return false;
        case DietaryPreference.diabeticFriendly:
          if (a.isAddedSugar) return false;
        case DietaryPreference.lowFodmap:
          if (a.isHighFodmap) return false;
        case DietaryPreference.halal:
          if (a.isPork || a.isAlcohol) return false;
        case DietaryPreference.kosher:
          if (a.isPork || a.isShellfish) return false;
        case DietaryPreference.hinduNoBeef:
          if (a.isBeef) return false;
        case DietaryPreference.jain:
          if (a.isAnimalFlesh || a.isEgg || a.isHoney || a.isRootVegetable || a.isAlcohol) {
            return false;
          }
        case DietaryPreference.buddhistVegetarian:
          if (a.isAnimalFlesh || a.isEgg || a.isAllium || a.isAlcohol) {
            return false;
          }
        case DietaryPreference.vegetarian:
          if (a.isAnimalFlesh) return false;
        case DietaryPreference.vegan:
          if (a.isAnimalDerived) return false;
        case DietaryPreference.pescatarian:
          if (a.isMeat || a.isPoultry) return false;
        case DietaryPreference.keto:
          if (a.isStarchyCarb) return false;
        case DietaryPreference.paleo:
          if (a.isGrain || a.isLegume || a.isDairy || a.isAddedSugar) {
            return false;
          }
        case DietaryPreference.whole30:
          if (a.isGrain || a.isLegume || a.isDairy || a.isAddedSugar || a.isAlcohol) {
            return false;
          }
        case DietaryPreference.mediterranean:
          if (a.isRedOrProcessedMeat) return false;
      }
    }
    return true;
  }

  /// Evaluates [recipe] against [preferences].
  /// If a required ingredient conflicts, searches [SubstitutionEngine] for the
  /// highest-similarity substitute that satisfies ALL active dietary preferences.
  /// Also handles Kosher meat+dairy separation via dairy-free smart swaps!
  static DietaryRecipeEvaluation evaluateRecipe(
    Recipe recipe,
    Set<DietaryPreference> preferences, {
    List<PantryItem> pantry = const [],
  }) {
    if (preferences.isEmpty) {
      return DietaryRecipeEvaluation.compatibleDirect;
    }

    // Optional recipe-level numeric guards (uses published or ingredient-calculated nutrition)
    final n = HealthConnectNutrientEnricher.enrichRecipeNutrition(recipe);
    if (n.calories > 0) {
      if (preferences.contains(DietaryPreference.lowSodium) &&
          n.sodiumMg > 750) {
        return const DietaryRecipeEvaluation(
          isCompatible: false,
          unresolvedIngredients: ['High sodium per serving'],
        );
      }
      if (preferences.contains(DietaryPreference.diabeticFriendly) &&
          n.sugarGrams > 18) {
        return const DietaryRecipeEvaluation(
          isCompatible: false,
          unresolvedIngredients: ['High sugar per serving'],
        );
      }
      if (preferences.contains(DietaryPreference.keto) &&
          (n.carbsGrams - n.fiberGrams) > 25) {
        return const DietaryRecipeEvaluation(
          isCompatible: false,
          unresolvedIngredients: ['High net carbs per serving'],
        );
      }
    }

    final requiredSwaps = <String, SubstitutionOption>{};
    final unresolved = <String>[];
    final requiredIngs = recipe.ingredients.where((i) => !i.optional).toList();

    for (final ing in requiredIngs) {
      if (isIngredientAllowed(ing.ingredientKey, preferences, nameOverride: ing.name)) {
        continue;
      }
      final swaps = SubstitutionEngine.findSubstitutions(
        ingredientKey: ing.ingredientKey,
        pantry: pantry,
        maxResults: 8,
      );
      final compliantSwap = swaps.cast<SubstitutionOption?>().firstWhere(
            (s) =>
                s != null &&
                isIngredientAllowed(
                  s.substituteKey,
                  preferences,
                  nameOverride: s.substituteName,
                ),
            orElse: () => null,
          );
      if (compliantSwap != null) {
        requiredSwaps[ing.ingredientKey] = compliantSwap;
      } else {
        unresolved.add(ing.name);
      }
    }

    if (unresolved.isNotEmpty) {
      return DietaryRecipeEvaluation(
        isCompatible: false,
        requiredSwaps: requiredSwaps,
        unresolvedIngredients: unresolved,
      );
    }

    // Kosher rule: cannot mix meat/poultry and dairy in the same recipe.
    // Attempt to rescue by swapping dairy ingredients to dairy-free alternatives!
    if (preferences.contains(DietaryPreference.kosher)) {
      final effectiveKeys = requiredIngs
          .map((i) => requiredSwaps[i.ingredientKey]?.substituteKey ?? i.ingredientKey)
          .toList();
      final hasMeatOrPoultry = effectiveKeys.any((k) {
        final a = attributesFor(k);
        return a.isMeat || a.isPoultry;
      });
      final hasDairy = effectiveKeys.any((k) => attributesFor(k).isDairy);
      if (hasMeatOrPoultry && hasDairy) {
        final dairyFreeSet = {...preferences, DietaryPreference.dairyFree};
        for (final ing in requiredIngs) {
          final effKey = requiredSwaps[ing.ingredientKey]?.substituteKey ?? ing.ingredientKey;
          if (!attributesFor(effKey).isDairy) continue;
          final swaps = SubstitutionEngine.findSubstitutions(
            ingredientKey: ing.ingredientKey,
            pantry: pantry,
            maxResults: 8,
          );
          final parveSwap = swaps.cast<SubstitutionOption?>().firstWhere(
                (s) =>
                    s != null &&
                    isIngredientAllowed(
                      s.substituteKey,
                      dairyFreeSet,
                      nameOverride: s.substituteName,
                    ),
                orElse: () => null,
              );
          if (parveSwap != null) {
            requiredSwaps[ing.ingredientKey] = parveSwap;
          } else {
            unresolved.add('${ing.name} (meat + dairy)');
          }
        }
      }
    }

    return DietaryRecipeEvaluation(
      isCompatible: unresolved.isEmpty,
      requiredSwaps: requiredSwaps,
      unresolvedIngredients: unresolved,
    );
  }

  /// Concise dietary/allergen tags for displaying in Ingredient Details modal.
  static List<String> dietaryLabelsForIngredient(
    String ingredientKey, {
    String? nameOverride,
    IngredientCategory? categoryOverride,
  }) {
    final a = attributesFor(
      ingredientKey,
      nameOverride: nameOverride,
      categoryOverride: categoryOverride,
    );
    final labels = <String>[];
    if (a.isDairy) labels.add('Dairy');
    if (a.isEgg) labels.add('Egg');
    if (a.isGluten) labels.add('Contains Gluten');
    if (a.isTreeNut) labels.add('Tree Nut');
    if (a.isPeanut) labels.add('Peanut');
    if (a.isSoy) labels.add('Soy');
    if (a.isFish) labels.add('Fish');
    if (a.isShellfish) labels.add('Shellfish');
    if (a.isSesame) labels.add('Sesame');
    if (a.isPork) labels.add('Pork');
    if (a.isBeef) labels.add('Beef');
    if (a.isAlcohol) labels.add('Alcohol');

    if (!a.isAnimalDerived) {
      labels.add('Vegan');
    } else if (!a.isAnimalFlesh) {
      labels.add('Vegetarian');
    }
    if (!a.isGluten) labels.add('Gluten-Free');
    if (!a.isPork && !a.isAlcohol) labels.add('Halal-Friendly');
    if (!a.isPork && !a.isShellfish) labels.add('Kosher-Friendly');
    return labels;
  }
}
