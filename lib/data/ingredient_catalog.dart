import '../models/models.dart';
import '../services/smart_ingredient_service.dart';
import 'ingredient_catalog_expanded_500.dart';
import 'ingredient_catalog_extended.dart';

/// Compact helper for USDA FoodData Central per-100g nutrition records.
NutritionInfo _n(
  double cal,
  double pro,
  double carb,
  double fat, {
  double sat = 0,
  double fib = 0,
  double sug = 0,
  double na = 0,
  double k = 0,
  double ca = 0,
  double fe = 0,
  double vitC = 0,
}) =>
    NutritionInfo(
      calories: cal,
      proteinGrams: pro,
      carbsGrams: carb,
      fatGrams: fat,
      saturatedFatGrams: sat,
      unsaturatedFatGrams: (fat - sat).clamp(0, 100),
      fiberGrams: fib,
      sugarGrams: sug,
      sodiumMg: na,
      potassiumMg: k,
      calciumMg: ca,
      ironMg: fe,
      vitaminCMg: vitC,
    );

class IngredientCatalog {
  /// 300 curated USDA FoodData Central ingredients across all 8 kitchen categories,
  /// plus any dynamically discovered ingredients persisted from online recipes.
  static final List<IngredientProfile> _baseItems = [
    // ======================= FRUITS (15) =======================
    IngredientProfile(
      key: 'apple',
      name: 'Apple',
      category: IngredientCategory.fruit,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 14,
      servingGrams: 182,
      servingLabel: '1 medium (182g)',
      nutritionPer100g: _n(52, 0.3, 13.8, 0.2, fib: 2.4, sug: 10.4, na: 1, k: 107, vitC: 4.6),
      aliases: const ['apples', 'honeycrisp apple', 'gala apple'],
    ),
    IngredientProfile(
      key: 'banana',
      name: 'Banana',
      category: IngredientCategory.fruit,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 5,
      servingGrams: 118,
      servingLabel: '1 medium (118g)',
      nutritionPer100g: _n(89, 1.1, 22.8, 0.3, fib: 2.6, sug: 12.2, na: 1, k: 358, vitC: 8.7),
      aliases: const ['bananas', 'ripe banana'],
    ),
    IngredientProfile(
      key: 'blueberries',
      name: 'Blueberries',
      category: IngredientCategory.fruit,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 6,
      servingGrams: 148,
      servingLabel: '1 cup (148g)',
      nutritionPer100g: _n(57, 0.7, 14.5, 0.3, fib: 2.4, sug: 10.0, na: 1, k: 77, vitC: 9.7),
      aliases: const ['blueberry', 'frozen blueberries', 'berries'],
    ),
    IngredientProfile(
      key: 'strawberries',
      name: 'Strawberries',
      category: IngredientCategory.fruit,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 5,
      servingGrams: 152,
      servingLabel: '1 cup (152g)',
      nutritionPer100g: _n(32, 0.7, 7.7, 0.3, fib: 2.0, sug: 4.9, na: 1, k: 153, vitC: 58.8),
      aliases: const ['strawberry', 'sliced strawberries'],
    ),
    IngredientProfile(
      key: 'raspberries',
      name: 'Raspberries',
      category: IngredientCategory.fruit,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 4,
      servingGrams: 123,
      servingLabel: '1 cup (123g)',
      nutritionPer100g: _n(52, 1.2, 11.9, 0.7, fib: 6.5, sug: 4.4, na: 1, k: 151, vitC: 26.2),
      aliases: const ['raspberry'],
    ),
    IngredientProfile(
      key: 'blackberries',
      name: 'Blackberries',
      category: IngredientCategory.fruit,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 4,
      servingGrams: 144,
      servingLabel: '1 cup (144g)',
      nutritionPer100g: _n(43, 1.4, 9.6, 0.5, fib: 5.3, sug: 4.9, na: 1, k: 162, vitC: 21.0),
      aliases: const ['blackberry'],
    ),
    IngredientProfile(
      key: 'avocado',
      name: 'Avocado',
      category: IngredientCategory.fruit,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 4,
      servingGrams: 150,
      servingLabel: '1 medium (150g)',
      nutritionPer100g: _n(160, 2.0, 8.5, 14.7, sat: 2.1, fib: 6.7, sug: 0.7, na: 7, k: 485, vitC: 10.0),
      aliases: const ['avocados', 'hass avocado'],
    ),
    IngredientProfile(
      key: 'lemon',
      name: 'Lemon',
      category: IngredientCategory.fruit,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 14,
      servingGrams: 58,
      servingLabel: '1 medium (58g)',
      nutritionPer100g: _n(29, 1.1, 9.3, 0.3, fib: 2.8, sug: 2.5, na: 2, k: 138, vitC: 53.0),
      aliases: const ['lemon juice', 'lemons', 'lemon zest'],
    ),
    IngredientProfile(
      key: 'lime',
      name: 'Lime',
      category: IngredientCategory.fruit,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 14,
      servingGrams: 67,
      servingLabel: '1 medium (67g)',
      nutritionPer100g: _n(30, 0.7, 10.5, 0.2, fib: 2.8, sug: 1.7, na: 2, k: 102, vitC: 29.1),
      aliases: const ['lime juice', 'limes'],
    ),
    IngredientProfile(
      key: 'orange',
      name: 'Orange',
      category: IngredientCategory.fruit,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 14,
      servingGrams: 131,
      servingLabel: '1 medium (131g)',
      nutritionPer100g: _n(47, 0.9, 11.8, 0.1, fib: 2.4, sug: 9.4, na: 0, k: 181, vitC: 53.2),
      aliases: const ['oranges', 'navel orange', 'mandarin'],
    ),
    IngredientProfile(
      key: 'mango',
      name: 'Mango',
      category: IngredientCategory.fruit,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 6,
      servingGrams: 165,
      servingLabel: '1 cup diced (165g)',
      nutritionPer100g: _n(60, 0.8, 15.0, 0.4, fib: 1.6, sug: 13.7, na: 1, k: 168, vitC: 36.4),
      aliases: const ['mangoes', 'frozen mango'],
    ),
    IngredientProfile(
      key: 'pineapple',
      name: 'Pineapple',
      category: IngredientCategory.fruit,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 5,
      servingGrams: 165,
      servingLabel: '1 cup chunks (165g)',
      nutritionPer100g: _n(50, 0.5, 13.1, 0.1, fib: 1.4, sug: 9.9, na: 1, k: 109, vitC: 47.8),
      aliases: const ['pineapple chunks'],
    ),
    IngredientProfile(
      key: 'grapes',
      name: 'Red Grapes',
      category: IngredientCategory.fruit,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 7,
      servingGrams: 151,
      servingLabel: '1 cup (151g)',
      nutritionPer100g: _n(69, 0.7, 18.1, 0.2, fib: 0.9, sug: 15.5, na: 2, k: 191, vitC: 3.2),
      aliases: const ['grape', 'green grapes'],
    ),
    IngredientProfile(
      key: 'peach',
      name: 'Peach',
      category: IngredientCategory.fruit,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 5,
      servingGrams: 150,
      servingLabel: '1 medium (150g)',
      nutritionPer100g: _n(39, 0.9, 9.5, 0.3, fib: 1.5, sug: 8.4, na: 0, k: 190, vitC: 6.6),
      aliases: const ['peaches', 'nectarine'],
    ),
    IngredientProfile(
      key: 'pear',
      name: 'Pear',
      category: IngredientCategory.fruit,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 7,
      servingGrams: 178,
      servingLabel: '1 medium (178g)',
      nutritionPer100g: _n(57, 0.4, 15.2, 0.1, fib: 3.1, sug: 9.8, na: 1, k: 116, vitC: 4.3),
      aliases: const ['pears', 'bartlett pear'],
    ),

    // ======================= VEGETABLES (21) =======================
    IngredientProfile(
      key: 'spinach',
      name: 'Baby Spinach',
      category: IngredientCategory.vegetable,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 5,
      servingGrams: 30,
      servingLabel: '1 cup raw (30g)',
      nutritionPer100g: _n(23, 2.9, 3.6, 0.4, fib: 2.2, sug: 0.4, na: 79, k: 558, ca: 99, fe: 2.7, vitC: 28.1),
      aliases: const ['spinach', 'fresh spinach'],
    ),
    IngredientProfile(
      key: 'kale',
      name: 'Kale',
      category: IngredientCategory.vegetable,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 6,
      servingGrams: 67,
      servingLabel: '1 cup chopped (67g)',
      nutritionPer100g: _n(35, 2.9, 4.4, 1.5, fib: 4.1, sug: 0.8, na: 53, k: 348, ca: 254, fe: 1.6, vitC: 93.4),
      aliases: const ['lacinato kale', 'curly kale'],
    ),
    IngredientProfile(
      key: 'broccoli',
      name: 'Broccoli Florets',
      category: IngredientCategory.vegetable,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 6,
      servingGrams: 91,
      servingLabel: '1 cup (91g)',
      nutritionPer100g: _n(34, 2.8, 6.6, 0.4, fib: 2.6, sug: 1.7, na: 33, k: 316, ca: 47, fe: 0.7, vitC: 89.2),
      aliases: const ['broccoli', 'steamed broccoli'],
    ),
    IngredientProfile(
      key: 'tomato',
      name: 'Tomatoes',
      category: IngredientCategory.vegetable,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 6,
      servingGrams: 123,
      servingLabel: '1 medium (123g)',
      nutritionPer100g: _n(18, 0.9, 3.9, 0.2, fib: 1.2, sug: 2.6, na: 5, k: 237, vitC: 13.7),
      aliases: const ['tomato', 'cherry tomatoes', 'diced tomatoes', 'roma tomato'],
    ),
    IngredientProfile(
      key: 'onion',
      name: 'Yellow Onion',
      category: IngredientCategory.vegetable,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 21,
      servingGrams: 110,
      servingLabel: '1 medium (110g)',
      nutritionPer100g: _n(40, 1.1, 9.3, 0.1, fib: 1.7, sug: 4.2, na: 4, k: 146, vitC: 7.4),
      aliases: const ['onion', 'sweet onion', 'onions'],
    ),
    IngredientProfile(
      key: 'red_onion',
      name: 'Red Onion',
      category: IngredientCategory.vegetable,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 21,
      servingGrams: 110,
      servingLabel: '1 medium (110g)',
      nutritionPer100g: _n(40, 1.1, 9.3, 0.1, fib: 1.7, sug: 4.2, na: 4, k: 146, vitC: 7.4),
      aliases: const ['purple onion'],
    ),
    IngredientProfile(
      key: 'garlic',
      name: 'Garlic',
      category: IngredientCategory.vegetable,
      defaultUnit: 'cloves',
      typicalShelfLifeDays: 30,
      servingGrams: 3,
      servingLabel: '1 clove (3g)',
      nutritionPer100g: _n(149, 6.4, 33.1, 0.5, fib: 2.1, sug: 1.0, na: 17, k: 401, ca: 181, fe: 1.7, vitC: 31.2),
      aliases: const ['garlic clove', 'garlic cloves', 'minced garlic'],
    ),
    IngredientProfile(
      key: 'bell_pepper',
      name: 'Bell Pepper',
      category: IngredientCategory.vegetable,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 7,
      servingGrams: 119,
      servingLabel: '1 medium (119g)',
      nutritionPer100g: _n(31, 1.0, 6.0, 0.3, fib: 2.1, sug: 4.2, na: 4, k: 211, vitC: 127.7),
      aliases: const ['red bell pepper', 'bell peppers', 'sweet pepper'],
    ),
    IngredientProfile(
      key: 'carrot',
      name: 'Carrots',
      category: IngredientCategory.vegetable,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 14,
      servingGrams: 61,
      servingLabel: '1 medium (61g)',
      nutritionPer100g: _n(41, 0.9, 9.6, 0.2, fib: 2.8, sug: 4.7, na: 69, k: 320, vitC: 5.9),
      aliases: const ['carrot', 'baby carrots'],
    ),
    IngredientProfile(
      key: 'sweet_potato',
      name: 'Sweet Potato',
      category: IngredientCategory.vegetable,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 21,
      servingGrams: 130,
      servingLabel: '1 medium (130g)',
      nutritionPer100g: _n(86, 1.6, 20.1, 0.1, fib: 3.0, sug: 4.2, na: 55, k: 337, vitC: 2.4),
      aliases: const ['sweet potatoes', 'yam'],
    ),
    IngredientProfile(
      key: 'russet_potato',
      name: 'Russet Potato',
      category: IngredientCategory.vegetable,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 21,
      servingGrams: 173,
      servingLabel: '1 medium (173g)',
      nutritionPer100g: _n(79, 2.1, 18.1, 0.1, fib: 1.3, sug: 0.6, na: 5, k: 417, vitC: 5.7),
      aliases: const ['potato', 'potatoes', 'yukon gold potato'],
    ),
    IngredientProfile(
      key: 'cucumber',
      name: 'Cucumber',
      category: IngredientCategory.vegetable,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 7,
      servingGrams: 150,
      servingLabel: '1/2 English (150g)',
      nutritionPer100g: _n(15, 0.7, 3.6, 0.1, fib: 0.5, sug: 1.7, na: 2, k: 147, vitC: 2.8),
      aliases: const ['english cucumber', 'cucumbers'],
    ),
    IngredientProfile(
      key: 'mushroom',
      name: 'Mushrooms',
      category: IngredientCategory.vegetable,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 5,
      servingGrams: 70,
      servingLabel: '1 cup sliced (70g)',
      nutritionPer100g: _n(22, 3.1, 3.3, 0.3, fib: 1.0, sug: 2.0, na: 5, k: 318, vitC: 2.1),
      aliases: const ['cremini mushrooms', 'button mushrooms', 'mushroom'],
    ),
    IngredientProfile(
      key: 'zucchini',
      name: 'Zucchini',
      category: IngredientCategory.vegetable,
      defaultUnit: 'medium',
      typicalShelfLifeDays: 7,
      servingGrams: 196,
      servingLabel: '1 medium (196g)',
      nutritionPer100g: _n(17, 1.2, 3.1, 0.3, fib: 1.0, sug: 2.5, na: 8, k: 261, vitC: 17.9),
      aliases: const ['courgette', 'summer squash'],
    ),
    IngredientProfile(
      key: 'asparagus',
      name: 'Asparagus',
      category: IngredientCategory.vegetable,
      defaultUnit: 'bunch',
      typicalShelfLifeDays: 5,
      servingGrams: 90,
      servingLabel: '6 spears (90g)',
      nutritionPer100g: _n(20, 2.2, 3.9, 0.1, fib: 2.1, sug: 1.9, na: 2, k: 202, fe: 2.1, vitC: 5.6),
      aliases: const ['asparagus spears'],
    ),
    IngredientProfile(
      key: 'cauliflower',
      name: 'Cauliflower',
      category: IngredientCategory.vegetable,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 7,
      servingGrams: 107,
      servingLabel: '1 cup florets (107g)',
      nutritionPer100g: _n(25, 1.9, 5.0, 0.3, fib: 2.0, sug: 1.9, na: 30, k: 299, vitC: 48.2),
      aliases: const ['cauliflower rice', 'cauliflower florets'],
    ),
    IngredientProfile(
      key: 'green_beans',
      name: 'Green Beans',
      category: IngredientCategory.vegetable,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 6,
      servingGrams: 100,
      servingLabel: '1 cup (100g)',
      nutritionPer100g: _n(31, 1.8, 7.0, 0.2, fib: 2.7, sug: 3.3, na: 6, k: 211, vitC: 12.2),
      aliases: const ['string beans', 'haricots verts'],
    ),
    IngredientProfile(
      key: 'celery',
      name: 'Celery',
      category: IngredientCategory.vegetable,
      defaultUnit: 'stalks',
      typicalShelfLifeDays: 10,
      servingGrams: 40,
      servingLabel: '1 stalk (40g)',
      nutritionPer100g: _n(14, 0.7, 3.0, 0.2, fib: 1.6, sug: 1.3, na: 80, k: 260, vitC: 3.1),
      aliases: const ['celery stalk', 'celery stalks'],
    ),
    IngredientProfile(
      key: 'corn',
      name: 'Sweet Corn',
      category: IngredientCategory.vegetable,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 7,
      servingGrams: 145,
      servingLabel: '1 cup kernels (145g)',
      nutritionPer100g: _n(86, 3.3, 18.7, 1.4, fib: 2.0, sug: 6.3, na: 15, k: 270, vitC: 6.8),
      aliases: const ['corn kernels', 'frozen corn'],
    ),
    IngredientProfile(
      key: 'romaine_lettuce',
      name: 'Romaine Lettuce',
      category: IngredientCategory.vegetable,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 7,
      servingGrams: 47,
      servingLabel: '1 cup shredded (47g)',
      nutritionPer100g: _n(17, 1.2, 3.3, 0.3, fib: 2.1, sug: 1.2, na: 8, k: 247, vitC: 4.0),
      aliases: const ['lettuce', 'mixed greens', 'salad greens'],
    ),
    IngredientProfile(
      key: 'jalapeno',
      name: 'Jalapeño Pepper',
      category: IngredientCategory.vegetable,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 10,
      servingGrams: 14,
      servingLabel: '1 pepper (14g)',
      nutritionPer100g: _n(29, 0.9, 6.5, 0.4, fib: 2.8, sug: 4.1, na: 3, k: 248, vitC: 118.6),
      aliases: const ['jalapeno', 'serrano pepper'],
    ),

    // ======================= PROTEINS (15) =======================
    IngredientProfile(
      key: 'chicken_breast',
      name: 'Chicken Breast',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 3,
      servingGrams: 113,
      servingLabel: '4 oz raw (113g)',
      nutritionPer100g: _n(120, 22.5, 0, 2.6, sat: 0.6, na: 45, k: 334, fe: 0.4),
      aliases: const ['chicken', 'boneless chicken', 'chicken tenderloin'],
    ),
    IngredientProfile(
      key: 'chicken_thigh',
      name: 'Chicken Thigh',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 3,
      servingGrams: 113,
      servingLabel: '4 oz boneless (113g)',
      nutritionPer100g: _n(144, 19.6, 0, 7.2, sat: 2.0, na: 86, k: 242, fe: 0.8),
      aliases: const ['chicken thighs', 'boneless thighs'],
    ),
    IngredientProfile(
      key: 'salmon',
      name: 'Salmon Fillet',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 2,
      servingGrams: 113,
      servingLabel: '4 oz fillet (113g)',
      nutritionPer100g: _n(208, 20.4, 0, 13.4, sat: 3.1, na: 59, k: 363, fe: 0.3),
      aliases: const ['salmon', 'atlantic salmon', 'wild salmon'],
    ),
    IngredientProfile(
      key: 'tuna',
      name: 'Canned Tuna',
      category: IngredientCategory.protein,
      defaultUnit: 'can',
      typicalShelfLifeDays: 365,
      servingGrams: 85,
      servingLabel: '3 oz drained (85g)',
      nutritionPer100g: _n(116, 25.5, 0, 0.8, sat: 0.2, na: 247, k: 237, fe: 1.5),
      aliases: const ['tuna', 'albacore tuna'],
    ),
    IngredientProfile(
      key: 'shrimp',
      name: 'Shrimp',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 2,
      servingGrams: 85,
      servingLabel: '3 oz raw (85g)',
      nutritionPer100g: _n(85, 20.1, 0, 0.5, sat: 0.1, na: 119, k: 264, ca: 64, fe: 0.5),
      aliases: const ['prawns', 'raw shrimp'],
    ),
    IngredientProfile(
      key: 'cod',
      name: 'Cod Fillet',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 2,
      servingGrams: 113,
      servingLabel: '4 oz fillet (113g)',
      nutritionPer100g: _n(82, 17.8, 0, 0.7, sat: 0.1, na: 54, k: 413, fe: 0.4),
      aliases: const ['white fish', 'tilapia', 'halibut'],
    ),
    IngredientProfile(
      key: 'ground_turkey',
      name: 'Ground Turkey (93% Lean)',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 3,
      servingGrams: 113,
      servingLabel: '4 oz raw (113g)',
      nutritionPer100g: _n(150, 19.7, 0, 7.7, sat: 2.1, na: 72, k: 256, fe: 1.2),
      aliases: const ['ground turkey', 'lean turkey', 'turkey mince'],
    ),
    IngredientProfile(
      key: 'ground_beef',
      name: 'Lean Ground Beef (90%)',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 3,
      servingGrams: 113,
      servingLabel: '4 oz raw (113g)',
      nutritionPer100g: _n(176, 20.0, 0, 10.0, sat: 3.9, na: 66, k: 318, fe: 2.2),
      aliases: const ['ground beef', 'beef mince', 'chuck beef'],
    ),
    IngredientProfile(
      key: 'sirloin_steak',
      name: 'Top Sirloin Steak',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 4,
      servingGrams: 113,
      servingLabel: '4 oz lean (113g)',
      nutritionPer100g: _n(158, 22.0, 0, 7.0, sat: 2.7, na: 56, k: 344, fe: 1.8),
      aliases: const ['steak', 'beef sirloin', 'flank steak'],
    ),
    IngredientProfile(
      key: 'pork_tenderloin',
      name: 'Pork Tenderloin',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 3,
      servingGrams: 113,
      servingLabel: '4 oz raw (113g)',
      nutritionPer100g: _n(109, 21.0, 0, 2.2, sat: 0.7, na: 52, k: 389, fe: 1.0),
      aliases: const ['pork loin', 'pork chop'],
    ),
    IngredientProfile(
      key: 'tofu',
      name: 'Firm Tofu',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 7,
      servingGrams: 85,
      servingLabel: '3 oz (85g)',
      nutritionPer100g: _n(144, 17.3, 2.8, 8.7, sat: 1.3, fib: 2.3, na: 14, k: 237, ca: 683, fe: 2.7),
      aliases: const ['tofu', 'extra firm tofu'],
    ),
    IngredientProfile(
      key: 'tempeh',
      name: 'Tempeh',
      category: IngredientCategory.protein,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 10,
      servingGrams: 85,
      servingLabel: '3 oz (85g)',
      nutritionPer100g: _n(192, 20.3, 7.6, 10.8, sat: 2.5, fib: 5.5, na: 9, k: 412, ca: 111, fe: 2.7),
      aliases: const ['soy tempeh'],
    ),
    IngredientProfile(
      key: 'edamame',
      name: 'Shelled Edamame',
      category: IngredientCategory.protein,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 5,
      servingGrams: 155,
      servingLabel: '1 cup cooked (155g)',
      nutritionPer100g: _n(121, 11.9, 8.9, 5.2, sat: 0.6, fib: 5.2, sug: 2.2, na: 6, k: 436, ca: 63, fe: 2.3),
      aliases: const ['edamame', 'soybeans'],
    ),
    IngredientProfile(
      key: 'turkey_bacon',
      name: 'Turkey Bacon',
      category: IngredientCategory.protein,
      defaultUnit: 'slices',
      typicalShelfLifeDays: 10,
      servingGrams: 28,
      servingLabel: '2 slices (28g)',
      nutritionPer100g: _n(218, 16.5, 2.1, 15.6, sat: 4.5, na: 1020, k: 220, fe: 1.1),
      aliases: const ['bacon'],
    ),
    IngredientProfile(
      key: 'egg_whites',
      name: 'Egg Whites',
      category: IngredientCategory.protein,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 10,
      servingGrams: 122,
      servingLabel: '1/2 cup (122g)',
      nutritionPer100g: _n(52, 10.9, 0.7, 0.2, sug: 0.7, na: 166, k: 163),
      aliases: const ['liquid egg whites', 'egg white'],
    ),

    // ======================= DAIRY & EGGS (13) =======================
    IngredientProfile(
      key: 'eggs',
      name: 'Eggs',
      category: IngredientCategory.dairy,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 21,
      servingGrams: 50,
      servingLabel: '1 large egg (50g)',
      nutritionPer100g: _n(143, 12.6, 0.7, 9.5, sat: 3.1, sug: 0.4, na: 142, k: 138, ca: 56, fe: 1.8),
      aliases: const ['egg', 'large egg', 'large eggs'],
    ),
    IngredientProfile(
      key: 'greek_yogurt',
      name: 'Plain Greek Yogurt (0%)',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 12,
      servingGrams: 170,
      servingLabel: '3/4 cup (170g)',
      nutritionPer100g: _n(59, 10.2, 3.6, 0.4, sat: 0.1, sug: 3.2, na: 36, k: 141, ca: 110),
      aliases: const ['greek yogurt', 'yogurt', 'plain greek yogurt', 'nonfat greek yogurt'],
    ),
    IngredientProfile(
      key: 'cottage_cheese',
      name: 'Cottage Cheese (2%)',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 10,
      servingGrams: 113,
      servingLabel: '1/2 cup (113g)',
      nutritionPer100g: _n(81, 10.4, 4.8, 2.3, sat: 1.2, sug: 4.0, na: 321, k: 125, ca: 111),
      aliases: const ['low fat cottage cheese', 'cottage cheese'],
    ),
    IngredientProfile(
      key: 'sour_cream',
      name: 'Sour Cream',
      category: IngredientCategory.dairy,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 14,
      servingGrams: 30,
      servingLabel: '2 tbsp (30g)',
      nutritionPer100g: _n(198, 2.4, 4.6, 19.4, sat: 10.1, sug: 3.4, na: 31, k: 125, ca: 101),
      aliases: const ['light sour cream'],
    ),
    IngredientProfile(
      key: 'milk',
      name: 'Milk (2%)',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 7,
      servingGrams: 244,
      servingLabel: '1 cup (244g)',
      nutritionPer100g: _n(50, 3.3, 4.8, 2.0, sat: 1.2, sug: 5.0, na: 47, k: 140, ca: 120),
      aliases: const ['milk', 'whole milk', '2% milk', 'skim milk', 'dairy milk'],
    ),
    IngredientProfile(
      key: 'almond_milk',
      name: 'Almond Milk (Unsweetened)',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 10,
      servingGrams: 240,
      servingLabel: '1 cup (240g)',
      nutritionPer100g: _n(15, 0.6, 0.6, 1.1, sat: 0.1, fib: 0.3, sug: 0, na: 72, k: 67, ca: 184),
      aliases: const ['almond milk', 'unsweetened almond milk', 'soy milk'],
    ),
    IngredientProfile(
      key: 'oat_milk',
      name: 'Oat Milk',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 10,
      servingGrams: 240,
      servingLabel: '1 cup (240g)',
      nutritionPer100g: _n(48, 1.0, 6.7, 2.0, sat: 0.2, fib: 0.8, sug: 2.9, na: 42, k: 160, ca: 146),
      aliases: const ['unsweetened oat milk'],
    ),
    IngredientProfile(
      key: 'cheddar',
      name: 'Cheddar Cheese',
      category: IngredientCategory.dairy,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 21,
      servingGrams: 28,
      servingLabel: '1 oz (28g)',
      nutritionPer100g: _n(403, 22.9, 3.1, 33.3, sat: 19.4, sug: 0.5, na: 653, k: 76, ca: 710),
      aliases: const ['cheddar', 'shredded cheddar', 'cheese'],
    ),
    IngredientProfile(
      key: 'mozzarella',
      name: 'Part-Skim Mozzarella',
      category: IngredientCategory.dairy,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 14,
      servingGrams: 28,
      servingLabel: '1 oz (28g)',
      nutritionPer100g: _n(254, 24.3, 2.8, 15.9, sat: 10.1, sug: 1.1, na: 619, k: 84, ca: 782),
      aliases: const ['mozzarella cheese', 'fresh mozzarella'],
    ),
    IngredientProfile(
      key: 'feta',
      name: 'Feta Cheese',
      category: IngredientCategory.dairy,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 14,
      servingGrams: 28,
      servingLabel: '1 oz crumbled (28g)',
      nutritionPer100g: _n(265, 14.2, 4.1, 21.5, sat: 13.3, sug: 4.1, na: 1140, k: 62, ca: 493),
      aliases: const ['feta', 'crumbled feta'],
    ),
    IngredientProfile(
      key: 'parmesan',
      name: 'Parmesan Cheese',
      category: IngredientCategory.dairy,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 45,
      servingGrams: 10,
      servingLabel: '2 tbsp grated (10g)',
      nutritionPer100g: _n(420, 38.0, 3.2, 28.0, sat: 17.3, sug: 0.1, na: 1529, k: 125, ca: 1109),
      aliases: const ['parmesan', 'parmigiano'],
    ),
    IngredientProfile(
      key: 'cream_cheese',
      name: 'Cream Cheese',
      category: IngredientCategory.dairy,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 21,
      servingGrams: 29,
      servingLabel: '2 tbsp (29g)',
      nutritionPer100g: _n(350, 6.2, 5.5, 34.4, sat: 20.2, sug: 3.8, na: 314, k: 132, ca: 97),
      aliases: const ['neufchatel'],
    ),
    IngredientProfile(
      key: 'ricotta',
      name: 'Part-Skim Ricotta',
      category: IngredientCategory.dairy,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 10,
      servingGrams: 62,
      servingLabel: '1/4 cup (62g)',
      nutritionPer100g: _n(138, 11.4, 5.1, 7.9, sat: 4.9, sug: 0.3, na: 98, k: 125, ca: 272),
      aliases: const ['ricotta cheese'],
    ),

    // ======================= DRY GOODS (22) =======================
    IngredientProfile(
      key: 'oats',
      name: 'Rolled Oats',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      servingGrams: 40,
      servingLabel: '1/2 cup dry (40g)',
      nutritionPer100g: _n(379, 13.2, 67.7, 6.5, sat: 1.1, fib: 10.1, sug: 1.0, na: 6, k: 362, fe: 4.3),
      aliases: const ['oatmeal', 'old fashioned oats', 'quick oats'],
    ),
    IngredientProfile(
      key: 'rice',
      name: 'Jasmine Rice (Dry)',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      servingGrams: 45,
      servingLabel: '1/4 cup dry (45g)',
      nutritionPer100g: _n(365, 7.1, 80.0, 0.7, sat: 0.2, fib: 1.3, sug: 0.1, na: 5, k: 115, fe: 0.8),
      aliases: const ['jasmine rice', 'white rice', 'cooked rice', 'rice'],
    ),
    IngredientProfile(
      key: 'brown_rice',
      name: 'Brown Rice (Dry)',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      servingGrams: 45,
      servingLabel: '1/4 cup dry (45g)',
      nutritionPer100g: _n(367, 7.5, 76.2, 3.2, sat: 0.6, fib: 3.6, sug: 0.7, na: 5, k: 250, fe: 1.3),
      aliases: const ['whole grain rice'],
    ),
    IngredientProfile(
      key: 'quinoa',
      name: 'Quinoa (Dry)',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      servingGrams: 45,
      servingLabel: '1/4 cup dry (45g)',
      nutritionPer100g: _n(368, 14.1, 64.2, 6.1, sat: 0.7, fib: 7.0, na: 5, k: 563, ca: 47, fe: 4.6),
      aliases: const ['quinoa', 'cooked quinoa', 'tri-color quinoa'],
    ),
    IngredientProfile(
      key: 'pasta',
      name: 'Whole Wheat Pasta',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 365,
      servingGrams: 56,
      servingLabel: '2 oz dry (56g)',
      nutritionPer100g: _n(348, 14.6, 75.0, 1.4, sat: 0.3, fib: 10.7, sug: 3.6, na: 5, k: 244, fe: 3.6),
      aliases: const ['pasta', 'penne', 'spaghetti', 'macaroni'],
    ),
    IngredientProfile(
      key: 'whole_wheat_bread',
      name: 'Whole Grain Bread',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'slices',
      typicalShelfLifeDays: 7,
      servingGrams: 32,
      servingLabel: '1 slice (32g)',
      nutritionPer100g: _n(252, 12.5, 42.7, 3.5, sat: 0.7, fib: 6.0, sug: 4.3, na: 455, k: 254, ca: 161, fe: 2.5),
      aliases: const ['bread', 'toast'],
    ),
    IngredientProfile(
      key: 'sourdough_bread',
      name: 'Sourdough Bread',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'slices',
      typicalShelfLifeDays: 5,
      servingGrams: 50,
      servingLabel: '1 slice (50g)',
      nutritionPer100g: _n(272, 10.8, 51.9, 2.4, sat: 0.5, fib: 2.2, sug: 4.6, na: 602, k: 117, fe: 3.9),
      aliases: const ['sourdough'],
    ),
    IngredientProfile(
      key: 'tortilla',
      name: 'Whole Wheat Tortilla',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'whole',
      typicalShelfLifeDays: 14,
      servingGrams: 45,
      servingLabel: '1 tortilla (45g)',
      nutritionPer100g: _n(310, 8.9, 53.0, 7.2, sat: 1.8, fib: 6.7, sug: 2.2, na: 620, k: 210, ca: 130),
      aliases: const ['tortillas', 'wrap', 'flour tortilla', 'corn tortilla'],
    ),
    IngredientProfile(
      key: 'all_purpose_flour',
      name: 'All-Purpose Flour',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      servingGrams: 30,
      servingLabel: '1/4 cup (30g)',
      nutritionPer100g: _n(364, 10.3, 76.3, 1.0, sat: 0.2, fib: 2.7, sug: 0.3, na: 2, k: 107, fe: 4.6),
      aliases: const ['flour', 'wheat flour'],
    ),
    IngredientProfile(
      key: 'almond_flour',
      name: 'Almond Flour',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      servingGrams: 28,
      servingLabel: '1/4 cup (28g)',
      nutritionPer100g: _n(571, 21.4, 21.4, 50.0, sat: 3.6, fib: 10.7, sug: 3.6, na: 0, k: 679, ca: 214, fe: 3.6),
      aliases: const ['almond meal'],
    ),
    IngredientProfile(
      key: 'chickpeas',
      name: 'Chickpeas (Cooked)',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      servingGrams: 164,
      servingLabel: '1 cup (164g)',
      nutritionPer100g: _n(164, 8.9, 27.4, 2.6, sat: 0.3, fib: 7.6, sug: 4.8, na: 7, k: 291, ca: 49, fe: 2.9),
      aliases: const ['chickpeas', 'garbanzo beans', 'canned chickpeas'],
    ),
    IngredientProfile(
      key: 'black_beans',
      name: 'Black Beans (Cooked)',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      servingGrams: 172,
      servingLabel: '1 cup (172g)',
      nutritionPer100g: _n(132, 8.9, 23.7, 0.5, sat: 0.1, fib: 8.7, sug: 0.3, na: 1, k: 355, ca: 27, fe: 2.1),
      aliases: const ['black beans', 'canned black beans', 'beans'],
    ),
    IngredientProfile(
      key: 'kidney_beans',
      name: 'Red Kidney Beans',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      servingGrams: 177,
      servingLabel: '1 cup cooked (177g)',
      nutritionPer100g: _n(127, 8.7, 22.8, 0.5, sat: 0.1, fib: 6.4, sug: 0.3, na: 2, k: 403, ca: 28, fe: 2.9),
      aliases: const ['kidney beans', 'red beans'],
    ),
    IngredientProfile(
      key: 'lentils',
      name: 'Red Lentils (Dry)',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      servingGrams: 48,
      servingLabel: '1/4 cup dry (48g)',
      nutritionPer100g: _n(358, 23.9, 63.1, 2.2, sat: 0.4, fib: 10.8, sug: 2.0, na: 7, k: 668, ca: 48, fe: 7.4),
      aliases: const ['lentil', 'green lentils', 'brown lentils', 'red lentils'],
    ),
    IngredientProfile(
      key: 'chia_seeds',
      name: 'Chia Seeds',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      servingGrams: 14,
      servingLabel: '1 tbsp (14g)',
      nutritionPer100g: _n(486, 16.5, 42.1, 30.7, sat: 3.3, fib: 34.4, na: 16, k: 407, ca: 631, fe: 7.7),
      aliases: const ['chia'],
    ),
    IngredientProfile(
      key: 'flax_seeds',
      name: 'Ground Flaxseed',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 180,
      servingGrams: 10,
      servingLabel: '1 tbsp (10g)',
      nutritionPer100g: _n(534, 18.3, 28.9, 42.2, sat: 3.7, fib: 27.3, sug: 1.6, na: 30, k: 813, ca: 255, fe: 5.7),
      aliases: const ['flax seeds', 'flaxseed'],
    ),
    IngredientProfile(
      key: 'almonds',
      name: 'Almonds',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 180,
      servingGrams: 28,
      servingLabel: '1 oz / ~23 nuts (28g)',
      nutritionPer100g: _n(579, 21.2, 21.6, 49.9, sat: 3.8, fib: 12.5, sug: 4.4, na: 1, k: 733, ca: 269, fe: 3.7),
      aliases: const ['sliced almonds', 'raw almonds'],
    ),
    IngredientProfile(
      key: 'walnuts',
      name: 'Walnuts',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 180,
      servingGrams: 28,
      servingLabel: '1 oz halves (28g)',
      nutritionPer100g: _n(654, 15.2, 13.7, 65.2, sat: 6.1, fib: 6.7, sug: 2.6, na: 2, k: 441, ca: 98, fe: 2.9),
      aliases: const ['walnut halves', 'chopped walnuts'],
    ),
    IngredientProfile(
      key: 'pumpkin_seeds',
      name: 'Pumpkin Seeds (Pepitas)',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 180,
      servingGrams: 28,
      servingLabel: '1 oz (28g)',
      nutritionPer100g: _n(559, 30.2, 10.7, 49.0, sat: 8.7, fib: 6.0, sug: 1.4, na: 7, k: 809, ca: 46, fe: 8.8),
      aliases: const ['pepitas'],
    ),
    IngredientProfile(
      key: 'protein_powder',
      name: 'Whey / Plant Protein Powder',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'scoop',
      typicalShelfLifeDays: 365,
      servingGrams: 32,
      servingLabel: '1 scoop (32g)',
      nutritionPer100g: _n(380, 76.0, 9.5, 4.5, sat: 1.8, fib: 2.0, sug: 3.0, na: 310, k: 450, ca: 350),
      aliases: const ['whey protein', 'protein powder'],
    ),
    IngredientProfile(
      key: 'dark_chocolate',
      name: 'Dark Chocolate (70%)',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'oz',
      typicalShelfLifeDays: 365,
      servingGrams: 28,
      servingLabel: '1 oz (28g)',
      nutritionPer100g: _n(598, 7.8, 45.9, 42.6, sat: 24.5, fib: 10.9, sug: 24.0, na: 20, k: 715, ca: 73, fe: 11.9),
      aliases: const ['chocolate chips', 'cocoa nibs'],
    ),
    IngredientProfile(
      key: 'cocoa_powder',
      name: 'Unsweetened Cocoa Powder',
      category: IngredientCategory.dryGoods,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 730,
      servingGrams: 5,
      servingLabel: '1 tbsp (5g)',
      nutritionPer100g: _n(228, 19.6, 57.9, 13.7, sat: 8.1, fib: 33.2, sug: 1.8, na: 21, k: 1524, ca: 128, fe: 13.9),
      aliases: const ['cocoa', 'cacao powder'],
    ),

    // ======================= SPICES (16 - SPICE RACK!) =======================
    IngredientProfile(
      key: 'kosher_salt',
      name: 'Kosher Salt',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 1825,
      servingGrams: 3,
      servingLabel: '1/2 tsp (3g)',
      nutritionPer100g: _n(0, 0, 0, 0, na: 38758),
      aliases: const ['salt', 'sea salt', 'table salt'],
    ),
    IngredientProfile(
      key: 'black_pepper',
      name: 'Black Pepper',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 2,
      servingLabel: '1 tsp (2g)',
      nutritionPer100g: _n(251, 10.4, 63.9, 3.3, fib: 25.3, na: 20, k: 1329, ca: 443, fe: 9.7),
      aliases: const ['peppercorns', 'cracked black pepper'],
    ),
    IngredientProfile(
      key: 'garlic_powder',
      name: 'Garlic Powder',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 3,
      servingLabel: '1 tsp (3g)',
      nutritionPer100g: _n(331, 16.6, 72.7, 0.7, fib: 9.0, sug: 2.4, na: 60, k: 1193, ca: 79, fe: 5.7),
      aliases: const ['granulated garlic'],
    ),
    IngredientProfile(
      key: 'onion_powder',
      name: 'Onion Powder',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 2.4,
      servingLabel: '1 tsp (2.4g)',
      nutritionPer100g: _n(341, 10.4, 79.1, 1.0, fib: 15.2, sug: 6.6, na: 73, k: 985, ca: 384, fe: 3.9),
      aliases: const ['granulated onion'],
    ),
    IngredientProfile(
      key: 'cumin',
      name: 'Ground Cumin',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 2,
      servingLabel: '1 tsp (2g)',
      nutritionPer100g: _n(375, 17.8, 44.2, 22.3, sat: 1.5, fib: 10.5, na: 168, k: 1788, ca: 931, fe: 66.4),
      aliases: const ['cumin', 'cumin seeds'],
    ),
    IngredientProfile(
      key: 'smoked_paprika',
      name: 'Smoked Paprika',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 2.3,
      servingLabel: '1 tsp (2.3g)',
      nutritionPer100g: _n(282, 14.1, 53.9, 12.9, sat: 2.1, fib: 34.9, sug: 10.3, na: 68, k: 2280, ca: 229, fe: 21.1),
      aliases: const ['paprika', 'sweet paprika'],
    ),
    IngredientProfile(
      key: 'chili_powder',
      name: 'Chili Powder',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 2.7,
      servingLabel: '1 tsp (2.7g)',
      nutritionPer100g: _n(282, 13.5, 49.7, 14.3, sat: 2.5, fib: 34.8, sug: 7.2, na: 2867, k: 1950, ca: 330, fe: 17.3),
      aliases: const ['ancho chili powder'],
    ),
    IngredientProfile(
      key: 'cayenne_pepper',
      name: 'Cayenne Pepper',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 1.8,
      servingLabel: '1 tsp (1.8g)',
      nutritionPer100g: _n(318, 12.0, 56.6, 17.3, sat: 3.3, fib: 27.2, sug: 10.3, na: 30, k: 2014, ca: 148, fe: 7.8, vitC: 76.4),
      aliases: const ['cayenne'],
    ),
    IngredientProfile(
      key: 'cinnamon',
      name: 'Ground Cinnamon',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 2.6,
      servingLabel: '1 tsp (2.6g)',
      nutritionPer100g: _n(247, 4.0, 80.6, 1.2, fib: 53.1, sug: 2.2, na: 10, k: 431, ca: 1002, fe: 8.3),
      aliases: const ['cinnamon', 'ceylon cinnamon'],
    ),
    IngredientProfile(
      key: 'turmeric',
      name: 'Ground Turmeric',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 3,
      servingLabel: '1 tsp (3g)',
      nutritionPer100g: _n(312, 9.7, 67.1, 3.3, sat: 1.8, fib: 22.7, sug: 3.2, na: 27, k: 2080, ca: 168, fe: 55.0),
      aliases: const ['turmeric'],
    ),
    IngredientProfile(
      key: 'oregano',
      name: 'Dried Oregano',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 1,
      servingLabel: '1 tsp (1g)',
      nutritionPer100g: _n(265, 9.0, 68.9, 4.3, sat: 1.6, fib: 42.5, sug: 4.1, na: 25, k: 1260, ca: 1597, fe: 36.8),
      aliases: const ['oregano'],
    ),
    IngredientProfile(
      key: 'basil_dried',
      name: 'Dried Basil',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 1,
      servingLabel: '1 tsp (1g)',
      nutritionPer100g: _n(233, 23.0, 47.8, 4.1, sat: 2.2, fib: 37.7, sug: 1.7, na: 76, k: 2630, ca: 2240, fe: 89.8),
      aliases: const ['basil', 'fresh basil'],
    ),
    IngredientProfile(
      key: 'thyme',
      name: 'Dried Thyme',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 1,
      servingLabel: '1 tsp (1g)',
      nutritionPer100g: _n(276, 9.1, 63.9, 7.4, sat: 2.7, fib: 37.0, na: 55, k: 814, ca: 1890, fe: 123.6),
      aliases: const ['fresh thyme'],
    ),
    IngredientProfile(
      key: 'italian_seasoning',
      name: 'Italian Seasoning',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 1,
      servingLabel: '1 tsp (1g)',
      nutritionPer100g: _n(268, 10.5, 64.0, 5.2, fib: 38.0, na: 40, k: 1450, ca: 1700, fe: 45.0),
      aliases: const ['herbs de provence'],
    ),
    IngredientProfile(
      key: 'curry_powder',
      name: 'Curry Powder',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 2,
      servingLabel: '1 tsp (2g)',
      nutritionPer100g: _n(325, 14.3, 55.8, 14.0, sat: 1.6, fib: 53.2, sug: 2.8, na: 52, k: 1170, ca: 525, fe: 19.1),
      aliases: const ['garam masala', 'madras curry'],
    ),
    IngredientProfile(
      key: 'red_pepper_flakes',
      name: 'Crushed Red Pepper',
      category: IngredientCategory.spice,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 730,
      servingGrams: 1.5,
      servingLabel: '1 tsp (1.5g)',
      nutritionPer100g: _n(318, 12.0, 56.6, 17.3, sat: 3.3, fib: 27.2, na: 30, k: 2014, fe: 7.8),
      aliases: const ['chili flakes', 'red pepper flakes'],
    ),

    // ======================= OILS & CONDIMENTS (15) =======================
    IngredientProfile(
      key: 'olive_oil',
      name: 'Extra Virgin Olive Oil',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      servingGrams: 14,
      servingLabel: '1 tbsp (14g)',
      nutritionPer100g: _n(884, 0, 0, 100.0, sat: 13.8, na: 2),
      aliases: const ['olive oil', 'evoo'],
    ),
    IngredientProfile(
      key: 'avocado_oil',
      name: 'Avocado Oil',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      servingGrams: 14,
      servingLabel: '1 tbsp (14g)',
      nutritionPer100g: _n(884, 0, 0, 100.0, sat: 11.6),
      aliases: const ['cooking oil', 'vegetable oil', 'canola oil'],
    ),
    IngredientProfile(
      key: 'coconut_oil',
      name: 'Coconut Oil',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      servingGrams: 14,
      servingLabel: '1 tbsp (14g)',
      nutritionPer100g: _n(892, 0, 0, 99.1, sat: 82.5),
      aliases: const ['virgin coconut oil'],
    ),
    IngredientProfile(
      key: 'butter',
      name: 'Unsalted Butter',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 30,
      servingGrams: 14,
      servingLabel: '1 tbsp (14g)',
      nutritionPer100g: _n(717, 0.9, 0.1, 81.1, sat: 51.4, na: 11, k: 24, ca: 24),
      aliases: const ['butter', 'salted butter', 'ghee'],
    ),
    IngredientProfile(
      key: 'peanut_butter',
      name: 'Peanut Butter',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 180,
      servingGrams: 32,
      servingLabel: '2 tbsp (32g)',
      nutritionPer100g: _n(598, 22.2, 22.3, 51.4, sat: 10.3, fib: 5.0, sug: 10.5, na: 426, k: 558, ca: 49, fe: 1.7),
      aliases: const ['natural peanut butter', 'creamy peanut butter'],
    ),
    IngredientProfile(
      key: 'almond_butter',
      name: 'Almond Butter',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 180,
      servingGrams: 32,
      servingLabel: '2 tbsp (32g)',
      nutritionPer100g: _n(614, 21.0, 18.8, 55.5, sat: 6.5, fib: 10.3, sug: 4.4, na: 7, k: 748, ca: 347, fe: 3.5),
      aliases: const ['creamy almond butter'],
    ),
    IngredientProfile(
      key: 'tahini',
      name: 'Tahini (Sesame Paste)',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 180,
      servingGrams: 15,
      servingLabel: '1 tbsp (15g)',
      nutritionPer100g: _n(595, 17.0, 21.2, 53.8, sat: 7.5, fib: 9.3, sug: 0.5, na: 115, k: 414, ca: 426, fe: 8.9),
      aliases: const ['sesame paste'],
    ),
    IngredientProfile(
      key: 'honey',
      name: 'Honey',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 730,
      servingGrams: 21,
      servingLabel: '1 tbsp (21g)',
      nutritionPer100g: _n(304, 0.3, 82.4, 0, fib: 0.2, sug: 82.1, na: 4, k: 52),
      aliases: const ['raw honey'],
    ),
    IngredientProfile(
      key: 'maple_syrup',
      name: 'Maple Syrup',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      servingGrams: 20,
      servingLabel: '1 tbsp (20g)',
      nutritionPer100g: _n(260, 0, 67.0, 0.1, sug: 60.5, na: 12, k: 212, ca: 102),
      aliases: const ['pure maple syrup'],
    ),
    IngredientProfile(
      key: 'soy_sauce',
      name: 'Soy Sauce (Low Sodium)',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      servingGrams: 16,
      servingLabel: '1 tbsp (16g)',
      nutritionPer100g: _n(53, 8.1, 4.9, 0.6, fib: 0.8, sug: 0.4, na: 3330, k: 435, fe: 1.5),
      aliases: const ['soy sauce', 'tamari', 'coconut aminos'],
    ),
    IngredientProfile(
      key: 'balsamic_vinegar',
      name: 'Balsamic Vinegar',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 1095,
      servingGrams: 16,
      servingLabel: '1 tbsp (16g)',
      nutritionPer100g: _n(88, 0.5, 17.0, 0, sug: 15.0, na: 23, k: 112, ca: 27),
      aliases: const ['vinegar', 'red wine vinegar'],
    ),
    IngredientProfile(
      key: 'apple_cider_vinegar',
      name: 'Apple Cider Vinegar',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 1095,
      servingGrams: 15,
      servingLabel: '1 tbsp (15g)',
      nutritionPer100g: _n(21, 0, 0.9, 0, sug: 0.4, na: 5, k: 73),
      aliases: const ['acv'],
    ),
    IngredientProfile(
      key: 'dijon_mustard',
      name: 'Dijon Mustard',
      category: IngredientCategory.condiment,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 365,
      servingGrams: 5,
      servingLabel: '1 tsp (5g)',
      nutritionPer100g: _n(66, 3.7, 5.8, 3.3, fib: 4.0, sug: 0.9, na: 1135, k: 152),
      aliases: const ['mustard', 'yellow mustard'],
    ),
    IngredientProfile(
      key: 'salsa',
      name: 'Chunky Salsa',
      category: IngredientCategory.condiment,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 14,
      servingGrams: 32,
      servingLabel: '2 tbsp (32g)',
      nutritionPer100g: _n(29, 1.5, 6.7, 0.2, fib: 1.9, sug: 4.0, na: 711, k: 295, vitC: 2.0),
      aliases: const ['pico de gallo', 'tomato salsa'],
    ),
    IngredientProfile(
      key: 'hot_sauce',
      name: 'Sriracha / Hot Sauce',
      category: IngredientCategory.condiment,
      defaultUnit: 'tsp',
      typicalShelfLifeDays: 365,
      servingGrams: 5,
      servingLabel: '1 tsp (5g)',
      nutritionPer100g: _n(93, 2.0, 19.0, 0.9, fib: 2.4, sug: 15.0, na: 1530, k: 220, vitC: 24.0),
      aliases: const ['sriracha', 'tabasco', 'chili sauce'],
    ),

    // ======================= BROTHS & LIQUIDS (7) =======================
    IngredientProfile(
      key: 'chicken_broth',
      name: 'Chicken Broth',
      category: IngredientCategory.liquid,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      servingGrams: 240,
      servingLabel: '1 cup (240g)',
      nutritionPer100g: _n(15, 2.0, 0.4, 0.5, sat: 0.1, na: 220, k: 85),
      aliases: const ['chicken stock', 'bone broth'],
    ),
    IngredientProfile(
      key: 'vegetable_broth',
      name: 'Vegetable Broth',
      category: IngredientCategory.liquid,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      servingGrams: 240,
      servingLabel: '1 cup (240g)',
      nutritionPer100g: _n(7, 0.2, 1.1, 0.1, sug: 0.6, na: 205, k: 60),
      aliases: const ['veggie broth', 'vegetable stock'],
    ),
    IngredientProfile(
      key: 'beef_broth',
      name: 'Beef Broth',
      category: IngredientCategory.liquid,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      servingGrams: 240,
      servingLabel: '1 cup (240g)',
      nutritionPer100g: _n(17, 2.7, 0.4, 0.5, sat: 0.2, na: 310, k: 100),
      aliases: const ['beef stock'],
    ),
    IngredientProfile(
      key: 'coconut_milk',
      name: 'Coconut Milk (Canned)',
      category: IngredientCategory.liquid,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      servingGrams: 80,
      servingLabel: '1/3 cup (80g)',
      nutritionPer100g: _n(197, 2.0, 2.8, 21.3, sat: 18.9, sug: 1.5, na: 13, k: 220, fe: 3.3),
      aliases: const ['light coconut milk'],
    ),
    IngredientProfile(
      key: 'crushed_tomatoes',
      name: 'Crushed Tomatoes (Canned)',
      category: IngredientCategory.liquid,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 365,
      servingGrams: 121,
      servingLabel: '1/2 cup (121g)',
      nutritionPer100g: _n(32, 1.6, 7.3, 0.3, fib: 1.9, sug: 4.4, na: 140, k: 293, vitC: 9.2),
      aliases: const ['tomato sauce', 'canned tomatoes'],
    ),
    IngredientProfile(
      key: 'tomato_paste',
      name: 'Tomato Paste',
      category: IngredientCategory.liquid,
      defaultUnit: 'tbsp',
      typicalShelfLifeDays: 365,
      servingGrams: 16,
      servingLabel: '1 tbsp (16g)',
      nutritionPer100g: _n(82, 4.3, 18.9, 0.5, fib: 4.1, sug: 12.2, na: 59, k: 1014, fe: 3.0, vitC: 21.9),
      aliases: const ['concentrated tomato paste'],
    ),
    IngredientProfile(
      key: 'marinara_sauce',
      name: 'Marinara Sauce',
      category: IngredientCategory.liquid,
      defaultUnit: 'cup',
      typicalShelfLifeDays: 180,
      servingGrams: 125,
      servingLabel: '1/2 cup (125g)',
      nutritionPer100g: _n(51, 1.4, 7.8, 1.6, sat: 0.2, fib: 1.8, sug: 5.0, na: 360, k: 310),
      aliases: const ['pasta sauce', 'spaghetti sauce'],
    ),
  ];

