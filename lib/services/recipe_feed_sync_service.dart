import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../data/ingredient_catalog.dart';
import '../data/ingredient_micronutrients.dart';
import '../models/models.dart';
import 'recipe_repository.dart';
import 'recipe_url_importer.dart';
import 'resilient_http_client.dart';
import 'smart_ingredient_service.dart';
import 'tag_normalizer.dart';

class FeedSyncReport {
  const FeedSyncReport({
    required this.feedsChecked,
    required this.recipesAdded,
    required this.totalRecipesNow,
    required this.addedTitles,
    required this.errors,
    this.wasCancelled = false,
  });

  final int feedsChecked;
  final int recipesAdded;
  final int totalRecipesNow;
  final List<String> addedTitles;
  final Map<String, String> errors;
  final bool wasCancelled;
}

class FeedSyncProgress {
  const FeedSyncProgress({
    required this.feedName,
    required this.completedFeeds,
    required this.totalFeeds,
    required this.recipesAddedSoFar,
    required this.totalRecipesNow,
    required this.targetRecipes,
  });

  final String feedName;
  final int completedFeeds;
  final int totalFeeds;
  final int recipesAddedSoFar;
  final int totalRecipesNow;
  final int targetRecipes;
}

/// Resilient HTTP session for long-running mobile syncs:
/// - Automatically rotates stale sockets if a SocketException/ClientException happens
///   (e.g., when switching apps or transitioning Wi-Fi <-> cellular)
/// - Retries transient socket/timeout errors once with short backoff
/// - Per-host circuit breaker skips dead/blocked domains after 2 consecutive failures
class _ResilientSyncHttp {
  _ResilientSyncHttp({http.Client? injectedClient})
      : _injectedClient = injectedClient,
        _client = injectedClient ?? createResilientHttpClient();

  final http.Client? _injectedClient;
  http.Client _client;
  final Map<String, int> _hostFailures = {};
  final Set<String> _trippedHosts = {};
  final Map<String, DateTime> _hostNextAllowed = {};

  http.Client get client => _client;
  bool get isLiveNetwork => _injectedClient == null;

  bool isHostTripped(Uri uri) => _trippedHosts.contains(uri.host.toLowerCase());

  void recordHostSuccess(Uri uri) {
    final host = uri.host.toLowerCase();
    _hostFailures.remove(host);
  }

  void recordHostFailure(Uri uri, {bool hardBlock = false}) {
    final host = uri.host.toLowerCase();
    final next = (_hostFailures[host] ?? 0) + (hardBlock ? 3 : 1);
    _hostFailures[host] = next;
    if (next >= 3) {
      _trippedHosts.add(host);
    }
  }

  Future<void> _paceHost(Uri uri) async {
    if (!isLiveNetwork) return;
    final host = uri.host.toLowerCase();
    final nextAllowed = _hostNextAllowed[host];
    final now = DateTime.now();
    if (nextAllowed != null && nextAllowed.isAfter(now)) {
      await Future<void>.delayed(nextAllowed.difference(now));
    }
    _hostNextAllowed[host] =
        DateTime.now().add(const Duration(milliseconds: 220));
  }

  void _rotateClientIfOwned() {
    if (_injectedClient != null) return;
    try {
      _client.close();
    } catch (_) {}
    _client = createResilientHttpClient();
  }

  Future<http.Response> getWithRetry(
    Uri uri, {
    required Map<String, String> headers,
    Duration timeout = const Duration(seconds: 12),
    int maxAttempts = 2,
  }) async {
    if (isHostTripped(uri)) {
      throw const _HostSkippedException('Temporarily unavailable');
    }

    Object? lastError;
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      await _paceHost(uri);
      try {
        final response = await _client
            .get(uri, headers: headers)
            .timeout(timeout);
        if (response.statusCode == 429) {
          // Politely honor Retry-After (bounded to 4s) and retry instead of immediately failing.
          final retryAfterSec =
              int.tryParse(response.headers['retry-after'] ?? '') ?? 2;
          final waitMs = (retryAfterSec.clamp(1, 4)) * 1000;
          if (isLiveNetwork) {
            _hostNextAllowed[uri.host.toLowerCase()] =
                DateTime.now().add(Duration(milliseconds: waitMs));
          }
          if (attempt < maxAttempts) {
            if (isLiveNetwork) {
              await Future<void>.delayed(Duration(milliseconds: waitMs));
            }
            continue;
          }
          recordHostFailure(uri);
        } else if (response.statusCode == 403) {
          recordHostFailure(uri);
        } else if (response.statusCode >= 200 && response.statusCode < 300) {
          recordHostSuccess(uri);
        }
        return response;
      } catch (e) {
        lastError = e;
        final lower = e.toString().toLowerCase();
        final isDnsOrCert = lower.contains('failed host lookup') ||
            lower.contains('nodename nor servname') ||
            lower.contains('handshake');
        if (isDnsOrCert) {
          recordHostFailure(uri, hardBlock: true);
          break;
        }
        // Transient socket reset, connection closed, or timeout: rotate client & retry once
        _rotateClientIfOwned();
        if (attempt < maxAttempts) {
          await Future<void>.delayed(Duration(milliseconds: 500 * attempt));
          continue;
        }
        recordHostFailure(uri);
      }
    }
    throw lastError ?? Exception('Request failed');
  }

  void close() {
    if (_injectedClient == null) {
      try {
        _client.close();
      } catch (_) {}
    }
  }
}

class _HostSkippedException implements Exception {
  const _HostSkippedException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Multi-source dynamic recipe sync engine subscribed by default to 85 active
/// recipe sites and open databases.
class RecipeFeedSyncService {
  static const int defaultFirstSyncTarget = 10000;

