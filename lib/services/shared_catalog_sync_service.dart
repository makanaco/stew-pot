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
    this.shards = const [],
    this.totalShardSizeBytes = 0,
    this.deltas = const [],
    this.generatedAt,
  });

  final int schemaVersion;
  final String version;
  final int totalRecipes;
  final SharedCatalogFile base;
  final List<SharedCatalogFile> shards;
  final int totalShardSizeBytes;
  final List<SharedCatalogFile> deltas;
  final DateTime? generatedAt;

  int get estimatedDownloadBytes =>
      totalShardSizeBytes > 0 ? totalShardSizeBytes : base.sizeBytes;

  factory SharedCatalogManifest.fromJson(Map<String, dynamic> json) {
    final baseJson = (json['base'] as Map<String, dynamic>?) ?? const {};
    final rawDeltas = (json['deltas'] as List<dynamic>?) ?? const [];
    final rawShards = (json['shards'] as List<dynamic>?) ?? const [];
    final parsedShards = rawShards
        .whereType<Map<String, dynamic>>()
        .map((s) => SharedCatalogFile.fromJson(s, fallbackId: 'shard'))
        .where((s) => s.url.isNotEmpty)
        .toList();
    final totalBytes = (json['totalShardSizeBytes'] as num?)?.toInt() ??
        parsedShards.fold<int>(0, (sum, s) => sum + s.sizeBytes);
    return SharedCatalogManifest(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      version: (json['version'] as String?) ?? '',
      totalRecipes: (json['totalRecipes'] as num?)?.toInt() ?? 0,
      base: SharedCatalogFile.fromJson(baseJson, fallbackId: 'base'),
      shards: parsedShards,
      totalShardSizeBytes: totalBytes,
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

class OfflineCatalogProgress {
  const OfflineCatalogProgress({
    required this.completedParts,
    required this.totalParts,
    required this.recipesSaved,
    required this.totalRecipes,
  });

  final int completedParts;
  final int totalParts;
  final int recipesSaved;
  final int totalRecipes;

  double get fraction =>
      totalParts <= 0 ? 0.0 : (completedParts / totalParts).clamp(0.0, 1.0);
}

class SharedCatalogSyncResult {
  const SharedCatalogSyncResult({
    this.recipesUpserted = 0,
    this.alreadyUpToDate = false,
    this.usedDeltaOnly = false,
    this.wasCancelled = false,
    this.catalogVersion,
    this.error,
  });

  final int recipesUpserted;
  final bool alreadyUpToDate;
  final bool usedDeltaOnly;
  final bool wasCancelled;
  final String? catalogVersion;
  final String? error;

  bool get succeeded => error == null;
}

/// Syncs Stew Pot's shared public recipe catalog (hosted on Cloudflare R2)
/// supporting both:
/// - Sharded full offline download (resumable, content-hashed chunks + daily deltas)
/// - Lightweight core base snapshot for backwards compatibility
/// with zero user accounts or personal data sent.
class SharedCatalogSyncService {
  static const String defaultManifestUrl = String.fromEnvironment(
    'STEWPOT_CATALOG_MANIFEST_URL',
    defaultValue: 'https://stewpot-edge.smkcasey.workers.dev/catalog/manifest.json',
  );
  static const String defaultWebOrigin = String.fromEnvironment(
    'STEWPOT_WEB_ORIGIN',
    defaultValue: 'https://stewpot.app',
  );

  static const String _metaBaseShaKey = 'shared_catalog_base_sha256';
  static const String _metaVersionKey = 'shared_catalog_version';
  static const String _metaDeltasKey = 'shared_catalog_applied_deltas';
  static const String _metaShardsKey = 'offline_catalog_applied_shards';

  static const Map<String, String> _headers = {
    'Accept': 'application/json, application/gzip, */*',
    'User-Agent': 'StewPotApp/2.0 (https://stewpot.pages.dev)',
  };

  /// Extracts a clean recipe ID from a bare ID, `.../r/<id>`, or `?recipe=<id>`.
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

  /// Fetches manifest metadata (recipe count, shard count, download size) without
  /// downloading any recipe data.
  static Future<SharedCatalogManifest?> fetchManifest({
    String manifestUrl = defaultManifestUrl,
    http.Client? client,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final httpClient = client ?? createResilientHttpClient();
    final ownsClient = client == null;
    try {
      final resp = await httpClient
          .get(Uri.parse(manifestUrl), headers: _headers)
          .timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded =
          jsonDecode(decodeUtf8OrGzip(resp.bodyBytes)) as Map<String, dynamic>;
      return SharedCatalogManifest.fromJson(decoded);
    } catch (_) {
      return null;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Downloads and imports the full sharded offline recipe catalog into [repository].
  /// Resumable: already-downloaded immutable shards are skipped automatically.
  static Future<SharedCatalogSyncResult> syncFullOfflineShards({
    required RecipeRepository repository,
    String manifestUrl = defaultManifestUrl,
    http.Client? client,
    bool Function()? isCancelled,
    void Function(OfflineCatalogProgress)? onProgress,
    Future<void> Function()? onShardCommitted,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final httpClient = client ?? createResilientHttpClient();
    final ownsClient = client == null;

    try {
      final manifest = await fetchManifest(
        manifestUrl: manifestUrl,
        client: httpClient,
        timeout: timeout,
      );
      if (manifest == null) {
        return const SharedCatalogSyncResult(
          error: 'Could not reach recipe catalog right now.',
        );
      }

      // If manifest has no v2 shards yet, fall back to base snapshot sync
      if (manifest.shards.isEmpty) {
        return await syncFromManifest(
          repository: repository,
          manifestUrl: manifestUrl,
          client: httpClient,
          timeout: timeout,
        );
      }

      final rawAppliedShards = await repository.getMeta(_metaShardsKey);
      final appliedShards = (rawAppliedShards ?? '')
          .split(',')
          .where((s) => s.trim().isNotEmpty)
          .toSet();
      final appliedVersion = await repository.getMeta(_metaVersionKey);
      final rawAppliedDeltas = await repository.getMeta(_metaDeltasKey);
      final appliedDeltas = (rawAppliedDeltas ?? '')
          .split(',')
          .where((s) => s.trim().isNotEmpty)
          .toSet();

      final pendingShards =
          manifest.shards.where((s) => !appliedShards.contains(s.id)).toList();
      final pendingDeltas =
          manifest.deltas.where((d) => !appliedDeltas.contains(d.id)).toList();

      if (pendingShards.isEmpty &&
          pendingDeltas.isEmpty &&
          appliedVersion == manifest.version) {
        return SharedCatalogSyncResult(
          recipesUpserted: 0,
          alreadyUpToDate: true,
          usedDeltaOnly: true,
          catalogVersion: manifest.version,
        );
      }

      int totalUpserted = 0;
      bool cancelled = false;

      // Fast path: if we already have at least one full shard set and only tiny deltas changed
      final alreadyHadFullOffline =
          appliedShards.isNotEmpty && pendingShards.length == manifest.shards.length && pendingDeltas.isNotEmpty;
      if (alreadyHadFullOffline) {
        for (int i = 0; i < pendingDeltas.length; i++) {
          if (isCancelled?.call() == true) {
            cancelled = true;
            break;
          }
          final delta = pendingDeltas[i];
          final recipes = await _downloadRecipesFile(
            httpClient,
            delta.url,
            timeout: timeout,
          );
          if (recipes.isNotEmpty) {
            await _upsertChunked(repository, recipes);
            totalUpserted += recipes.length;
          }
          appliedDeltas.add(delta.id);
          await repository.setMeta(_metaDeltasKey, appliedDeltas.join(','));
          await onShardCommitted?.call();
          onProgress?.call(
            OfflineCatalogProgress(
              completedParts: i + 1,
              totalParts: pendingDeltas.length,
              recipesSaved: totalUpserted,
              totalRecipes: manifest.totalRecipes,
            ),
          );
        }
        if (!cancelled) {
          await repository.setMeta(_metaVersionKey, manifest.version);
          await repository.setMeta(
            _metaShardsKey,
            manifest.shards.map((s) => s.id).join(','),
          );
        }
        return SharedCatalogSyncResult(
          recipesUpserted: totalUpserted,
          alreadyUpToDate: false,
          usedDeltaOnly: true,
          wasCancelled: cancelled,
          catalogVersion: manifest.version,
        );
      }

      // Resumable shard-by-shard download
      final totalParts = manifest.shards.length;
      int completedParts = totalParts - pendingShards.length;
      onProgress?.call(
        OfflineCatalogProgress(
          completedParts: completedParts,
          totalParts: totalParts,
          recipesSaved: totalUpserted,
          totalRecipes: manifest.totalRecipes,
        ),
      );

      for (final shard in pendingShards) {
        if (isCancelled?.call() == true) {
          cancelled = true;
          break;
        }
        final recipes = await _downloadRecipesFile(
          httpClient,
          shard.url,
          timeout: const Duration(seconds: 40),
        );
        if (recipes.isNotEmpty) {
          await _upsertChunked(repository, recipes);
          totalUpserted += recipes.length;
        }
        appliedShards.add(shard.id);
        completedParts++;
        await repository.setMeta(_metaShardsKey, appliedShards.join(','));
        await onShardCommitted?.call();
        onProgress?.call(
          OfflineCatalogProgress(
            completedParts: completedParts,
            totalParts: totalParts,
            recipesSaved: totalUpserted,
            totalRecipes: manifest.totalRecipes,
          ),
        );
      }

      if (!cancelled) {
        for (final d in manifest.deltas) {
          appliedDeltas.add(d.id);
        }
        await repository.setMeta(_metaDeltasKey, appliedDeltas.join(','));
        await repository.setMeta(_metaVersionKey, manifest.version);
        if (manifest.base.sha256.isNotEmpty) {
          await repository.setMeta(_metaBaseShaKey, manifest.base.sha256);
        }
      }

      return SharedCatalogSyncResult(
        recipesUpserted: totalUpserted,
        alreadyUpToDate: false,
        usedDeltaOnly: false,
        wasCancelled: cancelled,
        catalogVersion: manifest.version,
      );
    } catch (_) {
      return const SharedCatalogSyncResult(
        error: 'Could not download offline recipe catalog.',
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> clearSyncState(RecipeRepository repository) async {
    await repository.setMeta(_metaShardsKey, '');
    await repository.setMeta(_metaDeltasKey, '');
    await repository.setMeta(_metaVersionKey, '');
    await repository.setMeta(_metaBaseShaKey, '');
  }

  static Future<void> _upsertChunked(
    RecipeRepository repository,
    List<Recipe> recipes,
  ) async {
    for (int i = 0; i < recipes.length; i += 250) {
      final end = (i + 250).clamp(0, recipes.length);
      await repository.upsertRecipesBatch(recipes.sublist(i, end));
    }
  }

  /// Syncs the lightweight core base snapshot (or deltas) into [repository].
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
        return const SharedCatalogSyncResult(
          error: 'Shared catalog unavailable right now.',
        );
      }

      final manifestJson = jsonDecode(decodeUtf8OrGzip(manifestResp.bodyBytes))
          as Map<String, dynamic>;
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

      if (appliedVersion == manifest.version && pendingDeltas.isEmpty) {
        return SharedCatalogSyncResult(
          recipesUpserted: 0,
          alreadyUpToDate: true,
          usedDeltaOnly: true,
          catalogVersion: manifest.version,
        );
      }

      int totalUpserted = 0;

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
            await _upsertChunked(repository, deltaRecipes);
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

      final baseRecipes = await _downloadRecipesFile(
        httpClient,
        manifest.base.url,
        timeout: const Duration(seconds: 40),
      );
      if (baseRecipes.isNotEmpty) {
        await _upsertChunked(repository, baseRecipes);
        totalUpserted += baseRecipes.length;
      }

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

  /// Fetches a single shared recipe by ID or `.../r/<id>` link.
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
  /// to obtain a cross-platform share link.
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
