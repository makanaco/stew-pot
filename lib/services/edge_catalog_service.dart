import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/ingredient_micronutrients.dart';
import '../models/models.dart';
import 'resilient_http_client.dart';
import 'shared_catalog_sync_service.dart';

class EdgeCatalogStats {
  const EdgeCatalogStats({
    required this.totalRecipes,
    required this.searchableRecipes,
    this.shardCount = 0,
    this.totalShardSizeBytes = 0,
    this.version = '',
  });

  final int totalRecipes;
  final int searchableRecipes;
  final int shardCount;
  final int totalShardSizeBytes;
  final String version;

  factory EdgeCatalogStats.fromJson(Map<String, dynamic> json) {
    return EdgeCatalogStats(
      totalRecipes: (json['totalRecipes'] as num?)?.toInt() ?? 0,
      searchableRecipes: (json['searchableRecipes'] as num?)?.toInt() ?? 0,
      shardCount: (json['shardCount'] as num?)?.toInt() ?? 0,
      totalShardSizeBytes: (json['totalShardSizeBytes'] as num?)?.toInt() ?? 0,
      version: (json['version'] as String?) ?? '',
    );
  }
}

/// Stateless, zero-PII client for Stew Pot's Edge Recipe Catalog API
/// (Cloudflare Worker + D1 FTS5 + inverted ingredient/slot/tag indexes).
///
/// Powers Lightweight Mode on both Android (default) and Web/iOS PWA so users
/// can browse, search, and pantry-match tens of thousands of recipes without
/// storing the entire catalog on device — while never sending or saving any
/// personal identity or user profile data.
class EdgeCatalogService {
  EdgeCatalogService({
    String? apiOrigin,
    http.Client? client,
  })  : apiOrigin = _resolveApiOrigin(apiOrigin),
        _injectedClient = client;

  static const String _definedApiOrigin = String.fromEnvironment(
    'STEWPOT_API_ORIGIN',
    defaultValue: '',
  );

  static String _resolveApiOrigin(String? explicit) {
    if (explicit != null && explicit.trim().isNotEmpty) {
      return explicit.trim().replaceAll(RegExp(r'/$'), '');
    }
    if (_definedApiOrigin.trim().isNotEmpty) {
      return _definedApiOrigin.trim().replaceAll(RegExp(r'/$'), '');
    }
    // Derive from configured catalog manifest URL if it points at the Edge Worker
    final manifestUri = Uri.tryParse(SharedCatalogSyncService.defaultManifestUrl);
    if (manifestUri != null &&
        manifestUri.hasScheme &&
        manifestUri.host.isNotEmpty &&
        manifestUri.host != 'catalog.stewpot.app') {
      return '${manifestUri.scheme}://${manifestUri.authority}';
    }
    return 'https://stewpot.pages.dev';
  }

  static const Map<String, String> _headers = {
    'Accept': 'application/json',
    'User-Agent': 'StewPotApp/2.0 (https://stewpot.pages.dev)',
  };

  final String apiOrigin;
  final http.Client? _injectedClient;

  Future<T?> _withClient<T>(Future<T?> Function(http.Client client) fn) async {
    final client = _injectedClient ?? createResilientHttpClient();
    final owns = _injectedClient == null;
    try {
      return await fn(client);
    } catch (_) {
      return null;
    } finally {
      if (owns) client.close();
    }
  }

  static Recipe _hydrateNutrition(Recipe raw) {
    final slots = (!raw.isUserCreated &&
            Recipe.isLikelyDessert(title: raw.title, tags: raw.tags))
        ? const [MealSlot.dessert]
        : raw.mealSlots;
    final withSlots = identical(slots, raw.mealSlots)
        ? raw
        : raw.copyWith(mealSlots: slots);
    if (HealthConnectNutrientEnricher.hasPublishedMacros(
          withSlots.nutritionPerServing,
        ) ||
        withSlots.ingredients.isEmpty) {
      return withSlots;
    }
    return withSlots.copyWith(
      nutritionPerServing:
          HealthConnectNutrientEnricher.calculateFromIngredients(
        raw.ingredients,
        servings: raw.servings,
      ),
      useCalculatedNutrition: true,
    );
  }

