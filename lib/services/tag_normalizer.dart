/// Standardizes noisy source recipe tags (RSS, Schema.org keywords, recipeCategory,
/// recipeCuisine, TheMealDB categories/areas) into Stew Pot's canonical tag taxonomy,
/// while allowing genuinely novel culinary tags to be created cleanly during import.
class TagNormalizer {
  /// Core standardized tags shown and prioritized across Stew Pot.
  static const List<String> canonicalTags = [
    // Diet & Nutrition
    'High Protein',
    'Plant-Based',
    'Vegetarian',
    'Vegan',
    'Gluten-Free',
    'Dairy-Free',
    'Low Carb',
    'High Fiber',
    'Healthy',
    'Omega-3',
    'Low Calorie',
    // Cooking Style & Speed
    'Quick & Easy',
    'Meal Prep',
    'One-Pot',
    'Sheet Pan',
    'No Cook',
    'Air Fryer',
    'Slow Cooker',
    'Baked',
    'Grilling',
    // Dish Style & Occasion
    'Staple',
    'Comfort Food',
    'Salad',
    'Soup & Stew',
    'Pasta',
    'Stir-Fry',
    'Bread & Baking',
    'Seafood',
    'Breakfast',
    'Dessert & Sweet',
    'Spicy',
    'Savory',
    'Family Friendly',
    'Budget-Friendly',
    'Top Rated',
    // Cuisines
    'Italian',
    'Mexican',
    'Asian',
    'Mediterranean',
    'Indian',
    'French',
    'American',
    'Middle Eastern',
    'Japanese',
    'Thai',
    'Chinese',
    'Korean',
    'Greek',
    'Spanish',
    'Moroccan',
    'Cajun',
  ];

  static final Set<String> _canonicalSet = canonicalTags.toSet();

  static final Map<String, String> _canonicalByLower = {
    for (final tag in canonicalTags) _norm(tag): tag,
  };

