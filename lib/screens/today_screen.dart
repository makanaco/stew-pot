import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/ingredient_picture.dart';
import '../widgets/macro_dashboard_card.dart';
import 'recipe_detail_screen.dart';
import 'settings_sheet.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.controller});

  final StewPotController controller;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  MealSlot _selectedSlot = _defaultSlotForTimeOfDay();

  static MealSlot _defaultSlotForTimeOfDay() {
    final hour = DateTime.now().hour;
    if (hour < 11) return MealSlot.breakfast;
    if (hour < 15) return MealSlot.lunch;
    if (hour < 21) return MealSlot.dinner;
    return MealSlot.snack;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final suggestionsBySlot = ctrl.dailySuggestions;
    final slotSuggestions = suggestionsBySlot[_selectedSlot] ?? [];
    final expiring = ctrl.expiringSoonPantryItems;
    final logs = ctrl.todayMealLogs;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        MacroDashboardCard(
          consumed: ctrl.consumedToday,
          targets: ctrl.targets,
          onEditTargets: () => SettingsSheet.show(context, ctrl),
        ),
        if (expiring.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: StewPotColors.saffronSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: StewPotColors.saffron.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.hourglass_bottom_rounded,
                  color: StewPotColors.terracottaDeep,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Use Soon in Your Pantry',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        expiring
                            .take(4)
                            .map((i) {
                              final d = i.daysUntilExpiration();
                              final tag = d < 0
                                  ? 'expired'
                                  : d == 0
                                      ? 'today'
                                      : '${d}d';
                              return '${i.name} ($tag)';
                            })
                            .join(' • '),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: StewPotColors.charcoal,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        const Text(
          'Suggested Meals for Today',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: StewPotColors.charcoal,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Ranked by your dated pantry, owned gear, smart swaps & remaining macros.',
          style: TextStyle(fontSize: 13, color: StewPotColors.mutedInk),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: MealSlot.values.map((slot) {
              final selected = _selectedSlot == slot;
              final count = (suggestionsBySlot[slot] ?? [])
                  .where((s) => s.isReadyToCook)
                  .length;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    count > 0 ? '${slot.label} ($count ready)' : slot.label,
                  ),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedSlot = slot),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (slotSuggestions.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'No recipes yet for this meal slot. Import or create one in Recipes!',
              ),
            ),
          )
        else
          for (final suggestion in slotSuggestions.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _MealSuggestionCard(
                controller: ctrl,
                suggestion: suggestion,
              ),
            ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Text(
              'Today\'s Logged Meals',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: StewPotColors.charcoal,
              ),
            ),
            const Spacer(),
            Text(
              '${logs.length} logged',
              style: const TextStyle(
                fontSize: 13,
                color: StewPotColors.mutedInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (logs.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: StewPotColors.terracottaSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.restaurant_menu_rounded,
                      color: StewPotColors.terracotta,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'No meals logged today yet. Pick a suggested meal above to cook or log, and optionally send nutrition to Health Connect.',
                      style: TextStyle(
                        fontSize: 13,
                        color: StewPotColors.mutedInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          for (final entry in logs)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _MealLogTile(controller: ctrl, entry: entry),
            ),
      ],
    );
  }
}

class _MealSuggestionCard extends StatelessWidget {
  const _MealSuggestionCard({
    required this.controller,
    required this.suggestion,
  });

  final StewPotController controller;
  final MealSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final recipe = suggestion.recipe;
    final n = recipe.nutritionPerServing;
    final isReady = suggestion.isReadyToCook;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RecipeDetailScreen(
                controller: controller,
                recipe: recipe,
                initialSlot: suggestion.slot,
                initialSubstitutions: suggestion.recommendedSubstitutions,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: isReady
                          ? StewPotColors.sageSoft
                          : StewPotColors.saffronSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      suggestion.readinessLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: isReady
                            ? StewPotColors.sage
                            : StewPotColors.terracottaDeep,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${suggestion.matchScore.round()}% match',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: StewPotColors.terracottaDeep,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                recipe.title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: StewPotColors.charcoal,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${n.calories.round()} kcal • ${n.proteinGrams.round()}g P • ${n.carbsGrams.round()}g C • ${n.fatGrams.round()}g F • ${recipe.totalMinutes} min',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: StewPotColors.mutedInk,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: recipe.ingredients.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, index) {
                    final ing = recipe.ingredients[index];
                    final swap =
                        suggestion.recommendedSubstitutions[ing.ingredientKey];
                    return Tooltip(
                      message: swap != null
                          ? '${swap.substituteName} (swap for ${ing.name})'
                          : ing.name,
                      child: IngredientPicture(
                        ingredientKey: swap?.substituteKey ?? ing.ingredientKey,
                        size: 36,
                      ),
                    );
                  },
                ),
              ),
              if (suggestion.expiringSoonMatches.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Uses soon-to-expire: ${suggestion.expiringSoonMatches.join(', ')}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: StewPotColors.sage,
                  ),
                ),
              ],
              if (suggestion.recommendedSubstitutions.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Smart swap: ${suggestion.recommendedSubstitutions.values.map((s) => s.substituteName).join(', ')}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: StewPotColors.terracottaDeep,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final res = await controller.logMeal(
                          recipe: recipe,
                          slot: suggestion.slot,
                          appliedSubstitutions:
                              suggestion.recommendedSubstitutions,
                        );
                        if (!context.mounted) return;
                        final msg = res == null
                            ? 'Logged ${recipe.title}.'
                            : res.success
                                ? 'Logged & sent nutrition to Health Connect!'
                                : 'Logged locally (${res.errorMessage ?? 'sync pending'}).';
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(msg)));
                      },
                      child: const Text('Quick Log'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RecipeDetailScreen(
                              controller: controller,
                              recipe: recipe,
                              initialSlot: suggestion.slot,
                              initialSubstitutions:
                                  suggestion.recommendedSubstitutions,
                            ),
                          ),
                        );
                      },
                      child: const Text('View & Cook'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MealLogTile extends StatelessWidget {
  const _MealLogTile({required this.controller, required this.entry});

  final StewPotController controller;
  final MealLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final timeText = DateFormat.jm().format(entry.loggedAt);
    final n = entry.nutrition;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: StewPotColors.terracottaSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.local_dining_rounded,
                color: StewPotColors.terracottaDeep,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.recipeTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${entry.slot.label} • $timeText • ${n.calories.round()} kcal (${n.proteinGrams.round()}P/${n.carbsGrams.round()}C/${n.fatGrams.round()}F)',
                    style: const TextStyle(
                      fontSize: 12,
                      color: StewPotColors.mutedInk,
                    ),
                  ),
                  if (entry.healthConnectSynced)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.cloud_done_outlined,
                            size: 14,
                            color: StewPotColors.sage,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Sent to Health Connect',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: StewPotColors.sage,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (!entry.healthConnectSynced)
              IconButton(
                tooltip: 'Send to Health Connect (Write-Only)',
                onPressed: () async {
                  final res =
                      await controller.syncMealLogToHealthConnect(entry.id);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        res.success
                            ? 'Nutrition sent to Health Connect!'
                            : (res.errorMessage ??
                                'Could not sync to Health Connect.'),
                      ),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.upload_rounded,
                  color: StewPotColors.sage,
                ),
              ),
            IconButton(
              tooltip: 'Remove meal log',
              onPressed: () => controller.deleteMealLog(entry.id),
              icon: const Icon(
                Icons.delete_outline,
                size: 20,
                color: StewPotColors.mutedInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
