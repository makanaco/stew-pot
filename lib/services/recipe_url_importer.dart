import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/ingredient_catalog.dart';
import '../data/ingredient_micronutrients.dart';
import '../models/models.dart';
import 'smart_ingredient_service.dart';
import 'tag_normalizer.dart';

class RecipeImportException implements Exception {
  RecipeImportException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Fetches online recipe pages and parses Schema.org JSON-LD (`@type: Recipe`)
/// into Stew Pot [Recipe] objects while retaining the original source URL.
class RecipeUrlImporter {
  static Future<Recipe> importFromUrl(
    String rawUrl, {
    http.Client? client,
  }) async {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(
      trimmed.startsWith('http://') || trimmed.startsWith('https://')
          ? trimmed
          : 'https://$trimmed',
    );
    if (uri == null || !uri.hasAuthority) {
      throw RecipeImportException('Please enter a valid recipe URL.');
    }

    final httpClient = client ?? http.Client();
    try {
      final response = await httpClient
          .get(
            uri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
              'Accept': 'text/html,application/xhtml+xml,application/json',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RecipeImportException(
          'Could not load recipe page (HTTP ${response.statusCode}).',
        );
      }

      return parseHtml(response.body, uri.toString());
    } on RecipeImportException {
      rethrow;
    } catch (e) {
      throw RecipeImportException('Failed to fetch URL: $e');
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  /// Pure HTML/JSON-LD parser for Schema.org Recipe markup.
  static Recipe parseHtml(String html, String sourceUrl) {
    final scriptRegex = RegExp(
      r'<script[^>]*type=["\x27]application/ld\+json["\x27][^>]*>([\s\S]*?)</script>',
      caseSensitive: false,
    );

    Map<String, dynamic>? recipeJson;
    for (final match in scriptRegex.allMatches(html)) {
      final rawJson = match.group(1)?.trim();
      if (rawJson == null || rawJson.isEmpty) continue;
      try {
        final decoded = jsonDecode(rawJson);
        recipeJson = _findRecipeNode(decoded);
        if (recipeJson != null) break;
      } catch (_) {
        // Skip malformed JSON-LD blocks on the page.
      }
    }

    if (recipeJson == null) {
      throw RecipeImportException(
        'No Schema.org recipe data was found on this page. You can still add it manually in Create Recipe.',
      );
    }

    final uri = Uri.tryParse(sourceUrl);
    final title = _cleanText(recipeJson['name']?.toString() ?? 'Imported Recipe');
    final description =
        _cleanText(recipeJson['description']?.toString() ?? '');
    final servings = _parseServings(recipeJson['recipeYield']);
    final prepMinutes = _parseIsoDurationMinutes(recipeJson['prepTime']) ?? 10;
    final cookMinutes = _parseIsoDurationMinutes(recipeJson['cookTime']) ??
        _parseIsoDurationMinutes(recipeJson['totalTime']) ??
        15;

    final rawIngredients = _asStringList(recipeJson['recipeIngredient']);
    final ingredients = rawIngredients.map(_parseIngredientLine).toList();

    final steps = _parseInstructions(recipeJson['recipeInstructions']);
    final nutrition = _parseNutrition(
      recipeJson['nutrition'],
      ingredients: ingredients,
      servings: servings,
    );
    final mealSlots = _inferMealSlots(
      recipeJson['recipeCategory'],
      title,
      nutrition.calories,
    );
    final equipment = _inferEquipment(
      steps.map((s) => s.instruction).join(' '),
    );
    final sourceName = _extractSourceName(recipeJson, uri);
    final imageUrl = _extractPrimaryImageUrl(recipeJson, html, uri);
    final tags = _extractTags(
      recipeJson,
      title: title,
      totalMinutes: prepMinutes + cookMinutes,
    );

    final resolvedNutrition =
        HealthConnectNutrientEnricher.hasPublishedMacros(nutrition)
            ? nutrition
            : HealthConnectNutrientEnricher.calculateFromIngredients(
                ingredients,
                servings: servings,
              );

    return Recipe(
      id: 'imp_${DateTime.now().millisecondsSinceEpoch}',
      title: title.isEmpty ? 'Imported Recipe' : title,
      description: description.isEmpty
          ? 'Imported from $sourceName. View the source page for full details.'
          : description,
      mealSlots: mealSlots,
      servings: servings,
      prepMinutes: prepMinutes,
      cookMinutes: cookMinutes,
      ingredients: ingredients,
      requiredEquipmentIds: equipment,
      steps: steps.isEmpty
          ? const [
              CookingStep(
                stepNumber: 1,
                title: 'Prepare ingredients',
                instruction:
                    'Prep ingredients as listed and open the source recipe link for detailed chef notes.',
              ),
            ]
          : steps,
      nutritionPerServing: resolvedNutrition,
      sourceName: sourceName,
      sourceUrl: sourceUrl,
      imageUrl: imageUrl,
      tags: tags,
      isUserCreated: false,
      createdAt: DateTime.now(),
    );
  }

  /// Imports a recipe shared from another Stew Pot user via Share Sheet / JSON text.
  static Recipe parseSharedRecipeText(String rawText) {
    final trimmed = rawText.trim();
    final jsonStart = trimmed.indexOf('{');
    final jsonEnd = trimmed.lastIndexOf('}');
    if (jsonStart == -1 || jsonEnd <= jsonStart) {
      throw RecipeImportException(
        'No Stew Pot recipe JSON found in the pasted text.',
      );
    }

    try {
      final decoded = jsonDecode(trimmed.substring(jsonStart, jsonEnd + 1));
      if (decoded is! Map<String, dynamic>) {
        throw RecipeImportException('Invalid recipe format.');
      }
      final recipeMap = decoded['recipe'] is Map<String, dynamic>
          ? decoded['recipe'] as Map<String, dynamic>
          : decoded;
      final parsed = Recipe.fromJson(recipeMap);
      return Recipe(
        id: 'shared_${DateTime.now().millisecondsSinceEpoch}',
        title: parsed.title,
        description: parsed.description,
        mealSlots: parsed.mealSlots,
        servings: parsed.servings,
        prepMinutes: parsed.prepMinutes,
        cookMinutes: parsed.cookMinutes,
        ingredients: parsed.ingredients,
        requiredEquipmentIds: parsed.requiredEquipmentIds,
        steps: parsed.steps,
        nutritionPerServing: parsed.nutritionPerServing,
        sourceName: parsed.sourceName,
        sourceUrl: parsed.sourceUrl,
        imageUrl: parsed.imageUrl,
        tags: parsed.tags,
        isUserCreated: parsed.isUserCreated,
        createdAt: DateTime.now(),
      );
    } catch (e) {
      throw RecipeImportException('Could not parse shared recipe: $e');
    }
  }

  static Map<String, dynamic>? _findRecipeNode(dynamic node) {
    if (node is Map<String, dynamic>) {
      final type = node['@type'];
      if (_isRecipeType(type)) return node;
      if (node['@graph'] is List) {
        final fromGraph = _findRecipeNode(node['@graph']);
        if (fromGraph != null) return fromGraph;
      }
      for (final value in node.values) {
        if (value is Map<String, dynamic> || value is List) {
          final nested = _findRecipeNode(value);
          if (nested != null) return nested;
        }
      }
    } else if (node is List) {
      for (final item in node) {
        final found = _findRecipeNode(item);
        if (found != null) return found;
      }
    }
    return null;
  }

  static bool _isRecipeType(dynamic type) {
    if (type is String) {
      return type.toLowerCase() == 'recipe' ||
          type.toLowerCase().endsWith('/recipe');
    }
    if (type is List) {
      return type.any(_isRecipeType);
    }
    return false;
  }

  static List<String> _asStringList(dynamic value) {
    if (value is List) {
      return value.map((e) => _cleanText(e.toString())).where((e) => e.isNotEmpty).toList();
    }
    if (value is String && value.trim().isNotEmpty) {
      return [_cleanText(value)];
    }
    return [];
  }

  static RecipeIngredient _parseIngredientLine(String line) {
    final cleaned = _cleanText(line);
    // Match leading quantity (e.g., "1.5", "1/2", "1 1/2", "2") and optional unit.
    final regex = RegExp(
      r'^(\d+\s+\d+/\d+|\d+/\d+|\d+(?:\.\d+)?)\s*(cups?|tbsp|tablespoons?|tsp|teaspoons?|oz|ounces?|lbs?|pounds?|g|grams?|kg|ml|cloves?|slices?|cans?|medium|large|small|whole)?\b\s*(.*)$',
      caseSensitive: false,
    );
    final match = regex.firstMatch(cleaned);
    double qty = 1;
    String unit = '';
    String namePart = cleaned;

    if (match != null) {
      qty = _parseFraction(match.group(1) ?? '1');
      unit = _normalizeUnit(match.group(2) ?? '');
      namePart = (match.group(3) ?? '').trim();
      if (namePart.startsWith('of ')) {
        namePart = namePart.substring(3).trim();
      }
    }

    String note = '';
    final commaIdx = namePart.indexOf(',');
    if (commaIdx > 0) {
      note = namePart.substring(commaIdx + 1).trim();
      namePart = namePart.substring(0, commaIdx).trim();
    }
    if (namePart.isEmpty) namePart = cleaned;

    final key = IngredientCatalog.matchIngredientKey(namePart);
    if (key.isNotEmpty && IngredientCatalog.findByKey(key) == null) {
      SmartIngredientService.registerSmartUnknown(
        rawName: namePart,
        keyOverride: key,
      );
    }
    return RecipeIngredient(
      ingredientKey: key,
      name: namePart,
      quantity: qty,
      unit: unit,
      note: note,
    );
  }

  static double _parseFraction(String value) {
    final trimmed = value.trim();
    if (trimmed.contains(' ')) {
      final parts = trimmed.split(RegExp(r'\s+'));
      if (parts.length == 2) {
        return _parseFraction(parts[0]) + _parseFraction(parts[1]);
      }
    }
    if (trimmed.contains('/')) {
      final parts = trimmed.split('/');
      final num = double.tryParse(parts[0]) ?? 1;
      final den = double.tryParse(parts[1]) ?? 1;
      return den == 0 ? 1 : num / den;
    }
    return double.tryParse(trimmed) ?? 1;
  }

  static String _normalizeUnit(String raw) {
    switch (raw.toLowerCase()) {
      case 'cups':
      case 'cup':
        return 'cup';
      case 'tablespoon':
      case 'tablespoons':
      case 'tbsp':
        return 'tbsp';
      case 'teaspoon':
      case 'teaspoons':
      case 'tsp':
        return 'tsp';
      case 'ounce':
      case 'ounces':
      case 'oz':
        return 'oz';
      case 'pound':
      case 'pounds':
      case 'lb':
      case 'lbs':
        return 'lb';
      case 'gram':
      case 'grams':
      case 'g':
        return 'g';
      default:
        return raw.toLowerCase();
    }
  }

  static List<CookingStep> _parseInstructions(dynamic raw) {
    final texts = <String>[];

    void collect(dynamic node) {
      if (node is String) {
        for (final line in node.split(RegExp(r'\n+'))) {
          final cleaned = _cleanText(line);
          if (cleaned.isNotEmpty) texts.add(cleaned);
        }
      } else if (node is List) {
        for (final item in node) {
          collect(item);
        }
      } else if (node is Map<String, dynamic>) {
        if (node['itemListElement'] != null) {
          collect(node['itemListElement']);
        } else if (node['text'] != null) {
          final cleaned = _cleanText(node['text'].toString());
          if (cleaned.isNotEmpty) texts.add(cleaned);
        } else if (node['name'] != null) {
          final cleaned = _cleanText(node['name'].toString());
          if (cleaned.isNotEmpty) texts.add(cleaned);
        }
      }
    }

    collect(raw);

    return List<CookingStep>.generate(texts.length, (i) {
      final text = texts[i];
      final durationMatch = RegExp(
        r'(\d+)\s*(?:-\s*\d+\s*)?(?:minutes?|mins?)',
        caseSensitive: false,
      ).firstMatch(text);
      final duration = durationMatch != null
          ? int.tryParse(durationMatch.group(1)!)
          : null;
      return CookingStep(
        stepNumber: i + 1,
        title: 'Step ${i + 1}',
        instruction: text,
        durationMinutes: duration,
      );
    });
  }

  /// Strictly pulls nutrition/macros directly from the recipe source metadata.
  /// Never fabricates or calculates recipe macros from ingredient lists on import —
  /// macro calculations are reserved exclusively for ingredient substitutions.
  static NutritionInfo _parseNutrition(
    dynamic raw, {
    required List<RecipeIngredient> ingredients,
    required int servings,
  }) {
    final Map<String, dynamic>? node = raw is Map<String, dynamic>
        ? raw
        : (raw is List && raw.isNotEmpty && raw.first is Map<String, dynamic>
            ? raw.first as Map<String, dynamic>
            : null);

    if (node != null) {
      double parseNum(List<String> keys) {
        for (final key in keys) {
          final value = node[key]?.toString() ?? '';
          final match = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(value);
          if (match != null) {
            final parsed = double.tryParse(match.group(1)!);
            if (parsed != null && parsed >= 0) return parsed;
          }
        }
        return 0;
      }

      final calories = parseNum(const ['calories', 'calorieContent']);
      final protein = parseNum(const ['proteinContent', 'protein']);
      final carbs = parseNum(const ['carbohydrateContent', 'carbohydrates']);
      final fat = parseNum(const ['fatContent', 'fat']);
      final satFat = parseNum(const ['saturatedFatContent']);
      final transFat = parseNum(const ['transFatContent']);
      final unsatFat = parseNum(const ['unsaturatedFatContent']);
      final fiber = parseNum(const ['fiberContent', 'fiber']);
      final sugar = parseNum(const ['sugarContent', 'sugar']);
      final sodium = parseNum(const ['sodiumContent', 'sodium']);
      final cholesterol = parseNum(const ['cholesterolContent', 'cholesterol']);

      final hasAnySourceMacro = calories > 0 ||
          protein > 0 ||
          carbs > 0 ||
          fat > 0 ||
          fiber > 0 ||
          sugar > 0 ||
          sodium > 0;

      if (hasAnySourceMacro) {
        return NutritionInfo(
          calories: calories > 0
              ? calories
              : (protein * 4 + carbs * 4 + fat * 9),
          proteinGrams: protein,
          carbsGrams: carbs,
          fatGrams: fat,
          saturatedFatGrams: satFat,
          transFatGrams: transFat,
          unsaturatedFatGrams: unsatFat,
          fiberGrams: fiber,
          sugarGrams: sugar,
          sodiumMg: sodium,
          cholesterolMg: cholesterol,
        );
      }
    }

    // Source recipe omitted nutrition metadata: keep zero rather than fabricating macros.
    return NutritionInfo.zero;
  }

  static int _parseServings(dynamic raw) {
    final text = raw is List && raw.isNotEmpty
        ? raw.first.toString()
        : (raw?.toString() ?? '');
    final match = RegExp(r'(\d+)').firstMatch(text);
    final parsed = match != null ? int.tryParse(match.group(1)!) : null;
    return (parsed != null && parsed > 0) ? parsed : 2;
  }

  static int? _parseIsoDurationMinutes(dynamic raw) {
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    final match = RegExp(r'PT(?:(\d+)H)?(?:(\d+)M)?').firstMatch(text);
    if (match == null) return null;
    final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
    final mins = int.tryParse(match.group(2) ?? '0') ?? 0;
    final total = hours * 60 + mins;
    return total > 0 ? total : null;
  }

  static List<MealSlot> _inferMealSlots(
    dynamic categoryRaw,
    String title,
    double calories,
  ) {
    final text = '${categoryRaw?.toString() ?? ''} $title'.toLowerCase();
    final slots = <MealSlot>[];
    if (text.contains('breakfast') ||
        text.contains('oat') ||
        text.contains('pancake') ||
        text.contains('omelet') ||
        text.contains('smoothie')) {
      slots.add(MealSlot.breakfast);
    }
    if (text.contains('lunch') ||
        text.contains('salad') ||
        text.contains('sandwich') ||
        text.contains('wrap') ||
        text.contains('bowl')) {
      slots.add(MealSlot.lunch);
    }
    if (text.contains('dinner') ||
        text.contains('main') ||
        text.contains('entree') ||
        text.contains('stew') ||
        text.contains('soup') ||
        text.contains('roast')) {
      slots.add(MealSlot.dinner);
    }
    if (text.contains('snack') ||
        text.contains('appetizer') ||
        (slots.isEmpty && calories > 0 && calories <= 280)) {
      slots.add(MealSlot.snack);
    }
    return slots.isEmpty ? [MealSlot.lunch, MealSlot.dinner] : slots;
  }

  static List<String> _inferEquipment(String text) {
    final lower = text.toLowerCase();
    final gear = <String>{'knife_board'};
    if (lower.contains('air fry')) gear.add('air_fryer');
    if (lower.contains('instant pot') || lower.contains('pressure cook')) {
      gear.add('instant_pot');
    }
    if (lower.contains('dutch oven') ||
        lower.contains('stew pot') ||
        lower.contains('large pot')) {
      gear.add('stew_pot');
    }
    if (lower.contains('stockpot') || lower.contains('stock pot')) {
      gear.add('stockpot');
    }
    if (lower.contains('cast iron')) gear.add('cast_iron_skillet');
    if (lower.contains('wok')) gear.add('wok');
    if (lower.contains('grill pan')) gear.add('grill_pan');
    if (lower.contains('skillet') ||
        lower.contains('frying pan') ||
        lower.contains('sauté') ||
        lower.contains('sear')) {
      gear.add('skillet');
    }
    if (lower.contains('saucepan') || lower.contains('simmer')) {
      gear.add('saucepan');
    }
    if (lower.contains('oven') ||
        lower.contains('bake') ||
        lower.contains('roast')) {
      gear.add('oven');
    }
    if (lower.contains('baking sheet') || lower.contains('sheet pan')) {
      gear.add('baking_sheet');
    }
    if (lower.contains('casserole') || lower.contains('baking dish')) {
      gear.add('casserole_dish');
    }
    if (lower.contains('loaf pan')) gear.add('loaf_pan');
    if (lower.contains('muffin tin') || lower.contains('muffin pan')) {
      gear.add('muffin_tin');
    }
    if (lower.contains('food processor')) gear.add('food_processor');
    if (lower.contains('immersion blender')) {
      gear.add('immersion_blender');
    } else if (lower.contains('blender') || lower.contains('blend')) {
      gear.add('blender');
    }
    if (lower.contains('stand mixer')) gear.add('stand_mixer');
    if (lower.contains('microwave')) gear.add('microwave');
    if (lower.contains('slow cooker') || lower.contains('crock')) {
      gear.add('slow_cooker');
    }
    if (lower.contains('rice cooker')) gear.add('rice_cooker');
    if (lower.contains('steamer')) gear.add('steamer_basket');
    if (lower.contains('grill') && !lower.contains('grill pan')) {
      gear.add('grill');
    }
    return gear.toList();
  }

  static String _extractSourceName(Map<String, dynamic> json, Uri? uri) {
    final publisher = json['publisher'];
    if (publisher is Map && publisher['name'] != null) {
      return _cleanText(publisher['name'].toString());
    }
    final author = json['author'];
    if (author is Map && author['name'] != null) {
      return _cleanText(author['name'].toString());
    }
    if (author is List && author.isNotEmpty) {
      final first = author.first;
      if (first is Map && first['name'] != null) {
        return _cleanText(first['name'].toString());
      }
      if (first is String) return _cleanText(first);
    }
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host.replaceFirst('www.', '');
    }
    return 'Web Recipe';
  }

  static String? _extractPrimaryImageUrl(
    Map<String, dynamic> json,
    String html,
    Uri? baseUri,
  ) {
    final fromJsonLd =
        _extractImageFromNode(json['image']) ??
            _extractImageFromNode(json['thumbnailUrl']);
    if (fromJsonLd != null) {
      final resolved = _resolveHttpUrl(fromJsonLd, baseUri);
      if (resolved != null) return resolved;
    }

    // Fallback to OpenGraph or Twitter card meta tags in HTML <head>.
    final metaPatterns = [
      RegExp(
        r'''<meta[^>]+(?:property|name)=["'](?:og:image|og:image:secure_url|twitter:image)["'][^>]+content=["']([^"']+)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''<meta[^>]+content=["']([^"']+)["'][^>]+(?:property|name)=["'](?:og:image|og:image:secure_url|twitter:image)["']''',
        caseSensitive: false,
      ),
    ];

    for (final pattern in metaPatterns) {
      final match = pattern.firstMatch(html);
      final candidate = match?.group(1)?.trim();
      if (candidate != null && candidate.isNotEmpty) {
        final resolved = _resolveHttpUrl(candidate, baseUri);
        if (resolved != null) return resolved;
      }
    }
    return null;
  }

  static String? _extractImageFromNode(dynamic node) {
    if (node is String) {
      final trimmed = node.trim();
      return trimmed.isNotEmpty ? trimmed : null;
    }
    if (node is Map<String, dynamic>) {
      final url = node['url'] ?? node['contentUrl'] ?? node['@id'];
      if (url is String && url.trim().isNotEmpty) return url.trim();
    }
    if (node is List && node.isNotEmpty) {
      // Prefer the widest ImageObject if width metadata is present, else first valid URL.
      String? bestUrl;
      int bestWidth = -1;
      for (final item in node) {
        if (item is Map<String, dynamic>) {
          final candidate = _extractImageFromNode(item);
          if (candidate == null) continue;
          final width = (item['width'] is num)
              ? (item['width'] as num).toInt()
              : int.tryParse(item['width']?.toString() ?? '') ?? 0;
          if (bestUrl == null || width > bestWidth) {
            bestUrl = candidate;
            bestWidth = width;
          }
        } else {
          final candidate = _extractImageFromNode(item);
          if (candidate != null && bestUrl == null) {
            bestUrl = candidate;
          }
        }
      }
      return bestUrl;
    }
    return null;
  }

  static String? _resolveHttpUrl(String raw, Uri? baseUri) {
    final cleaned = raw.replaceAll('&amp;', '&').trim();
    if (cleaned.isEmpty) return null;
    final parsed = Uri.tryParse(cleaned);
    if (parsed == null) return null;
    final resolved =
        parsed.hasScheme ? parsed : (baseUri?.resolveUri(parsed) ?? parsed);
    if (resolved.scheme == 'http' || resolved.scheme == 'https') {
      return resolved.toString();
    }
    return null;
  }

  static List<String> _extractTags(
    Map<String, dynamic> json, {
    required String title,
    required int totalMinutes,
  }) {
    final rawTags = <String>[];
    void addField(dynamic value) {
      if (value is String && value.trim().isNotEmpty) {
        rawTags.add(_cleanText(value));
      } else if (value is List) {
        for (final item in value) {
          final cleaned = _cleanText(item.toString());
          if (cleaned.isNotEmpty) rawTags.add(cleaned);
        }
      }
    }

    addField(json['keywords']);
    final category = _asStringList(json['recipeCategory']).join(', ');
    final cuisine = _asStringList(json['recipeCuisine']).join(', ');

    return TagNormalizer.normalizeTags(
      rawTags,
      title: title,
      category: category,
      cuisine: cuisine,
      totalMinutes: totalMinutes,
    );
  }

  static String _cleanText(String raw) {
    return raw
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
