import '../data/ingredient_catalog.dart';
import '../data/ingredient_micronutrients.dart';
import '../models/models.dart';
import 'smart_ingredient_service.dart';

/// Smartly parses raw OCR or pasted recipe text into an editable [Recipe] draft.
///
/// Handles section headings ("Ingredients", "Directions", "Steps", "Method"),
/// Unicode & slash fractions (`½`, `1 1/2`, `2/3`), common units, servings,
/// prep/cook times, canonical pantry matching, equipment inference,
/// Dessert-aware meal slots, and automatic nutrition calculation.
class RecipeTextParser {
  static const Map<String, String> _unicodeFractions = {
    '¼': '1/4',
    '½': '1/2',
    '¾': '3/4',
    '⅓': '1/3',
    '⅔': '2/3',
    '⅕': '1/5',
    '⅖': '2/5',
    '⅗': '3/5',
    '⅘': '4/5',
    '⅙': '1/6',
    '⅚': '5/6',
    '⅛': '1/8',
    '⅜': '3/8',
    '⅝': '5/8',
    '⅞': '7/8',
  };

  static final Set<String> _knownUnits = {
    'cup',
    'cups',
    'c',
    'tbsp',
    'tablespoon',
    'tablespoons',
    'tbs',
    'tsp',
    'teaspoon',
    'teaspoons',
    'oz',
    'ounce',
    'ounces',
    'lb',
    'lbs',
    'pound',
    'pounds',
    'g',
    'gram',
    'grams',
    'kg',
    'kilogram',
    'kilograms',
    'ml',
    'milliliter',
    'milliliters',
    'l',
    'liter',
    'liters',
    'clove',
    'cloves',
    'can',
    'cans',
    'slice',
    'slices',
    'piece',
    'pieces',
    'pinch',
    'pinches',
    'dash',
    'sprig',
    'sprigs',
    'bunch',
    'bunches',
    'stalk',
    'stalks',
    'head',
    'heads',
    'pkg',
    'package',
    'packages',
    'jar',
    'bottle',
    'stick',
    'sticks',
    'small',
    'medium',
    'large',
  };

  static final RegExp _ingredientsHeaderRe = RegExp(
    r'^(ingredients?|what\s+you.?ll\s+need|you\s+will\s+need|shopping\s+list)\s*:?$',
    caseSensitive: false,
  );
  static final RegExp _stepsHeaderRe = RegExp(
    r'^(directions?|instructions?|method|steps?|preparation|how\s+to\s+make|procedure)\s*:?$',
    caseSensitive: false,
  );
  static final RegExp _notesHeaderRe = RegExp(
    r'^(notes?|tips?|serving\s+suggestions?|chef.?s\s+note)\s*:?$',
    caseSensitive: false,
  );
  static final RegExp _servingsRe = RegExp(
    r'\b(?:serves|servings?|yields?|makes)\s*:?\s*(\d{1,2})\b',
    caseSensitive: false,
  );
  static final RegExp _prepTimeRe = RegExp(
    r'\bprep(?:\s*time)?\s*:?\s*(?:(\d+)\s*(?:h|hr|hrs|hour|hours))?\s*(?:(\d+)\s*(?:m|min|mins|minute|minutes))?\b',
    caseSensitive: false,
  );
  static final RegExp _cookTimeRe = RegExp(
    r'\b(?:cook|bake|total)(?:\s*time)?\s*:?\s*(?:(\d+)\s*(?:h|hr|hrs|hour|hours))?\s*(?:(\d+)\s*(?:m|min|mins|minute|minutes))?\b',
    caseSensitive: false,
  );
  static final RegExp _leadingBulletRe = RegExp(r'^[\-\*\•\u2022\u25AA\u25E6\u00B7]+\s*');
  static final RegExp _leadingNumberRe = RegExp(r'^(?:step\s*)?(\d+)[\.\)\:\-]\s+', caseSensitive: false);
  static final RegExp _qtyPrefixRe = RegExp(
    r'^(\d+\s+\d+/\d+|\d+/\d+|\d+(?:\.\d+)?)\s*(.*)$',
  );
  static final RegExp _imperativeStartRe = RegExp(
    r'^(preheat|heat|mix|stir|combine|whisk|fold|bake|cook|roast|simmer|boil|saute|sauté|chop|dice|slice|mince|pour|add|toss|serve|let|cool|chill|freeze|refrigerate|blend|puree|whisk|beat|cream|spread|place|transfer|remove|drain|rinse|season|garnish|cover|uncover|bring|reduce|flip|brown|melt|grease|line|knead|roll|cut|scoop|drop|arrange|top|sprinkle)\b',
    caseSensitive: false,
  );

