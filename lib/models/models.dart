import 'dart:convert';

enum MealSlot {
  breakfast('Breakfast', 'breakfast'),
  lunch('Lunch', 'lunch'),
  dinner('Dinner', 'dinner'),
  snack('Snacks', 'snack');

  const MealSlot(this.label, this.wireName);

  final String label;
  final String wireName;

  static MealSlot fromWire(String? value) {
    final normalized = value?.toLowerCase().trim();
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

class NutritionInfo {
  const NutritionInfo({
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    this.saturatedFatGrams = 0,
    this.transFatGrams = 0,
    this.unsaturatedFatGrams = 0,
    this.fiberGrams = 0,
    this.sugarGrams = 0,
    this.sodiumMg = 0,
    this.cholesterolMg = 0,
    this.potassiumMg = 0,
    this.calciumMg = 0,
    this.ironMg = 0,
    this.vitaminAMcg = 0,
    this.vitaminCMg = 0,
    this.vitaminDMcg = 0,
  });

  static const NutritionInfo zero = NutritionInfo(
    calories: 0,
    proteinGrams: 0,
    carbsGrams: 0,
    fatGrams: 0,
  );

  final double calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final double saturatedFatGrams;
  final double transFatGrams;
  final double unsaturatedFatGrams;
  final double fiberGrams;
  final double sugarGrams;
  final double sodiumMg;
  final double cholesterolMg;
  final double potassiumMg;
  final double calciumMg;
  final double ironMg;
  final double vitaminAMcg;
  final double vitaminCMg;
  final double vitaminDMcg;

  NutritionInfo scale(double multiplier) {
    final factor = multiplier < 0 ? 0.0 : multiplier;
    return NutritionInfo(
      calories: calories * factor,
      proteinGrams: proteinGrams * factor,
      carbsGrams: carbsGrams * factor,
      fatGrams: fatGrams * factor,
      saturatedFatGrams: saturatedFatGrams * factor,
      transFatGrams: transFatGrams * factor,
      unsaturatedFatGrams: unsaturatedFatGrams * factor,
      fiberGrams: fiberGrams * factor,
      sugarGrams: sugarGrams * factor,
      sodiumMg: sodiumMg * factor,
      cholesterolMg: cholesterolMg * factor,
      potassiumMg: potassiumMg * factor,
      calciumMg: calciumMg * factor,
      ironMg: ironMg * factor,
      vitaminAMcg: vitaminAMcg * factor,
      vitaminCMg: vitaminCMg * factor,
      vitaminDMcg: vitaminDMcg * factor,
    );
  }

  NutritionInfo operator +(NutritionInfo other) {
    return NutritionInfo(
      calories: calories + other.calories,
      proteinGrams: proteinGrams + other.proteinGrams,
      carbsGrams: carbsGrams + other.carbsGrams,
      fatGrams: fatGrams + other.fatGrams,
      saturatedFatGrams: saturatedFatGrams + other.saturatedFatGrams,
      transFatGrams: transFatGrams + other.transFatGrams,
      unsaturatedFatGrams: unsaturatedFatGrams + other.unsaturatedFatGrams,
      fiberGrams: fiberGrams + other.fiberGrams,
      sugarGrams: sugarGrams + other.sugarGrams,
      sodiumMg: sodiumMg + other.sodiumMg,
      cholesterolMg: cholesterolMg + other.cholesterolMg,
      potassiumMg: potassiumMg + other.potassiumMg,
      calciumMg: calciumMg + other.calciumMg,
      ironMg: ironMg + other.ironMg,
      vitaminAMcg: vitaminAMcg + other.vitaminAMcg,
      vitaminCMg: vitaminCMg + other.vitaminCMg,
      vitaminDMcg: vitaminDMcg + other.vitaminDMcg,
    );
  }

  NutritionInfo applyDelta({
    double caloriesDelta = 0,
    double proteinDelta = 0,
    double carbsDelta = 0,
    double fatDelta = 0,
  }) {
    return NutritionInfo(
      calories: (calories + caloriesDelta).clamp(0, 10000),
      proteinGrams: (proteinGrams + proteinDelta).clamp(0, 1000),
      carbsGrams: (carbsGrams + carbsDelta).clamp(0, 1000),
      fatGrams: (fatGrams + fatDelta).clamp(0, 1000),
      saturatedFatGrams: saturatedFatGrams,
      transFatGrams: transFatGrams,
      unsaturatedFatGrams: unsaturatedFatGrams,
      fiberGrams: fiberGrams,
      sugarGrams: sugarGrams,
      sodiumMg: sodiumMg,
      cholesterolMg: cholesterolMg,
      potassiumMg: potassiumMg,
      calciumMg: calciumMg,
      ironMg: ironMg,
      vitaminAMcg: vitaminAMcg,
      vitaminCMg: vitaminCMg,
      vitaminDMcg: vitaminDMcg,
    );
  }

  Map<String, dynamic> toJson() => {
        'calories': calories,
        'proteinGrams': proteinGrams,
        'carbsGrams': carbsGrams,
        'fatGrams': fatGrams,
        'saturatedFatGrams': saturatedFatGrams,
        'transFatGrams': transFatGrams,
        'unsaturatedFatGrams': unsaturatedFatGrams,
        'fiberGrams': fiberGrams,
        'sugarGrams': sugarGrams,
        'sodiumMg': sodiumMg,
        'cholesterolMg': cholesterolMg,
        'potassiumMg': potassiumMg,
        'calciumMg': calciumMg,
        'ironMg': ironMg,
        'vitaminAMcg': vitaminAMcg,
        'vitaminCMg': vitaminCMg,
        'vitaminDMcg': vitaminDMcg,
      };

  factory NutritionInfo.fromJson(Map<String, dynamic> json) {
    double read(String key) => (json[key] as num?)?.toDouble() ?? 0.0;
    return NutritionInfo(
      calories: read('calories'),
      proteinGrams: read('proteinGrams'),
      carbsGrams: read('carbsGrams'),
      fatGrams: read('fatGrams'),
      saturatedFatGrams: read('saturatedFatGrams'),
      transFatGrams: read('transFatGrams'),
      unsaturatedFatGrams: read('unsaturatedFatGrams'),
      fiberGrams: read('fiberGrams'),
      sugarGrams: read('sugarGrams'),
      sodiumMg: read('sodiumMg'),
      cholesterolMg: read('cholesterolMg'),
      potassiumMg: read('potassiumMg'),
      calciumMg: read('calciumMg'),
      ironMg: read('ironMg'),
      vitaminAMcg: read('vitaminAMcg'),
      vitaminCMg: read('vitaminCMg'),
      vitaminDMcg: read('vitaminDMcg'),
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
  final DateTime? createdAt;

  int get totalMinutes => prepMinutes + cookMinutes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'mealSlots': mealSlots.map((m) => m.wireName).toList(),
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
        'createdAt': createdAt?.toIso8601String(),
      };

  String toShareJson() => const JsonEncoder.withIndent('  ').convert({
        'format': 'stew_pot_recipe_v1',
        'recipe': toJson(),
      });

  factory Recipe.fromJson(Map<String, dynamic> json) {
    return Recipe(
      id: json['id'] as String,
      title: json['title'] as String,
      description: (json['description'] as String?) ?? '',
      mealSlots: ((json['mealSlots'] as List?) ?? ['lunch'])
          .map((e) => MealSlot.fromWire(e as String?))
          .toList(),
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
      nutritionPerServing: NutritionInfo.fromJson(
        (json['nutritionPerServing'] as Map<String, dynamic>?) ?? {},
      ),
      sourceName: (json['sourceName'] as String?) ?? 'Stew Pot Community',
      sourceUrl: json['sourceUrl'] as String?,
      imageUrl: json['imageUrl'] as String?,
      tags: ((json['tags'] as List?) ?? []).map((e) => e.toString()).toList(),
      isUserCreated: (json['isUserCreated'] as bool?) ?? false,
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
      return 'Ready with $substitutedIngredientCount smart swap${substitutedIngredientCount > 1 ? 's' : ''}';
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
    bool? healthConnectSynced,
    String? healthConnectRecordId,
  }) {
    return MealLogEntry(
      id: id,
      recipeId: recipeId,
      recipeTitle: recipeTitle,
      slot: slot,
      servings: servings,
      loggedAt: loggedAt,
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
