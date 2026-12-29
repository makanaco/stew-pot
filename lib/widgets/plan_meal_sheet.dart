import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import 'recipe_hero_image.dart';

/// Bottom sheet to schedule any recipe onto a date within the next 2 weeks (14 days)
/// and a chosen meal slot (Breakfast, Lunch, Dinner, Snacks).
class PlanMealSheet extends StatefulWidget {
  const PlanMealSheet({
    super.key,
    required this.controller,
    required this.recipe,
    this.initialDate,
    this.initialSlot,
  });

  final StewPotController controller;
  final Recipe recipe;
  final DateTime? initialDate;
  final MealSlot? initialSlot;

  static Future<PlannedMeal?> show(
    BuildContext context, {
    required StewPotController controller,
    required Recipe recipe,
    DateTime? initialDate,
    MealSlot? initialSlot,
  }) {
    return showModalBottomSheet<PlannedMeal>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PlanMealSheet(
        controller: controller,
        recipe: recipe,
        initialDate: initialDate,
        initialSlot: initialSlot,
      ),
    );
  }

  @override
  State<PlanMealSheet> createState() => _PlanMealSheetState();
}

class _PlanMealSheetState extends State<PlanMealSheet> {
  late DateTime _selectedDate;
  late MealSlot _selectedSlot;
  double _servings = 1.0;

  @override
  void initState() {
    super.initState();
    final dates = widget.controller.plannerDates;
    if (widget.initialDate != null) {
      final d = widget.initialDate!;
      _selectedDate = DateTime(d.year, d.month, d.day);
      if (_selectedDate.isBefore(dates.first) ||
          _selectedDate.isAfter(dates.last)) {
        _selectedDate = dates.first;
      }
    } else {
      _selectedDate = dates.first;
    }
    _selectedSlot = widget.initialSlot ??
        (widget.recipe.mealSlots.isNotEmpty
            ? widget.recipe.mealSlots.first
            : MealSlot.dinner);
  }

  @override
  Widget build(BuildContext context) {
    final dates = widget.controller.plannerDates;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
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
          Row(
            children: [
              RecipeHeroImage(
                imageUrl: widget.recipe.imageUrl,
                width: 56,
                height: 56,
                borderRadius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Plan Meal (Next 2 Weeks)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: StewPotColors.terracottaDeep,
                      ),
                    ),
                    Text(
                      widget.recipe.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Choose Day (up to 14 days ahead)',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 70,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: dates.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final day = dates[index];
                final isSelected = day.year == _selectedDate.year &&
                    day.month == _selectedDate.month &&
                    day.day == _selectedDate.day;
                final dayLabel = index == 0
                    ? 'Today'
                    : index == 1
                        ? 'Tmrw'
                        : DateFormat.E().format(day);

                return InkWell(
                  onTap: () => setState(() => _selectedDate = day),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 62,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? StewPotColors.terracotta
                          : StewPotColors.cardSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? StewPotColors.terracotta
                            : StewPotColors.border,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          dayLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.9)
                                : StewPotColors.mutedInk,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DateFormat.MMMd().format(day),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: isSelected
                                ? Colors.white
                                : StewPotColors.charcoal,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Meal Slot',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: MealSlot.values.map((slot) {
              return ChoiceChip(
                label: Text(slot.label),
                selected: _selectedSlot == slot,
                onSelected: (_) => setState(() => _selectedSlot = slot),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          const Text(
            'Servings',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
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
              selected: {_servings},
              onSelectionChanged: (s) => setState(() => _servings = s.first),
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () async {
                final planned = await widget.controller.scheduleMeal(
                  recipeId: widget.recipe.id,
                  date: _selectedDate,
                  slot: _selectedSlot,
                  servings: _servings,
                );
                if (context.mounted) Navigator.of(context).pop(planned);
              },
              icon: const Icon(Icons.event_available_rounded, size: 19),
              label: Text(
                'Plan for ${DateFormat.MMMd().format(_selectedDate)} • ${_selectedSlot.label}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
