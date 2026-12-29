import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/ingredient_catalog.dart';
import '../models/models.dart';

/// Displays a simple, clean vector illustration identifying an ingredient.
/// Renders identically across Android, iOS, and Web without external image fetches.
class IngredientPicture extends StatelessWidget {
  const IngredientPicture({
    super.key,
    required this.ingredientKey,
    this.size = 42,
    this.category,
  });

  final String ingredientKey;
  final double size;
  final IngredientCategory? category;

  @override
  Widget build(BuildContext context) {
    final resolvedCategory =
        category ?? IngredientCatalog.inferCategory(ingredientKey);
    final bgColor = _categoryBackground(resolvedCategory);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: bgColor.withValues(alpha: 0.7),
          width: 1,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(size * 0.14),
        child: CustomPaint(
          painter: _IngredientVectorPainter(
            ingredientKey: ingredientKey,
            category: resolvedCategory,
          ),
        ),
      ),
    );
  }

  static Color _categoryBackground(IngredientCategory category) {
    return switch (category) {
      IngredientCategory.fruit => const Color(0xFFFDF0E6),
      IngredientCategory.vegetable => const Color(0xFFE7F4EC),
      IngredientCategory.protein => const Color(0xFFFCEAE5),
      IngredientCategory.dairy => const Color(0xFFEAF2FA),
      IngredientCategory.dryGoods => const Color(0xFFFBF1DF),
      IngredientCategory.spice => const Color(0xFFF6EBE4),
      IngredientCategory.condiment => const Color(0xFFFCF6DC),
      IngredientCategory.liquid => const Color(0xFFE7F3F6),
    };
  }

  /// Representative spice color for the Virtual Spice Rack glass jars.
  static Color spiceColorForKey(String key) {
    return switch (key) {
      'kosher_salt' || 'sea_salt' => const Color(0xFFEFECE6),
      'black_pepper' => const Color(0xFF3E3B39),
      'white_pepper' => const Color(0xFFDAD3C3),
      'garlic_powder' => const Color(0xFFE7D9B8),
      'onion_powder' => const Color(0xFFEADBC0),
      'ground_ginger' => const Color(0xFFDAB97A),
      'cumin' || 'ground_coriander' => const Color(0xFFA8763E),
      'smoked_paprika' || 'chipotle_powder' => const Color(0xFFC23B22),
      'chili_powder' || 'cajun_seasoning' || 'taco_seasoning' => const Color(0xFF9E2B1E),
      'cayenne_pepper' || 'red_pepper_flakes' => const Color(0xFFD63826),
      'cinnamon' || 'allspice' || 'cloves' || 'nutmeg' || 'star_anise' => const Color(0xFF8C4A27),
      'turmeric' || 'curry_powder' || 'saffron' => const Color(0xFFE6A117),
      'sumac' => const Color(0xFF8B2232),
      'garam_masala' || 'fenugreek' => const Color(0xFF9F5B27),
      'mustard_seed' => const Color(0xFFD9A63B),
      'cardamom' || 'fennel_seed' || 'matcha' => const Color(0xFF6B8E4E),
      'oregano' || 'basil_dried' || 'thyme' || 'italian_seasoning' || 'herbes_de_provence' || 'dried_rosemary' || 'dried_parsley' || 'bay_leaf' || 'zaatar' => const Color(0xFF4F7341),
      _ => Color.lerp(
            const Color(0xFFA96434),
            const Color(0xFF6A7E45),
            (key.hashCode.abs() % 10) / 10.0,
          )!,
    };
  }
}

class _IngredientVectorPainter extends CustomPainter {
  _IngredientVectorPainter({
    required this.ingredientKey,
    required this.category,
  });

