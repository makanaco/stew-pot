import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../models/models.dart';
import 'recipe_repository.dart';
import 'recipe_url_importer.dart';

class FeedSyncReport {
  const FeedSyncReport({
    required this.feedsChecked,
    required this.recipesAdded,
    required this.addedTitles,
    required this.errors,
  });

  final int feedsChecked;
  final int recipesAdded;
  final List<String> addedTitles;
  final Map<String, String> errors;
}

class FeedSyncProgress {
  const FeedSyncProgress({
    required this.feedName,
    required this.completedFeeds,
    required this.totalFeeds,
    required this.recipesAddedSoFar,
  });

  final String feedName;
  final int completedFeeds;
  final int totalFeeds;
  final int recipesAddedSoFar;
}

/// Dynamically discovers and imports newly published online recipes from
/// RSS 2.0 and Atom publisher feeds using Schema.org JSON-LD extraction.
class RecipeFeedSyncService {
  static const List<RecipeFeed> defaultFeeds = [
    RecipeFeed(
      id: 'feed_budget_bytes',
      name: 'Budget Bytes',
      feedUrl: 'https://www.budgetbytes.com/feed/',
      siteUrl: 'https://www.budgetbytes.com',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_cookie_and_kate',
      name: 'Cookie and Kate',
      feedUrl: 'https://cookieandkate.com/feed/',
      siteUrl: 'https://cookieandkate.com',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_minimalist_baker',
      name: 'Minimalist Baker',
      feedUrl: 'https://minimalistbaker.com/feed/',
      siteUrl: 'https://minimalistbaker.com',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_love_and_lemons',
      name: 'Love and Lemons',
      feedUrl: 'https://www.loveandlemons.com/feed/',
      siteUrl: 'https://www.loveandlemons.com',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_skinnytaste',
      name: 'Skinnytaste',
      feedUrl: 'https://www.skinnytaste.com/feed/',
      siteUrl: 'https://www.skinnytaste.com',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_pinch_of_yum',
      name: 'Pinch of Yum',
      feedUrl: 'https://pinchofyum.com/feed/',
      siteUrl: 'https://pinchofyum.com',
      enabled: false,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_downshiftology',
      name: 'Downshiftology',
      feedUrl: 'https://downshiftology.com/feed/',
      siteUrl: 'https://downshiftology.com',
      enabled: false,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_once_upon_a_chef',
      name: 'Once Upon a Chef',
      feedUrl: 'https://www.onceuponachef.com/feed',
      siteUrl: 'https://www.onceuponachef.com',
      enabled: false,
      isBuiltIn: true,
    ),
  ];

  /// Pure RSS 2.0 / Atom XML parser returning candidate article URLs in newest-first order.
  static List<String> extractFeedLinks(String xmlContent, {int maxLinks = 15}) {
    final doc = XmlDocument.parse(xmlContent);
    final links = <String>[];
    final seen = <String>{};

    void addCandidate(String? raw) {
      if (raw == null) return;
      final trimmed = raw.trim();
      if (trimmed.isEmpty || seen.contains(trimmed)) return;
      final uri = Uri.tryParse(trimmed);
      if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
        seen.add(trimmed);
        links.add(trimmed);
      }
    }

    // RSS 2.0: <channel><item><link>https://...</link>
    for (final item in doc.findAllElements('item')) {
      final linkElem = item.getElement('link');
      addCandidate(linkElem?.innerText);
      if (links.length >= maxLinks) return links;
    }

    // Atom: <feed><entry><link rel="alternate" href="https://..."/>
    if (links.isEmpty) {
      for (final entry in doc.findAllElements('entry')) {
        String? chosen;
        for (final linkElem in entry.findElements('link')) {
          final rel = linkElem.getAttribute('rel') ?? 'alternate';
          final href = linkElem.getAttribute('href');
          if (href != null && href.isNotEmpty) {
            if (rel == 'alternate') {
              chosen = href;
              break;
            }
            chosen ??= href;
          }
        }
        addCandidate(chosen);
        if (links.length >= maxLinks) return links;
      }
    }

