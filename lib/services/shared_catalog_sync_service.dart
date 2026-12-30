import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'gzip_decoder.dart';
import 'recipe_repository.dart';
import 'resilient_http_client.dart';

class SharedCatalogFile {
  const SharedCatalogFile({
    required this.id,
    required this.url,
    required this.count,
    required this.sizeBytes,
    this.sha256 = '',
    this.publishedAt,
  });

  final String id;
  final String url;
  final int count;
  final int sizeBytes;
  final String sha256;
  final DateTime? publishedAt;

  factory SharedCatalogFile.fromJson(
    Map<String, dynamic> json, {
    String fallbackId = 'base',
  }) {
    return SharedCatalogFile(
      id: (json['id'] as String?) ?? fallbackId,
      url: (json['url'] as String?) ?? '',
      count: (json['count'] as num?)?.toInt() ?? 0,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      sha256: (json['sha256'] as String?) ?? '',
      publishedAt: json['publishedAt'] != null
          ? DateTime.tryParse(json['publishedAt'] as String)
          : null,
    );
  }
}

class SharedCatalogManifest {
  const SharedCatalogManifest({
    required this.schemaVersion,
    required this.version,
    required this.totalRecipes,
    required this.base,
    this.deltas = const [],
    this.generatedAt,
  });

  final int schemaVersion;
  final String version;
  final int totalRecipes;
  final SharedCatalogFile base;
  final List<SharedCatalogFile> deltas;
  final DateTime? generatedAt;

  factory SharedCatalogManifest.fromJson(Map<String, dynamic> json) {
    final baseJson = (json['base'] as Map<String, dynamic>?) ?? const {};
    final rawDeltas = (json['deltas'] as List<dynamic>?) ?? const [];
    return SharedCatalogManifest(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      version: (json['version'] as String?) ?? '',
      totalRecipes: (json['totalRecipes'] as num?)?.toInt() ?? 0,
      base: SharedCatalogFile.fromJson(baseJson, fallbackId: 'base'),
      deltas: rawDeltas
          .whereType<Map<String, dynamic>>()
          .map(SharedCatalogFile.fromJson)
          .where((d) => d.url.isNotEmpty)
          .toList(),
      generatedAt: json['generatedAt'] != null
          ? DateTime.tryParse(json['generatedAt'] as String)
          : null,
    );
  }
}

class SharedCatalogSyncResult {
  const SharedCatalogSyncResult({
    this.recipesUpserted = 0,
    this.alreadyUpToDate = false,
    this.usedDeltaOnly = false,
    this.catalogVersion,
    this.error,
  });

  final int recipesUpserted;
  final bool alreadyUpToDate;
  final bool usedDeltaOnly;
  final String? catalogVersion;
  final String? error;

  bool get succeeded => error == null;
}

/// Syncs Stew Pot's shared public recipe catalog (hosted on Cloudflare R2/Pages
/// for stewpot.app) using a fast single-file base snapshot plus tiny daily
/// incremental deltas, with zero user accounts or personal data sent.
class SharedCatalogSyncService {
  static const String defaultManifestUrl = String.fromEnvironment(
    'STEWPOT_CATALOG_MANIFEST_URL',
    defaultValue: 'https://catalog.stewpot.app/manifest.json',
  );
  static const String defaultWebOrigin = String.fromEnvironment(
    'STEWPOT_WEB_ORIGIN',
    defaultValue: 'https://stewpot.app',
  );

  static const String _metaBaseShaKey = 'shared_catalog_base_sha256';
  static const String _metaVersionKey = 'shared_catalog_version';
  static const String _metaDeltasKey = 'shared_catalog_applied_deltas';

  static const Map<String, String> _headers = {
    'Accept': 'application/json, application/gzip, */*',
    'User-Agent': 'StewPotApp/1.0 (https://stewpot.app)',
  };