  static String _normalizeLine(String raw) {
    var line = raw.trim();
    _unicodeFractions.forEach((glyph, frac) {
      if (line.contains(glyph)) {
        line = line.replaceAllMapped(
          RegExp('(\\d)$glyph'),
          (m) => '${m.group(1)} $frac',
        );
        line = line.replaceAll(glyph, frac);
      }
    });
    return line.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static int? _extractMinutes(RegExpMatch? match) {
    if (match == null) return null;
    final hrs = int.tryParse(match.group(1) ?? '') ?? 0;
    final mins = int.tryParse(match.group(2) ?? '') ?? 0;
    final total = hrs * 60 + mins;
    return total > 0 && total <= 1440 ? total : null;
  }

  static double _parseQuantity(String raw) {
    final parts = raw.trim().split(RegExp(r'\s+'));
    double total = 0;
    for (final p in parts) {
      if (p.contains('/')) {
        final f = p.split('/');
        if (f.length == 2) {
          final num = double.tryParse(f[0]);
          final den = double.tryParse(f[1]);
          if (num != null && den != null && den > 0) {
            total += num / den;
          }
        }
      } else {
        total += double.tryParse(p) ?? 0;
      }
    }
    return total > 0 ? total : 1.0;
  }

  static RecipeIngredient? parseIngredientLine(String rawLine) {
    var line = _normalizeLine(rawLine).replaceFirst(_leadingBulletRe, '').trim();
    if (line.length < 2) return null;

    double qty = 1.0;
    String rest = line;
    final qtyMatch = _qtyPrefixRe.firstMatch(line);
    if (qtyMatch != null) {
      qty = _parseQuantity(qtyMatch.group(1)!);
      rest = (qtyMatch.group(2) ?? '').trim();
    }

    String unit = 'unit';
    final words = rest.split(RegExp(r'\s+'));
    if (words.isNotEmpty) {
      final candidate = words.first.toLowerCase().replaceAll(RegExp(r'[.,]$'), '');
      if (_knownUnits.contains(candidate)) {
        unit = candidate;
        rest = words.skip(1).join(' ').trim();
      }
    }

    if (rest.toLowerCase().startsWith('of ')) {
      rest = rest.substring(3).trim();
    }

    // Split optional parenthetical or comma-note
    String note = '';
    final commaIdx = rest.indexOf(',');
    if (commaIdx > 2 && commaIdx < rest.length - 1) {
      note = rest.substring(commaIdx + 1).trim();
      rest = rest.substring(0, commaIdx).trim();
    }
    final optional = line.toLowerCase().contains('optional');
    final cleanName = SmartIngredientService.cleanIngredientPhrase(rest);
    final displayName = cleanName.isNotEmpty
        ? SmartIngredientService.displayTitle(cleanName)
        : SmartIngredientService.displayTitle(rest);
    if (displayName.isEmpty) return null;

    final matchedKey = IngredientCatalog.matchIngredientKey(rest);
    final finalKey = matchedKey.isNotEmpty
        ? matchedKey
        : SmartIngredientService.toSlugKey(cleanName.isNotEmpty ? cleanName : rest);

    return RecipeIngredient(
      ingredientKey: finalKey,
      name: displayName,
      quantity: double.parse(qty.toStringAsFixed(2)),
      unit: unit,
      note: note,
      optional: optional,
    );
  }

  static List<String> _inferEquipment(String fullText) {
    final lower = fullText.toLowerCase();
    final gear = <String>{'knife_board'};
    if (lower.contains('air fry')) gear.add('air_fryer');
    if (lower.contains('instant pot') || lower.contains('pressure cook')) {
      gear.add('instant_pot');
    }
    if (lower.contains('slow cook') || lower.contains('crockpot')) {
      gear.add('slow_cooker');
    }
    if (lower.contains('dutch oven') || lower.contains('large pot')) {
      gear.add('stew_pot');
    }
    if (lower.contains('skillet') || lower.contains('frying pan')) {
      gear.add('skillet');
    }
    if (lower.contains('saucepan')) gear.add('saucepan');
    if (lower.contains('baking sheet') || lower.contains('sheet pan')) {
      gear.add('baking_sheet');
    }
    if (lower.contains('bake') || lower.contains('oven') || lower.contains('preheat')) {
      gear.add('oven');
    }
    if (lower.contains('blender')) gear.add('blender');
    if (lower.contains('whisk') || lower.contains('mixing bowl')) {
      gear.add('mixing_bowl');
    }
    return gear.toList();
  }

  static Recipe parseRecipeText(String rawText) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map(_normalizeLine)
        .where((l) => l.isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      return Recipe(
        id: 'scan_${DateTime.now().millisecondsSinceEpoch}',
        title: 'Scanned Recipe',
        description: 'Scanned from photo. Review and edit before saving.',
        mealSlots: const [MealSlot.dinner],
        servings: 2,
        prepMinutes: 10,
        cookMinutes: 20,
        ingredients: const [],
        requiredEquipmentIds: const ['skillet', 'knife_board'],
        steps: const [],
        nutritionPerServing: NutritionInfo.zero,
        sourceName: 'Scanned Recipe',
        tags: const ['Scanned'],
        isUserCreated: true,
        useCalculatedNutrition: true,
        createdAt: DateTime.now(),
      );
    }

    String title = '';
    int servings = 4;
    int? prepMinutes;
    int? cookMinutes;
    final descriptionLines = <String>[];
    final ingredientLines = <String>[];
    final stepLines = <String>[];
    final noteLines = <String>[];

    // Section tracking: 'header', 'ingredients', 'steps', 'notes'
    String section = 'header';

    for (final line in lines) {
      final clean = line.replaceFirst(_leadingBulletRe, '').trim();

      if (_ingredientsHeaderRe.hasMatch(clean)) {
        section = 'ingredients';
        continue;
      }
      if (_stepsHeaderRe.hasMatch(clean)) {
        section = 'steps';
        continue;
      }
      if (_notesHeaderRe.hasMatch(clean)) {
        section = 'notes';
        continue;
      }

      // Extract metadata lines anywhere before/in header
      final servMatch = _servingsRe.firstMatch(clean);
      if (servMatch != null) {
        final parsed = int.tryParse(servMatch.group(1) ?? '');
        if (parsed != null && parsed >= 1 && parsed <= 48) {
          servings = parsed;
        }
        if (section == 'header') continue;
      }

      final prepMatch = _prepTimeRe.firstMatch(clean);
      final prepVal = _extractMinutes(prepMatch);
      if (prepVal != null) {
        prepMinutes = prepVal;
        if (section == 'header') continue;
      }

      final cookMatch = _cookTimeRe.firstMatch(clean);
      final cookVal = _extractMinutes(cookMatch);
      if (cookVal != null) {
        cookMinutes = cookVal;
        if (section == 'header') continue;
      }

      if (section == 'header') {
        if (title.isEmpty) {
          title = clean.replaceFirst(_leadingNumberRe, '').trim();
          continue;
        }
        // Heuristic transition if no explicit "Ingredients" header appeared
        if (_qtyPrefixRe.hasMatch(clean) &&
            (line.startsWith('-') ||
                line.startsWith('*') ||
                line.startsWith('•') ||
                clean.split(' ').length <= 9)) {
          section = 'ingredients';
          ingredientLines.add(line);
          continue;
        }
        if (_leadingNumberRe.hasMatch(clean) ||
            (_imperativeStartRe.hasMatch(clean) && clean.length >= 25)) {
          section = 'steps';
          stepLines.add(clean);
          continue;
        }
        if (descriptionLines.length < 2) {
          descriptionLines.add(clean);
        } else {
          ingredientLines.add(line);
        }
      } else if (section == 'ingredients') {
        // Heuristic auto-transition to steps if we see numbered instructions or long imperative sentences
        if (_leadingNumberRe.hasMatch(clean) && clean.length > 22 && ingredientLines.isNotEmpty) {
          section = 'steps';
          stepLines.add(clean);
        } else if (!_qtyPrefixRe.hasMatch(clean) &&
            _imperativeStartRe.hasMatch(clean) &&
            clean.length >= 30 &&
            ingredientLines.isNotEmpty) {
          section = 'steps';
          stepLines.add(clean);
        } else {
          ingredientLines.add(line);
        }
      } else if (section == 'steps') {
        stepLines.add(clean);
      } else if (section == 'notes') {
        noteLines.add(clean);
      }
    }

    if (title.isEmpty) {
      title = 'Scanned Recipe';
    }

    final ingredients = <RecipeIngredient>[];
    final seenKeys = <String>{};
    for (final raw in ingredientLines) {
      final parsed = parseIngredientLine(raw);
      if (parsed == null) continue;
      if (seenKeys.add(parsed.ingredientKey)) {
        ingredients.add(parsed);
      }
    }

    // Build clean numbered CookingSteps (merge continuation lines into previous step when appropriate)
    final steps = <CookingStep>[];
    final buffer = StringBuffer();
    void flushStep() {
      final text = buffer.toString().trim();
      if (text.isNotEmpty) {
        steps.add(
          CookingStep(
            stepNumber: steps.length + 1,
            title: 'Step ${steps.length + 1}',
            instruction: text,
          ),
        );
      }
      buffer.clear();
    }

    for (final raw in stepLines) {
      final numMatch = _leadingNumberRe.firstMatch(raw);
      if (numMatch != null) {
        flushStep();
        buffer.write(raw.substring(numMatch.end).trim());
        continue;
      }
      if (buffer.isEmpty) {
        buffer.write(raw);
      } else if (raw.length < 40 && !RegExp(r'[.!?]$').hasMatch(buffer.toString().trim())) {
        // Likely OCR line-wrap inside the same sentence
        buffer.write(' $raw');
      } else {
        flushStep();
        buffer.write(raw);
      }
    }
    flushStep();

    final descParts = <String>[
      ...descriptionLines,
      if (noteLines.isNotEmpty) noteLines.join(' '),
    ];
    final description = descParts.isNotEmpty
        ? descParts.join(' ')
        : 'Scanned from photo. Review details and save.';

    final nutrition = HealthConnectNutrientEnricher.calculateFromIngredients(
      ingredients,
      servings: servings,
    );
    final slots = Recipe.classifyMealSlots(
      title: title,
      tags: const ['Scanned'],
      calories: nutrition.calories,
    );

    return Recipe(
      id: 'scan_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      description: description,
      mealSlots: slots,
      servings: servings,
      prepMinutes: prepMinutes ?? 10,
      cookMinutes: cookMinutes ?? 20,
      ingredients: ingredients,
      requiredEquipmentIds: _inferEquipment(rawText),
      steps: steps,
      nutritionPerServing: nutrition,
      sourceName: 'Scanned Recipe',
      tags: const ['Scanned'],
      isUserCreated: true,
      useCalculatedNutrition: true,
      createdAt: DateTime.now(),
    );
  }
}