  static final Map<String, IngredientProfile> _dynamicByKey = {};
  static List<IngredientProfile>? _cachedItems;
  static Map<String, IngredientProfile>? _cachedByKey;
  static List<MapEntry<String, String>>? _cachedPhraseIndex;

  static void _invalidateCache() {
    _cachedItems = null;
    _cachedByKey = null;
    _cachedPhraseIndex = null;
  }

  /// Registers a newly discovered ingredient profile at runtime so its category,
  /// icon, and per-100g macros are immediately available everywhere in the app.
  static void registerDynamicProfile(IngredientProfile profile) {
    final map = byKey;
    if (map.containsKey(profile.key) && !_dynamicByKey.containsKey(profile.key)) {
      return; // Never overwrite a curated USDA built-in profile.
    }
    _dynamicByKey[profile.key] = profile;
    _invalidateCache();
  }

  static void registerDynamicProfiles(Iterable<IngredientProfile> profiles) {
    bool changed = false;
    final builtInKeys = {
      for (final p in _baseItems) p.key,
      for (final p in extendedIngredientCatalogItems) p.key,
      for (final p in expanded500IngredientCatalogItems) p.key,
    };
    for (final profile in profiles) {
      if (!builtInKeys.contains(profile.key)) {
        _dynamicByKey[profile.key] = profile;
        changed = true;
      }
    }
    if (changed) _invalidateCache();
  }