  /// Extracts a clean recipe ID from a bare ID, `stewpot.app/r/<id>`, or `?recipe=<id>`.
  static String? extractRecipeIdFromLink(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme) {
      final qRecipe = uri.queryParameters['recipe']?.trim();
      if (qRecipe != null && qRecipe.isNotEmpty) return qRecipe;
      final idx = uri.pathSegments.indexOf('r');
      if (idx != -1 && idx + 1 < uri.pathSegments.length) {
        final id = uri.pathSegments[idx + 1].trim();
        return id.isEmpty ? null : id;
      }
      return null;
    }
    if (!trimmed.contains('/') && !trimmed.contains(' ')) {
      return trimmed;
    }
    return null;
  }

  /// Builds a canonical cross-platform link for a catalog recipe ID.
  static String buildRecipeWebUrl(
    String recipeId, {
    String webOrigin = defaultWebOrigin,
  }) {
    final cleanOrigin = webOrigin.replaceAll(RegExp(r'/$'), '');
    return '$cleanOrigin/r/${Uri.encodeComponent(recipeId)}';
  }

  /// Syncs the shared catalog manifest into [repository].
  /// - First run: downloads the compressed base snapshot once.
  /// - Subsequent runs: skips if unchanged, or downloads only tiny new deltas.
  static Future<SharedCatalogSyncResult> syncFromManifest({
    required RecipeRepository repository,
    String manifestUrl = defaultManifestUrl,
    http.Client? client,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final httpClient = client ?? createResilientHttpClient();
    final ownsClient = client == null;

    try {
      final manifestResp = await httpClient
          .get(Uri.parse(manifestUrl), headers: _headers)
          .timeout(timeout);
      if (manifestResp.statusCode < 200 || manifestResp.statusCode >= 300) {
        return SharedCatalogSyncResult(
          error: 'Shared catalog unavailable right now.',
        );
      }

      final manifestJson =
          jsonDecode(decodeUtf8OrGzip(manifestResp.bodyBytes)) as Map<String, dynamic>;
      final manifest = SharedCatalogManifest.fromJson(manifestJson);
      if (manifest.base.url.isEmpty) {
        return const SharedCatalogSyncResult(
          error: 'Shared catalog manifest is empty.',
        );
      }

      final appliedBaseSha = await repository.getMeta(_metaBaseShaKey);
      final appliedVersion = await repository.getMeta(_metaVersionKey);
      final rawAppliedDeltas = await repository.getMeta(_metaDeltasKey);
      final appliedDeltas = (rawAppliedDeltas ?? '')
          .split(',')
          .where((s) => s.trim().isNotEmpty)
          .toSet();

      final pendingDeltas = manifest.deltas
          .where((d) => !appliedDeltas.contains(d.id))
          .toList();

      // Case 1: Already synced this exact version and all deltas
      if (appliedVersion == manifest.version && pendingDeltas.isEmpty) {
        return SharedCatalogSyncResult(
          recipesUpserted: 0,
          alreadyUpToDate: true,
          usedDeltaOnly: true,
          catalogVersion: manifest.version,
        );
      }

      int totalUpserted = 0;

      // Case 2: Already have a base snapshot AND deltas are available -> apply tiny deltas only!
      final hasMatchingBase = appliedBaseSha != null &&
          appliedBaseSha.isNotEmpty &&
          (appliedBaseSha == manifest.base.sha256 || pendingDeltas.isNotEmpty);

      if (hasMatchingBase && pendingDeltas.isNotEmpty) {
        for (final delta in pendingDeltas) {
          final deltaRecipes = await _downloadRecipesFile(
            httpClient,
            delta.url,
            timeout: timeout,
          );
          if (deltaRecipes.isNotEmpty) {
            await repository.upsertRecipesBatch(deltaRecipes);
            totalUpserted += deltaRecipes.length;
          }
          appliedDeltas.add(delta.id);
        }
        await repository.setMeta(_metaDeltasKey, appliedDeltas.join(','));
        await repository.setMeta(_metaVersionKey, manifest.version);
        if (manifest.base.sha256.isNotEmpty) {
          await repository.setMeta(_metaBaseShaKey, manifest.base.sha256);
        }
        return SharedCatalogSyncResult(
          recipesUpserted: totalUpserted,
          alreadyUpToDate: false,
          usedDeltaOnly: true,
          catalogVersion: manifest.version,
        );
      }

      // Case 3: First sync or refreshed base snapshot -> download full base snapshot once
      final baseRecipes = await _downloadRecipesFile(
        httpClient,
        manifest.base.url,
        timeout: const Duration(seconds: 40),
      );
      if (baseRecipes.isNotEmpty) {
        // Upsert in 250-recipe chunks so UI stays silky smooth on Android/iOS
        for (int i = 0; i < baseRecipes.length; i += 250) {
          final end = (i + 250).clamp(0, baseRecipes.length);
          await repository.upsertRecipesBatch(baseRecipes.sublist(i, end));
        }
        totalUpserted += baseRecipes.length;
      }

      // Mark all manifest deltas up to this snapshot as applied
      for (final d in manifest.deltas) {
        appliedDeltas.add(d.id);
      }
      await repository.setMeta(_metaDeltasKey, appliedDeltas.join(','));
      await repository.setMeta(_metaVersionKey, manifest.version);
      if (manifest.base.sha256.isNotEmpty) {
        await repository.setMeta(_metaBaseShaKey, manifest.base.sha256);
      }

      return SharedCatalogSyncResult(
        recipesUpserted: totalUpserted,
        alreadyUpToDate: false,
        usedDeltaOnly: false,
        catalogVersion: manifest.version,
      );
    } catch (_) {
      return const SharedCatalogSyncResult(
        error: 'Could not reach shared recipe catalog.',
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<List<Recipe>> _downloadRecipesFile(
    http.Client client,
    String url, {
    required Duration timeout,
  }) async {
    final resp =
        await client.get(Uri.parse(url), headers: _headers).timeout(timeout);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Catalog download failed');
    }
    final text = decodeUtf8OrGzip(resp.bodyBytes);
    final decoded = jsonDecode(text);
    final List<dynamic> list;
    if (decoded is Map<String, dynamic>) {
      list = (decoded['recipes'] as List<dynamic>?) ?? const [];
    } else if (decoded is List<dynamic>) {
      list = decoded;
    } else {
      return const [];
    }
    final out = <Recipe>[];
    for (final item in list) {
      if (item is Map<String, dynamic>) {
        try {
          out.add(Recipe.fromJson(item));
        } catch (_) {}
      }
    }
    return out;
  }

  /// Fetches a single shared recipe by ID or `stewpot.app/r/<id>` link.
  static Future<Recipe?> fetchSharedRecipe(
    String idOrUrl, {
    String webOrigin = defaultWebOrigin,
    http.Client? client,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final id = extractRecipeIdFromLink(idOrUrl);
    if (id == null) return null;
    final httpClient = client ?? createResilientHttpClient();
    final ownsClient = client == null;
    try {
      final url =
          '${webOrigin.replaceAll(RegExp(r'/$'), '')}/api/recipes/${Uri.encodeComponent(id)}';
      final resp =
          await httpClient.get(Uri.parse(url), headers: _headers).timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final recipeMap = (decoded['recipe'] as Map<String, dynamic>?) ?? decoded;
      return Recipe.fromJson(recipeMap);
    } catch (_) {
      return null;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Publishes a single recipe anonymously (zero user identity or personal data)
  /// to obtain a cross-platform `https://stewpot.app/r/<shortId>` link.
  static Future<String?> publishAnonymousShareLink(
    Recipe recipe, {
    String webOrigin = defaultWebOrigin,
    http.Client? client,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final httpClient = client ?? createResilientHttpClient();
    final ownsClient = client == null;
    try {
      final url = '${webOrigin.replaceAll(RegExp(r'/$'), '')}/api/share';
      final resp = await httpClient
          .post(
            Uri.parse(url),
            headers: {
              ..._headers,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'recipe': recipe.toJson()}),
          )
          .timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final shareUrl = (decoded['url'] as String?)?.trim();
      if (shareUrl != null && shareUrl.startsWith('http')) {
        return shareUrl;
      }
      final id = (decoded['id'] as String?)?.trim();
      if (id != null && id.isNotEmpty) {
        return '${webOrigin.replaceAll(RegExp(r'/$'), '')}/r/$id';
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }
}
