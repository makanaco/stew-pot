import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/ingredient_catalog.dart';
import '../models/models.dart';
import 'recipe_repository.dart';

/// Smart ingredient identification, culinary categorization, and on-demand
/// nutrition/macro lookup for newly encountered ingredients from online recipes.
///
/// Design:
/// 1. Strips preparation adjectives, parenthetical notes, and trailing serving hints.
/// 2. Classifies unknown ingredients into one of Stew Pot's 8 kitchen categories
///    using comprehensive culinary vocabulary & suffix rules.
/// 3. Pulls per-100g macros from Open Food Facts (or category-calibrated USDA
///    baselines if offline) when needed for pantry details or smart substitutions,
///    and caches the resolved profile in SQLite (`dynamic_ingredients`) + memory.
class SmartIngredientService {
  static final RegExp _parenRegex = RegExp(r'\([^)]*\)');
  static final RegExp _noiseWordsRegex = RegExp(
    r'\b(freshly|fresh|organic|raw|cooked|uncooked|boneless|skinless|bone-in|skin-on|'
    r'extra[- ]virgin|virgin|unsalted|salted|lightly salted|low[- ]sodium|reduced[- ]sodium|'
    r'no[- ]salt[- ]added|unsweetened|sweetened|plain|whole|skim|low[- ]fat|fat[- ]free|'
    r'finely|coarsely|thinly|thickly|roughly|lightly|tightly|firmly|well|'
    r'chopped|diced|minced|sliced|grated|shredded|crushed|mashed|peeled|seeded|cored|'
    r'halved|quartered|trimmed|rinsed|drained|patted dry|melted|softened|chilled|cold|warm|hot|'
    r'room temperature|at room temperature|divided|packed|sifted|toasted|roasted|steamed|'
    r'canned|frozen|thawed|dried|dehydrated|large|medium|small|jumbo|baby|ripe|unripe|'
    r'to taste|for serving|for garnish|optional|plus more|or more|about|approx)\b',
    caseSensitive: false,
  );

  /// Cleans free-form recipe ingredient text down to the core culinary noun phrase.
  static String cleanIngredientPhrase(String raw) {
    var cleaned = raw.toLowerCase();
    cleaned = cleaned.replaceAll(_parenRegex, ' ');
    cleaned = cleaned.replaceAll(RegExp(r'[,;:\-\*•]+'), ' ');
    cleaned = cleaned.replaceAll(_noiseWordsRegex, ' ');
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.isEmpty ? raw.toLowerCase().trim() : cleaned;
  }