  static List<IngredientProfile> get items {
    if (_cachedItems != null) return _cachedItems!;
    final merged = <String, IngredientProfile>{};
    for (final p in _baseItems) {
      merged[p.key] = p;
    }
    for (final p in extendedIngredientCatalogItems) {
      merged.putIfAbsent(p.key, () => p);
    }
    for (final p in expanded500IngredientCatalogItems) {
      merged.putIfAbsent(p.key, () => p);
    }
    for (final entry in _dynamicByKey.entries) {
      merged.putIfAbsent(entry.key, () => entry.value);
    }
    _cachedItems = List.unmodifiable(merged.values);
    return _cachedItems!;
  }

  static Map<String, IngredientProfile> get byKey {
    if (_cachedByKey != null) return _cachedByKey!;
    _cachedByKey = {
      for (final item in items) item.key: item,
    };
    return _cachedByKey!;
  }

  static List<MapEntry<String, String>> get _phraseIndex {
    if (_cachedPhraseIndex != null) return _cachedPhraseIndex!;
    final entries = <MapEntry<String, String>>[];
    for (final profile in items) {
      entries.add(MapEntry(profile.name.toLowerCase(), profile.key));
      for (final alias in profile.aliases) {
        final a = alias.toLowerCase().trim();
        if (a.isNotEmpty) entries.add(MapEntry(a, profile.key));
      }
    }
    // Longest phrase first so "chicken broth" matches before "chicken",
    // "almond milk" before "milk", "sweet potato" before "potato", etc.
    entries.sort((a, b) => b.key.length.compareTo(a.key.length));
    _cachedPhraseIndex = entries;
    return entries;
  }

