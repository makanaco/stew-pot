import '../models/models.dart';

class IngredientCatalog {
  static const List<IngredientProfile> items = [
    // Proteins
    IngredientProfile(
      key: 'chicken_breast',
      name: 'Chicken Breast',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 3,
      aliases: ['chicken', 'boneless chicken', 'chicken tenderloin'],
    ),
    IngredientProfile(
      key: 'chicken_thigh',
      name: 'Chicken Thigh',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 3,
      aliases: ['chicken thighs', 'boneless thighs'],
    ),
    IngredientProfile(
      key: 'salmon',
      name: 'Salmon Fillet',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 2,
      aliases: ['salmon', 'atlantic salmon', 'wild salmon'],
    ),
    IngredientProfile(
      key: 'eggs',
      name: 'Eggs',
      category: IngredientCategory.protein,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 21,
      aliases: ['egg', 'large egg', 'large eggs'],
    ),
    IngredientProfile(
      key: 'egg_whites',
      name: 'Egg Whites',
      category: IngredientCategory.protein,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 10,
      aliases: ['liquid egg whites', 'egg white'],
    ),
    IngredientProfile(
      key: 'ground_turkey',
      name: 'Ground Turkey',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 3,
      aliases: ['lean turkey', 'turkey mince'],
    ),
    IngredientProfile(
      key: 'ground_beef',
      name: 'Lean Ground Beef',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 3,
      aliases: ['ground beef', 'beef mince', 'chuck beef'],
    ),
    IngredientProfile(
      key: 'tofu',
      name: 'Firm Tofu',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 7,
      aliases: ['tofu', 'extra firm tofu'],
    ),
    IngredientProfile(
      key: 'chickpeas',
      name: 'Chickpeas',
      category: IngredientCategory.protein,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      aliases: ['garbanzo beans', 'canned chickpeas'],
    ),
    IngredientProfile(
      key: 'black_beans',
      name: 'Black Beans',
      category: IngredientCategory.protein,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      aliases: ['canned black beans', 'beans'],
    ),
    IngredientProfile(
      key: 'lentils',
      name: 'Red Lentils',
      category: IngredientCategory.protein,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      aliases: ['lentil', 'green lentils', 'brown lentils'],
    ),
    IngredientProfile(
      key: 'tuna',
      name: 'Canned Tuna',
      category: IngredientCategory.protein,
      defaultUnit: 'can',
      typicalShelfLifeDays: 365,
      aliases: ['tuna', 'albacore tuna'],
    ),

    // Dairy & Alternatives
    IngredientProfile(
      key: 'greek_yogurt',
      name: 'Plain Greek Yogurt',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 12,
      aliases: ['greek yogurt', 'yogurt', 'nonfat greek yogurt'],
    ),
    IngredientProfile(
      key: 'sour_cream',
      name: 'Sour Cream',
      category: IngredientCategory.dairy,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 14,
      aliases: ['light sour cream'],
    ),
    IngredientProfile(
      key: 'cottage_cheese',
      name: 'Cottage Cheese',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 10,
      aliases: ['low fat cottage cheese'],
    ),
    IngredientProfile(
      key: 'milk',
      name: 'Milk',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 7,
      aliases: ['whole milk', '2% milk', 'skim milk', 'dairy milk'],
    ),
    IngredientProfile(
      key: 'almond_milk',
      name: 'Almond Milk',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 10,
      aliases: ['unsweetened almond milk', 'oat milk', 'soy milk'],
    ),
    IngredientProfile(
      key: 'butter',
      name: 'Unsalted Butter',
      category: IngredientCategory.fat,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 30,
      aliases: ['butter', 'salted butter'],
    ),
    IngredientProfile(
      key: 'cheddar',
      name: 'Cheddar Cheese',
      category: IngredientCategory.dairy,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 21,
      aliases: ['cheddar', 'shredded cheddar', 'cheese'],
    ),
    IngredientProfile(
      key: 'feta',
      name: 'Feta Cheese',
      category: IngredientCategory.dairy,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 14,
      aliases: ['feta', 'crumbled feta'],
    ),
    IngredientProfile(
      key: 'parmesan',
      name: 'Parmesan Cheese',
      category: IngredientCategory.dairy,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 45,
      aliases: ['parmesan', 'parmigiano'],
    ),

    // Produce
    IngredientProfile(
      key: 'spinach',
      name: 'Baby Spinach',
      category: IngredientCategory.produce,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 5,
      aliases: ['spinach', 'fresh spinach'],
    ),
    IngredientProfile(
      key: 'kale',
      name: 'Kale',
      category: IngredientCategory.produce,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 6,
      aliases: ['lacinato kale', 'curly kale'],
    ),
    IngredientProfile(
      key: 'broccoli',
      name: 'Broccoli Florets',
      category: IngredientCategory.produce,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 6,
      aliases: ['broccoli', 'steamed broccoli'],
    ),
    IngredientProfile(
      key: 'tomato',
      name: 'Tomatoes',
      category: IngredientCategory.produce,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 6,
      aliases: ['tomato', 'cherry tomatoes', 'diced tomatoes', 'roma tomato'],
    ),
    IngredientProfile(
      key: 'avocado',
      name: 'Avocado',
      category: IngredientCategory.produce,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 4,
      aliases: ['avocados', 'hass avocado'],
    ),
    IngredientProfile(
      key: 'banana',
      name: 'Banana',
      category: IngredientCategory.produce,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 5,
      aliases: ['bananas', 'ripe banana'],
    ),
    IngredientProfile(
      key: 'blueberries',
      name: 'Blueberries',
      category: IngredientCategory.produce,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 6,
      aliases: ['blueberry', 'frozen blueberries', 'berries'],
    ),
    IngredientProfile(
      key: 'strawberries',
      name: 'Strawberries',
      category: IngredientCategory.produce,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 5,
      aliases: ['strawberry', 'sliced strawberries'],
    ),
    IngredientProfile(
      key: 'apple',
      name: 'Apple',
      category: IngredientCategory.produce,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 14,
      aliases: ['apples', 'honeycrisp apple'],
    ),
    IngredientProfile(
      key: 'lemon',
      name: 'Lemon',
      category: IngredientCategory.produce,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 14,
      aliases: ['lemon juice', 'lemons', 'lemon zest'],
    ),
    IngredientProfile(
      key: 'lime',
      name: 'Lime',
      category: IngredientCategory.produce,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 14,
      aliases: ['lime juice', 'limes'],
    ),
    IngredientProfile(
      key: 'garlic',
      name: 'Garlic',
      category: IngredientCategory.spice,
      defaultUnit: 'cloves',
      typicalShelfLifeDays: 30,
      aliases: ['garlic clove', 'garlic cloves', 'minced garlic'],
    ),
    IngredientProfile(
      key: 'onion',
      name: 'Yellow Onion',
      category: IngredientCategory.produce,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 21,
      aliases: ['onion', 'red onion', 'sweet onion', 'onions'],
    ),
    IngredientProfile(
      key: 'bell_pepper',
      name: 'Bell Pepper',
      category: IngredientCategory.produce,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 7,
      aliases: ['red bell pepper', 'bell peppers', 'sweet pepper'],
    ),
    IngredientProfile(
      key: 'carrot',
      name: 'Carrots',
      category: IngredientCategory.produce,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 14,
      aliases: ['carrot', 'baby carrots'],
    ),
    IngredientProfile(
      key: 'sweet_potato',
      name: 'Sweet Potato',
      category: IngredientCategory.produce,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 21,
      aliases: ['sweet potatoes', 'yam'],
    ),
    IngredientProfile(
      key: 'cucumber',
      name: 'Cucumber',
      category: IngredientCategory.produce,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 7,
      aliases: ['english cucumber', 'cucumbers'],
    ),
    IngredientProfile(
      key: 'mushroom',
      name: 'Mushrooms',
      category: IngredientCategory.produce,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 5,
      aliases: ['cremini mushrooms', 'button mushrooms', 'mushroom'],
    ),

    // Grains & Bakery
    IngredientProfile(
      key: 'oats',
      name: 'Rolled Oats',
      category: IngredientCategory.grain,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      aliases: ['oatmeal', 'old fashioned oats', 'quick oats'],
    ),
    IngredientProfile(
      key: 'rice',
      name: 'Jasmine Rice',
      category: IngredientCategory.grain,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      aliases: ['white rice', 'brown rice', 'cooked rice', 'rice'],
    ),
    IngredientProfile(
      key: 'quinoa',
      name: 'Quinoa',
      category: IngredientCategory.grain,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      aliases: ['cooked quinoa', 'tri-color quinoa'],
    ),
    IngredientProfile(
      key: 'pasta',
      name: 'Whole Wheat Pasta',
      category: IngredientCategory.grain,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 365,
      aliases: ['pasta', 'penne', 'spaghetti', 'macaroni'],
    ),
    IngredientProfile(
      key: 'whole_wheat_bread',
      name: 'Whole Grain Bread',
      category: IngredientCategory.grain,
      defaultUnit: 'slices',
      typicalShelfLifeDays: 7,
      aliases: ['bread', 'sourdough', 'toast', 'sourdough bread'],
    ),
    IngredientProfile(
      key: 'tortilla',
      name: 'Whole Wheat Tortilla',
      category: IngredientCategory.grain,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 14,
      aliases: ['tortillas', 'wrap', 'flour tortilla', 'corn tortilla'],
    ),

    // Oils, Pantry, Broths
    IngredientProfile(
      key: 'olive_oil',
      name: 'Extra Virgin Olive Oil',
      category: IngredientCategory.fat,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      aliases: ['olive oil', 'evoo'],
    ),
    IngredientProfile(
      key: 'avocado_oil',
      name: 'Avocado Oil',
      category: IngredientCategory.fat,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      aliases: ['cooking oil', 'vegetable oil', 'canola oil'],
    ),
    IngredientProfile(
      key: 'peanut_butter',
      name: 'Peanut Butter',
      category: IngredientCategory.pantry,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 180,
      aliases: ['natural peanut butter', 'creamy peanut butter'],
    ),
    IngredientProfile(
      key: 'almond_butter',
      name: 'Almond Butter',
      category: IngredientCategory.pantry,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 180,
      aliases: ['creamy almond butter'],
    ),
    IngredientProfile(
      key: 'honey',
      name: 'Honey',
      category: IngredientCategory.pantry,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 730,
      aliases: ['raw honey'],
    ),
    IngredientProfile(
      key: 'maple_syrup',
      name: 'Maple Syrup',
      category: IngredientCategory.pantry,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      aliases: ['pure maple syrup'],
    ),
    IngredientProfile(
      key: 'soy_sauce',
      name: 'Soy Sauce',
      category: IngredientCategory.liquid,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      aliases: ['low sodium soy sauce', 'tamari', 'coconut aminos'],
    ),
    IngredientProfile(
      key: 'chicken_broth',
      name: 'Chicken Broth',
      category: IngredientCategory.liquid,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      aliases: ['chicken stock', 'bone broth'],
    ),
    IngredientProfile(
      key: 'vegetable_broth',
      name: 'Vegetable Broth',
      category: IngredientCategory.liquid,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      aliases: ['veggie broth', 'vegetable stock'],
    ),
    IngredientProfile(
      key: 'chia_seeds',
      name: 'Chia Seeds',
      category: IngredientCategory.pantry,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      aliases: ['flax seeds', 'flaxseed'],
    ),
    IngredientProfile(
      key: 'almonds',
      name: 'Almonds',
      category: IngredientCategory.pantry,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 180,
      aliases: ['sliced almonds', 'walnuts', 'mixed nuts'],
    ),
    IngredientProfile(
      key: 'cumin',
      name: 'Ground Cumin',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 365,
      aliases: ['cumin', 'paprika', 'smoked paprika', 'curry powder'],
    ),
    IngredientProfile(
      key: 'cinnamon',
      name: 'Ground Cinnamon',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 365,
      aliases: ['cinnamon'],
    ),
  ];