  /// Converts a raw ingredient name into a clean Title Case display label.
  static String displayTitle(String raw) {
    final cleaned = cleanIngredientPhrase(raw);
    if (cleaned.isEmpty) return raw.trim();
    return cleaned
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  /// Converts any phrase into a deterministic snake_case ingredient key.
  static String toSlugKey(String raw) {
    return cleanIngredientPhrase(raw)
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  /// Comprehensive culinary category classifier for any unknown ingredient.
  static IngredientCategory classifyCategory(String keyOrName) {
    final lower = keyOrName.toLowerCase().replaceAll('_', ' ').trim();

    // 1. Broths, Stocks, Cooking Wines & Liquids (check before meats so "chicken stock" -> liquid)
    const liquidKeywords = [
      'broth', 'stock', 'bouillon', 'dashi', 'consomme', 'juice', 'cider',
      'wine', 'mirin', 'sake', 'sherry', 'marsala', 'brandy', 'bourbon', 'rum',
      'vodka', 'beer', 'ale', 'stout', 'coffee', 'espresso', 'tea', 'water',
      'club soda', 'seltzer', 'passata', 'coconut milk', 'coconut cream',
      'clam juice', 'tomato sauce', 'marinara', 'crushed tomato', 'tomato puree',
    ];
    for (final kw in liquidKeywords) {
      if (lower.contains(kw)) return IngredientCategory.liquid;
    }

    // 2. Oils, Sauces, Vinegars, Spreads, Pastes & Condiments
    const condimentKeywords = [
      'oil', 'vinegar', 'sauce', 'paste', 'pesto', 'mayo', 'mayonnaise', 'aioli',
      'ketchup', 'mustard', 'salsa', 'relish', 'chutney', 'jam', 'jelly',
      'marmalade', 'preserves', 'honey', 'syrup', 'molasses', 'treacle', 'agave',
      'tahini', 'hummus', 'guacamole', 'tzatziki', 'dressing', 'vinaigrette',
      'glaze', 'marinade', 'sriracha', 'gochujang', 'harissa', 'sambal', 'miso',
      'tamari', 'aminos', 'worcestershire', 'teriyaki', 'hoisin', 'caper',
      'olive', 'pickle', 'cornichon', 'gherkin', 'kimchi', 'sauerkraut',
      'peanut butter', 'almond butter', 'cashew butter', 'sunbutter', 'nutella',
      'tamarind', 'chili crisp', 'butter', 'margarine', 'shortening', 'lard',
    ];
    for (final kw in condimentKeywords) {
      if (lower.contains(kw)) return IngredientCategory.condiment;
    }

    // 3. Spices, Seasonings & Dried Aromatics
    const spiceKeywords = [
      'salt', 'peppercorn', 'black pepper', 'white pepper', 'cayenne', 'paprika',
      'cumin', 'turmeric', 'cinnamon', 'nutmeg', 'clove', 'allspice', 'cardamom',
      'coriander seed', 'ground coriander', 'fennel seed', 'caraway', 'anise',
      'saffron', 'sumac', 'zaatar', 'za\'atar', 'masala', 'curry powder',
      'chili powder', 'chipotle powder', 'garlic powder', 'onion powder',
      'ginger powder', 'ground ginger', 'mustard powder', 'seasoning', 'spice',
      'oregano', 'thyme', 'bay leaf', 'bay leaves', 'marjoram', 'tarragon',
      'herbes', 'herbs de provence', 'red pepper flake', 'chili flake',
      'gochugaru', 'aleppo', 'fenugreek', 'matcha', 'dukkah', 'ras el hanout',
      'old bay', 'five spice', 'dried basil', 'dried rosemary', 'dried sage',
      'dried parsley', 'dried dill', 'dried mint',
    ];
    for (final kw in spiceKeywords) {
      if (lower.contains(kw)) return IngredientCategory.spice;
    }

    // 4. Dairy, Cheeses & Eggs
    const dairyKeywords = [
      'milk', 'cream', 'half and half', 'half-and-half', 'buttermilk', 'yogurt',
      'yoghurt', 'kefir', 'skyr', 'labneh', 'cheese', 'cheddar', 'mozzarella',
      'parmesan', 'parmigiano', 'pecorino', 'feta', 'ricotta', 'mascarpone',
      'gruyere', 'gruyère', 'brie', 'camembert', 'gouda', 'fontina', 'havarti',
      'provolone', 'gorgonzola', 'roquefort', 'stilton', 'cotija', 'queso',
      'halloumi', 'paneer', 'chevre', 'manchego', 'asiago', 'burrata', 'ghee',
      'creme fraiche', 'crème fraîche', 'sour cream', 'egg', 'eggs', 'custard',
    ];
    for (final kw in dairyKeywords) {
      if (lower.contains(kw)) return IngredientCategory.dairy;
    }

    // 5. Proteins (Meat, Poultry, Seafood, Plant Proteins)
    const proteinKeywords = [
      'chicken', 'turkey', 'duck', 'goose', 'quail', 'beef', 'steak', 'brisket',
      'sirloin', 'ribeye', 'chuck', 'veal', 'pork', 'bacon', 'pancetta', 'ham',
      'prosciutto', 'sausage', 'chorizo', 'salami', 'pepperoni', 'lamb',
      'venison', 'bison', 'meatball', 'salmon', 'tuna', 'cod', 'tilapia',
      'halibut', 'mahi', 'trout', 'haddock', 'bass', 'snapper', 'mackerel',
      'sardine', 'anchovy', 'anchovies', 'herring', 'swordfish', 'flounder',
      'sole', 'fish', 'shrimp', 'prawn', 'crab', 'lobster', 'scallop', 'mussel',
      'clam', 'oyster', 'squid', 'calamari', 'octopus', 'crawfish', 'tofu',
      'tempeh', 'seitan', 'edamame', 'protein powder', 'collagen',
    ];
    for (final kw in proteinKeywords) {
      if (lower.contains(kw)) return IngredientCategory.protein;
    }

    // 6. Fruits & Berries
    const fruitKeywords = [
      'apple', 'banana', 'berry', 'berries', 'blueberry', 'strawberry',
      'raspberry', 'blackberry', 'cranberry', 'cherry', 'cherries', 'avocado',
      'lemon', 'lime', 'orange', 'grapefruit', 'tangerine', 'mandarin',
      'clementine', 'yuzu', 'citrus', 'mango', 'pineapple', 'grape', 'peach',
      'pear', 'plum', 'apricot', 'nectarine', 'fig', 'date', 'raisin',
      'sultana', 'currant', 'prune', 'pomegranate', 'kiwi', 'melon',
      'watermelon', 'cantaloupe', 'honeydew', 'papaya', 'guava', 'passion fruit',
      'lychee', 'persimmon', 'rhubarb', 'plantain', 'coconut', 'dragon fruit',
      'kumquat', 'quince',
    ];
    for (final kw in fruitKeywords) {
      if (lower.contains(kw)) return IngredientCategory.fruit;
    }

    // 7. Dry Goods, Grains, Flours, Baking, Pastas, Beans, Nuts & Seeds
    const dryGoodsKeywords = [
      'flour', 'starch', 'cornmeal', 'polenta', 'grits', 'masa', 'baking powder',
      'baking soda', 'bicarbonate', 'yeast', 'sugar', 'cocoa', 'chocolate',
      'vanilla', 'extract', 'panko', 'breadcrumb', 'bread crumb', 'crouton',
      'bread', 'baguette', 'ciabatta', 'brioche', 'sourdough', 'pita', 'naan',
      'flatbread', 'tortilla', 'bagel', 'muffin', 'bun', 'roll', 'cracker',
      'chip', 'dough', 'pastry', 'crust', 'wrapper', 'rice', 'quinoa', 'oat',
      'couscous', 'farro', 'barley', 'bulgur', 'millet', 'freekeh', 'buckwheat',
      'pasta', 'spaghetti', 'penne', 'rigatoni', 'fettuccine', 'linguine',
      'macaroni', 'fusilli', 'orzo', 'lasagna', 'noodle', 'ramen', 'udon',
      'soba', 'vermicelli', 'gnocchi', 'ravioli', 'tortellini', 'bean', 'lentil',
      'chickpea', 'garbanzo', 'split pea', 'almond', 'walnut', 'pecan', 'cashew',
      'pistachio', 'hazelnut', 'macadamia', 'pine nut', 'peanut', 'chestnut',
      'seed', 'chia', 'flax', 'hemp', 'pepita', 'sesame', 'poppy', 'granola',
      'muesli', 'cereal', 'nori', 'seaweed', 'kombu', 'gelatin', 'agar', 'pectin',
    ];
    for (final kw in dryGoodsKeywords) {
      if (lower.contains(kw)) return IngredientCategory.dryGoods;
    }

    // 8. Default: Vegetables & Fresh Herbs
    return IngredientCategory.vegetable;
  }

  /// Realistic USDA-calibrated baseline macros per 100g by category when offline.
  static NutritionInfo baselineNutritionForCategory(IngredientCategory category) {
    return switch (category) {
      IngredientCategory.fruit => const NutritionInfo(
          calories: 55,
          proteinGrams: 0.8,
          carbsGrams: 13.5,
          fatGrams: 0.3,
          fiberGrams: 2.3,
          sugarGrams: 9.5,
        ),
      IngredientCategory.vegetable => const NutritionInfo(
          calories: 32,
          proteinGrams: 1.8,
          carbsGrams: 6.2,
          fatGrams: 0.3,
          fiberGrams: 2.4,
          sugarGrams: 2.5,
        ),
      IngredientCategory.protein => const NutritionInfo(
          calories: 175,
          proteinGrams: 21.0,
          carbsGrams: 1.0,
          fatGrams: 9.5,
          saturatedFatGrams: 2.8,
          unsaturatedFatGrams: 6.7,
        ),
      IngredientCategory.dairy => const NutritionInfo(
          calories: 210,
          proteinGrams: 11.0,
          carbsGrams: 4.5,
          fatGrams: 16.5,
          saturatedFatGrams: 10.5,
          unsaturatedFatGrams: 6.0,
        ),
      IngredientCategory.dryGoods => const NutritionInfo(
          calories: 345,
          proteinGrams: 10.5,
          carbsGrams: 68.0,
          fatGrams: 3.5,
          fiberGrams: 5.0,
        ),
      IngredientCategory.spice => const NutritionInfo(
          calories: 280,
          proteinGrams: 10.0,
          carbsGrams: 52.0,
          fatGrams: 8.0,
          fiberGrams: 24.0,
        ),
      IngredientCategory.condiment => const NutritionInfo(
          calories: 180,
          proteinGrams: 1.5,
          carbsGrams: 14.0,
          fatGrams: 13.0,
          sodiumMg: 650,
        ),
      IngredientCategory.liquid => const NutritionInfo(
          calories: 35,
          proteinGrams: 1.0,
          carbsGrams: 5.5,
          fatGrams: 0.5,
        ),
    };
  }

  static int defaultShelfLifeForCategory(IngredientCategory category) {
    return switch (category) {
      IngredientCategory.fruit => 7,
      IngredientCategory.vegetable => 8,
      IngredientCategory.protein => 4,
      IngredientCategory.dairy => 14,
      IngredientCategory.dryGoods => 240,
      IngredientCategory.spice => 540,
      IngredientCategory.condiment => 180,
      IngredientCategory.liquid => 90,
    };
  }

  static double defaultServingGramsForCategory(IngredientCategory category) {
    return switch (category) {
      IngredientCategory.fruit => 120,
      IngredientCategory.vegetable => 90,
      IngredientCategory.protein => 113,
      IngredientCategory.dairy => 45,
      IngredientCategory.dryGoods => 60,
      IngredientCategory.spice => 3,
      IngredientCategory.condiment => 15,
      IngredientCategory.liquid => 120,
    };
  }

  /// Creates an immediate smart profile for a newly discovered ingredient
  /// (and registers it in memory so icons, categories, and swaps recognize it instantly).
  static IngredientProfile registerSmartUnknown({
    required String rawName,
    String? keyOverride,
    IngredientCategory? categoryOverride,
    NutritionInfo? nutritionOverride,
  }) {
    final key = (keyOverride != null && keyOverride.isNotEmpty)
        ? keyOverride
        : toSlugKey(rawName);
    final existing = IngredientCatalog.findByKey(key);
    if (existing != null) return existing;

    final category = categoryOverride ?? classifyCategory(rawName);
    final servingGrams = defaultServingGramsForCategory(category);
    final profile = IngredientProfile(
      key: key.isEmpty ? 'custom_ingredient' : key,
      name: displayTitle(rawName),
      category: category,
      defaultUnit: 'item',
      typicalShelfLifeDays: defaultShelfLifeForCategory(category),
      servingGrams: servingGrams,
      servingLabel: '1 serving (${servingGrams.round()}g)',
      nutritionPer100g:
          nutritionOverride ?? baselineNutritionForCategory(category),
      aliases: [rawName.toLowerCase().trim()],
    );
    IngredientCatalog.registerDynamicProfile(profile);
    return profile;
  }

  /// Queries Open Food Facts to fetch real per-100g macros for a newly discovered
  /// ingredient. Returns `null` if offline or no valid match is found.
  static Future<NutritionInfo?> lookupOnlineNutrition(
    String ingredientName, {
    http.Client? client,
  }) async {
    final query = cleanIngredientPhrase(ingredientName);
    if (query.isEmpty) return null;

    final httpClient = client ?? http.Client();
    try {
      final uri = Uri.https(
        'world.openfoodfacts.org',
        '/cgi/search.pl',
        {
          'search_terms': query,
          'search_simple': '1',
          'action': 'process',
          'json': '1',
          'page_size': '4',
          'fields': 'product_name,nutriments',
        },
      );
      final res = await httpClient
          .get(
            uri,
            headers: const {
              'User-Agent': 'StewPot/1.0 (Meal Planning App)',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic>) return null;
      final products = decoded['products'];
      if (products is! List) return null;

      for (final p in products) {
        if (p is! Map<String, dynamic>) continue;
        final nutriments = p['nutriments'];
        if (nutriments is! Map<String, dynamic>) continue;

        double numVal(String k) {
          final v = nutriments[k];
          if (v is num) return v.toDouble();
          return double.tryParse(v?.toString() ?? '') ?? 0;
        }

        final kcal = numVal('energy-kcal_100g');
        final protein = numVal('proteins_100g');
        final carbs = numVal('carbohydrates_100g');
        final fat = numVal('fat_100g');
        final effectiveKcal =
            kcal > 0 ? kcal : (protein * 4 + carbs * 4 + fat * 9);
        if (effectiveKcal <= 0 && protein <= 0 && carbs <= 0 && fat <= 0) {
          continue;
        }
        final sat = numVal('saturated-fat_100g');
        return NutritionInfo(
          calories: effectiveKcal,
          proteinGrams: protein,
          carbsGrams: carbs,
          fatGrams: fat,
          saturatedFatGrams: sat,
          unsaturatedFatGrams: (fat - sat).clamp(0, 100),
          fiberGrams: numVal('fiber_100g'),
          sugarGrams: numVal('sugars_100g'),
          sodiumMg: numVal('sodium_100g') * 1000,
        );
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  /// Resolves an unknown ingredient: classifies it, optionally fetches live per-100g
  /// macros online, caches it in `IngredientCatalog`, and persists it in SQLite.
  static Future<IngredientProfile> resolveAndPersistIngredient({
    required String rawName,
    String? keyOverride,
    RecipeRepository? repository,
    http.Client? client,
    bool fetchOnlineMacros = true,
  }) async {
    final key = (keyOverride != null && keyOverride.isNotEmpty)
        ? keyOverride
        : IngredientCatalog.matchIngredientKey(rawName);

    final existing = IngredientCatalog.findByKey(key);
    if (existing != null) return existing;

    final category = classifyCategory(rawName);
    NutritionInfo? liveMacros;
    if (fetchOnlineMacros) {
      liveMacros = await lookupOnlineNutrition(rawName, client: client);
    }

    final profile = registerSmartUnknown(
      rawName: rawName,
      keyOverride: key,
      categoryOverride: category,
      nutritionOverride: liveMacros,
    );
    if (repository != null) {
      await repository.upsertDynamicIngredient(profile);
    }
    return profile;
  }
}