  static IngredientProfile? findByKey(String key) => byKey[key];

  static String _singularizeToken(String token) {
    if (token.length <= 3) return token;
    if (token.endsWith('ies')) {
      return '${token.substring(0, token.length - 3)}y';
    }
    if (token.endsWith('oes') || token.endsWith('ses') || token.endsWith('ches')) {
      return token.substring(0, token.length - 2);
    }
    if (token.endsWith('s') && !token.endsWith('ss')) {
      return token.substring(0, token.length - 1);
    }
    return token;
  }

  /// Resolves free-form ingredient names (e.g. from web Schema.org recipes or user input)
  /// aggressively into the 500+ canonical ingredient catalog so single-recipe-specific
  /// ingredients are avoided whenever a standard match exists.
  static String matchIngredientKey(String rawName) {
    final direct = rawName.toLowerCase().trim();
    if (byKey.containsKey(direct)) return direct;

    final cleaned = SmartIngredientService.cleanIngredientPhrase(rawName);
    final slug = cleaned
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (byKey.containsKey(slug)) return slug;

    // 1. Exact phrase / alias match (on both raw and prep-stripped phrase)
    for (final entry in _phraseIndex) {
      if (direct == entry.key || cleaned == entry.key) {
        return entry.value;
      }
    }

    // 2. Word-boundary substring match (longest culinary phrase wins!)
    final paddedDirect = ' $direct ';
    final paddedCleaned = ' $cleaned ';
    for (final entry in _phraseIndex) {
      if (entry.key.length < 3) continue;
      final token = ' ${entry.key} ';
      if (paddedCleaned.contains(token) || paddedDirect.contains(token)) {
        return entry.value;
      }
    }

    // 3. Singular/plural tolerant phrase match (e.g., "courgettes", "tomatoes", "berries")
    final singularWords = cleaned
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map(_singularizeToken)
        .join(' ');
    if (singularWords != cleaned && singularWords.length >= 3) {
      final paddedSingular = ' $singularWords ';
      for (final entry in _phraseIndex) {
        if (entry.key == singularWords ||
            (entry.key.length >= 3 &&
                paddedSingular.contains(' ${entry.key} '))) {
          return entry.value;
        }
      }
    }

    // 4. General contains fallback for multi-word aliases
    for (final entry in _phraseIndex) {
      if (entry.key.length >= 4 &&
          (cleaned.contains(entry.key) || direct.contains(entry.key))) {
        return entry.value;
      }
    }

    // 5. Head-noun & token-overlap canonical matcher against the 500+ library:
    // Matches phrases like "aged sharp white Vermont cheddar" -> "cheddar",
    // "heirloom beefsteak tomato" -> "tomato", "pure dark amber maple syrup" -> "maple_syrup".
    final queryTokens = singularWords
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length >= 3)
        .toList();
    if (queryTokens.isNotEmpty) {
      final headNoun = queryTokens.last;
      final querySet = queryTokens.toSet();
      String? bestKey;
      double bestScore = 0;

      for (final profile in items) {
        final keyTokens = profile.key
            .split('_')
            .where((t) => t.length >= 3)
            .map(_singularizeToken)
            .toSet();
        if (keyTokens.isEmpty) continue;
        final overlap = querySet.intersection(keyTokens).length;
        if (overlap == 0) continue;

        final headMatches = keyTokens.contains(headNoun) ? 1.5 : 0.0;
        final coverage = overlap / keyTokens.length;
        final score = overlap + coverage + headMatches;
        if (score > bestScore &&
            (overlap >= 2 || (headMatches > 0 && coverage >= 1.0))) {
          bestScore = score;
          bestKey = profile.key;
        }
      }
      if (bestKey != null) return bestKey;
    }

