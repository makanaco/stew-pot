import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';

/// Modal sheet for managing dynamic RSS/Atom food-blog recipe feeds
/// that automatically import newly published online Schema.org recipes.
class RecipeFeedsSheet extends StatefulWidget {
  const RecipeFeedsSheet({super.key, required this.controller});

  final StewPotController controller;

  static Future<void> show(BuildContext context, StewPotController controller) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RecipeFeedsSheet(controller: controller),
    );
  }

  @override
  State<RecipeFeedsSheet> createState() => _RecipeFeedsSheetState();
}

class _RecipeFeedsSheetState extends State<RecipeFeedsSheet> {
  final _nameCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  String? _addError;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAddFeed() async {
    try {
      await widget.controller.addCustomFeed(_nameCtrl.text, _urlCtrl.text);
      _nameCtrl.clear();
      _urlCtrl.clear();
      setState(() => _addError = null);
    } catch (e) {
      setState(() => _addError = e.toString());
    }
  }

  Future<void> _handleSyncNow() async {
    final report = await widget.controller.syncRecipeFeeds(maxNewPerFeed: 3);
    if (!mounted) return;
    final msg = report.recipesAdded > 0
        ? 'Imported ${report.recipesAdded} new recipe${report.recipesAdded == 1 ? '' : 's'} from ${report.feedsChecked} feeds!'
        : (report.errors.isEmpty
            ? 'Checked ${report.feedsChecked} feeds — your library is already up to date.'
            : 'Checked ${report.feedsChecked} feeds (${report.errors.length} could not be reached).');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final progress = ctrl.feedSyncProgress;

        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.84,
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
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dynamic Recipe Feeds',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Auto-discover newly published Schema.org recipes',
                            style: TextStyle(
                              fontSize: 12.5,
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
                        '${ctrl.totalRecipeCount} recipes',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: StewPotColors.sage,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Auto-check feeds for new recipes',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            ctrl.lastFeedAutoSync == null
                                ? 'Not synced yet • Stored in indexed SQLite FTS5'
                                : 'Last synced ${DateFormat('MMM d • h:mm a').format(ctrl.lastFeedAutoSync!)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          value: ctrl.autoSyncFeeds,
                          onChanged: (v) => ctrl.setAutoSyncFeeds(v),
                        ),
                        if (ctrl.isSyncingFeeds && progress != null) ...[
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: progress.totalFeeds > 0
                                ? progress.completedFeeds / progress.totalFeeds
                                : null,
                            color: StewPotColors.terracotta,
                            backgroundColor: StewPotColors.terracottaSoft,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Checking ${progress.feedName} (${progress.completedFeeds + 1}/${progress.totalFeeds}) • ${progress.recipesAddedSoFar} added',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: StewPotColors.terracottaDeep,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed:
                                ctrl.isSyncingFeeds ? null : _handleSyncNow,
                            icon: ctrl.isSyncingFeeds
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.rss_feed_rounded, size: 18),
                            label: Text(
                              ctrl.isSyncingFeeds
                                  ? 'Syncing Feeds...'
                                  : 'Check Enabled Feeds Now',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Publisher Feeds',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: ListView(
                    children: [
                      for (final feed in ctrl.feeds)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              feed.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              feed.lastError != null
                                  ? 'Sync note: ${feed.lastError}'
                                  : '${feed.importedCount} imported • ${feed.feedUrl}',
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
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 19,
                                    ),
                                  ),
                                Switch.adaptive(
                                  value: feed.enabled,
                                  onChanged: (_) =>
                                      ctrl.toggleFeedEnabled(feed.id),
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
                                'Add Custom Recipe Blog RSS / Atom Feed',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _nameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Blog Name (optional)',
                                  hintText: 'e.g., RecipeTin Eats',
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _urlCtrl,
                                keyboardType: TextInputType.url,
                                decoration: const InputDecoration(
                                  labelText: 'RSS / Atom Feed URL *',
                                  hintText: 'https://example.com/feed/',
                                ),
                              ),
                              if (_addError != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _addError!,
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
}
