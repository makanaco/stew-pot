import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme/stew_pot_theme.dart';

class MacroDashboardCard extends StatelessWidget {
  const MacroDashboardCard({
    super.key,
    required this.consumed,
    required this.targets,
    required this.onEditTargets,
  });

  final NutritionInfo consumed;
  final DailyMacroTargets targets;
  final VoidCallback onEditTargets;

  @override
  Widget build(BuildContext context) {
    final calProgress = targets.calories <= 0
        ? 0.0
        : (consumed.calories / targets.calories).clamp(0.0, 1.0);
    final remainingCals = (targets.calories - consumed.calories).round();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Today\'s Macros',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: StewPotColors.charcoal,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: onEditTargets,
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: const Text('Targets'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: StewPotColors.terracottaDeep,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 90,
                        height: 90,
                        child: CircularProgressIndicator(
                          value: calProgress,
                          strokeWidth: 9,
                          strokeCap: StrokeCap.round,
                          backgroundColor: StewPotColors.terracottaSoft,
                          valueColor: const AlwaysStoppedAnimation(
                            StewPotColors.terracotta,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${consumed.calories.round()}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: StewPotColors.charcoal,
                            ),
                          ),
                          Text(
                            'of ${targets.calories.round()}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: StewPotColors.mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    children: [
                      _MacroBar(
                        label: 'Protein',
                        current: consumed.proteinGrams,
                        target: targets.proteinGrams,
                        unit: 'g',
                        color: StewPotColors.terracotta,
                      ),
                      const SizedBox(height: 10),
                      _MacroBar(
                        label: 'Carbs',
                        current: consumed.carbsGrams,
                        target: targets.carbsGrams,
                        unit: 'g',
                        color: StewPotColors.saffron,
                      ),
                      const SizedBox(height: 10),
                      _MacroBar(
                        label: 'Fat',
                        current: consumed.fatGrams,
                        target: targets.fatGrams,
                        unit: 'g',
                        color: StewPotColors.sage,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: StewPotColors.cream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    remainingCals >= 0
                        ? '$remainingCals kcal remaining'
                        : '${remainingCals.abs()} kcal over goal',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: StewPotColors.charcoal,
                    ),
                  ),
                  Text(
                    'Fiber ${consumed.fiberGrams.round()}g • Na ${consumed.sodiumMg.round()}mg',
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
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.label,
    required this.current,
    required this.target,
    required this.unit,
    required this.color,
  });

  final String label;
  final double current;
  final double target;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pct = target <= 0 ? 0.0 : (current / target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: StewPotColors.charcoal,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${current.round()}/${target.round()}$unit',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: StewPotColors.mutedInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 7,
            backgroundColor: color.withValues(alpha: 0.16),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}
