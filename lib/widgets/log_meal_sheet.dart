import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../services/health_connect_service.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';

/// Modal collecting Portion & Meal Slot exclusively when logging a meal
/// (either via "Log Meal" or at the end of Cooking Mode).
class LogMealSheet extends StatefulWidget {
  const LogMealSheet({
    super.key,
    required this.controller,
    required this.recipe,
    required this.initialSlot,
    this.appliedSubstitutions = const {},
  });

  final StewPotController controller;
  final Recipe recipe;
  final MealSlot initialSlot;
  final Map<String, SubstitutionOption> appliedSubstitutions;

  static Future<HealthConnectWriteResult?> show(
    BuildContext context, {
    required StewPotController controller,
    required Recipe recipe,
    MealSlot? initialSlot,
    Map<String, SubstitutionOption> appliedSubstitutions = const {},
  }) {
    final resolvedSlot = initialSlot ?? _defaultSlot(recipe);
    return showModalBottomSheet<HealthConnectWriteResult?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => LogMealSheet(
        controller: controller,
        recipe: recipe,
        initialSlot: resolvedSlot,
        appliedSubstitutions: appliedSubstitutions,
      ),
    );
  }

  static MealSlot _defaultSlot(Recipe recipe) {
    final hour = DateTime.now().hour;
    final byTime = hour < 11
        ? MealSlot.breakfast
        : hour < 15
            ? MealSlot.lunch
            : hour < 21
                ? MealSlot.dinner
                : MealSlot.snack;
    if (recipe.mealSlots.contains(byTime)) return byTime;
    return recipe.mealSlots.isNotEmpty ? recipe.mealSlots.first : byTime;
  }

  @override
  State<LogMealSheet> createState() => _LogMealSheetState();
}

class _LogMealSheetState extends State<LogMealSheet> {
  late MealSlot _slot;
  double _portion = 1.0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _slot = widget.initialSlot;
  }

  NutritionInfo _effectiveNutrition() {
    var base = widget.recipe.nutritionPerServing;
    for (final sub in widget.appliedSubstitutions.values) {
      base = base.applyDelta(
        caloriesDelta: sub.caloriesDelta,
        proteinDelta: sub.proteinDelta,
        carbsDelta: sub.carbsDelta,
        fatDelta: sub.fatDelta,
      );
    }
    return base.scale(_portion);
  }

  Future<void> _confirmLog() async {
    setState(() => _saving = true);
    final result = await widget.controller.logMeal(
      recipe: widget.recipe,
      slot: _slot,
      servings: _portion,
      appliedSubstitutions: widget.appliedSubstitutions,
    );
    if (!mounted) return;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final nutrition = _effectiveNutrition();
    final hasNutrition = nutrition.calories > 0 || nutrition.proteinGrams > 0;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              const Text(
                'Portion & Meal Slot',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                widget.recipe.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: StewPotColors.mutedInk,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'How much did you eat?',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<double>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0.5, label: Text('0.5x')),
                    ButtonSegment(value: 1.0, label: Text('1x')),
                    ButtonSegment(value: 1.5, label: Text('1.5x')),
                    ButtonSegment(value: 2.0, label: Text('2x')),
                  ],
                  selected: {_portion},
                  onSelectionChanged: (s) =>
                      setState(() => _portion = s.first),
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Meal Slot',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final slot in MealSlot.values)
                    ChoiceChip(
                      label: Text(slot.label),
                      selected: _slot == slot,
                      onSelected: (_) => setState(() => _slot = slot),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: StewPotColors.cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: StewPotColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasNutrition
                          ? 'Nutrition to Log (${_portion}x serving)'
                          : 'Nutrition Not Published by Source',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: StewPotColors.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${nutrition.calories.round()} kcal  •  ${nutrition.proteinGrams.round()}g P  •  ${nutrition.carbsGrams.round()}g C  •  ${nutrition.fatGrams.round()}g F',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: StewPotColors.charcoal,
                      ),
                    ),
                    if (widget.appliedSubstitutions.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Includes ${widget.appliedSubstitutions.length} applied smart swap(s).',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: StewPotColors.terracottaDeep,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _confirmLog,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded,
                          size: 19),
                  label: Text(
                    _saving
                        ? 'Logging & Syncing...'
                        : 'Log to ${_slot.label}',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
