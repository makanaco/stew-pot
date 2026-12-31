import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';

/// Unified modal for managing online recipe sources and importing individual
/// recipe links, using clean everyday language with a single Sync button.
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

  // Sources tab state
  final _feedSearchCtrl = TextEditingController();
  final _customNameCtrl = TextEditingController();
  final _customUrlCtrl = TextEditingController();
  String _feedSearch = '';
  String? _selectedCategory;
  String? _addFeedError;

  // Import link tab state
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
          const SnackBar(content: Text('Added recipe source.')),
        );
      }
    } catch (_) {
      setState(() => _addFeedError = 'Please enter a valid website link.');
    }
  }

  Future<void> _handleSync() async {
    final report = await widget.controller.syncRecipeFeeds();
    if (!mounted) return;
    final msg = report.wasCancelled
        ? 'Sync paused — ${report.recipesAdded} new recipes saved.'
        : report.recipesAdded > 0
            ? 'Added ${report.recipesAdded} new recipes!'
            : 'All checked sources are up to date.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _handleImportSingleUrl() async {
    final raw = _recipeUrlCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() => _importUrlError = 'Please enter a recipe link.');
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
        SnackBar(content: Text('Imported "${recipe.title}"!')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _importingUrl = false;
        _importUrlError =
            'Could not find a recipe at that link. Please double-check the address.';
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
                    Expanded(
                      child: Text(
                        kIsWeb ? 'Recipe Library' : 'Recipe Sources & Import',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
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
                    Tab(
                      text: kIsWeb
                          ? 'Shared Library'
                          : 'Sources ($enabledCount/${ctrl.feeds.length})',
                    ),
                    const Tab(text: 'Import Link'),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildSourcesTab(ctrl),
                      _buildImportLinkTab(),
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

  Widget _buildSourcesTab(StewPotController ctrl) {
    final progress = ctrl.feedSyncProgress;
    final categories = ctrl.feeds.map((f) => f.category).toSet().toList();

    final filteredFeeds = ctrl.feeds.where((f) {
      if (_selectedCategory != null && f.category != _selectedCategory) {
        return false;
      }
      if (_feedSearch.isNotEmpty) {
        final q = _feedSearch.toLowerCase();
        return f.name.toLowerCase().contains(q) ||
            f.category.toLowerCase().contains(q);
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
                    'Auto-sync recipes on launch',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  subtitle: ctrl.lastFeedAutoSync == null
                      ? null
                      : Text(
                          'Last updated ${DateFormat('MMM d • h:mm a').format(ctrl.lastFeedAutoSync!)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                  value: ctrl.autoSyncFeeds,
                  onChanged: (v) => ctrl.setAutoSyncFeeds(v),
                ),
                if (ctrl.isSyncingFeeds && progress != null) ...[
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: progress.totalFeeds > 0
                        ? ((progress.completedFeeds + 1) / progress.totalFeeds)
                            .clamp(0.02, 1.0)
                        : null,
                    color: StewPotColors.terracotta,
                    backgroundColor: StewPotColors.terracottaSoft,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Updating ${progress.feedName} (${progress.completedFeeds + 1}/${progress.totalFeeds})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
                      label: const Text('Stop Sync'),
                    ),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _handleSync,
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('Sync Recipes'),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (kIsWeb) ...[
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.cloud_done_outlined,
                    size: 20,
                    color: StewPotColors.sage,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Stew Pot automatically syncs the shared recipe library when you open the site. Any recipes you create or edit stay saved privately in your browser.',
                      style: TextStyle(
                        fontSize: 13,
                        color: StewPotColors.mutedInk,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ] else ...[
          TextField(
            controller: _feedSearchCtrl,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              hintText: 'Search recipe sources...',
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
                  label: const Text('All'),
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
                title: Text(
                  feed.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  feed.lastError != null
                      ? feed.lastError!
                      : '${feed.category} • ${feed.importedCount} recipes',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: StewPotColors.mutedInk,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!feed.isBuiltIn)
                      IconButton(
                        tooltip: 'Remove source',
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
                    'Add a Recipe Source',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _customNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Name (optional)',
                      hintText: 'e.g., RecipeTin Eats',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _customUrlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Website Link *',
                      hintText: 'https://example.com',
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
                      label: const Text('Add Source'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  Widget _buildImportLinkTab() {
    return ListView(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Import a Recipe',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Paste a link to any online recipe to save its photo, ingredients, steps, and nutrition.',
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
                    labelText: 'Recipe Link',
                    hintText: 'https://...',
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
                      _importingUrl ? 'Importing...' : 'Import Recipe',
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