  final String ingredientKey;
  final IngredientCategory category;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    switch (ingredientKey) {
      // Fruits
      case 'avocado':
        _drawAvocado(canvas, w, h, cx, cy);
      case 'apple':
      case 'peach':
      case 'nectarine':
      case 'apricot':
      case 'plum':
      case 'pomegranate':
      case 'fig':
        _drawApple(
          canvas,
          w,
          h,
          cx,
          cy,
          switch (ingredientKey) {
            'peach' || 'nectarine' || 'apricot' => const Color(0xFFF29B67),
            'plum' || 'fig' => const Color(0xFF7B3F6E),
            'pomegranate' => const Color(0xFFB7243A),
            _ => const Color(0xFFCF3A32),
          },
        );
      case 'pear':
      case 'kiwi':
        _drawPear(canvas, w, h, cx);
      case 'banana':
      case 'plantain':
        _drawBanana(canvas, w, h);
      case 'blueberries':
      case 'blackberries':
      case 'grapes':
      case 'cherries':
      case 'raisins':
      case 'dates':
      case 'dried_cranberries':
        _drawBerries(
          canvas,
          w,
          h,
          switch (ingredientKey) {
            'blackberries' => const Color(0xFF2B2738),
            'grapes' => const Color(0xFF7B3F6E),
            'cherries' || 'dried_cranberries' => const Color(0xFFB92336),
            'dates' || 'raisins' => const Color(0xFF6D422B),
            _ => const Color(0xFF3E5296),
          },
        );
      case 'strawberries':
      case 'raspberries':
      case 'watermelon':
        _drawStrawberry(
          canvas,
          w,
          h,
          cx,
          ingredientKey == 'raspberries'
              ? const Color(0xFFC92A5B)
              : const Color(0xFFD83748),
        );
      case 'lemon':
      case 'lemon_juice':
        _drawCitrus(canvas, w, h, cx, cy, const Color(0xFFF3C623));
      case 'lime':
      case 'lime_juice':
        _drawCitrus(canvas, w, h, cx, cy, const Color(0xFF6BBF47));
      case 'orange':
      case 'clementine':
      case 'grapefruit':
      case 'cantaloupe':
        _drawCitrus(
          canvas,
          w,
          h,
          cx,
          cy,
          ingredientKey == 'grapefruit'
              ? const Color(0xFFEC6B6B)
              : const Color(0xFFEF8B24),
        );
      case 'mango':
      case 'papaya':
        _drawMango(canvas, w, h, cx, cy);
      case 'pineapple':
      case 'shredded_coconut':
        _drawPineapple(canvas, w, h, cx);

      // Vegetables & Fresh Herbs
      case 'tomato':
      case 'cherry_tomatoes':
      case 'sun_dried_tomatoes':
      case 'crushed_tomatoes':
      case 'tomato_paste':
      case 'tomato_sauce':
      case 'marinara_sauce':
      case 'salsa':
      case 'radish':
      case 'beet':
        _drawTomato(canvas, w, h, cx, cy);
      case 'carrot':
      case 'parsnip':
      case 'rhubarb':
        _drawCarrot(canvas, w, h);
      case 'spinach':
      case 'kale':
      case 'romaine_lettuce':
      case 'arugula':
      case 'cabbage':
      case 'red_cabbage':
      case 'bok_choy':
      case 'cilantro':
      case 'parsley':
      case 'fresh_basil':
      case 'fresh_mint':
      case 'fresh_dill':
      case 'fresh_rosemary':
      case 'fresh_sage':
      case 'artichoke':
        _drawLeafyGreen(
          canvas,
          w,
          h,
          ingredientKey == 'kale' ||
              ingredientKey == 'fresh_rosemary' ||
              ingredientKey == 'fresh_sage',
        );
      case 'broccoli':
      case 'cauliflower':
      case 'brussels_sprouts':
        _drawBroccoli(
          canvas,
          w,
          h,
          cx,
          ingredientKey == 'cauliflower'
              ? const Color(0xFFF0ECE1)
              : const Color(0xFF337A42),
        );
      case 'garlic':
      case 'fennel':
        _drawGarlic(canvas, w, h, cx, cy);
      case 'onion':
      case 'red_onion':
      case 'shallot':
      case 'ginger':
        _drawOnion(
          canvas,
          w,
          h,
          cx,
          cy,
          (ingredientKey == 'red_onion' || ingredientKey == 'shallot')
              ? const Color(0xFF9C4B76)
              : const Color(0xFFD99A4E),
        );
      case 'bell_pepper':
        _drawBellPepper(canvas, w, h, cx, const Color(0xFFE04C38));
      case 'jalapeno':
      case 'poblano_pepper':
      case 'okra':
        _drawBellPepper(canvas, w, h, cx, const Color(0xFF3A8541));
      case 'sweet_potato':
      case 'russet_potato':
      case 'yukon_potato':
      case 'butternut_squash':
      case 'pumpkin_puree':
      case 'eggplant':
        _drawSweetPotato(
          canvas,
          w,
          h,
          cx,
          cy,
          switch (ingredientKey) {
            'russet_potato' || 'yukon_potato' => const Color(0xFFB58C5A),
            'eggplant' => const Color(0xFF5D346A),
            _ => const Color(0xFFCA6231),
          },
        );
      case 'cucumber':
      case 'zucchini':
        _drawCucumber(canvas, w, h, cx, cy);
      case 'mushroom':
        _drawMushroom(canvas, w, h, cx);
      case 'asparagus':
      case 'green_beans':
      case 'celery':
      case 'green_onion':
      case 'leek':
      case 'chives':
      case 'lemongrass':
      case 'snap_peas':
      case 'bean_sprouts':
        _drawGreenStalks(canvas, w, h);
      case 'corn':
        _drawCorn(canvas, w, h, cx);
      case 'peas':
        _drawBeans(canvas, w, h, const Color(0xFF569D48));

      // Proteins
      case 'eggs':
      case 'egg_whites':
      case 'egg_yolks':
        _drawEgg(canvas, w, h, cx, cy, ingredientKey == 'egg_whites');
      case 'salmon':
      case 'smoked_salmon':
      case 'tuna':
      case 'cod':
      case 'tilapia':
      case 'halibut':
      case 'sardines':
      case 'anchovies':
        _drawFish(
          canvas,
          w,
          h,
          cx,
          cy,
          switch (ingredientKey) {
            'salmon' || 'smoked_salmon' => const Color(0xFFEA7D5F),
            'cod' || 'tilapia' || 'halibut' => const Color(0xFFE8ECEE),
            _ => const Color(0xFFD99594),
          },
        );
      case 'shrimp':
      case 'prawn':
      case 'crab':
      case 'scallops':
      case 'mussels':
      case 'calamari':
        _drawShrimp(canvas, w, h, cx, cy);
      case 'chicken_breast':
      case 'chicken_thigh':
      case 'chicken_drumsticks':
      case 'turkey_breast':
      case 'ground_turkey':
      case 'ground_beef':
      case 'sirloin_steak':
      case 'beef_chuck':
      case 'pork_tenderloin':
      case 'pork_chop':
      case 'ground_pork':
      case 'bacon':
      case 'turkey_bacon':
      case 'prosciutto':
      case 'italian_sausage':
      case 'chorizo':
      case 'pepperoni':
      case 'lamb':
      case 'duck_breast':
      case 'seitan':
        _drawProteinCut(
          canvas,
          w,
          h,
          cx,
          cy,
          ingredientKey == 'ground_beef' ||
              ingredientKey == 'sirloin_steak' ||
              ingredientKey == 'beef_chuck' ||
              ingredientKey == 'bacon' ||
              ingredientKey == 'turkey_bacon' ||
              ingredientKey == 'chorizo' ||
              ingredientKey == 'pepperoni' ||
              ingredientKey == 'lamb' ||
              ingredientKey == 'prosciutto',
        );
      case 'tofu':
      case 'tempeh':
        _drawTofu(canvas, w, h, ingredientKey == 'tempeh');
      case 'edamame':
        _drawBeans(canvas, w, h, const Color(0xFF66A84E));

      // Dairy
      case 'greek_yogurt':
      case 'sour_cream':
      case 'cottage_cheese':
      case 'ricotta':
      case 'cream_cheese':
      case 'mascarpone':
      case 'creme_fraiche':
      case 'kefir':
        _drawBowlDairy(canvas, w, h, cx);
      case 'milk':
      case 'almond_milk':
      case 'oat_milk':
      case 'soy_milk':
      case 'coconut_milk':
      case 'coconut_cream':
      case 'heavy_cream':
      case 'half_and_half':
      case 'buttermilk':
      case 'condensed_milk':
      case 'evaporated_milk':
        _drawCarton(
          canvas,
          w,
          h,
          (ingredientKey == 'milk' ||
                  ingredientKey == 'heavy_cream' ||
                  ingredientKey == 'half_and_half' ||
                  ingredientKey == 'buttermilk')
              ? const Color(0xFF5D9BD1)
              : const Color(0xFFDEC39B),
        );
      case 'cheddar':
      case 'feta':
      case 'parmesan':
      case 'pecorino':
      case 'mozzarella':
      case 'goat_cheese':
      case 'gruyere':
      case 'monterey_jack':
      case 'brie':
      case 'blue_cheese':
      case 'queso_fresco':
      case 'halloumi':
        _drawCheese(
          canvas,
          w,
          h,
          ingredientKey == 'feta' ||
              ingredientKey == 'mozzarella' ||
              ingredientKey == 'goat_cheese' ||
              ingredientKey == 'brie' ||
              ingredientKey == 'queso_fresco' ||
              ingredientKey == 'halloumi',
        );

      // Dry Goods
      case 'chickpeas':
      case 'black_beans':
      case 'kidney_beans':
      case 'white_beans':
      case 'pinto_beans':
      case 'lentils':
        _drawBeans(
          canvas,
          w,
          h,
          switch (ingredientKey) {
            'black_beans' => const Color(0xFF3A3639),
            'kidney_beans' => const Color(0xFF8C2A2A),
            'white_beans' => const Color(0xFFE7DFCF),
            'pinto_beans' => const Color(0xFFAE8363),
            'lentils' => const Color(0xFFD16638),
            _ => const Color(0xFFD8AE6E),
          },
        );
      case 'oats':
      case 'rice':
      case 'brown_rice':
      case 'arborio_rice':
      case 'quinoa':
      case 'couscous':
      case 'farro':
      case 'pasta':
      case 'orzo':
      case 'gnocchi':
      case 'rice_noodles':
      case 'ramen_noodles':
      case 'all_purpose_flour':
      case 'bread_flour':
      case 'whole_wheat_flour':
      case 'almond_flour':
      case 'coconut_flour':
      case 'cornstarch':
      case 'cornmeal':
      case 'sugar':
      case 'brown_sugar':
      case 'powdered_sugar':
      case 'baking_powder':
      case 'baking_soda':
      case 'yeast':
      case 'panko':
      case 'granola':
      case 'protein_powder':
      case 'nutritional_yeast':
      case 'gelatin':
      case 'nori':
        _drawGrainBowl(canvas, w, h, cx, ingredientKey);
      case 'whole_wheat_bread':
      case 'sourdough_bread':
      case 'baguette':
      case 'pita_bread':
      case 'pizza_dough':
      case 'tortilla':
      case 'tortilla_chips':
        _drawBread(
          canvas,
          w,
          h,
          cx,
          ingredientKey == 'tortilla' ||
              ingredientKey == 'pita_bread' ||
              ingredientKey == 'tortilla_chips',
        );
      case 'chia_seeds':
      case 'flax_seeds':
      case 'sesame_seeds':
      case 'sunflower_seeds':
      case 'almonds':
      case 'walnuts':
      case 'pecans':
      case 'cashews':
      case 'pistachios':
      case 'pine_nuts':
      case 'peanuts':
      case 'pumpkin_seeds':
        _drawNutsSeeds(canvas, w, h, ingredientKey);
      case 'dark_chocolate':
      case 'chocolate_chips':
      case 'cocoa_powder':
        _drawChocolate(canvas, w, h);

      // Oils & Condiments
      case 'butter':
      case 'ghee':
        _drawButter(canvas, w, h);
      case 'olive_oil':
      case 'avocado_oil':
      case 'coconut_oil':
      case 'sesame_oil':
      case 'vegetable_oil':
      case 'balsamic_vinegar':
      case 'apple_cider_vinegar':
      case 'red_wine_vinegar':
      case 'white_wine_vinegar':
      case 'rice_vinegar':
      case 'hot_sauce':
      case 'sriracha':
      case 'soy_sauce':
      case 'tamari':
      case 'worcestershire_sauce':
      case 'fish_sauce':
      case 'oyster_sauce':
      case 'hoisin_sauce':
      case 'bbq_sauce':
      case 'ketchup':
      case 'vanilla_extract':
      case 'ranch_dressing':
      case 'white_wine':
      case 'red_wine':
      case 'mirin':
      case 'shaoxing_wine':
      case 'beer':
        _drawBottle(canvas, w, h, cx, ingredientKey);
      case 'peanut_butter':
      case 'almond_butter':
      case 'tahini':
      case 'honey':
      case 'maple_syrup':
      case 'molasses':
      case 'dijon_mustard':
      case 'yellow_mustard':
      case 'mayonnaise':
      case 'pesto':
      case 'gochujang':
      case 'miso_paste':
      case 'chili_crisp':
      case 'curry_paste':
      case 'tamarind_paste':
      case 'capers':
      case 'olives':
      case 'pickles':
      case 'jam':
      case 'hummus':
        _drawJar(canvas, w, h, cx, ingredientKey);

      // Broths & Liquids
      case 'chicken_broth':
      case 'vegetable_broth':
      case 'beef_broth':
      case 'bone_broth':
      case 'fish_stock':
      case 'bouillon':
      case 'orange_juice':
      case 'coffee':
      case 'water':
      case 'coconut_water':
        _drawBrothPot(canvas, w, h, cx, ingredientKey);

      // Spices (both built-in and dynamically classified spices!)
      case 'kosher_salt':
      case 'sea_salt':
      case 'black_pepper':
      case 'white_pepper':
      case 'garlic_powder':
      case 'onion_powder':
      case 'ground_ginger':
      case 'cumin':
      case 'smoked_paprika':
      case 'chili_powder':
      case 'chipotle_powder':
      case 'cayenne_pepper':
      case 'cinnamon':
      case 'nutmeg':
      case 'cloves':
      case 'allspice':
      case 'cardamom':
      case 'ground_coriander':
      case 'fennel_seed':
      case 'mustard_seed':
      case 'star_anise':
      case 'saffron':
      case 'sumac':
      case 'zaatar':
      case 'garam_masala':
      case 'cajun_seasoning':
      case 'taco_seasoning':
      case 'herbes_de_provence':
      case 'turmeric':
      case 'oregano':
      case 'basil_dried':
      case 'thyme':
      case 'dried_rosemary':
      case 'dried_parsley':
      case 'bay_leaf':
      case 'fenugreek':
      case 'matcha':
      case 'italian_seasoning':
      case 'curry_powder':
      case 'red_pepper_flakes':
        _drawSpiceJar(canvas, w, h, cx, IngredientPicture.spiceColorForKey(ingredientKey));

      default:
        _drawSmartPatternOrFallback(canvas, w, h, cx, cy, ingredientKey, category);
    }
  }

  void _drawSmartPatternOrFallback(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double cy,
    String key,
    IngredientCategory cat,
  ) {
    if (cat == IngredientCategory.spice ||
        key.contains('salt') ||
        key.contains('spice') ||
        key.contains('seasoning') ||
        key.contains('peppercorn') ||
        key.contains('paprika') ||
        key.contains('dried_')) {
      _drawSpiceJar(canvas, w, h, cx, IngredientPicture.spiceColorForKey(key));
      return;
    }
    if (key.contains('mushroom') || key.contains('porcini')) {
      _drawMushroom(canvas, w, h, cx);
    } else if (key.contains('cheese') ||
        key.contains('burrata') ||
        key.contains('provolone') ||
        key.contains('gouda') ||
        key.contains('fontina') ||
        key.contains('jack') ||
        key.contains('manchego') ||
        key.contains('paneer') ||
        key.contains('oaxaca') ||
        key.contains('ricotta')) {
      _drawCheese(
        canvas,
        w,
        h,
        key.contains('burrata') || key.contains('paneer') || key.contains('ricotta'),
      );
    } else if (key.contains('milk') || key.contains('cream') || key.contains('labneh')) {
      if (key.contains('labneh') || key.contains('neufchatel')) {
        _drawBowlDairy(canvas, w, h, cx);
      } else {
        _drawCarton(canvas, w, h, const Color(0xFF5D9BD1));
      }
    } else if (key.contains('butter') && !key.contains('nut') && !key.contains('cashew') && !key.contains('seed') && !key.contains('apple')) {
      _drawButter(canvas, w, h);
    } else if (key.contains('oil') ||
        key.contains('vinegar') ||
        key.contains('wine') ||
        key.contains('sherry') ||
        key.contains('brandy') ||
        key.contains('beer') ||
        key.contains('glaze') ||
        key.contains('sauce') ||
        key.contains('dressing') ||
        key.contains('smoke') ||
        key.contains('brine') ||
        key.contains('water')) {
      _drawBottle(canvas, w, h, cx, key);
    } else if (key.contains('paste') ||
        key.contains('butter') ||
        key.contains('chutney') ||
        key.contains('kimchi') ||
        key.contains('sauerkraut') ||
        key.contains('agave') ||
        key.contains('molasses') ||
        key.contains('sambal') ||
        key.contains('chimichurri') ||
        key.contains('applesauce')) {
      _drawJar(canvas, w, h, cx, key);
    } else if (key.contains('broth') ||
        key.contains('stock') ||
        key.contains('juice') ||
        key.contains('cider') ||
        key.contains('tea') ||
        key.contains('soup')) {
      _drawBrothPot(canvas, w, h, cx, key);
    } else if (key.contains('bean') ||
        key.contains('lentil') ||
        key.contains('pea')) {
      _drawBeans(canvas, w, h, const Color(0xFFD16638));
    } else if (key.contains('nut') || key.contains('seed') || key.contains('hemp')) {
      _drawNutsSeeds(canvas, w, h, key);
    } else if (key.contains('bread') ||
        key.contains('brioche') ||
        key.contains('muffin') ||
        key.contains('naan') ||
        key.contains('tortilla') ||
        key.contains('pastry') ||
        key.contains('wrapper') ||
        key.contains('crouton') ||
        key.contains('cracker')) {
      _drawBread(canvas, w, h, cx, key.contains('tortilla') || key.contains('naan'));
    } else if (key.contains('chocolate') || key.contains('cacao') || key.contains('espresso')) {
      _drawChocolate(canvas, w, h);
    } else if (key.contains('flour') ||
        key.contains('starch') ||
        key.contains('sugar') ||
        key.contains('rice') ||
        key.contains('oat') ||
        key.contains('barley') ||
        key.contains('bulgur') ||
        key.contains('buckwheat') ||
        key.contains('spaghetti') ||
        key.contains('penne') ||
        key.contains('lasagna') ||
        key.contains('ravioli') ||
        key.contains('noodle') ||
        key.contains('wakame') ||
        key.contains('tartar')) {
      _drawGrainBowl(canvas, w, h, cx, key);
    } else if (key.contains('salmon') ||
        key.contains('trout') ||
        key.contains('mackerel') ||
        key.contains('bass') ||
        key.contains('snapper') ||
        key.contains('catfish') ||
        key.contains('flounder') ||
        key.contains('swordfish')) {
      _drawFish(canvas, w, h, cx, cy, const Color(0xFFE8ECEE));
    } else if (key.contains('lobster') ||
        key.contains('clam') ||
        key.contains('oyster') ||
        key.contains('crawfish') ||
        key.contains('octopus')) {
      _drawShrimp(canvas, w, h, cx, cy);
    } else if (cat == IngredientCategory.protein) {
      _drawProteinCut(
        canvas,
        w,
        h,
        cx,
        cy,
        key.contains('beef') ||
            key.contains('steak') ||
            key.contains('rib') ||
            key.contains('brisket') ||
            key.contains('bison') ||
            key.contains('bacon') ||
            key.contains('sausage'),
      );
    } else if (key.contains('lettuce') ||
        key.contains('chard') ||
        key.contains('green') ||
        key.contains('cabbage') ||
        key.contains('radicchio') ||
        key.contains('basil') ||
        key.contains('thyme') ||
        key.contains('oregano') ||
        key.contains('tarragon') ||
        key.contains('leaves') ||
        key.contains('sea_beans')) {
      _drawLeafyGreen(canvas, w, h, false);
    } else if (key.contains('broccolini')) {
      _drawBroccoli(canvas, w, h, cx, const Color(0xFF337A42));
    } else if (key.contains('pepper') || key.contains('chili')) {
      _drawBellPepper(canvas, w, h, cx, const Color(0xFFE04C38));
    } else if (key.contains('tomato') || key.contains('tomatillo')) {
      _drawTomato(canvas, w, h, cx, cy);
    } else if (key.contains('squash') || key.contains('taro') || key.contains('turnip') || key.contains('kohlrabi')) {
      _drawSweetPotato(canvas, w, h, cx, cy, const Color(0xFFCA6231));
    } else if (key.contains('onion') || key.contains('garlic') || key.contains('galangal') || key.contains('horseradish')) {
      _drawOnion(canvas, w, h, cx, cy, const Color(0xFFD99A4E));
    } else if (key.contains('orange') || key.contains('lemon') || key.contains('lime') || key.contains('kumquat')) {
      _drawCitrus(canvas, w, h, cx, cy, const Color(0xFFEF8B24));
    } else if (key.contains('berr') || key.contains('prune') || key.contains('fig')) {
      _drawBerries(canvas, w, h, const Color(0xFF7B3F6E));
    } else if (cat == IngredientCategory.fruit) {
      _drawApple(canvas, w, h, cx, cy, const Color(0xFFF29B67));
    } else {
      _drawCategoryFallback(canvas, w, h, cx, cy, cat);
    }
  }

  void _drawAvocado(Canvas c, double w, double h, double cx, double cy) {
    c.drawOval(Rect.fromCenter(center: Offset(cx, cy + h * 0.04), width: w * 0.68, height: h * 0.84), Paint()..color = const Color(0xFF3E7B3F));
    c.drawOval(Rect.fromCenter(center: Offset(cx, cy + h * 0.04), width: w * 0.54, height: h * 0.70), Paint()..color = const Color(0xFFC8E28A));
    c.drawCircle(Offset(cx, cy + h * 0.14), w * 0.16, Paint()..color = const Color(0xFF7B4B2A));
  }

  void _drawTomato(Canvas c, double w, double h, double cx, double cy) {
    c.drawCircle(Offset(cx, cy + h * 0.06), w * 0.38, Paint()..color = const Color(0xFFD93B2B));
    c.drawOval(Rect.fromCenter(center: Offset(cx - w * 0.12, cy - h * 0.04), width: w * 0.14, height: h * 0.22), Paint()..color = Colors.white.withValues(alpha: 0.35));
    final stem = Paint()
      ..color = const Color(0xFF3A7D3B)
      ..strokeWidth = w * 0.09
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    c.drawLine(Offset(cx, h * 0.14), Offset(cx, h * 0.28), stem);
    c.drawLine(Offset(cx - w * 0.16, h * 0.24), Offset(cx + w * 0.16, h * 0.24), stem);
  }

  void _drawApple(Canvas c, double w, double h, double cx, double cy, Color bodyColor) {
    final p = Paint()..color = bodyColor;
    c.drawCircle(Offset(cx - w * 0.12, cy + h * 0.08), w * 0.28, p);
    c.drawCircle(Offset(cx + w * 0.12, cy + h * 0.08), w * 0.28, p);
    c.drawLine(Offset(cx, h * 0.26), Offset(cx + w * 0.04, h * 0.11), Paint()..color = const Color(0xFF6B4226)..strokeWidth = w * 0.08..strokeCap = StrokeCap.round);
    c.drawOval(Rect.fromCenter(center: Offset(cx + w * 0.16, h * 0.19), width: w * 0.22, height: h * 0.11), Paint()..color = const Color(0xFF4C9A48));
  }

  void _drawPear(Canvas c, double w, double h, double cx) {
    final p = Paint()..color = const Color(0xFFA9C94A);
    c.drawCircle(Offset(cx, h * 0.62), w * 0.28, p);
    c.drawCircle(Offset(cx, h * 0.38), w * 0.18, p);
    c.drawLine(Offset(cx, h * 0.22), Offset(cx + w * 0.04, h * 0.10), Paint()..color = const Color(0xFF6B4226)..strokeWidth = w * 0.07..strokeCap = StrokeCap.round);
  }

  void _drawMango(Canvas c, double w, double h, double cx, double cy) {
    c.save();
    c.translate(cx, cy);
    c.rotate(-0.35);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.78, height: h * 0.56), Paint()..color = const Color(0xFFF3A12C));
    c.drawOval(Rect.fromCenter(center: Offset(-w * 0.10, -h * 0.05), width: w * 0.34, height: h * 0.26), Paint()..color = const Color(0xFFE05737).withValues(alpha: 0.7));
    c.restore();
  }

  void _drawPineapple(Canvas c, double w, double h, double cx) {
    c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.62), width: w * 0.52, height: h * 0.54), Paint()..color = const Color(0xFFE7A928));
    final crown = Paint()..color = const Color(0xFF3E8E41)..strokeWidth = w * 0.09..strokeCap = StrokeCap.round;
    c.drawLine(Offset(cx, h * 0.36), Offset(cx, h * 0.12), crown);
    c.drawLine(Offset(cx, h * 0.36), Offset(cx - w * 0.16, h * 0.18), crown);
    c.drawLine(Offset(cx, h * 0.36), Offset(cx + w * 0.16, h * 0.18), crown);
  }

  void _drawBanana(Canvas c, double w, double h) {
    final paint = Paint()
      ..color = const Color(0xFFF3CA3E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.22
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(w * 0.22, h * 0.72)
      ..quadraticBezierTo(w * 0.65, h * 0.76, w * 0.78, h * 0.22);
    c.drawPath(path, paint);
    c.drawCircle(Offset(w * 0.79, h * 0.19), w * 0.06, Paint()..color = const Color(0xFF6D4C2F));
  }

  void _drawBerries(Canvas c, double w, double h, Color base) {
    c.drawCircle(Offset(w * 0.34, h * 0.62), w * 0.22, Paint()..color = base);
    c.drawCircle(Offset(w * 0.66, h * 0.62), w * 0.22, Paint()..color = base.withValues(alpha: 0.85));
    c.drawCircle(Offset(w * 0.50, h * 0.36), w * 0.22, Paint()..color = base);
    c.drawCircle(Offset(w * 0.44, h * 0.31), w * 0.05, Paint()..color = Colors.white.withValues(alpha: 0.45));
  }

  void _drawStrawberry(Canvas c, double w, double h, double cx, Color color) {
    final path = Path()
      ..moveTo(cx, h * 0.88)
      ..quadraticBezierTo(w * 0.12, h * 0.55, w * 0.22, h * 0.32)
      ..quadraticBezierTo(cx, h * 0.22, w * 0.78, h * 0.32)
      ..quadraticBezierTo(w * 0.88, h * 0.55, cx, h * 0.88);
    c.drawPath(path, Paint()..color = color);
    c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.26), width: w * 0.42, height: h * 0.14), Paint()..color = const Color(0xFF47944A));
  }

  void _drawCitrus(Canvas c, double w, double h, double cx, double cy, Color color) {
    c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: w * 0.82, height: h * 0.64), Paint()..color = color);
    c.drawCircle(Offset(cx, cy), w * 0.20, Paint()..color = Colors.white.withValues(alpha: 0.55));
    final spoke = Paint()..color = color..strokeWidth = w * 0.05;
    for (int i = 0; i < 4; i++) {
      final angle = i * math.pi / 4;
      c.drawLine(
        Offset(cx - math.cos(angle) * w * 0.18, cy - math.sin(angle) * w * 0.18),
        Offset(cx + math.cos(angle) * w * 0.18, cy + math.sin(angle) * w * 0.18),
        spoke,
      );
    }
  }

  void _drawCarrot(Canvas c, double w, double h) {
    final carrot = Path()
      ..moveTo(w * 0.22, h * 0.82)
      ..lineTo(w * 0.64, h * 0.28)
      ..lineTo(w * 0.78, h * 0.42)
      ..close();
    c.drawPath(carrot, Paint()..color = const Color(0xFFEB7D2A));
    final frond = Paint()..color = const Color(0xFF3E8E41)..strokeWidth = w * 0.08..strokeCap = StrokeCap.round;
    c.drawLine(Offset(w * 0.70, h * 0.34), Offset(w * 0.82, h * 0.16), frond);
    c.drawLine(Offset(w * 0.70, h * 0.34), Offset(w * 0.62, h * 0.14), frond);
  }

  void _drawLeafyGreen(Canvas c, double w, double h, bool dark) {
    final leafColor = dark ? const Color(0xFF285F3C) : const Color(0xFF459A55);
    final path = Path()
      ..moveTo(w * 0.24, h * 0.82)
      ..quadraticBezierTo(w * 0.18, h * 0.26, w * 0.76, h * 0.20)
      ..quadraticBezierTo(w * 0.82, h * 0.74, w * 0.24, h * 0.82);
    c.drawPath(path, Paint()..color = leafColor);
    c.drawLine(Offset(w * 0.24, h * 0.82), Offset(w * 0.66, h * 0.32), Paint()..color = const Color(0xFFA8E0AE)..strokeWidth = w * 0.06..strokeCap = StrokeCap.round);
  }

  void _drawBroccoli(Canvas c, double w, double h, double cx, Color crownColor) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - w * 0.11, h * 0.50, w * 0.22, h * 0.34), Radius.circular(w * 0.07)), Paint()..color = const Color(0xFF7BB661));
    final crown = Paint()..color = crownColor;
    c.drawCircle(Offset(cx - w * 0.18, h * 0.42), w * 0.18, crown);
    c.drawCircle(Offset(cx + w * 0.18, h * 0.42), w * 0.18, crown);
    c.drawCircle(Offset(cx, h * 0.30), w * 0.21, crown);
  }

  void _drawGreenStalks(Canvas c, double w, double h) {
    final stalk = Paint()..color = const Color(0xFF4C9A48)..strokeWidth = w * 0.11..strokeCap = StrokeCap.round;
    c.drawLine(Offset(w * 0.30, h * 0.82), Offset(w * 0.40, h * 0.18), stalk);
    c.drawLine(Offset(w * 0.50, h * 0.84), Offset(w * 0.52, h * 0.16), stalk);
    c.drawLine(Offset(w * 0.70, h * 0.82), Offset(w * 0.64, h * 0.20), stalk);
  }

  void _drawCorn(Canvas c, double w, double h, double cx) {
    c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.46), width: w * 0.38, height: h * 0.64), Paint()..color = const Color(0xFFF3C623));
    final husk = Paint()..color = const Color(0xFF539B4B);
    c.drawOval(Rect.fromCenter(center: Offset(cx - w * 0.16, h * 0.68), width: w * 0.22, height: h * 0.36), husk);
    c.drawOval(Rect.fromCenter(center: Offset(cx + w * 0.16, h * 0.68), width: w * 0.22, height: h * 0.36), husk);
  }

  void _drawGarlic(Canvas c, double w, double h, double cx, double cy) {
    final outline = Paint()..color = const Color(0xFFBAAC9E)..style = PaintingStyle.stroke..strokeWidth = w * 0.05;
    final path = Path()
      ..moveTo(cx, h * 0.14)
      ..quadraticBezierTo(w * 0.86, h * 0.44, w * 0.76, h * 0.76)
      ..quadraticBezierTo(cx, h * 0.90, w * 0.24, h * 0.76)
      ..quadraticBezierTo(w * 0.14, h * 0.44, cx, h * 0.14);
    c.drawPath(path, Paint()..color = const Color(0xFFF3ECE2));
    c.drawPath(path, outline);
    c.drawLine(Offset(cx, h * 0.24), Offset(cx, h * 0.80), outline);
  }

  void _drawOnion(Canvas c, double w, double h, double cx, double cy, Color body) {
    c.drawCircle(Offset(cx, cy + h * 0.08), w * 0.34, Paint()..color = body);
    c.drawCircle(Offset(cx, cy + h * 0.08), w * 0.22, Paint()..color = Colors.white.withValues(alpha: 0.45)..style = PaintingStyle.stroke..strokeWidth = w * 0.06);
    c.drawLine(Offset(cx, h * 0.24), Offset(cx, h * 0.10), Paint()..color = const Color(0xFF6B8E4E)..strokeWidth = w * 0.07..strokeCap = StrokeCap.round);
  }

  void _drawBellPepper(Canvas c, double w, double h, double cx, Color color) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.28, w * 0.26, h * 0.56), Radius.circular(w * 0.12)), Paint()..color = color);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.54, h * 0.28, w * 0.26, h * 0.56), Radius.circular(w * 0.12)), Paint()..color = color);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.35, h * 0.26, w * 0.30, h * 0.58), Radius.circular(w * 0.12)), Paint()..color = color.withValues(alpha: 0.85));
    c.drawLine(Offset(cx, h * 0.26), Offset(cx + w * 0.05, h * 0.13), Paint()..color = const Color(0xFF3E7D3B)..strokeWidth = w * 0.08..strokeCap = StrokeCap.round);
  }

  void _drawSweetPotato(Canvas c, double w, double h, double cx, double cy, Color color) {
    c.save();
    c.translate(cx, cy);
    c.rotate(-0.45);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.84, height: h * 0.44), Paint()..color = color);
    c.restore();
  }

  void _drawCucumber(Canvas c, double w, double h, double cx, double cy) {
    c.drawCircle(Offset(cx, cy), w * 0.36, Paint()..color = const Color(0xFF3E8447));
    c.drawCircle(Offset(cx, cy), w * 0.28, Paint()..color = const Color(0xFFD5F0C5));
    final seed = Paint()..color = const Color(0xFF7CB874);
    for (int i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      c.drawCircle(Offset(cx + math.cos(a) * w * 0.13, cy + math.sin(a) * w * 0.13), w * 0.035, seed);
    }
  }

  void _drawMushroom(Canvas c, double w, double h, double cx) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - w * 0.14, h * 0.48, w * 0.28, h * 0.34), Radius.circular(w * 0.08)), Paint()..color = const Color(0xFFE6DDD2));
    final cap = Path()
      ..moveTo(w * 0.14, h * 0.52)
      ..quadraticBezierTo(cx, h * 0.08, w * 0.86, h * 0.52)
      ..close();
    c.drawPath(cap, Paint()..color = const Color(0xFF9C7B63));
  }

  void _drawEgg(Canvas c, double w, double h, double cx, double cy, bool whitesOnly) {
    final rect = Rect.fromCenter(center: Offset(cx, cy), width: w * 0.64, height: h * 0.78);
    c.drawOval(rect, Paint()..color = Colors.white);
    c.drawOval(rect, Paint()..color = const Color(0xFFD5CCC2)..style = PaintingStyle.stroke..strokeWidth = w * 0.05);
    if (!whitesOnly) {
      c.drawCircle(Offset(cx, cy + h * 0.06), w * 0.18, Paint()..color = const Color(0xFFF3A721));
    }
  }

  void _drawFish(Canvas c, double w, double h, double cx, double cy, Color filletColor) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: w * 0.76, height: h * 0.48), Radius.circular(w * 0.18)), Paint()..color = filletColor);
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.6)..strokeWidth = w * 0.06..strokeCap = StrokeCap.round;
    for (final dx in [-0.18, 0.0, 0.18]) {
      c.drawLine(Offset(cx + w * dx - w * 0.05, cy - h * 0.16), Offset(cx + w * dx + w * 0.05, cy + h * 0.16), stripe);
    }
  }

  void _drawShrimp(Canvas c, double w, double h, double cx, double cy) {
    final arc = Paint()
      ..color = const Color(0xFFEB7556)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.22
      ..strokeCap = StrokeCap.round;
    c.drawArc(Rect.fromCenter(center: Offset(cx, cy), width: w * 0.56, height: h * 0.56), -math.pi * 0.6, math.pi * 1.35, false, arc);
  }

  void _drawProteinCut(Canvas c, double w, double h, double cx, double cy, bool redMeat) {
    final color = redMeat ? const Color(0xFFB5453A) : const Color(0xFFE6A27C);
    final path = Path()
      ..moveTo(w * 0.22, h * 0.66)
      ..quadraticBezierTo(w * 0.14, h * 0.30, w * 0.50, h * 0.22)
      ..quadraticBezierTo(w * 0.86, h * 0.24, w * 0.80, h * 0.58)
      ..quadraticBezierTo(w * 0.62, h * 0.82, w * 0.22, h * 0.66);
    c.drawPath(path, Paint()..color = color);
    final mark = Paint()..color = Colors.white.withValues(alpha: 0.45)..strokeWidth = w * 0.06..strokeCap = StrokeCap.round;
    c.drawLine(Offset(w * 0.38, h * 0.44), Offset(w * 0.56, h * 0.38), mark);
    c.drawLine(Offset(w * 0.42, h * 0.58), Offset(w * 0.62, h * 0.52), mark);
  }

  void _drawTofu(Canvas c, double w, double h, bool tempeh) {
    final fill = Paint()..color = tempeh ? const Color(0xFFD5B994) : const Color(0xFFF7F2E7);
    final border = Paint()..color = const Color(0xFFCBBFA8)..style = PaintingStyle.stroke..strokeWidth = w * 0.05;
    final r1 = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.18, h * 0.36, w * 0.38, h * 0.38), Radius.circular(w * 0.06));
    final r2 = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.44, h * 0.24, w * 0.38, h * 0.38), Radius.circular(w * 0.06));
    c.drawRRect(r1, fill);
    c.drawRRect(r1, border);
    c.drawRRect(r2, fill);
    c.drawRRect(r2, border);
  }

  void _drawBeans(Canvas c, double w, double h, Color color) {
    final paint = Paint()..color = color;
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.34, h * 0.42), width: w * 0.28, height: h * 0.24), paint);
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.66, h * 0.44), width: w * 0.28, height: h * 0.24), paint);
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.50, h * 0.68), width: w * 0.30, height: h * 0.24), paint);
  }

  void _drawBowlDairy(Canvas c, double w, double h, double cx) {
    final bowl = Path()
      ..moveTo(w * 0.16, h * 0.48)
      ..lineTo(w * 0.84, h * 0.48)
      ..quadraticBezierTo(w * 0.78, h * 0.84, cx, h * 0.84)
      ..quadraticBezierTo(w * 0.22, h * 0.84, w * 0.16, h * 0.48);
    c.drawPath(bowl, Paint()..color = const Color(0xFF4C7FA8));
    c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.44), width: w * 0.62, height: h * 0.24), Paint()..color = Colors.white);
  }

  void _drawCarton(Canvas c, double w, double h, Color bodyColor) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.26, h * 0.34, w * 0.48, h * 0.50), Radius.circular(w * 0.06)), Paint()..color = bodyColor);
    final top = Path()
      ..moveTo(w * 0.26, h * 0.34)
      ..lineTo(w * 0.50, h * 0.16)
      ..lineTo(w * 0.74, h * 0.34)
      ..close();
    c.drawPath(top, Paint()..color = Colors.white);
    c.drawRect(Rect.fromLTWH(w * 0.34, h * 0.48, w * 0.32, h * 0.20), Paint()..color = Colors.white.withValues(alpha: 0.75));
  }

  void _drawCheese(Canvas c, double w, double h, bool white) {
    final wedge = Path()
      ..moveTo(w * 0.16, h * 0.74)
      ..lineTo(w * 0.84, h * 0.74)
      ..lineTo(w * 0.74, h * 0.28)
      ..close();
    c.drawPath(wedge, Paint()..color = white ? const Color(0xFFF4F1EA) : const Color(0xFFF0B429));
    final hole = Paint()..color = white ? const Color(0xFFD3CEC4) : const Color(0xFFD38E16);
    c.drawCircle(Offset(w * 0.58, h * 0.58), w * 0.06, hole);
    c.drawCircle(Offset(w * 0.42, h * 0.64), w * 0.045, hole);
  }

  void _drawButter(Canvas c, double w, double h) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.16, h * 0.36, w * 0.68, h * 0.34), Radius.circular(w * 0.08)), Paint()..color = const Color(0xFFF6D55C));
  }

  void _drawBottle(Canvas c, double w, double h, double cx, String key) {
    final bodyColor = switch (key) {
      'hot_sauce' => const Color(0xFFD63B2A),
      'soy_sauce' || 'balsamic_vinegar' => const Color(0xFF42312B),
      'apple_cider_vinegar' => const Color(0xFFD99A36),
      'coconut_oil' => const Color(0xFFEAE6DC),
      _ => const Color(0xFFB5A92A),
    };
    c.drawRect(Rect.fromLTWH(cx - w * 0.08, h * 0.14, w * 0.16, h * 0.22), Paint()..color = const Color(0xFF6A7D56));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.26, h * 0.34, w * 0.48, h * 0.52), Radius.circular(w * 0.14)), Paint()..color = bodyColor);
    c.drawCircle(Offset(cx, h * 0.60), w * 0.11, Paint()..color = Colors.white.withValues(alpha: 0.45));
  }

  void _drawGrainBowl(Canvas c, double w, double h, double cx, String key) {
    final grainColor = switch (key) {
      'rice' || 'all_purpose_flour' || 'protein_powder' => const Color(0xFFF8F6F0),
      'pasta' => const Color(0xFFE8B44C),
      _ => const Color(0xFFD8B787),
    };
    c.drawArc(Rect.fromLTWH(w * 0.18, h * 0.24, w * 0.64, h * 0.44), math.pi, math.pi, true, Paint()..color = grainColor);
    final bowl = Path()
      ..moveTo(w * 0.14, h * 0.48)
      ..lineTo(w * 0.86, h * 0.48)
      ..quadraticBezierTo(w * 0.78, h * 0.84, cx, h * 0.84)
      ..quadraticBezierTo(w * 0.22, h * 0.84, w * 0.14, h * 0.48);
    c.drawPath(bowl, Paint()..color = const Color(0xFFC85A32));
  }

  void _drawBread(Canvas c, double w, double h, double cx, bool tortilla) {
    if (tortilla) {
      c.drawCircle(Offset(cx, h * 0.50), w * 0.36, Paint()..color = const Color(0xFFE3C492));
      c.drawCircle(Offset(cx - w * 0.10, h * 0.44), w * 0.06, Paint()..color = const Color(0xFFB68A52));
      c.drawCircle(Offset(cx + w * 0.12, h * 0.58), w * 0.05, Paint()..color = const Color(0xFFB68A52));
      return;
    }
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.24, w * 0.60, h * 0.58), Radius.circular(w * 0.16)), Paint()..color = const Color(0xFFA76B38));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.27, h * 0.31, w * 0.46, h * 0.44), Radius.circular(w * 0.10)), Paint()..color = const Color(0xFFEAD2AA));
  }

  void _drawNutsSeeds(Canvas c, double w, double h, String key) {
    final color = switch (key) {
      'chia_seeds' => const Color(0xFF42474A),
      'pumpkin_seeds' => const Color(0xFF5D8748),
      'walnuts' => const Color(0xFF8C5B32),
      _ => const Color(0xFFB57C43),
    };
    final paint = Paint()..color = color;
    for (final pt in [Offset(0.32, 0.38), Offset(0.64, 0.36), Offset(0.48, 0.54), Offset(0.32, 0.68), Offset(0.66, 0.66)]) {
      c.drawOval(Rect.fromCenter(center: Offset(w * pt.dx, h * pt.dy), width: w * 0.22, height: h * 0.15), paint);
    }
  }

  void _drawChocolate(Canvas c, double w, double h) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.18, h * 0.22, w * 0.64, h * 0.56), Radius.circular(w * 0.08)), Paint()..color = const Color(0xFF593524));
    final grid = Paint()..color = const Color(0xFF3D2216)..strokeWidth = w * 0.05;
    c.drawLine(Offset(w * 0.50, h * 0.22), Offset(w * 0.50, h * 0.78), grid);
    c.drawLine(Offset(w * 0.18, h * 0.50), Offset(w * 0.82, h * 0.50), grid);
  }

  void _drawJar(Canvas c, double w, double h, double cx, String key) {
    final fill = switch (key) {
      'honey' => const Color(0xFFE8A428),
      'maple_syrup' => const Color(0xFF9C4A1A),
      'dijon_mustard' => const Color(0xFFD9AE32),
      'tahini' => const Color(0xFFDDC59E),
      _ => const Color(0xFFB97D44),
    };
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.28, h * 0.16, w * 0.44, h * 0.12), Radius.circular(w * 0.04)), Paint()..color = const Color(0xFF5D655F));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.22, h * 0.28, w * 0.56, h * 0.56), Radius.circular(w * 0.12)), Paint()..color = fill);
    c.drawRect(Rect.fromLTWH(w * 0.30, h * 0.46, w * 0.40, h * 0.20), Paint()..color = Colors.white.withValues(alpha: 0.78));
  }

  void _drawSpiceJar(Canvas c, double w, double h, double cx, Color spiceColor) {
    // Cork / metal shaker cap
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.30, h * 0.12, w * 0.40, h * 0.15), Radius.circular(w * 0.05)), Paint()..color = const Color(0xFFA67C52));
    // Glass jar body
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.22, h * 0.27, w * 0.56, h * 0.60), Radius.circular(w * 0.12)), Paint()..color = spiceColor);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.22, h * 0.27, w * 0.56, h * 0.60), Radius.circular(w * 0.12)), Paint()..color = const Color(0xFF8B7D70)..style = PaintingStyle.stroke..strokeWidth = w * 0.04);
    // Front label strip
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.29, h * 0.47, w * 0.42, h * 0.20), Radius.circular(w * 0.04)), Paint()..color = const Color(0xFFFAF6F0));
  }

  void _drawBrothPot(Canvas c, double w, double h, double cx, String key) {
    final liquid = key == 'beef_broth'
        ? const Color(0xFF6B3A26)
        : const Color(0xFFDFA33D);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.38, w * 0.60, h * 0.44), Radius.circular(w * 0.10)), Paint()..color = const Color(0xFF4F5D57));
    c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.38), width: w * 0.56, height: h * 0.14), Paint()..color = liquid);
  }

  void _drawCategoryFallback(
    Canvas c,
    double w,
    double h,
    double cx,
    double cy,
    IngredientCategory cat,
  ) {
    switch (cat) {
      case IngredientCategory.fruit:
        _drawApple(c, w, h, cx, cy, const Color(0xFFCF3A32));
      case IngredientCategory.vegetable:
        _drawLeafyGreen(c, w, h, false);
      case IngredientCategory.protein:
        _drawProteinCut(c, w, h, cx, cy, false);
      case IngredientCategory.dairy:
        _drawBowlDairy(c, w, h, cx);
      case IngredientCategory.dryGoods:
        _drawGrainBowl(c, w, h, cx, 'oats');
      case IngredientCategory.spice:
        _drawSpiceJar(c, w, h, cx, const Color(0xFFA96434));
      case IngredientCategory.condiment:
        _drawBottle(c, w, h, cx, 'olive_oil');
      case IngredientCategory.liquid:
        _drawBrothPot(c, w, h, cx, 'chicken_broth');
    }
  }

  @override
  bool shouldRepaint(covariant _IngredientVectorPainter oldDelegate) =>
      oldDelegate.ingredientKey != ingredientKey ||
      oldDelegate.category != category;
}