    return slug.isNotEmpty
        ? slug
        : direct
            .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
            .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  static IngredientCategory inferCategory(String keyOrName) {
    final profile = byKey[keyOrName] ?? byKey[matchIngredientKey(keyOrName)];
    if (profile != null) return profile.category;
    return SmartIngredientService.classifyCategory(keyOrName);
  }

  static List<EquipmentItem> defaultEquipment() => const [
        // Cookware & Stovetop (11)
        EquipmentItem(
          id: 'stew_pot',
          name: 'Stew Pot / Dutch Oven',
          category: 'Stovetop & Cookware',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'skillet',
          name: 'Skillet / Frying Pan',
          category: 'Stovetop & Cookware',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'cast_iron_skillet',
          name: 'Cast Iron Skillet',
          category: 'Stovetop & Cookware',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'saucepan',
          name: 'Saucepan',
          category: 'Stovetop & Cookware',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'stockpot',
          name: 'Large Stockpot',
          category: 'Stovetop & Cookware',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'saute_pan',
          name: 'Deep Sauté Pan',
          category: 'Stovetop & Cookware',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'wok',
          name: 'Wok',
          category: 'Stovetop & Cookware',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'grill_pan',
          name: 'Stovetop Grill Pan',
          category: 'Stovetop & Cookware',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'griddle',
          name: 'Flat Griddle',
          category: 'Stovetop & Cookware',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'braiser',
          name: 'Braiser Pan',
          category: 'Stovetop & Cookware',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'double_boiler',
          name: 'Double Boiler',
          category: 'Stovetop & Cookware',
          isOwned: false,
        ),

        // Baking & Roasting (11)
        EquipmentItem(
          id: 'oven',
          name: 'Oven',
          category: 'Baking & Roasting',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'baking_sheet',
          name: 'Rimmed Baking Sheet',
          category: 'Baking & Roasting',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'casserole_dish',
          name: '9×13 Baking / Casserole Dish',
          category: 'Baking & Roasting',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'loaf_pan',
          name: 'Loaf Pan',
          category: 'Baking & Roasting',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'muffin_tin',
          name: 'Muffin / Cupcake Tin',
          category: 'Baking & Roasting',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'cake_pan',
          name: 'Round Cake Pans',
          category: 'Baking & Roasting',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'springform_pan',
          name: 'Springform Pan',
          category: 'Baking & Roasting',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'pie_dish',
          name: 'Pie / Tart Dish',
          category: 'Baking & Roasting',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'roasting_pan',
          name: 'Roasting Pan & Rack',
          category: 'Baking & Roasting',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'cooling_rack',
          name: 'Wire Cooling Rack',
          category: 'Baking & Roasting',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'pizza_stone',
          name: 'Pizza Stone / Baking Steel',
          category: 'Baking & Roasting',
          isOwned: false,
        ),

        // Countertop Appliances (15)
        EquipmentItem(
          id: 'microwave',
          name: 'Microwave',
          category: 'Appliances',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'blender',
          name: 'Countertop Blender',
          category: 'Appliances',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'immersion_blender',
          name: 'Immersion / Stick Blender',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'food_processor',
          name: 'Food Processor',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'air_fryer',
          name: 'Air Fryer',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'slow_cooker',
          name: 'Slow Cooker / Crock-Pot',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'instant_pot',
          name: 'Instant Pot / Pressure Cooker',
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
          id: 'stand_mixer',
          name: 'Stand Mixer',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'hand_mixer',
          name: 'Electric Hand Mixer',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'toaster_oven',
          name: 'Toaster / Convection Oven',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'waffle_maker',
          name: 'Waffle Maker',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'panini_press',
          name: 'Panini Press / Contact Grill',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'sous_vide',
          name: 'Sous Vide Immersion Circulator',
          category: 'Appliances',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'espresso_maker',
          name: 'Coffee / Espresso Maker',
          category: 'Appliances',
          isOwned: true,
        ),

        // Prep Tools & Utensils (12)
        EquipmentItem(
          id: 'knife_board',
          name: 'Chef Knife & Cutting Board',
          category: 'Prep & Tools',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'mixing_bowls',
          name: 'Mixing Bowls',
          category: 'Prep & Tools',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'measuring_set',
          name: 'Measuring Cups & Spoons',
          category: 'Prep & Tools',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'colander',
          name: 'Colander / Fine-Mesh Strainer',
          category: 'Prep & Tools',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'whisk',
          name: 'Wire Whisk',
          category: 'Prep & Tools',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'tongs_spatula',
          name: 'Kitchen Tongs & Spatula',
          category: 'Prep & Tools',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'box_grater',
          name: 'Box Grater & Microplane',
          category: 'Prep & Tools',
          isOwned: true,
        ),
        EquipmentItem(
          id: 'kitchen_scale',
          name: 'Digital Kitchen Scale',
          category: 'Prep & Tools',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'meat_thermometer',
          name: 'Instant-Read Thermometer',
          category: 'Prep & Tools',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'rolling_pin',
          name: 'Rolling Pin',
          category: 'Prep & Tools',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'mandoline',
          name: 'Mandoline Slicer',
          category: 'Prep & Tools',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'mortar_pestle',
          name: 'Mortar & Pestle',
          category: 'Prep & Tools',
          isOwned: false,
        ),

        // Outdoor & Specialty (3)
        EquipmentItem(
          id: 'grill',
          name: 'Outdoor / Indoor Grill',
          category: 'Outdoor & Specialty',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'smoker',
          name: 'BBQ Smoker',
          category: 'Outdoor & Specialty',
          isOwned: false,
        ),
        EquipmentItem(
          id: 'steamer_basket',
          name: 'Steamer Basket / Bamboo Steamer',
          category: 'Outdoor & Specialty',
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

  /// Realistic starter pantry spanning Fruits, Vegetables, Proteins, Dairy & Eggs,
  /// Dry Goods, Virtual Spice Rack, Oils & Condiments, and Broths & Liquids.
  static List<PantryItem> starterPantry([DateTime? now]) {
    final today = now ?? DateTime.now();
    DateTime daysFromNow(int d) =>
        DateTime(today.year, today.month, today.day).add(Duration(days: d));
    DateTime daysAgo(int d) =>
        DateTime(today.year, today.month, today.day).subtract(Duration(days: d));

    PantryItem make(
      String key,
      double qty,
      int addedDaysAgo,
      int expiresInDays, {
      String notes = '',
    }) {
      final profile = byKey[key]!;
      return PantryItem(
        id: 'p_$key',
        ingredientKey: profile.key,
        name: profile.name,
        category: profile.category,
        quantity: qty,
        unit: profile.defaultUnit,
        addedDate: daysAgo(addedDaysAgo),
        expirationDate: daysFromNow(expiresInDays),
        notes: notes,
      );
    }

    return [
      // Fruits
      make('avocado', 2, 2, 2),
      make('banana', 4, 2, 2),
      make('blueberries', 2, 2, 3),
      make('lemon', 3, 3, 11),
      make('apple', 3, 2, 12),

      // Vegetables
      make('spinach', 4, 3, 1, notes: 'Fresh organic clamshell'),
      make('tomato', 4, 2, 4),
      make('carrot', 5, 3, 11),
      make('onion', 3, 4, 18),
      make('garlic', 10, 5, 25),

      // Proteins
      make('chicken_breast', 24, 1, 2, notes: 'Use soon — great for dinner'),

      // Dairy & Eggs
      make('almond_milk', 4, 2, 8),
      make('greek_yogurt', 3, 2, 9),
      make('eggs', 12, 4, 16),

      // Dry Goods
      make('whole_wheat_bread', 10, 2, 5),
      make('oats', 6, 12, 160),
      make('chickpeas', 3, 15, 280),
      make('rice', 5, 20, 300),

      // Virtual Spice Rack
      make('kosher_salt', 24, 30, 700),
      make('black_pepper', 18, 30, 500),
      make('garlic_powder', 14, 25, 450),
      make('smoked_paprika', 12, 20, 420),
      make('cumin', 10, 20, 400),
      make('cinnamon', 12, 30, 520),
      make('oregano', 10, 30, 480),

      // Oils & Condiments
      make('peanut_butter', 16, 10, 150),
      make('olive_oil', 24, 30, 240),
      make('honey', 12, 30, 500),

      // Broths & Liquids
      make('chicken_broth', 4, 10, 140),
    ];
  }
}