  /// Synonym / variant map -> one or more canonical tags.
  static const Map<String, List<String>> _synonymMap = {
    // Diet & Nutrition
    'high protein': ['High Protein'],
    'highprotein': ['High Protein'],
    'lean protein': ['High Protein'],
    'protein': ['High Protein'],
    'protein rich': ['High Protein'],
    'no cook protein': ['High Protein', 'No Cook'],
    'post workout': ['High Protein'],
    'pre workout': ['Healthy'],
    'high energy': ['Healthy'],
    'plant based': ['Plant-Based'],
    'plantbased': ['Plant-Based'],
    'meatless': ['Plant-Based', 'Vegetarian'],
    'vegetarian': ['Vegetarian'],
    'veggie': ['Vegetarian'],
    'vegan': ['Vegan', 'Plant-Based'],
    'gluten free': ['Gluten-Free'],
    'glutenfree': ['Gluten-Free'],
    'gf': ['Gluten-Free'],
    'dairy free': ['Dairy-Free'],
    'dairyfree': ['Dairy-Free'],
    'lactose free': ['Dairy-Free'],
    'low carb': ['Low Carb'],
    'lowcarb': ['Low Carb'],
    'keto': ['Low Carb'],
    'ketogenic': ['Low Carb'],
    'high fiber': ['High Fiber'],
    'fiber': ['High Fiber'],
    'fiber rich': ['High Fiber'],
    'healthy': ['Healthy'],
    'healthy macro': ['Healthy'],
    'balanced': ['Healthy'],
    'clean eating': ['Healthy'],
    'nutritious': ['Healthy'],
    'light': ['Healthy'],
    'fresh': ['Healthy'],
    'refreshing': ['Healthy'],
    'antioxidant': ['Healthy'],
    'vitamin c': ['Healthy'],
    'omega 3': ['Omega-3'],
    'omega3': ['Omega-3'],
    'low calorie': ['Low Calorie'],
    'low cal': ['Low Calorie'],
    'skinny': ['Low Calorie'],

    // Speed & Method
    'quick': ['Quick & Easy'],
    'quick easy': ['Quick & Easy'],
    'quick and easy': ['Quick & Easy'],
    'fast': ['Quick & Easy'],
    'easy': ['Quick & Easy'],
    'simple': ['Quick & Easy'],
    'weeknight': ['Quick & Easy'],
    '3 minute': ['Quick & Easy'],
    '5 minute': ['Quick & Easy'],
    '10 minute': ['Quick & Easy'],
    '15 minute': ['Quick & Easy'],
    '20 minute': ['Quick & Easy'],
    '25 minute': ['Quick & Easy'],
    '30 minute': ['Quick & Easy'],
    '30 min': ['Quick & Easy'],
    'under 30 minutes': ['Quick & Easy'],
    'meal prep': ['Meal Prep'],
    'make ahead': ['Meal Prep'],
    'freezer friendly': ['Meal Prep'],
    'one pot': ['One-Pot'],
    'one pan': ['One-Pot'],
    'one skillet': ['One-Pot'],
    'skillet': ['One-Pot'],
    'dutch oven': ['One-Pot'],
    'sheet pan': ['Sheet Pan'],
    'sheetpan': ['Sheet Pan'],
    'traybake': ['Sheet Pan'],
    'no cook': ['No Cook'],
    'nocook': ['No Cook'],
    'raw': ['No Cook'],
    'air fryer': ['Air Fryer'],
    'airfryer': ['Air Fryer'],
    'slow cooker': ['Slow Cooker'],
    'crockpot': ['Slow Cooker'],
    'crock pot': ['Slow Cooker'],
    'instant pot': ['One-Pot'],
    'pressure cooker': ['One-Pot'],
    'baked': ['Baked'],
    'roast': ['Baked'],
    'roasted': ['Baked'],
    'grill': ['Grilling'],
    'grilled': ['Grilling'],
    'grilling': ['Grilling'],
    'bbq': ['Grilling'],
    'barbecue': ['Grilling'],

    // Dish Style & Vibe
    'staple': ['Staple'],
    'classic': ['Staple'],
    'basics': ['Staple'],
    'from scratch': ['Staple'],
    'comfort': ['Comfort Food'],
    'comfort food': ['Comfort Food'],
    'cozy': ['Comfort Food'],
    'cozy dinner': ['Comfort Food'],
    'hearty': ['Comfort Food'],
    'sunday dinner': ['Comfort Food'],
    'weekend': ['Comfort Food'],
    'salad': ['Salad'],
    'salads': ['Salad'],
    'caesar salad': ['Salad'],
    'soup': ['Soup & Stew'],
    'soups': ['Soup & Stew'],
    'stew': ['Soup & Stew'],
    'stews': ['Soup & Stew'],
    'soup stew': ['Soup & Stew'],
    'chili': ['Soup & Stew'],
    'chowder': ['Soup & Stew'],
    'pasta': ['Pasta'],
    'pasta sauce': ['Pasta'],
    'noodles': ['Pasta'],
    'spaghetti': ['Pasta'],
    'stir fry': ['Stir-Fry'],
    'stirfry': ['Stir-Fry'],
    'wok': ['Stir-Fry'],
    'bread': ['Bread & Baking'],
    'baking': ['Bread & Baking'],
    'baking bread': ['Bread & Baking'],
    'homemade bread': ['Bread & Baking'],
    'baked goods': ['Bread & Baking'],
    'pastry': ['Bread & Baking'],
    'seafood': ['Seafood'],
    'fish': ['Seafood'],
    'coastal': ['Seafood'],
    'shellfish': ['Seafood'],
    'breakfast': ['Breakfast'],
    'breakfast classic': ['Breakfast'],
    'brunch': ['Breakfast'],
    'dessert': ['Dessert & Sweet'],
    'desserts': ['Dessert & Sweet'],
    'sweet': ['Dessert & Sweet'],
    'sweet crunch': ['Dessert & Sweet'],
    'treats': ['Dessert & Sweet'],
    'spicy': ['Spicy'],
    'hot': ['Spicy'],
    'sweet spicy': ['Dessert & Sweet', 'Spicy'],
    'savory': ['Savory'],
    'creamy': ['Savory'],
    'crunchy': ['Savory'],
    'crisp': ['Savory'],
    'kid friendly': ['Family Friendly'],
    'family favorite': ['Family Friendly'],
    'family friendly': ['Family Friendly'],
    'crowd pleaser': ['Family Friendly'],
    'budget': ['Budget-Friendly'],
    'budget friendly': ['Budget-Friendly'],
    'cheap': ['Budget-Friendly'],
    'frugal': ['Budget-Friendly'],
    'everyday': ['Budget-Friendly'],
    'top rated': ['Top Rated'],
    'best': ['Top Rated'],

    // Cuisines
    'italian': ['Italian'],
    'mexican': ['Mexican'],
    'tex mex': ['Mexican'],
    'texmex': ['Mexican'],
    'asian': ['Asian'],
    'pan asian': ['Asian'],
    'mediterranean': ['Mediterranean'],
    'indian': ['Indian'],
    'curry': ['Indian'],
    'french': ['French'],
    'american': ['American'],
    'southern': ['American'],
    'middle eastern': ['Middle Eastern'],
    'lebanese': ['Middle Eastern'],
    'turkish': ['Middle Eastern'],
    'japanese': ['Japanese'],
    'bento': ['Japanese'],
    'thai': ['Thai'],
    'thai inspired': ['Thai'],
    'chinese': ['Chinese'],
    'sichuan': ['Chinese'],
    'cantonese': ['Chinese'],
    'korean': ['Korean'],
    'greek': ['Greek'],
    'spanish': ['Spanish'],
    'moroccan': ['Moroccan'],
    'cajun': ['Cajun'],
    'creole': ['Cajun'],
  };

