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

        final statusLabel = switch (availability) {
          HealthConnectAvailability.available => hasFull
              ? 'Connected (Full Read & Write Nutrition)'
              : hasWrite
                  ? 'Connected (Write Only — Grant Read for 2-Way Sync)'
                  : 'Available — Permission Needed',
          HealthConnectAvailability.updateRequired =>
            'Health Connect Update Required',
          HealthConnectAvailability.unavailable =>
            'Health Connect Not Installed',
          HealthConnectAvailability.unsupportedPlatform =>
            'Android Device Required for Health Connect',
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
                  'Health Connect & Macro Goals',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: StewPotColors.charcoal,
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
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
                                  const Text(
                                    'Health Connect Food Sync',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    statusLabel,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: StewPotColors.mutedInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: StewPotColors.sageSoft.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.sync_rounded,
                                size: 18,
                                color: StewPotColors.sage,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Two-Way Nutrition Sync: Stew Pot sends complete meal nutrition (calories, macros, fiber, sugar, fats, sodium, cholesterol, vitamins & minerals), removes deleted meals from Health Connect automatically, and can read food logs back into your daily macro totals.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    color: StewPotColors.charcoal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Auto-sync logged & deleted meals',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          value: ctrl.autoSyncHealthConnect,
                          onChanged: (v) => ctrl.setAutoSyncHealthConnect(v),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            if (availability ==
                                    HealthConnectAvailability.available &&
                                !hasFull)
                              FilledButton.icon(
                                onPressed: _requestingPermission
                                    ? null
                                    : () async {
                                        setState(
                                            () => _requestingPermission = true);
                                        await ctrl
                                            .requestHealthConnectWritePermission();
                                        if (mounted) {
                                          setState(() =>
                                              _requestingPermission = false);
                                        }
                                      },
                                icon: const Icon(Icons.sync_rounded, size: 18),
                                label: Text(
                                  _requestingPermission
                                      ? 'Requesting...'
                                      : 'Grant Read & Write Nutrition',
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
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        imported > 0
                                            ? 'Synced $imported meal(s) from Health Connect.'
                                            : 'Meal history is already up to date with Health Connect.',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.download_rounded,
                                    size: 18),
                                label: const Text('Pull from Health Connect'),
                              ),
                            if (availability ==
                                    HealthConnectAvailability.available ||
                                availability ==
                                    HealthConnectAvailability.updateRequired)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    ctrl.openHealthConnectSettings(),
                                icon: const Icon(Icons.settings_outlined,
                                    size: 18),
                                label: const Text('Health Connect Settings'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: StewPotColors.terracottaSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.rss_feed_rounded,
                        color: StewPotColors.terracottaDeep,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'Dynamic Recipe Feeds & Library',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    subtitle: Text(
                      '${ctrl.totalRecipeCount} recipes in SQLite FTS5 • ${ctrl.feeds.where((f) => f.enabled).length} feeds active',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      RecipeFeedsSheet.show(context, ctrl);
                    },
                  ),
                ),
                const SizedBox(height: 18),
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
              ],
            ),
          ),
        );
      },
    );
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