  static const Map<String, String> _requestHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36',
    'Accept':
        'application/rss+xml, application/atom+xml, application/xml, text/xml, application/json, text/html;q=0.9, */*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9',
    'Cache-Control': 'no-cache',
  };

  /// Turns any low-level network/site issue into plain, everyday language with
  /// zero technical or coding jargon.
  static String friendlyError(Object error) {
    if (error is _HostSkippedException) return error.message;
    final lower = error.toString().toLowerCase();
    if (lower.contains('failed host lookup') ||
        lower.contains('nodename nor servname')) {
      return 'Offline — will try again later';
    }
    if (lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('connection reset') ||
        lower.contains('connection closed')) {
      return 'Connection interrupted — will try again';
    }
    if (lower.contains('timeoutexception') || lower.contains('timed out')) {
      return 'Took too long to respond';
    }
    return 'Temporarily unavailable';
  }

  /// 85 legitimate, active recipe RSS feeds & public recipe databases enabled by default.
  static const List<RecipeFeed> defaultFeeds = [
    // --- Major Publications & Open Recipe Databases (11) ---
    RecipeFeed(
      id: 'db_themealdb',
      name: 'TheMealDB Open Database',
      feedUrl: 'https://www.themealdb.com/api/json/v1/1/search.php?f=a',
      siteUrl: 'https://www.themealdb.com',
      sourceType: 'themealdb',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_nyt_food',
      name: 'NYT Food & Dining',
      feedUrl: 'https://rss.nytimes.com/services/xml/rss/nyt/DiningandWine.xml',
      siteUrl: 'https://cooking.nytimes.com',
      sourceType: 'rss',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'sitemap_nyt_cooking',
      name: 'NYT Cooking Recipes',
      feedUrl: 'https://cooking.nytimes.com/sitemap.xml',
      siteUrl: 'https://cooking.nytimes.com',
      sourceType: 'sitemap',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'sitemap_bbc_good_food',
      name: 'BBC Good Food Catalogue',
      feedUrl: 'https://www.bbcgoodfood.com/sitemap.xml',
      siteUrl: 'https://www.bbcgoodfood.com/recipes',
      sourceType: 'sitemap',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'sitemap_serious_eats',
      name: 'Serious Eats Recipes',
      feedUrl: 'https://www.seriouseats.com/sitemap.xml',
      siteUrl: 'https://www.seriouseats.com',
      sourceType: 'sitemap',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'sitemap_simply_recipes',
      name: 'Simply Recipes',
      feedUrl: 'https://www.simplyrecipes.com/sitemap.xml',
      siteUrl: 'https://www.simplyrecipes.com',
      sourceType: 'sitemap',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'sitemap_allrecipes',
      name: 'Allrecipes Database',
      feedUrl: 'https://www.allrecipes.com/sitemap.xml',
      siteUrl: 'https://www.allrecipes.com',
      sourceType: 'sitemap',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'sitemap_eatingwell',
      name: 'EatingWell Recipes',
      feedUrl: 'https://www.eatingwell.com/sitemap.xml',
      siteUrl: 'https://www.eatingwell.com',
      sourceType: 'sitemap',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_bon_appetit',
      name: 'Bon Appétit Recipes',
      feedUrl: 'https://www.bonappetit.com/feed/recipes-rss-feed/rss',
      siteUrl: 'https://www.bonappetit.com/recipes',
      sourceType: 'rss',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_epicurious',
      name: 'Epicurious',
      feedUrl: 'https://www.epicurious.com/feed/recipes-rss-feed/rss',
      siteUrl: 'https://www.epicurious.com',
      sourceType: 'rss',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),
    RecipeFeed(
      id: 'feed_food52',
      name: 'Food52 Recipes',
      feedUrl: 'https://food52.com/blog.rss',
      siteUrl: 'https://food52.com/recipes',
      sourceType: 'rss',
      category: 'Databases & Major',
      enabled: true,
      isBuiltIn: true,
    ),

    // --- Everyday & Home Cooking (22) ---
    RecipeFeed(id: 'feed_budget_bytes', name: 'Budget Bytes', feedUrl: 'https://www.budgetbytes.com/feed/', siteUrl: 'https://www.budgetbytes.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_recipetin_eats', name: 'RecipeTin Eats', feedUrl: 'https://www.recipetineats.com/feed/', siteUrl: 'https://www.recipetineats.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_smitten_kitchen', name: 'Smitten Kitchen', feedUrl: 'https://smittenkitchen.com/feed/', siteUrl: 'https://smittenkitchen.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_once_upon_a_chef', name: 'Once Upon a Chef', feedUrl: 'https://www.onceuponachef.com/feed/', siteUrl: 'https://www.onceuponachef.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_pinch_of_yum', name: 'Pinch of Yum', feedUrl: 'https://pinchofyum.com/feed/', siteUrl: 'https://pinchofyum.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_natashas_kitchen', name: "Natasha's Kitchen", feedUrl: 'https://natashaskitchen.com/feed/', siteUrl: 'https://natashaskitchen.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_spend_with_pennies', name: 'Spend With Pennies', feedUrl: 'https://www.spendwithpennies.com/feed/', siteUrl: 'https://www.spendwithpennies.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_damn_delicious', name: 'Damn Delicious', feedUrl: 'https://damndelicious.net/feed/', siteUrl: 'https://damndelicious.net', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_gimme_some_oven', name: 'Gimme Some Oven', feedUrl: 'https://www.gimmesomeoven.com/feed/', siteUrl: 'https://www.gimmesomeoven.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_half_baked_harvest', name: 'Half Baked Harvest', feedUrl: 'https://www.halfbakedharvest.com/feed/', siteUrl: 'https://www.halfbakedharvest.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_the_recipe_critic', name: 'The Recipe Critic', feedUrl: 'https://therecipecritic.com/feed/', siteUrl: 'https://therecipecritic.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_tastes_better', name: 'Tastes Better From Scratch', feedUrl: 'https://tastesbetterfromscratch.com/feed/', siteUrl: 'https://tastesbetterfromscratch.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_cafe_delites', name: 'Cafe Delites', feedUrl: 'https://cafedelites.com/feed/', siteUrl: 'https://cafedelites.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_carlsbad_cravings', name: 'Carlsbad Cravings', feedUrl: 'https://carlsbadcravings.com/feed/', siteUrl: 'https://carlsbadcravings.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_closet_cooking', name: 'Closet Cooking', feedUrl: 'https://www.closetcooking.com/feed/', siteUrl: 'https://www.closetcooking.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_two_peas', name: 'Two Peas & Their Pod', feedUrl: 'https://www.twopeasandtheirpod.com/feed/', siteUrl: 'https://www.twopeasandtheirpod.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_inspired_taste', name: 'Inspired Taste', feedUrl: 'https://www.inspiredtaste.net/feed/', siteUrl: 'https://www.inspiredtaste.net', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_alexandra_cooks', name: "Alexandra's Kitchen", feedUrl: 'https://alexandracooks.com/feed/', siteUrl: 'https://alexandracooks.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_whats_gaby_cooking', name: "What's Gaby Cooking", feedUrl: 'https://whatsgabycooking.com/feed/', siteUrl: 'https://whatsgabycooking.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_foodie_crush', name: 'FoodieCrush', feedUrl: 'https://www.foodiecrush.com/feed/', siteUrl: 'https://www.foodiecrush.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_modern_proper', name: 'The Modern Proper', feedUrl: 'https://themodernproper.com/feed/', siteUrl: 'https://themodernproper.com', category: 'Everyday', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_well_plated', name: 'Well Plated', feedUrl: 'https://www.wellplated.com/feed/', siteUrl: 'https://www.wellplated.com', category: 'Everyday', enabled: true, isBuiltIn: true),

    // --- Healthy, Macro-Friendly & Meal Prep (15) ---
    RecipeFeed(id: 'feed_skinnytaste', name: 'Skinnytaste', feedUrl: 'https://www.skinnytaste.com/feed/', siteUrl: 'https://www.skinnytaste.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_downshiftology', name: 'Downshiftology', feedUrl: 'https://downshiftology.com/feed/', siteUrl: 'https://downshiftology.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_ambitious_kitchen', name: 'Ambitious Kitchen', feedUrl: 'https://www.ambitiouskitchen.com/feed/', siteUrl: 'https://www.ambitiouskitchen.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_eating_bird_food', name: 'Eating Bird Food', feedUrl: 'https://www.eatingbirdfood.com/feed/', siteUrl: 'https://www.eatingbirdfood.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_fit_foodie_finds', name: 'Fit Foodie Finds', feedUrl: 'https://fitfoodiefinds.com/feed/', siteUrl: 'https://fitfoodiefinds.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_healthy_fitness_meals', name: 'Healthy Fitness Meals', feedUrl: 'https://healthyfitnessmeals.com/feed/', siteUrl: 'https://healthyfitnessmeals.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_clean_and_delicious', name: 'Clean & Delicious', feedUrl: 'https://cleananddelicious.com/feed/', siteUrl: 'https://cleananddelicious.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_defined_dish', name: 'The Defined Dish', feedUrl: 'https://thedefineddish.com/feed/', siteUrl: 'https://thedefineddish.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_lexis_clean_kitchen', name: "Lexi's Clean Kitchen", feedUrl: 'https://lexiscleankitchen.com/feed/', siteUrl: 'https://lexiscleankitchen.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_nom_nom_paleo', name: 'Nom Nom Paleo', feedUrl: 'https://nomnompaleo.com/feed/', siteUrl: 'https://nomnompaleo.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_paleomg', name: 'PaleOMG', feedUrl: 'https://paleomg.com/feed/', siteUrl: 'https://paleomg.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_recipe_runner', name: 'Recipe Runner', feedUrl: 'https://reciperunner.com/feed/', siteUrl: 'https://reciperunner.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_gimme_delicious', name: 'Gimme Delicious', feedUrl: 'https://gimmedelicious.com/feed/', siteUrl: 'https://gimmedelicious.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_kalyns_kitchen', name: "Kalyn's Kitchen", feedUrl: 'https://kalynskitchen.com/feed/', siteUrl: 'https://kalynskitchen.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_iowa_girl_eats', name: 'Iowa Girl Eats', feedUrl: 'https://iowagirleats.com/feed/', siteUrl: 'https://iowagirleats.com', category: 'Healthy & Macro', enabled: true, isBuiltIn: true),

    // --- Plant-Based & Vegetarian (12) ---
    RecipeFeed(id: 'feed_cookie_and_kate', name: 'Cookie and Kate', feedUrl: 'https://cookieandkate.com/feed/', siteUrl: 'https://cookieandkate.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_minimalist_baker', name: 'Minimalist Baker', feedUrl: 'https://minimalistbaker.com/feed/', siteUrl: 'https://minimalistbaker.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_love_and_lemons', name: 'Love and Lemons', feedUrl: 'https://www.loveandlemons.com/feed/', siteUrl: 'https://www.loveandlemons.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_rainbow_plant_life', name: 'Rainbow Plant Life', feedUrl: 'https://rainbowplantlife.com/feed/', siteUrl: 'https://rainbowplantlife.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_pick_up_limes', name: 'Pick Up Limes', feedUrl: 'https://www.pickuplimes.com/sitemap.xml', siteUrl: 'https://www.pickuplimes.com', sourceType: 'sitemap', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_vegan_richa', name: 'Vegan Richa', feedUrl: 'https://www.veganricha.com/feed/', siteUrl: 'https://www.veganricha.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_oh_she_glows', name: 'Oh She Glows', feedUrl: 'https://ohsheglows.com/feed/', siteUrl: 'https://ohsheglows.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_nora_cooks', name: 'Nora Cooks', feedUrl: 'https://www.noracooks.com/feed/', siteUrl: 'https://www.noracooks.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_a_couple_cooks', name: 'A Couple Cooks', feedUrl: 'https://www.acouplecooks.com/feed/', siteUrl: 'https://www.acouplecooks.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_detoxinista', name: 'Detoxinista', feedUrl: 'https://detoxinista.com/feed/', siteUrl: 'https://detoxinista.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_making_thyme', name: 'Making Thyme for Health', feedUrl: 'https://www.makingthymeforhealth.com/feed/', siteUrl: 'https://www.makingthymeforhealth.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_connoisseurus_veg', name: 'Connoisseurus Veg', feedUrl: 'https://www.connoisseurusveg.com/feed/', siteUrl: 'https://www.connoisseurusveg.com', category: 'Plant-Based', enabled: true, isBuiltIn: true),

    // --- Global Cuisines (16) ---
    RecipeFeed(id: 'feed_woks_of_life', name: 'The Woks of Life', feedUrl: 'https://thewoksoflife.com/feed/', siteUrl: 'https://thewoksoflife.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_just_one_cookbook', name: 'Just One Cookbook', feedUrl: 'https://www.justonecookbook.com/feed/', siteUrl: 'https://www.justonecookbook.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_maangchi', name: 'Maangchi', feedUrl: 'https://www.maangchi.com/feed/', siteUrl: 'https://www.maangchi.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_hot_thai_kitchen', name: 'Hot Thai Kitchen', feedUrl: 'https://hot-thai-kitchen.com/feed/', siteUrl: 'https://hot-thai-kitchen.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_omnivores_cookbook', name: "Omnivore's Cookbook", feedUrl: 'https://omnivorescookbook.com/feed/', siteUrl: 'https://omnivorescookbook.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_tiffy_cooks', name: 'Tiffy Cooks', feedUrl: 'https://tiffycooks.com/feed/', siteUrl: 'https://tiffycooks.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_mediterranean_dish', name: 'The Mediterranean Dish', feedUrl: 'https://www.themediterraneandish.com/feed/', siteUrl: 'https://www.themediterraneandish.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_feel_good_foodie', name: 'Feel Good Foodie', feedUrl: 'https://feelgoodfoodie.net/feed/', siteUrl: 'https://feelgoodfoodie.net', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_swasthis_recipes', name: "Swasthi's Recipes", feedUrl: 'https://www.indianhealthyrecipes.com/feed/', siteUrl: 'https://www.indianhealthyrecipes.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_veg_recipes_india', name: 'Veg Recipes of India', feedUrl: 'https://www.vegrecipesofindia.com/feed/', siteUrl: 'https://www.vegrecipesofindia.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_ministry_of_curry', name: 'Ministry of Curry', feedUrl: 'https://ministryofcurry.com/feed/', siteUrl: 'https://ministryofcurry.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_isabel_eats', name: 'Isabel Eats', feedUrl: 'https://www.isabeleats.com/feed/', siteUrl: 'https://www.isabeleats.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_pati_jinich', name: 'Pati Jinich', feedUrl: 'https://patijinich.com/feed/', siteUrl: 'https://patijinich.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_my_colombian', name: 'My Colombian Recipes', feedUrl: 'https://www.mycolombianrecipes.com/feed/', siteUrl: 'https://www.mycolombianrecipes.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_sip_and_feast', name: 'Sip and Feast', feedUrl: 'https://www.sipandfeast.com/feed/', siteUrl: 'https://www.sipandfeast.com', category: 'Global', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_david_lebovitz', name: 'David Lebovitz', feedUrl: 'https://www.davidlebovitz.com/feed/', siteUrl: 'https://www.davidlebovitz.com', category: 'Global', enabled: true, isBuiltIn: true),

    // --- Baking, Bread & Comfort Classics (9) ---
    RecipeFeed(id: 'feed_sallys_baking', name: "Sally's Baking Addiction", feedUrl: 'https://sallysbakingaddiction.com/feed/', siteUrl: 'https://sallysbakingaddiction.com', category: 'Baking & Bread', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_king_arthur', name: 'King Arthur Baking', feedUrl: 'https://www.kingarthurbaking.com/blog/rss.xml', siteUrl: 'https://www.kingarthurbaking.com/recipes', category: 'Baking & Bread', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_preppy_kitchen', name: 'Preppy Kitchen', feedUrl: 'https://preppykitchen.com/feed/', siteUrl: 'https://preppykitchen.com', category: 'Baking & Bread', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_sugar_spun_run', name: 'Sugar Spun Run', feedUrl: 'https://sugarspunrun.com/feed/', siteUrl: 'https://sugarspunrun.com', category: 'Baking & Bread', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_handle_the_heat', name: 'Handle the Heat', feedUrl: 'https://handletheheat.com/feed/', siteUrl: 'https://handletheheat.com', category: 'Baking & Bread', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_joy_food_sunshine', name: 'JoyFoodSunshine', feedUrl: 'https://joyfoodsunshine.com/feed/', siteUrl: 'https://joyfoodsunshine.com', category: 'Baking & Bread', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_clever_carrot', name: 'The Clever Carrot', feedUrl: 'https://www.theclevercarrot.com/feed/', siteUrl: 'https://www.theclevercarrot.com', category: 'Baking & Bread', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_southern_bite', name: 'Southern Bite', feedUrl: 'https://southernbite.com/feed/', siteUrl: 'https://southernbite.com', category: 'Baking & Bread', enabled: true, isBuiltIn: true),
    RecipeFeed(id: 'feed_joy_the_baker', name: 'Joy the Baker', feedUrl: 'https://joythebaker.com/feed/', siteUrl: 'https://joythebaker.com', category: 'Baking & Bread', enabled: true, isBuiltIn: true),
  ];

  /// Pure RSS 2.0, Atom, and XML Sitemap (`<urlset>` / `<sitemapindex>`) link extractor.
  static List<String> extractFeedLinks(String xmlContent, {int maxLinks = 200}) {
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

    // 1. RSS 2.0: <channel><item><link>
    for (final item in doc.findAllElements('item')) {
      addCandidate(item.getElement('link')?.innerText);
      if (links.length >= maxLinks) return links;
    }

    // 2. Atom: <feed><entry><link rel="alternate" href="..."/>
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

    // 3. XML Sitemap: <urlset><url><loc>
    if (links.isEmpty) {
      for (final urlNode in doc.findAllElements('url')) {
        addCandidate(urlNode.getElement('loc')?.innerText);
        if (links.length >= maxLinks) return links;
      }
    }

    return links;
  }

  /// Extracts child sitemap URLs from a `<sitemapindex>`, prioritizing recipe/post sitemaps.
  static List<String> extractChildSitemaps(String xmlContent, {int maxSitemaps = 6}) {
    final doc = XmlDocument.parse(xmlContent);
    final all = <String>[];
    for (final node in doc.findAllElements('sitemap')) {
      final loc = node.getElement('loc')?.innerText.trim();
      if (loc != null && (loc.startsWith('http://') || loc.startsWith('https://'))) {
        all.add(loc);
      }
    }
    all.sort((a, b) {
      int rank(String u) {
        final l = u.toLowerCase();
        if (l.contains('recipe')) return 0;
        if (l.contains('post')) return 1;
        return 2;
      }

      return rank(a).compareTo(rank(b));
    });
    return all.take(maxSitemaps).toList();
  }

  /// Converts a TheMealDB JSON meal object into a Stew Pot [Recipe] with USDA-estimated macros.
  static Recipe? parseTheMealDbMeal(Map<String, dynamic> meal) {
    final idMeal = meal['idMeal']?.toString();
    final title = meal['strMeal']?.toString().trim();
    if (idMeal == null || title == null || title.isEmpty) return null;

    final ingredients = <RecipeIngredient>[];
    for (int i = 1; i <= 20; i++) {
      final rawIng = meal['strIngredient$i']?.toString().trim() ?? '';
      if (rawIng.isEmpty) continue;
      final rawMeasure = meal['strMeasure$i']?.toString().trim() ?? '';
      final key = IngredientCatalog.matchIngredientKey(rawIng);
      if (key.isNotEmpty && IngredientCatalog.findByKey(key) == null) {
        SmartIngredientService.registerSmartUnknown(
          rawName: rawIng,
          keyOverride: key,
        );
      }
      final parsedQty = _parseLeadingQty(rawMeasure);
      final unit = rawMeasure
          .replaceFirst(RegExp(r'^[\d./\s]+'), '')
          .trim()
          .split(' ')
          .first;
      ingredients.add(
        RecipeIngredient(
          ingredientKey: key,
          name: rawIng,
          quantity: parsedQty,
          unit: unit.length <= 10 ? unit : '',
        ),
      );
    }

    final rawInstructions = meal['strInstructions']?.toString() ?? '';
    final stepLines = rawInstructions
        .split(RegExp(r'\r?\n+'))
        .map((s) => s.trim())
        .where((s) => s.length > 6)
        .toList();
    final steps = stepLines.isEmpty
        ? const [
            CookingStep(
              stepNumber: 1,
              title: 'Prepare & Cook',
              instruction: 'Follow source instructions for full method.',
            ),
          ]
        : List<CookingStep>.generate(
            stepLines.length.clamp(1, 10),
            (i) => CookingStep(
              stepNumber: i + 1,
              title: 'Step ${i + 1}',
              instruction: stepLines[i],
            ),
          );

    final category = meal['strCategory']?.toString() ?? '';
    final area = meal['strArea']?.toString() ?? '';
    final slots = _mapTheMealDbSlots(category);
    final sourceUrl = (meal['strSource']?.toString().trim().isNotEmpty ?? false)
        ? meal['strSource'].toString().trim()
        : 'https://www.themealdb.com/meal/$idMeal';
    final imageUrl = meal['strMealThumb']?.toString().trim();

    // TheMealDB omits nutrition facts, so calculate totals from ingredients.
    final nutrition = HealthConnectNutrientEnricher.calculateFromIngredients(
      ingredients,
      servings: 2,
    );

    return Recipe(
      id: 'tmdb_$idMeal',
      title: title,
      description: [
        if (area.isNotEmpty) '$area cuisine',
        if (category.isNotEmpty) category,
        'from TheMealDB Open Recipe Database.',
      ].join(' • '),
      mealSlots: slots,
      servings: 2,
      prepMinutes: 12,
      cookMinutes: 22,
      ingredients: ingredients,
      requiredEquipmentIds: const ['skillet', 'knife_board'],
      steps: steps,
      nutritionPerServing: nutrition,
      sourceName: 'TheMealDB',
      sourceUrl: sourceUrl,
      imageUrl: (imageUrl != null && imageUrl.startsWith('http')) ? imageUrl : null,
      tags: TagNormalizer.normalizeTags(
        [
          if (meal['strTags'] != null) meal['strTags'].toString(),
          if (area.isNotEmpty) area,
          if (category.isNotEmpty) category,
        ],
        title: title,
        category: category,
        cuisine: area,
        totalMinutes: 34,
      ),
      isUserCreated: false,
      useCalculatedNutrition: true,
      createdAt: DateTime.now(),
    );
  }

  /// Syncs enabled recipe sources in priority order (0-recipe and oldest-synced
  /// sources first), using polite per-host concurrency, automatic moved-address
  /// recovery, and batched commits so progress is never lost.
  static Future<FeedSyncReport> syncEnabledFeeds({
    required RecipeRepository repository,
    int maxNewPerFeed = 120,
    bool deepSync = true,
    int targetTotalRecipes = defaultFirstSyncTarget,
    int concurrency = 2,
    http.Client? client,
    bool Function()? isCancelled,
    void Function(FeedSyncProgress)? onProgress,
    Future<void> Function()? onBatchCommitted,
  }) async {
    final feeds = (await repository.getFeeds())
        .where((f) => f.enabled)
        .toList();
    // Prioritize sources with 0 imported recipes or oldest sync time so every
    // enabled source gets a fair turn even if an earlier run stopped midway.
    feeds.sort((a, b) {
      final aZero = a.importedCount == 0 ? 0 : 1;
      final bZero = b.importedCount == 0 ? 0 : 1;
      if (aZero != bZero) return aZero.compareTo(bZero);
      final aTime = a.lastSyncedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.lastSyncedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aTime.compareTo(bTime);
    });
    int totalNow = await repository.countRecipes();

    if (feeds.isEmpty) {
      return FeedSyncReport(
        feedsChecked: 0,
        recipesAdded: 0,
        totalRecipesNow: totalNow,
        addedTitles: const [],
        errors: const {},
      );
    }

    final session = _ResilientSyncHttp(injectedClient: client);
    final addedTitles = <String>[];
    final errors = <String, String>{};
    int completedFeeds = 0;
    bool cancelled = false;

    final effectivePerFeedLimit = deepSync ? maxNewPerFeed : maxNewPerFeed.clamp(1, 20);

    try {
      for (final feed in feeds) {
        if (isCancelled?.call() == true) {
          cancelled = true;
          break;
        }
        if (deepSync && totalNow >= targetTotalRecipes) {
          break;
        }

        onProgress?.call(
          FeedSyncProgress(
            feedName: feed.name,
            completedFeeds: completedFeeds,
            totalFeeds: feeds.length,
            recipesAddedSoFar: addedTitles.length,
            totalRecipesNow: totalNow,
            targetRecipes: targetTotalRecipes,
          ),
        );

        int importedForFeed = 0;
        String? feedError;
        String effectiveFeedUrl = feed.feedUrl;
        String effectiveSourceType = feed.sourceType;

        try {
          if (feed.sourceType == 'themealdb') {
            final added = await _syncTheMealDb(
              repository: repository,
              session: session,
              isCancelled: isCancelled,
            );
            importedForFeed = added.length;
            addedTitles.addAll(added);
            totalNow = await repository.countRecipes();
            if (importedForFeed > 0) {
              await onBatchCommitted?.call();
            }
          } else {
            final discovery = await _discoverUrlsForFeed(
              feed: feed,
              session: session,
              deepSync: deepSync,
              maxCandidates: effectivePerFeedLimit * 2,
              isCancelled: isCancelled,
            );
            effectiveFeedUrl = discovery.resolvedFeedUrl;
            effectiveSourceType = discovery.resolvedSourceType;
            final candidateLinks = discovery.urls;

            final existing = await repository.existingSourceUrls(candidateLinks);
            final unseen = candidateLinks
                .where((u) => !existing.contains(u))
                .take(effectivePerFeedLimit * 2)
                .toList();

            final pendingBatch = <Recipe>[];
            int cursor = 0;
            bool flushing = false;

            Future<void> flushBatch() async {
              if (pendingBatch.isEmpty || flushing) return;
              flushing = true;
              try {
                final toCommit = List<Recipe>.from(pendingBatch);
                pendingBatch.clear();
                await repository.upsertRecipesBatch(toCommit);
                totalNow = await repository.countRecipes();
                await onBatchCommitted?.call();
                onProgress?.call(
                  FeedSyncProgress(
                    feedName: feed.name,
                    completedFeeds: completedFeeds,
                    totalFeeds: feeds.length,
                    recipesAddedSoFar: addedTitles.length,
                    totalRecipesNow: totalNow,
                    targetRecipes: targetTotalRecipes,
                  ),
                );
              } finally {
                flushing = false;
              }
            }

            Future<void> worker() async {
              while (true) {
                if (isCancelled?.call() == true) {
                  cancelled = true;
                  return;
                }
                if (importedForFeed >= effectivePerFeedLimit) return;
                if (deepSync &&
                    totalNow + pendingBatch.length >= targetTotalRecipes) {
                  return;
                }
                if (cursor >= unseen.length) return;
                final articleUrl = unseen[cursor++];
                final uri = Uri.tryParse(articleUrl);
                if (uri == null || session.isHostTripped(uri)) continue;

                try {
                  final res = await session.getWithRetry(
                    uri,
                    headers: const {
                      'User-Agent':
                          'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36',
                      'Accept':
                          'text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8',
                      'Accept-Language': 'en-US,en;q=0.9',
                    },
                    timeout: const Duration(seconds: 12),
                    maxAttempts: 2,
                  );
                  if (res.statusCode < 200 || res.statusCode >= 300) continue;
                  final recipe = RecipeUrlImporter.parseHtml(
                    res.body,
                    articleUrl,
                  );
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
                    tags: TagNormalizer.normalizeTags(
                      [...recipe.tags, feed.category],
                      title: recipe.title,
                      totalMinutes: recipe.totalMinutes,
                    ),
                    isUserCreated: false,
                    useCalculatedNutrition: recipe.useCalculatedNutrition,
                    createdAt: DateTime.now(),
                  );
                  pendingBatch.add(stamped);
                  importedForFeed++;
                  addedTitles.add(stamped.title);
                  if (pendingBatch.length >= 10) {
                    await flushBatch();
                  }
                } catch (_) {
                  // Skip non-recipe posts, paywalled pages, or transient host errors cleanly.
                }
              }
            }

            final workerCount =
                concurrency.clamp(1, unseen.isEmpty ? 1 : unseen.length);
            await Future.wait(List.generate(workerCount, (_) => worker()));
            await flushBatch();
          }
        } catch (e) {
          feedError = friendlyError(e);
          errors[feed.name] = feedError;
        }

        try {
          await repository.upsertFeed(
            feed.copyWith(
              feedUrl: effectiveFeedUrl,
              sourceType: effectiveSourceType,
              lastSyncedAt: DateTime.now(),
              importedCount: feed.importedCount + importedForFeed,
              lastError: feedError,
              clearError: feedError == null,
            ),
          );
        } catch (_) {}

        completedFeeds++;
      }
    } finally {
      session.close();
    }

    await repository.setMeta(
      'last_feed_auto_sync',
      DateTime.now().toIso8601String(),
    );
    totalNow = await repository.countRecipes();

    return FeedSyncReport(
      feedsChecked: completedFeeds,
      recipesAdded: addedTitles.length,
      totalRecipesNow: totalNow,
      addedTitles: addedTitles,
      errors: errors,
      wasCancelled: cancelled,
    );
  }

  static Future<List<String>> _syncTheMealDb({
    required RecipeRepository repository,
    required _ResilientSyncHttp session,
    bool Function()? isCancelled,
  }) async {
    const letters = 'abcdefghijklmnopqrstuvwxyz';
    final collected = <Recipe>[];

    for (int i = 0; i < letters.length; i += 3) {
      if (isCancelled?.call() == true) break;
      final chunk = letters.substring(i, (i + 3).clamp(0, letters.length));
      await Future.wait(
        chunk.split('').map((letter) async {
          try {
            final res = await session.getWithRetry(
              Uri.parse(
                'https://www.themealdb.com/api/json/v1/1/search.php?f=$letter',
              ),
              headers: _requestHeaders,
              timeout: const Duration(seconds: 10),
              maxAttempts: 2,
            );
            if (res.statusCode != 200) return;
            final decoded = jsonDecode(res.body) as Map<String, dynamic>;
            final meals = decoded['meals'] as List<dynamic>?;
            if (meals == null) return;
            for (final raw in meals) {
              if (raw is Map<String, dynamic>) {
                final parsed = parseTheMealDbMeal(raw);
                if (parsed != null) collected.add(parsed);
              }
            }
          } catch (_) {}
        }),
      );
    }

    if (collected.isEmpty) return [];
    final existingUrls = await repository.existingSourceUrls(
      collected.map((r) => r.sourceUrl ?? '').where((u) => u.isNotEmpty),
    );
    final fresh = collected
        .where((r) => r.sourceUrl == null || !existingUrls.contains(r.sourceUrl))
        .toList();
    if (fresh.isNotEmpty) {
      await repository.upsertRecipesBatch(fresh);
    }
    return fresh.map((r) => r.title).toList();
  }

  static Future<_FeedDiscoveryResult> _discoverUrlsForFeed({
    required RecipeFeed feed,
    required _ResilientSyncHttp session,
    required bool deepSync,
    required int maxCandidates,
    bool Function()? isCancelled,
  }) async {
    final discovered = <String>[];
    final seen = <String>{};

    void addAllFiltered(Iterable<String> urls, {bool requireRecipePath = false}) {
      for (final u in urls) {
        if (discovered.length >= maxCandidates) break;
        if (requireRecipePath) {
          final lower = u.toLowerCase();
          if (!lower.contains('/recipe')) continue;
        }
        if (seen.add(u)) discovered.add(u);
      }
    }

    String resolvedFeedUrl = feed.feedUrl;
    String resolvedSourceType = feed.sourceType;
    http.Response? firstRes;

    try {
      final res = await session.getWithRetry(
        Uri.parse(feed.feedUrl),
        headers: _requestHeaders,
        timeout: const Duration(seconds: 12),
        maxAttempts: 2,
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        firstRes = res;
      }
    } catch (_) {
      // Fall through to alternate feed discovery if live network.
    }

    // Automatic moved-address recovery on 404/403: check common alternate
    // feed/sitemap paths or HTML <link rel="alternate"> from the site homepage.
    if (firstRes == null && session.isLiveNetwork && feed.siteUrl.isNotEmpty) {
      final siteUri = Uri.tryParse(feed.siteUrl);
      if (siteUri != null && !session.isHostTripped(siteUri)) {
        final origin = '${siteUri.scheme}://${siteUri.host}';
        final fallbacks = <(String, String)>[
          ('$origin/feed/', 'rss'),
          ('$origin/recipes/feed/', 'rss'),
          ('$origin/rss.xml', 'rss'),
          ('$origin/sitemap_index.xml', 'sitemap'),
          ('$origin/sitemap.xml', 'sitemap'),
        ].where((c) => c.$1 != feed.feedUrl).toList();

        for (final candidate in fallbacks) {
          if (isCancelled?.call() == true) break;
          try {
            final alt = await session.getWithRetry(
              Uri.parse(candidate.$1),
              headers: _requestHeaders,
              timeout: const Duration(seconds: 9),
              maxAttempts: 1,
            );
            if (alt.statusCode >= 200 &&
                alt.statusCode < 300 &&
                (alt.body.contains('<rss') ||
                    alt.body.contains('<feed') ||
                    alt.body.contains('<urlset') ||
                    alt.body.contains('<sitemapindex'))) {
              firstRes = alt;
              resolvedFeedUrl = candidate.$1;
              resolvedSourceType = candidate.$2;
              break;
            }
          } catch (_) {}
        }

        // Last resort: inspect homepage <link rel="alternate" type="application/rss+xml">
        if (firstRes == null && isCancelled?.call() != true) {
          try {
            final home = await session.getWithRetry(
              siteUri,
              headers: _requestHeaders,
              timeout: const Duration(seconds: 9),
              maxAttempts: 1,
            );
            if (home.statusCode >= 200 && home.statusCode < 300) {
              final linkMatch = RegExp(
                r'''<link[^>]+type=["']application/(?:rss|atom)\+xml["'][^>]+href=["']([^"']+)["']''',
                caseSensitive: false,
              ).firstMatch(home.body);
              final rawHref = linkMatch?.group(1)?.trim();
              if (rawHref != null && rawHref.isNotEmpty) {
                final resolvedUri = siteUri.resolve(rawHref);
                final alt = await session.getWithRetry(
                  resolvedUri,
                  headers: _requestHeaders,
                  timeout: const Duration(seconds: 9),
                  maxAttempts: 1,
                );
                if (alt.statusCode >= 200 && alt.statusCode < 300) {
                  firstRes = alt;
                  resolvedFeedUrl = resolvedUri.toString();
                  resolvedSourceType = 'rss';
                }
              }
            }
          } catch (_) {}
        }
      }
    }

    if (firstRes == null) {
      throw const _HostSkippedException('Temporarily unavailable');
    }

    if (resolvedSourceType == 'sitemap') {
      final requireRecipePath = resolvedFeedUrl.contains('bbcgoodfood') ||
          resolvedFeedUrl.contains('nytimes') ||
          resolvedFeedUrl.contains('allrecipes') ||
          resolvedFeedUrl.contains('pickuplimes');
      final childSitemaps = extractChildSitemaps(
        firstRes.body,
        maxSitemaps: deepSync ? 4 : 1,
      );
      if (childSitemaps.isNotEmpty) {
        for (final childUrl in childSitemaps) {
          if (isCancelled?.call() == true || discovered.length >= maxCandidates) {
            break;
          }
          try {
            final childRes = await session.getWithRetry(
              Uri.parse(childUrl),
              headers: _requestHeaders,
              timeout: const Duration(seconds: 10),
              maxAttempts: 2,
            );
            if (childRes.statusCode == 200) {
              addAllFiltered(
                extractFeedLinks(childRes.body, maxLinks: maxCandidates),
                requireRecipePath: requireRecipePath,
              );
            }
          } catch (_) {}
        }
      } else {
        addAllFiltered(
          extractFeedLinks(firstRes.body, maxLinks: maxCandidates),
          requireRecipePath: requireRecipePath,
        );
      }
      return _FeedDiscoveryResult(
        urls: discovered,
        resolvedFeedUrl: resolvedFeedUrl,
        resolvedSourceType: resolvedSourceType,
      );
    }

    // RSS / Atom feed page 1
    addAllFiltered(extractFeedLinks(firstRes.body, maxLinks: maxCandidates));

    // Paginate WordPress feeds (?paged=2..8) to steadily grow the library.
    if (deepSync && resolvedFeedUrl.contains('/feed')) {
      for (int page = 2; page <= 8; page++) {
        if (isCancelled?.call() == true || discovered.length >= maxCandidates) {
          break;
        }
        final sep = resolvedFeedUrl.contains('?') ? '&' : '?';
        final pagedUrl = '$resolvedFeedUrl${sep}paged=$page';
        try {
          final res = await session.getWithRetry(
            Uri.parse(pagedUrl),
            headers: _requestHeaders,
            timeout: const Duration(seconds: 9),
            maxAttempts: 2,
          );
          if (res.statusCode != 200) break;
          final pageLinks = extractFeedLinks(res.body, maxLinks: 40);
          if (pageLinks.isEmpty) break;
          final before = discovered.length;
          addAllFiltered(pageLinks);
          if (discovered.length == before) break;
        } catch (_) {
          break;
        }
      }
    }

    return _FeedDiscoveryResult(
      urls: discovered,
      resolvedFeedUrl: resolvedFeedUrl,
      resolvedSourceType: resolvedSourceType,
    );
  }

  static double _parseLeadingQty(String raw) {
    final m = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(raw);
    return m != null ? (double.tryParse(m.group(1)!) ?? 1.0) : 1.0;
  }

  static List<MealSlot> _mapTheMealDbSlots(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('breakfast')) return [MealSlot.breakfast];
    if (lower.contains('dessert') || lower.contains('desert')) {
      return [MealSlot.dessert];
    }
    if (lower.contains('starter') || lower.contains('side')) {
      return [MealSlot.snack];
    }
    return [MealSlot.lunch, MealSlot.dinner];
  }
}

class _FeedDiscoveryResult {
  const _FeedDiscoveryResult({
    required this.urls,
    required this.resolvedFeedUrl,
    required this.resolvedSourceType,
  });

  final List<String> urls;
  final String resolvedFeedUrl;
  final String resolvedSourceType;
}