  /// Low-signal / metadata / SEO tags that should never pollute the tag list.
  static const Set<String> _ignoredTags = {
    'imported',
    'database',
    'databases major',
    'databases and major',
    'global',
    'recipe',
    'recipes',
    'food',
    'cooking',
    'homemade',
    'delicious',
    'yummy',
    'tasty',
    'main',
    'main course',
    'main dish',
    'entree',
    'entrees',
    'dinner',
    'lunch',
    'snack',
    'snacks',
    'meal',
    'meals',
    'dish',
    'side',
    'side dish',
    'miscellaneous',
    'misc',
    'other',
    'uncategorized',
    'unknown',
    'general',
    'smart swap friendly',
    'substitution friendly',
    'beef',
    'chicken',
    'pork',
    'lamb',
    'goat',
    'spring',
    'summer',
    'fall',
    'winter',
    'autumn',
    'tropical',
    'starter',
    'appetizer',
  };

  /// Normalizes a list of raw source tags into standardized Stew Pot tags.
  ///
  /// - Maps known synonyms and phrases onto [canonicalTags].
  /// - Infers helpful canonical tags from [title], [category], [cuisine], and [totalMinutes].
  /// - Allows truly novel, clean culinary tags (e.g. "Vietnamese", "Sourdough", "Paleo")
  ///   to be preserved in Title Case when no canonical match exists.
  static List<String> normalizeTags(
    Iterable<String> rawTags, {
    String? title,
    String? category,
    String? cuisine,
    int? totalMinutes,
    int maxTags = 6,
  }) {
    final canonical = <String>{};
    final novel = <String>{};

    void processRaw(String raw) {
      final cleaned = raw
          .replaceAll(RegExp(r'[#@]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (cleaned.isEmpty) return;

      final norm = _norm(cleaned);
      if (norm.isEmpty || _ignoredTags.contains(norm)) return;

      // 1. Direct canonical match
      final directCanonical = _canonicalByLower[norm];
      if (directCanonical != null) {
        canonical.add(directCanonical);
        return;
      }

      // 2. Exact synonym match
      final mapped = _synonymMap[norm];
      if (mapped != null) {
        canonical.addAll(mapped);
        return;
      }

      // 3. Substring / phrase match against high-confidence canonical tags & synonyms
      bool matchedSubstring = false;
      for (final entry in _synonymMap.entries) {
        if (entry.key.length >= 5 && norm.contains(entry.key)) {
          canonical.addAll(entry.value);
          matchedSubstring = true;
          break;
        }
      }
      if (matchedSubstring) return;

      // 4. Preserve truly novel, clean tags (1–3 words, <= 24 chars, alphabetic)
      final words = cleaned.split(RegExp(r'\s+'));
      final looksClean = cleaned.length >= 3 &&
          cleaned.length <= 24 &&
          words.length <= 3 &&
          RegExp(r'^[A-Za-z][A-Za-z0-9\s\-&]+$').hasMatch(cleaned) &&
          !norm.contains('recipe') &&
          !norm.contains('http') &&
          !norm.contains('www');
      if (looksClean) {
        novel.add(_toTitleCase(cleaned));
      }
    }

    for (final raw in rawTags) {
      for (final piece in raw.split(RegExp(r'[,;|/]'))) {
        processRaw(piece);
      }
    }

    if (category != null && category.trim().isNotEmpty) {
      for (final piece in category.split(RegExp(r'[,;|/]'))) {
        processRaw(piece);
      }
    }
    if (cuisine != null && cuisine.trim().isNotEmpty) {
      for (final piece in cuisine.split(RegExp(r'[,;|/]'))) {
        processRaw(piece);
      }
    }

    // 5. Light title & cook-time association to connect recipes with standard tags
    if (title != null && title.trim().isNotEmpty) {
      final t = _norm(title);
      if (t.contains('salad')) canonical.add('Salad');
      if (t.contains('soup') ||
          t.contains('stew') ||
          t.contains('chili') ||
          t.contains('chowder') ||
          t.contains('ramen') ||
          t.contains('pho')) {
        canonical.add('Soup & Stew');
      }
      if (t.contains('pasta') ||
          t.contains('spaghetti') ||
          t.contains('penne') ||
          t.contains('lasagna') ||
          t.contains('alfredo') ||
          t.contains('carbonara') ||
          t.contains('bolognese') ||
          t.contains('mac and cheese') ||
          t.contains('gnocchi')) {
        canonical.add('Pasta');
      }
      if (t.contains('stir fry') || t.contains('stirfry')) {
        canonical.add('Stir-Fry');
      }
      if (t.contains('bread') ||
          t.contains('focaccia') ||
          t.contains('sourdough') ||
          t.contains('muffin') ||
          t.contains('scone') ||
          t.contains('biscuit')) {
        canonical.add('Bread & Baking');
      }
      if (t.contains('taco') ||
          t.contains('burrito') ||
          t.contains('enchilada') ||
          t.contains('quesadilla') ||
          t.contains('fajita')) {
        canonical.add('Mexican');
      }
      if (t.contains('curry') ||
          t.contains('tikka') ||
          t.contains('masala') ||
          t.contains('dal') ||
          t.contains('biryani')) {
        canonical.add('Indian');
      }
      if (t.contains('pad thai') || t.contains('thai')) {
        canonical.add('Thai');
      }
      if (t.contains('teriyaki') ||
          t.contains('miso') ||
          t.contains('ramen') ||
          t.contains('sushi') ||
          t.contains('katsu')) {
        canonical.add('Japanese');
      }
      if (t.contains('kimchi') ||
          t.contains('bibimbap') ||
          t.contains('bulgogi') ||
          t.contains('korean')) {
        canonical.add('Korean');
      }
      if (t.contains('salmon') ||
          t.contains('shrimp') ||
          t.contains('tuna') ||
          t.contains('cod') ||
          t.contains('tilapia') ||
          t.contains('halibut')) {
        canonical.add('Seafood');
      }
      if (t.contains('sheet pan')) canonical.add('Sheet Pan');
      if (t.contains('air fryer')) canonical.add('Air Fryer');
      if (t.contains('slow cooker')) canonical.add('Slow Cooker');
      if (t.contains('one pot') || t.contains('one pan')) {
        canonical.add('One-Pot');
      }
    }

    if (totalMinutes != null && totalMinutes > 0 && totalMinutes <= 20) {
      canonical.add('Quick & Easy');
    }

    // Return canonical tags first, followed by genuinely novel tags, capped at maxTags
    final ordered = <String>[
      ...canonical,
      ...novel.where((t) => !_canonicalSet.contains(t)),
    ];
    return ordered.take(maxTags).toList();
  }

  static bool isCanonical(String tag) => _canonicalSet.contains(tag);

  static String _norm(String raw) => raw
      .toLowerCase()
      .replaceAll('&', ' ')
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static String _toTitleCase(String input) {
    return input
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) {
          if (w == '&') return '&';
          if (w.contains('-')) {
            return w
                .split('-')
                .map((p) => p.isEmpty
                    ? p
                    : '${p[0].toUpperCase()}${p.substring(1).toLowerCase()}')
                .join('-');
          }
          return '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
        })
        .join(' ');
  }
}
