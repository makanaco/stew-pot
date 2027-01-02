import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../services/health_connect_service.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import 'recipe_feeds_sheet.dart';

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({super.key, required this.controller});

  final StewPotController controller;

  static Future<void> show(BuildContext context, StewPotController controller) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SettingsSheet(controller: controller),
    );
  }

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  late final TextEditingController _calCtrl;
  late final TextEditingController _proCtrl;
  late final TextEditingController _carbCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _fiberCtrl;
  late final TextEditingController _sodiumCtrl;
  bool _requestingPermission = false;

  @override
  void initState() {
    super.initState();
    final t = widget.controller.targets;
    _calCtrl = TextEditingController(text: t.calories.round().toString());
    _proCtrl = TextEditingController(text: t.proteinGrams.round().toString());
    _carbCtrl = TextEditingController(text: t.carbsGrams.round().toString());
    _fatCtrl = TextEditingController(text: t.fatGrams.round().toString());
    _fiberCtrl = TextEditingController(text: t.fiberGrams.round().toString());
    _sodiumCtrl = TextEditingController(text: t.sodiumMg.round().toString());
  }

  @override
  void dispose() {
    _calCtrl.dispose();
    _proCtrl.dispose();
    _carbCtrl.dispose();
    _fatCtrl.dispose();
    _fiberCtrl.dispose();
    _sodiumCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveTargets() async {
    double parse(TextEditingController c, double fallback) =>
        double.tryParse(c.text.trim()) ?? fallback;
    final t = widget.controller.targets;
    await widget.controller.updateMacroTargets(
      DailyMacroTargets(
        calories: parse(_calCtrl, t.calories),
        proteinGrams: parse(_proCtrl, t.proteinGrams),
        carbsGrams: parse(_carbCtrl, t.carbsGrams),
        fatGrams: parse(_fatCtrl, t.fatGrams),
        fiberGrams: parse(_fiberCtrl, t.fiberGrams),
        sodiumMg: parse(_sodiumCtrl, t.sodiumMg),
      ),
    );
    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Daily macro targets updated.')),
      );
    }
  }

  void _showDietaryPreferencesSheet(BuildContext context) {
    final ctrl = widget.controller;
    String search = '';
    final searchCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => AnimatedBuilder(
        animation: ctrl,
        builder: (context, _) => StatefulBuilder(
          builder: (context, setModalState) {
            final active = ctrl.dietaryPreferences;
            return Padding(
              padding: EdgeInsets.only(
                left: 18,
                right: 18,
                top: 14,
                bottom: MediaQuery.of(context).viewInsets.bottom + 18,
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
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Dietary Preferences',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (active.isNotEmpty)
                          TextButton(
                            onPressed: () => ctrl.clearDietaryPreferences(),
                            child: const Text('Clear'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: searchCtrl,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Search diets, allergies, or religious rules...',
                        suffixIcon: search.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  searchCtrl.clear();
                                  setModalState(() => search = '');
                                },
                              )
                            : null,
                      ),
                      onChanged: (v) => setModalState(() => search = v.trim()),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final group in DietaryPreferenceGroup.values) ...[
                            Builder(
                              builder: (context) {
                                final items = DietaryPreference.values
                                    .where((p) => p.group == group)
                                    .where((p) {
                                  if (search.isEmpty) return true;
                                  final q = search.toLowerCase();
                                  return p.label.toLowerCase().contains(q) ||
                                      p.description.toLowerCase().contains(q);
                                }).toList();
                                if (items.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 8,
                                        bottom: 6,
                                      ),
                                      child: Text(
                                        group.label,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: StewPotColors.terracottaDeep,
                                        ),
                                      ),
                                    ),
                                    for (final pref in items)
                                      Card(
                                        margin:
                                            const EdgeInsets.only(bottom: 8),
                                        child: CheckboxListTile(
                                          dense: true,
                                          value: active.contains(pref),
                                          activeColor: StewPotColors.terracotta,
                                          onChanged: (_) =>
                                              ctrl.toggleDietaryPreference(pref),
                                          title: Text(
                                            pref.label,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          subtitle: Text(
                                            pref.description,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: StewPotColors.mutedInk,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        child: Text(
                          active.isEmpty
                              ? 'Done'
                              : 'Apply (${active.length} active)',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final availability = ctrl.healthAvailability;
        final hasWrite = ctrl.hasHealthWritePermission;
        final hasRead = ctrl.hasHealthReadPermission;
        final hasFull = ctrl.hasFullHealthPermissions;
        final activeDiets = ctrl.dietaryPreferences;
        final formattedRecipes =
            NumberFormat.decimalPattern().format(ctrl.totalRecipeCount);

        final statusLabel = switch (availability) {
          HealthConnectAvailability.available => hasFull
              ? 'Connected (Read & Write)'
              : hasWrite
                  ? 'Write only — grant read for 2-way sync'
                  : 'Permission needed',
          HealthConnectAvailability.updateRequired => 'Update required',
          HealthConnectAvailability.unavailable => 'Not installed',
          HealthConnectAvailability.unsupportedPlatform => 'Android only',
        };

        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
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
                const SizedBox(height: 16),
                const Text(
                  'Settings',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: StewPotColors.charcoal,
                  ),
                ),
                const SizedBox(height: 14),

                // 1. Dietary Preferences Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: StewPotColors.terracottaSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.spa_outlined,
                                color: StewPotColors.terracottaDeep,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Dietary Preferences',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    activeDiets.isEmpty
                                        ? 'No dietary restrictions set'
                                        : '${activeDiets.length} active • substitutions enabled',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: StewPotColors.mutedInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonal(
                              onPressed: () =>
                                  _showDietaryPreferencesSheet(context),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('Edit'),
                            ),
                          ],
                        ),
                        if (activeDiets.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: activeDiets
                                .map(
                                  (pref) => InputChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      pref.label,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    onDeleted: () =>
                                        ctrl.toggleDietaryPreference(pref),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Exclusive Import & Recipe Feeds Entry Point
                Card(
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: StewPotColors.saffronSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ctrl.isSyncingFeeds
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: StewPotColors.terracottaDeep,
                              ),
                            )
                          : const Icon(
                              Icons.sync_rounded,
                              color: StewPotColors.terracottaDeep,
                              size: 20,
                            ),
                    ),
                    title: const Text(
                      'Recipe Sync & Import',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    subtitle: Text(
                      ctrl.isSyncingFeeds
                          ? 'Syncing recipe database ($formattedRecipes recipes)'
                          : ctrl.lastFeedAutoSync != null
                              ? '$formattedRecipes recipes • Last sync ${DateFormat('MMM d').format(ctrl.lastFeedAutoSync!)}${ctrl.lastSyncWasPartial ? ' (partial)' : ''}'
                              : '$formattedRecipes recipes • Sync, Link, or Scan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      RecipeFeedsSheet.show(context, ctrl);
                    },
                  ),
                ),
                const SizedBox(height: 12),

                // 2b. Optional Offline Recipe Catalog (Android user choice; Lightweight by default)
                if (!kIsWeb) ...[
                  Builder(
                    builder: (context) {
                      final isOffline = ctrl.offlineCatalogEnabled;
                      final isDownloading = ctrl.isDownloadingOfflineCatalog;
                      final progress = ctrl.offlineCatalogProgress;
                      final stats = ctrl.remoteCatalogStats;
                      final localFmt = NumberFormat.decimalPattern()
                          .format(ctrl.localRecipeCount);
                      final sizeMb = stats != null &&
                              stats.totalShardSizeBytes > 0
                          ? (stats.totalShardSizeBytes / (1024 * 1024))
                              .toStringAsFixed(1)
                          : null;

                      final statusSubtitle = isDownloading
                          ? (progress != null && progress.totalParts > 0
                              ? 'Downloading part ${progress.completedParts} of ${progress.totalParts}...'
                              : 'Preparing offline recipe catalog...')
                          : isOffline
                              ? '$localFmt recipes saved on device for offline use'
                              : sizeMb != null
                                  ? 'Lightweight mode • Download full catalog (~$sizeMb MB) for offline search'
                                  : 'Lightweight mode • Search online, or download full catalog for offline use';

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: isOffline
                                          ? StewPotColors.sageSoft
                                          : StewPotColors.terracottaSoft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      isOffline
                                          ? Icons.offline_pin_rounded
                                          : Icons.cloud_download_outlined,
                                      color: isOffline
                                          ? StewPotColors.sage
                                          : StewPotColors.terracottaDeep,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Offline Recipe Catalog',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14.5,
                                          ),
                                        ),
                                        Text(
                                          statusSubtitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: StewPotColors.mutedInk,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (isDownloading) ...[
                                const SizedBox(height: 10),
                                LinearProgressIndicator(
                                  value: progress != null &&
                                          progress.totalParts > 0
                                      ? progress.fraction
                                      : null,
                                  minHeight: 6,
                                  borderRadius: BorderRadius.circular(4),
                                  color: StewPotColors.terracotta,
                                  backgroundColor: StewPotColors.cream,
                                ),
                              ],
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (isDownloading)
                                    OutlinedButton.icon(
                                      onPressed:
                                          ctrl.cancelOfflineCatalogDownload,
                                      icon: const Icon(
                                        Icons.stop_circle_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Cancel'),
                                    )
                                  else if (!isOffline)
                                    FilledButton.icon(
                                      onPressed: () async {
                                        final messenger =
                                            ScaffoldMessenger.of(context);
                                        final res = await ctrl
                                            .downloadFullOfflineCatalog();
                                        if (!context.mounted) return;
                                        messenger.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              res.wasCancelled
                                                  ? 'Offline download paused.'
                                                  : res.succeeded
                                                      ? 'Full recipe catalog saved for offline use!'
                                                      : (res.error ??
                                                          'Could not download offline catalog.'),
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.download_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        sizeMb != null
                                            ? 'Download Full Catalog (~$sizeMb MB)'
                                            : 'Download Full Catalog',
                                      ),
                                    )
                                  else ...[
                                    FilledButton.tonalIcon(
                                      onPressed: () async {
                                        final messenger =
                                            ScaffoldMessenger.of(context);
                                        final res = await ctrl
                                            .downloadFullOfflineCatalog();
                                        if (!context.mounted) return;
                                        messenger.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              res.alreadyUpToDate
                                                  ? 'Offline catalog is up to date.'
                                                  : res.succeeded
                                                      ? 'Added ${res.recipesUpserted} new recipes offline.'
                                                      : (res.error ??
                                                          'Could not update offline catalog.'),
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.sync_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Check for Updates'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        final messenger =
                                            ScaffoldMessenger.of(context);
                                        await ctrl.removeOfflineCatalog();
                                        if (!context.mounted) return;
                                        messenger.showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Switched back to Lightweight Mode. Saved and planned recipes were kept.',
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Remove Offline Copy'),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                ],

                // 3. Clean & Concise Health Connect / Apple Health Card (mobile only)
                if (!kIsWeb) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: StewPotColors.sageSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.favorite_rounded,
                                  color: StewPotColors.sage,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      defaultTargetPlatform ==
                                              TargetPlatform.iOS
                                          ? 'Apple Health'
                                          : 'Health Connect',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      statusLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: StewPotColors.mutedInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: const Text(
                              'Auto-sync meals & deletions',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            value: ctrl.autoSyncHealthConnect,
                            onChanged: (v) => ctrl.setAutoSyncHealthConnect(v),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (availability ==
                                      HealthConnectAvailability.available &&
                                  !hasFull)
                                FilledButton.icon(
                                  onPressed: _requestingPermission
                                      ? null
                                      : () async {
                                          setState(() =>
                                              _requestingPermission = true);
                                          await ctrl
                                              .requestHealthConnectWritePermission();
                                          if (mounted) {
                                            setState(() =>
                                                _requestingPermission = false);
                                          }
                                        },
                                  icon:
                                      const Icon(Icons.sync_rounded, size: 17),
                                  label: Text(
                                    _requestingPermission
                                        ? 'Connecting...'
                                        : 'Connect',
                                  ),
                                ),
                              if (availability ==
                                      HealthConnectAvailability.available &&
                                  hasRead)
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final imported = await ctrl
                                        .syncMealsFromHealthConnect(days: 14);
                                    if (!context.mounted) return;
                                    final serviceLabel =
                                        defaultTargetPlatform ==
                                                TargetPlatform.iOS
                                            ? 'Apple Health'
                                            : 'Health Connect';
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          imported > 0
                                              ? 'Synced $imported meal(s) from $serviceLabel.'
                                              : 'Already up to date.',
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.download_rounded,
                                      size: 17),
                                  label: const Text('Pull Meals'),
                                ),
                              if (availability ==
                                      HealthConnectAvailability.available ||
                                  availability ==
                                      HealthConnectAvailability.updateRequired)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      ctrl.openHealthConnectSettings(),
                                  icon: const Icon(Icons.open_in_new_rounded,
                                      size: 16),
                                  label: const Text('Manage'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                // 4. Daily Macro Targets
                const Text(
                  'Daily Macro Targets',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: StewPotColors.charcoal,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _TargetField(
                        controller: _calCtrl,
                        label: 'Calories (kcal)',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TargetField(
                        controller: _proCtrl,
                        label: 'Protein (g)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _TargetField(
                        controller: _carbCtrl,
                        label: 'Carbs (g)',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TargetField(
                        controller: _fatCtrl,
                        label: 'Fat (g)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _TargetField(
                        controller: _fiberCtrl,
                        label: 'Fiber (g)',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TargetField(
                        controller: _sodiumCtrl,
                        label: 'Sodium (mg)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saveTargets,
                    child: const Text('Save Macro Targets'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final data = ctrl.exportLocalBackupJson();
                          await Clipboard.setData(ClipboardData(text: data));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Local backup copied to clipboard.',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_all_rounded, size: 17),
                        label: const Text(
                          'Copy Backup',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showRestoreBackupDialog(context),
                        icon: const Icon(Icons.restore_rounded, size: 17),
                        label: const Text(
                          'Restore Backup',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await ctrl.restartTutorial();
                    },
                    icon: const Icon(Icons.help_outline_rounded, size: 18),
                    label: const Text('Replay App Tour'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showRestoreBackupDialog(BuildContext context) async {
    final backupCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Restore Local Backup'),
        content: TextField(
          controller: backupCtrl,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText: 'Paste your previously copied Stew Pot backup...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                final count = await widget.controller
                    .importLocalBackupJson(backupCtrl.text);
                if (!dialogCtx.mounted) return;
                Navigator.of(dialogCtx).pop();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Restored $count item(s) from local backup.'),
                  ),
                );
              } catch (_) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Could not read that backup.'),
                  ),
                );
              }
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    backupCtrl.dispose();
  }
}

class _TargetField extends StatelessWidget {
  const _TargetField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
    );
  }
}