  static final Map<String, IngredientProfile> byKey = {
    for (final item in items) item.key: item,
  };

  static IngredientProfile? findByKey(String key) => byKey[key];

  /// Resolves free-form ingredient names (e.g. from web Schema.org recipes or user input)
  /// to a canonical ingredient key for visual illustrations and smart substitutions.
  static String matchIngredientKey(String rawName) {
    final normalized = rawName.toLowerCase().trim();
    if (byKey.containsKey(normalized)) return normalized;

    for (final profile in items) {
      if (normalized == profile.name.toLowerCase()) {
        return profile.key;
      }
      for (final alias in profile.aliases) {
        if (normalized == alias.toLowerCase()) {
          return profile.key;
        }
      }
    }

    // Substring match, preferring longer/more specific names first.
    final sorted = List<IngredientProfile>.from(items)
      ..sort((a, b) => b.name.length.compareTo(a.name.length));
    for (final profile in sorted) {
      if (normalized.contains(profile.name.toLowerCase())) {
        return profile.key;
      }
      for (final alias in profile.aliases) {
        if (normalized.contains(alias.toLowerCase())) {
          return profile.key;
        }
      }
    }

    return normalized
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  static IngredientCategory inferCategory(String keyOrName) {
    final profile = byKey[keyOrName] ?? byKey[matchIngredientKey(keyOrName)];
    if (profile != null) return profile.category;
    final lower = keyOrName.toLowerCase();
    if (lower.contains('chicken') ||
        lower.contains('beef') ||
        lower.contains('fish') ||
        lower.contains('pork') ||
        lower.contains('shrimp') ||
        lower.contains('turkey')) {
      return IngredientCategory.protein;
    }
    if (lower.contains('milk') ||
        lower.contains('cheese') ||
        lower.contains('yogurt') ||
        lower.contains('cream')) {
      return IngredientCategory.dairy;
    }
    if (lower.contains('oil') || lower.contains('butter')) {
      return IngredientCategory.fat;
    }
    if (lower.contains('broth') ||
        lower.contains('stock') ||
        lower.contains('sauce') ||
        lower.contains('vinegar')) {
      return IngredientCategory.liquid;
    }
    if (lower.contains('pepper') ||
        lower.contains('salt') ||
        lower.contains('spice') ||
        lower.contains('herb') ||
        lower.contains('basil') ||
        lower.contains('oregano')) {
      return IngredientCategory.spice;
    }
    return IngredientCategory.produce;
  }

  static List<EquipmentItem> defaultEquipment() => const [
        EquipmentItem(
          id: 'stew_pot',
          name: 'Stew Pot / Dutch Oven',
          category: 'Stovetop',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'skillet',
          name: 'Skillet / Frying Pan',
          category: 'Stovetop',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'saucepan',
          name: 'Saucepan',
          category: 'Stovetop',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'knife_board',
          name: 'Knife & Cutting Board',
          category: 'Prep',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'oven',
          name: 'Oven',
          category: 'Baking & Roasting',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'baking_sheet',
          name: 'Baking Sheet',
          category: 'Baking & Roasting',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'blender',
          name: 'Blender',
          category: 'Appliances',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'microwave',
          name: 'Microwave',
          category: 'Appliances',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'air_fryer',
          name: 'Air Fryer',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'slow_cooker',
          name: 'Slow Cooker',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'rice_cooker',
          name: 'Rice Cooker',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'grill',
          name: 'Outdoor / Indoor Grill',
          category: 'Cooking',
          isOwned: false,
        ),
      ];

  static String equipmentNameById(
    String id,
    List<EquipmentItem> equipmentList,
  ) {
    for (final item in equipmentList) {
      if (item.id == id) return item.name;
    }
    return id
        .split('_')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  /// Realistic initial pantry with varied dates so expiration alerts & smart swaps shine immediately.
  static List<PantryItem> starterPantry([DateTime? now]) {
    final today = now ?? DateTime.now();
    DateTime daysFromNow(int d) =>
        DateTime(today.year, today.month, today.day).add(Duration(days: d));
    DateTime daysAgo(int d) =>
        DateTime(today.year, today.month, today.day).subtract(Duration(days: d));

    return [
      PantryItem(
        id: 'p_chicken_breast',
        ingredientKey: 'chicken_breast',
        name: 'Chicken Breast',
        category: IngredientCategory.protein,
        quantity: 24,
        unit: 'oz',
        addedDate: daysAgo(1),
        expirationDate: daysFromNow(2),
        notes: 'Use soon — great for dinner or meal prep',
      ),
      PantryItem(
        id: 'p_spinach',
        ingredientKey: 'spinach',
        name: 'Baby Spinach',
        category: IngredientCategory.produce,
        quantity: 4,
        unit: 'cup',
        addedDate: daysAgo(3),
        expirationDate: daysFromNow(1),
        notes: 'Fresh organic clamshell',
      ),
      PantryItem(
        id: 'p_eggs',
        ingredientKey: 'eggs',
        name: 'Eggs',
        category: IngredientCategory.protein,
        quantity: 12,
        unit: 'whole',
        addedDate: daysAgo(4),
        expirationDate: daysFromNow(16),
      ),
      PantryItem(
        id: 'p_greek_yogurt',
        ingredientKey: 'greek_yogurt',
        name: 'Plain Greek Yogurt',
        category: IngredientCategory.dairy,
        quantity: 3,
        unit: 'cup',
        addedDate: daysAgo(2),
        expirationDate: daysFromNow(9),
      ),
      PantryItem(
        id: 'p_oats',
        ingredientKey: 'oats',
        name: 'Rolled Oats',
        category: IngredientCategory.grain,
        quantity: 6,
        unit: 'cup',
        addedDate: daysAgo(12),
        expirationDate: daysFromNow(160),
      ),
      PantryItem(
        id: 'p_blueberries',
        ingredientKey: 'blueberries',
        name: 'Blueberries',
        category: IngredientCategory.produce,
        quantity: 2,
        unit: 'cup',
        addedDate: daysAgo(2),
        expirationDate: daysFromNow(3),
      ),
      PantryItem(
        id: 'p_banana',
        ingredientKey: 'banana',
        name: 'Banana',
        category: IngredientCategory.produce,
        quantity: 4,
        unit: 'whole',
        addedDate: daysAgo(2),
        expirationDate: daysFromNow(2),
      ),
      PantryItem(
        id: 'p_rice',
        ingredientKey: 'rice',
        name: 'Jasmine Rice',
        category: IngredientCategory.grain,
        quantity: 5,
        unit: 'cup',
        addedDate: daysAgo(20),
        expirationDate: daysFromNow(300),
      ),
      PantryItem(
        id: 'p_chickpeas',
        ingredientKey: 'chickpeas',
        name: 'Chickpeas',
        category: IngredientCategory.protein,
        quantity: 3,
        unit: 'cup',
        addedDate: daysAgo(15),
        expirationDate: daysFromNow(280),
      ),
      PantryItem(
        id: 'p_tomato',
        ingredientKey: 'tomato',
        name: 'Tomatoes',
        category: IngredientCategory.produce,
        quantity: 4,
        unit: 'medium',
        addedDate: daysAgo(2),
        expirationDate: daysFromNow(4),
      ),
      PantryItem(
        id: 'p_avocado',
        ingredientKey: 'avocado',
        name: 'Avocado',
        category: IngredientCategory.produce,
        quantity: 2,
        unit: 'whole',
        addedDate: daysAgo(2),
        expirationDate: daysFromNow(2),
      ),
      PantryItem(
        id: 'p_lemon',
        ingredientKey: 'lemon',
        name: 'Lemon',
        category: IngredientCategory.produce,
        quantity: 3,
        unit: 'whole',
        addedDate: daysAgo(3),
        expirationDate: daysFromNow(11),
      ),
      PantryItem(
        id: 'p_garlic',
        ingredientKey: 'garlic',
        name: 'Garlic',
        category: IngredientCategory.spice,
        quantity: 10,
        unit: 'cloves',
        addedDate: daysAgo(5),
        expirationDate: daysFromNow(25),
      ),
      PantryItem(
        id: 'p_onion',
        ingredientKey: 'onion',
        name: 'Yellow Onion',
        category: IngredientCategory.produce,
        quantity: 3,
        unit: 'medium',
        addedDate: daysAgo(4),
        expirationDate: daysFromNow(18),
      ),
      PantryItem(
        id: 'p_olive_oil',
        ingredientKey: 'olive_oil',
        name: 'Extra Virgin Olive Oil',
        category: IngredientCategory.fat,
        quantity: 24,
        unit: 'tbsp',
        addedDate: daysAgo(30),
        expirationDate: daysFromNow(240),
      ),
      PantryItem(
        id: 'p_peanut_butter',
        ingredientKey: 'peanut_butter',
        name: 'Peanut Butter',
        category: IngredientCategory.pantry,
        quantity: 16,
        unit: 'tbsp',
        addedDate: daysAgo(10),
        expirationDate: daysFromNow(150),
      ),
      PantryItem(
        id: 'p_honey',
        ingredientKey: 'honey',
        name: 'Honey',
        category: IngredientCategory.pantry,
        quantity: 12,
        unit: 'tbsp',
        addedDate: daysAgo(30),
        expirationDate: daysFromNow(500),
      ),
      PantryItem(
        id: 'p_whole_wheat_bread',
        ingredientKey: 'whole_wheat_bread',
        name: 'Whole Grain Bread',
        category: IngredientCategory.grain,
        quantity: 10,
        unit: 'slices',
        addedDate: daysAgo(2),
        expirationDate: daysFromNow(5),
      ),
      PantryItem(
        id: 'p_chicken_broth',
        ingredientKey: 'chicken_broth',
        name: 'Chicken Broth',
        category: IngredientCategory.liquid,
        quantity: 4,
        unit: 'cup',
        addedDate: daysAgo(10),
        expirationDate: daysFromNow(140),
      ),
      PantryItem(
        id: 'p_carrot',
        ingredientKey: 'carrot',
        name: 'Carrots',
        category: IngredientCategory.produce,
        quantity: 5,
        unit: 'medium',
        addedDate: daysAgo(3),
        expirationDate: daysFromNow(11),
      ),
      PantryItem(
        id: 'p_apple',
        ingredientKey: 'apple',
        name: 'Apple',
        category: IngredientCategory.produce,
        quantity: 3,
        unit: 'whole',
        addedDate: daysAgo(2),
        expirationDate: daysFromNow(12),
      ),
      PantryItem(
        id: 'p_almond_milk',
        ingredientKey: 'almond_milk',
        name: 'Almond Milk',
        category: IngredientCategory.dairy,
        quantity: 4,
        unit: 'cup',
        addedDate: daysAgo(2),
        expirationDate: daysFromNow(8),
      ),
    ];
  }
}
