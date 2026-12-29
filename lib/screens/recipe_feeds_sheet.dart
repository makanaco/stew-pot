import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../services/recipe_feed_sync_service.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';

/// Unified modal combining:
/// 1. Dynamic Online Recipe Feeds & Databases (85+ active RSS feeds, NYT Cooking,
///    BBC Good Food, TheMealDB, Serious Eats, Allrecipes, plus custom RSS feeds)
///    with Quick Sync & 10,000+ Deep Catalog Sync.
/// 2. Direct single-recipe Web URL Importer (Schema.org JSON-LD + primary photo).
class RecipeFeedsSheet extends StatefulWidget {
  const RecipeFeedsSheet({
    super.key,
    required this.controller,
    this.initialTab = 0,
  });

  final StewPotController controller;
  final int initialTab;

  static Future<void> show(
    BuildContext context,
    StewPotController controller, {
    int initialTab = 0,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RecipeFeedsSheet(
        controller: controller,
        initialTab: initialTab,
      ),
    );
  }

  @override
  State<RecipeFeedsSheet> createState() => _RecipeFeedsSheetState();
}

class _RecipeFeedsSheetState extends State<RecipeFeedsSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Feeds tab state
  final _feedSearchCtrl = TextEditingController();
  final _customNameCtrl = TextEditingController();
  final _customUrlCtrl = TextEditingController();
  String _feedSearch = '';
  String? _selectedCategory;
  String? _addFeedError;

  // Import URL tab state
  final _recipeUrlCtrl = TextEditingController();
  bool _importingUrl = false;
  String? _importUrlError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _feedSearchCtrl.dispose();
    _customNameCtrl.dispose();
    _customUrlCtrl.dispose();
    _recipeUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAddFeed() async {
    try {
      await widget.controller.addCustomFeed(
        _customNameCtrl.text,
        _customUrlCtrl.text,
      );
      _customNameCtrl.clear();
      _customUrlCtrl.clear();
      setState(() => _addFeedError = null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subscribed to custom recipe feed!')),
        );
      }
    } catch (e) {
      setState(() => _addFeedError = e.toString());
    }
  }

  Future<void> _handleSync({required bool deepSync}) async {
    final report = await widget.controller.syncRecipeFeeds(
      deepSync: deepSync,
      maxNewPerFeed: deepSync ? 180 : 4,
      targetTotalRecipes: RecipeFeedSyncService.defaultFirstSyncTarget,
    );
    if (!mounted) return;
    final msg = report.wasCancelled
        ? 'Sync paused — added ${report.recipesAdded} recipes (${report.totalRecipesNow} total).'
        : report.recipesAdded > 0
            ? 'Added ${report.recipesAdded} new recipes (${report.totalRecipesNow} total in library)!'
            : 'Checked ${report.feedsChecked} sources — library up to date (${report.totalRecipesNow} total).';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _handleImportSingleUrl() async {
    final raw = _recipeUrlCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() => _importUrlError = 'Please enter a recipe URL.');
      return;
    }
    setState(() {
      _importingUrl = true;
      _importUrlError = null;
    });
    try {
      final recipe = await widget.controller.importRecipeFromUrl(raw);
      if (!mounted) return;
      _recipeUrlCtrl.clear();
      setState(() => _importingUrl = false);
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported & saved "${recipe.title}"!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importingUrl = false;
        _importUrlError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final enabledCount = ctrl.feeds.where((f) => f.enabled).length;

        return Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 14,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.86,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: StewPotColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Import & Recipe Feeds',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'SQLite FTS5 library • Schema.org & open databases',
                            style: TextStyle(
                              fontSize: 12,
                              color: StewPotColors.mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: StewPotColors.sageSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${NumberFormat.decimalPattern().format(ctrl.totalRecipeCount)} recipes',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: StewPotColors.sage,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TabBar(
                  controller: _tabController,
                  labelColor: StewPotColors.terracottaDeep,
                  unselectedLabelColor: StewPotColors.mutedInk,
                  indicatorColor: StewPotColors.terracotta,
                  tabs: [
                    Tab(text: 'Feeds & Databases ($enabledCount/${ctrl.feeds.length})'),
                    const Tab(text: 'Import Recipe URL'),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildFeedsTab(ctrl),
                      _buildImportUrlTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFeedsTab(StewPotController ctrl) {
    final progress = ctrl.feedSyncProgress;
    final categories = ctrl.feeds.map((f) => f.category).toSet().toList();

    final filteredFeeds = ctrl.feeds.where((f) {
      if (_selectedCategory != null && f.category != _selectedCategory) {
        return false;
      }
      if (_feedSearch.isNotEmpty) {
        final q = _feedSearch.toLowerCase();
        return f.name.toLowerCase().contains(q) ||
            f.category.toLowerCase().contains(q) ||
            f.feedUrl.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return ListView(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Auto-grow library from active feeds',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    ctrl.lastFeedAutoSync == null
                        ? 'Targets 10,000+ recipes on first sync (resumable)'
                        : 'Last synced ${DateFormat('MMM d • h:mm a').format(ctrl.lastFeedAutoSync!)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  value: ctrl.autoSyncFeeds,
                  onChanged: (v) => ctrl.setAutoSyncFeeds(v),
                ),
                if (ctrl.isSyncingFeeds && progress != null) ...[
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: progress.targetRecipes > 0
                        ? (progress.totalRecipesNow / progress.targetRecipes)
                            .clamp(0.02, 1.0)
                        : null,
                    color: StewPotColors.terracotta,
                    backgroundColor: StewPotColors.terracottaSoft,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Syncing ${progress.feedName} (${progress.completedFeeds + 1}/${progress.totalFeeds}) • ${NumberFormat.decimalPattern().format(progress.totalRecipesNow)} / ${NumberFormat.decimalPattern().format(progress.targetRecipes)} recipes',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: StewPotColors.terracottaDeep,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                if (ctrl.isSyncingFeeds)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => ctrl.cancelFeedSync(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: StewPotColors.danger,
                        side: const BorderSide(color: StewPotColors.danger),
                      ),
                      icon: const Icon(Icons.pause_circle_outline, size: 18),
                      label: const Text('Pause Sync (Progress Saved)'),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _handleSync(deepSync: false),
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: const Text('Quick Sync'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _handleSync(deepSync: true),
                          icon: const Icon(Icons.cloud_download_outlined,
                              size: 17),
                          label: const Text('Deep Sync (10K)'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _feedSearchCtrl,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            hintText: 'Filter ${ctrl.feeds.length} feeds (NYT, BBC Good Food, etc.)...',
            suffixIcon: _feedSearch.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () {
                      _feedSearchCtrl.clear();
                      setState(() => _feedSearch = '');
                    },
                  )
                : null,
          ),
          onChanged: (v) => setState(() => _feedSearch = v.trim()),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: Text('All (${ctrl.feeds.length})'),
                selected: _selectedCategory == null,
                onSelected: (_) => setState(() => _selectedCategory = null),
              ),
              for (final cat in categories) ...[
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(cat),
                  selected: _selectedCategory == cat,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final feed in filteredFeeds)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              dense: true,
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      feed.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: feed.sourceType == 'rss'
                          ? StewPotColors.cream
                          : StewPotColors.sageSoft,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      feed.sourceType == 'themealdb'
                          ? 'DB API'
                          : feed.sourceType == 'sitemap'
                              ? 'CATALOG'
                              : 'RSS',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: feed.sourceType == 'rss'
                            ? StewPotColors.mutedInk
                            : StewPotColors.sage,
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Text(
                feed.lastError != null
                    ? 'Note: ${feed.lastError}'
                    : '${feed.category} • ${feed.importedCount} imported',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: feed.lastError != null
                      ? StewPotColors.danger
                      : StewPotColors.mutedInk,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!feed.isBuiltIn)
                    IconButton(
                      tooltip: 'Remove custom feed',
                      onPressed: () => ctrl.deleteFeed(feed.id),
                      icon: const Icon(Icons.delete_outline, size: 18),
                    ),
                  Switch.adaptive(
                    value: feed.enabled,
                    onChanged: (_) => ctrl.toggleFeedEnabled(feed.id),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Add Custom Recipe Blog RSS / Atom / Sitemap',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _customNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Source Name (optional)',
                    hintText: 'e.g., RecipeTin Eats',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _customUrlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'RSS / Atom Feed URL *',
                    hintText: 'https://example.com/feed/',
                  ),
                ),
                if (_addFeedError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _addFeedError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: StewPotColors.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _handleAddFeed,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Subscribe to Feed'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _buildImportUrlTab() {
    return ListView(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Import a Recipe from Any Website',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Paste any recipe page URL (NYT Cooking, BBC Good Food, Serious Eats, food blogs, etc.). Stew Pot extracts the primary photo, ingredients, basic cooking steps, nutrition (with USDA fallback), and keeps a direct link back to the original site.',
                  style: TextStyle(
                    fontSize: 13,
                    color: StewPotColors.mutedInk,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _recipeUrlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.link_rounded),
                    labelText: 'Recipe Page URL',
                    hintText: 'https://www.bbcgoodfood.com/recipes/...',
                  ),
                ),
                if (_importUrlError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _importUrlError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: StewPotColors.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _importingUrl ? null : _handleImportSingleUrl,
                    icon: _importingUrl
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      _importingUrl ? 'Importing Recipe...' : 'Import Recipe',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