    return links;
  }

  /// Syncs all enabled feeds, importing up to [maxNewPerFeed] newly published
  /// Schema.org recipes per feed while skipping already-stored URLs in O(log N).
  static Future<FeedSyncReport> syncEnabledFeeds({
    required RecipeRepository repository,
    int maxNewPerFeed = 3,
    http.Client? client,
    void Function(FeedSyncProgress)? onProgress,
  }) async {
    final feeds = (await repository.getFeeds())
        .where((f) => f.enabled)
        .toList();
    if (feeds.isEmpty) {
      return const FeedSyncReport(
        feedsChecked: 0,
        recipesAdded: 0,
        addedTitles: [],
        errors: {},
      );
    }

    final httpClient = client ?? http.Client();
    final addedTitles = <String>[];
    final errors = <String, String>{};
    int completed = 0;

    try {
      for (final feed in feeds) {
        onProgress?.call(
          FeedSyncProgress(
            feedName: feed.name,
            completedFeeds: completed,
            totalFeeds: feeds.length,
            recipesAddedSoFar: addedTitles.length,
          ),
        );

        int importedForFeed = 0;
        String? feedError;

        try {
          final uri = Uri.parse(feed.feedUrl);
          final response = await httpClient.get(
            uri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
              'Accept': 'application/rss+xml, application/atom+xml, application/xml, text/xml',
            },
          ).timeout(const Duration(seconds: 10));

          if (response.statusCode < 200 || response.statusCode >= 300) {
            throw Exception('HTTP ${response.statusCode}');
          }

          final candidateLinks = extractFeedLinks(response.body, maxLinks: 12);
          final existing = await repository.existingSourceUrls(candidateLinks);
          final unseen =
              candidateLinks.where((u) => !existing.contains(u)).toList();

          for (final articleUrl in unseen) {
            if (importedForFeed >= maxNewPerFeed) break;
            try {
              final recipe = await RecipeUrlImporter.importFromUrl(
                articleUrl,
                client: httpClient,
              );
              // Stamp a deterministic URL-based ID so re-imports stay idempotent.
              final stableId =
                  'feed_${feed.id}_${articleUrl.hashCode.abs()}';
              final stamped = Recipe(
                id: stableId,
                title: recipe.title,
                description: recipe.description,
                mealSlots: recipe.mealSlots,
                servings: recipe.servings,
                prepMinutes: recipe.prepMinutes,
                cookMinutes: recipe.cookMinutes,
                ingredients: recipe.ingredients,
                requiredEquipmentIds: recipe.requiredEquipmentIds,
                steps: recipe.steps,
                nutritionPerServing: recipe.nutritionPerServing,
                sourceName: recipe.sourceName.isEmpty
                    ? feed.name
                    : recipe.sourceName,
                sourceUrl: articleUrl,
                imageUrl: recipe.imageUrl,
                tags: {...recipe.tags, 'Auto-Synced'}.toList(),
                isUserCreated: false,
                createdAt: DateTime.now(),
              );
              await repository.upsertRecipe(stamped);
              importedForFeed++;
              addedTitles.add(stamped.title);
            } catch (_) {
              // Skip non-recipe blog posts (roundups, newsletters, etc.).
            }
          }
        } catch (e) {
          feedError = e.toString();
          errors[feed.name] = feedError;
        }

        await repository.upsertFeed(
          feed.copyWith(
            lastSyncedAt: DateTime.now(),
            importedCount: feed.importedCount + importedForFeed,
            lastError: feedError,
            clearError: feedError == null,
          ),
        );

        completed++;
      }
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }

    await repository.setMeta(
      'last_feed_auto_sync',
      DateTime.now().toIso8601String(),
    );

    return FeedSyncReport(
      feedsChecked: feeds.length,
      recipesAdded: addedTitles.length,
      addedTitles: addedTitles,
      errors: errors,
    );
  }
}