  static List<Recipe> _decodeRecipesList(dynamic rawList) {
    if (rawList is! List) return const [];
    final out = <Recipe>[];
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        try {
          out.add(_hydrateNutrition(Recipe.fromJson(item)));
        } catch (_) {}
      }
    }
    return out;
  }

  Future<EdgeCatalogStats?> fetchStats({
    Duration timeout = const Duration(seconds: 7),
  }) {
    return _withClient((client) async {
      final resp = await client
          .get(Uri.parse('$apiOrigin/api/catalog/stats'), headers: _headers)
          .timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      return EdgeCatalogStats.fromJson(decoded);
    });
  }

  Future<List<MapEntry<String, int>>?> fetchPopularTags({
    int limit = 50,
    Duration timeout = const Duration(seconds: 7),
  }) {
    return _withClient((client) async {
      final uri = Uri.parse('$apiOrigin/api/recipes/tags')
          .replace(queryParameters: {'limit': '$limit'});
      final resp = await client.get(uri, headers: _headers).timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final raw = decoded['tags'];
      if (raw is! List) return null;
      final out = <MapEntry<String, int>>[];
      for (final item in raw) {
        if (item is Map<String, dynamic>) {
          final tag = (item['tag'] as String?)?.trim() ?? '';
          final count = (item['count'] as num?)?.toInt() ?? 0;
          if (tag.isNotEmpty) out.add(MapEntry(tag, count));
        }
      }
      return out;
    });
  }

  Future<List<Recipe>?> searchRecipes({
    String query = '',
    MealSlot? slot,
    String? tag,
    int limit = 30,
    int offset = 0,
    int? randomSeed,
    Duration timeout = const Duration(seconds: 8),
  }) {
    return _withClient((client) async {
      final params = <String, String>{
        'limit': '$limit',
        'offset': '$offset',
      };
      if (query.trim().isNotEmpty) params['q'] = query.trim();
      if (slot != null) params['slot'] = slot.wireName;
      if (tag != null && tag.trim().isNotEmpty) params['tag'] = tag.trim();
      if (randomSeed != null && randomSeed > 0) params['seed'] = '$randomSeed';

      final uri = Uri.parse('$apiOrigin/api/recipes/search')
          .replace(queryParameters: params);
      final resp = await client.get(uri, headers: _headers).timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      return _decodeRecipesList(decoded['recipes']);
    });
  }

  Future<List<Recipe>?> getRecipesUsingIngredient({
    required String ingredientKey,
    int limit = 20,
    int offset = 0,
    Duration timeout = const Duration(seconds: 8),
  }) {
    return _withClient((client) async {
      final uri = Uri.parse('$apiOrigin/api/recipes/by-ingredient').replace(
        queryParameters: {
          'key': ingredientKey,
          'limit': '$limit',
          'offset': '$offset',
        },
      );
      final resp = await client.get(uri, headers: _headers).timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      return _decodeRecipesList(decoded['recipes']);
    });
  }

  Future<List<Recipe>?> matchIngredients({
    required Set<String> ingredientKeys,
    String query = '',
    MealSlot? slot,
    String? tag,
    int limit = 80,
    Duration timeout = const Duration(seconds: 9),
  }) {
    if (ingredientKeys.isEmpty) return Future.value(const []);
    return _withClient((client) async {
      final payload = <String, dynamic>{
        'ingredientKeys': ingredientKeys.take(80).toList(),
        'limit': limit,
        if (query.trim().isNotEmpty) 'query': query.trim(),
        if (slot != null) 'slot': slot.wireName,
        if (tag != null && tag.trim().isNotEmpty) 'tag': tag.trim(),
      };
      final resp = await client
          .post(
            Uri.parse('$apiOrigin/api/recipes/match-ingredients'),
            headers: {
              ..._headers,
              'Content-Type': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      return _decodeRecipesList(decoded['recipes']);
    });
  }
}
