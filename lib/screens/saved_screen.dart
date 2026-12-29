import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/macro_dashboard_card.dart';
import '../widgets/plan_meal_sheet.dart';
import '../widgets/recipe_hero_image.dart';
import 'recipe_detail_screen.dart';
import 'settings_sheet.dart';

/// Unified "Saved" tab providing:
/// 1. Saved Meals — running list of bookmarked/saved recipes
/// 2. 2-Week Planner — schedule and manage meals up to 14 days in the future
/// 3. Meal History — chronological log of meals made with exact date & time + Health Connect sync
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key, required this.controller});

  final StewPotController controller;

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _selectedDayIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _pickRecipeForSlot(DateTime date, MealSlot slot) async {
    final ctrl = widget.controller;
    final suggestions = ctrl.dailySuggestions[slot] ?? [];
    final saved = ctrl.savedRecipes;
    final all = ctrl.recipes;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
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
                      Text(
                        'Plan ${slot.label} • ${DateFormat.MMMEd().format(date)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Pick from smart pantry suggestions, saved meals, or your full library.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: StewPotColors.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      if (suggestions.isNotEmpty) ...[
                        const _SectionHeader('Smart Suggestions for This Slot'),
                        for (final s in suggestions.take(3))
                          _PickerRecipeTile(
                            recipe: s.recipe,
                            subtitle:
                                '${s.readinessLabel} • ${s.recipe.nutritionPerServing.calories.round()} kcal',
                            onTap: () async {
                              await ctrl.scheduleMeal(
                                recipeId: s.recipe.id,
                                date: date,
                                slot: slot,
                              );
                              if (sheetCtx.mounted) {
                                Navigator.of(sheetCtx).pop();
                              }
                            },
                          ),
                      ],
                      if (saved.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const _SectionHeader('Saved Meals'),
                        for (final r in saved)
                          _PickerRecipeTile(
                            recipe: r,
                            subtitle:
                                '${r.nutritionPerServing.calories.round()} kcal • ${r.nutritionPerServing.proteinGrams.round()}g P',
                            onTap: () async {
                              await ctrl.scheduleMeal(
                                recipeId: r.id,
                                date: date,
                                slot: slot,
                              );
                              if (sheetCtx.mounted) {
                                Navigator.of(sheetCtx).pop();
                              }
                            },
                          ),
                      ],
                      const SizedBox(height: 12),
                      const _SectionHeader('All Recipes'),
                      for (final r in all)
                        _PickerRecipeTile(
                          recipe: r,
                          subtitle:
                              '${r.sourceName} • ${r.nutritionPerServing.calories.round()} kcal',
                          onTap: () async {
                            await ctrl.scheduleMeal(
                              recipeId: r.id,
                              date: date,
                              slot: slot,
                            );
                            if (sheetCtx.mounted) {
                              Navigator.of(sheetCtx).pop();
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TabBar(
            controller: _tabController,
            labelColor: StewPotColors.terracottaDeep,
            unselectedLabelColor: StewPotColors.mutedInk,
            indicatorColor: StewPotColors.terracotta,
            tabs: [
              Tab(text: 'Saved (${ctrl.savedRecipes.length})'),
              Tab(text: '2-Wk Plan (${ctrl.plannedMeals.length})'),
              Tab(text: 'History (${ctrl.mealLogs.length})'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildSavedMealsTab(ctrl),
              _buildPlannerTab(ctrl),
              _buildHistoryTab(ctrl),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSavedMealsTab(StewPotController ctrl) {
    final saved = ctrl.savedRecipes;
    if (saved.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: StewPotColors.terracottaSoft,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.bookmark_border_rounded,
                  size: 36,
                  color: StewPotColors.terracottaDeep,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'No Saved Meals Yet',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Tap the bookmark icon on any recipe in the Recipes tab to build your running list of go-to meals.',
                textAlign: TextAlign.center,
                style: TextStyle(color: StewPotColors.mutedInk, fontSize: 13.5),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      itemCount: saved.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final recipe = saved[index];
        final eval = ctrl.evaluateRecipe(recipe);
        final n = recipe.nutritionPerServing;

        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => RecipeDetailScreen(
                    controller: ctrl,
                    recipe: recipe,
                    initialSubstitutions: eval.recommendedSubstitutions,
                  ),
                ),
              );
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    RecipeHeroImage(
                      imageUrl: recipe.imageUrl,
                      width: double.infinity,
                      height: 145,
                      borderRadius: 0,
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          eval.readinessLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: IconButton.filledTonal(
                        tooltip: 'Remove from Saved',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.9),
                        ),
                        onPressed: () => ctrl.toggleSavedRecipe(recipe.id),
                        icon: const Icon(
                          Icons.bookmark_rounded,
                          color: StewPotColors.terracotta,
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${n.calories.round()} kcal • ${n.proteinGrams.round()}g P • ${n.carbsGrams.round()}g C • ${n.fatGrams.round()}g F • ${recipe.totalMinutes} min',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: StewPotColors.mutedInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final planned = await PlanMealSheet.show(
                                  context,
                                  controller: ctrl,
                                  recipe: recipe,
                                );
                                if (planned != null && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Planned ${recipe.title} for ${DateFormat.MMMd().format(planned.date)} (${planned.slot.label}).',
                                      ),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 16,
                              ),
                              label: const Text('Plan Meal'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RecipeDetailScreen(
                                      controller: ctrl,
                                      recipe: recipe,
                                      initialSubstitutions:
                                          eval.recommendedSubstitutions,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.soup_kitchen_rounded,
                                size: 17,
                              ),
                              label: const Text('Cook'),
                            ),
                          ),
                        ],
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

  Widget _buildPlannerTab(StewPotController ctrl) {
    final dates = ctrl.plannerDates;
    final safeIdx = _selectedDayIndex.clamp(0, dates.length - 1);
    final selectedDate = dates[safeIdx];
    final dayPlans = ctrl.plannedMealsForDate(selectedDate);
    final plannedMacros = ctrl.plannedMacrosForDate(selectedDate);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    safeIdx == 0
                        ? 'Today • ${DateFormat.MMMEd().format(selectedDate)}'
                        : DateFormat.MMMEd().format(selectedDate),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    'Plan meals up to 2 weeks ahead (14 days)',
                    style:
                        TextStyle(fontSize: 12.5, color: StewPotColors.mutedInk),
                  ),
                ],
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () async {
                await ctrl.autoFillDayPlan(selectedDate);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Filled empty slots for ${DateFormat.MMMd().format(selectedDate)} with top pantry suggestions!',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.auto_awesome_rounded, size: 17),
              label: const Text('Auto-Fill'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 14-day horizontal date selector
        SizedBox(
          height: 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: dates.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final day = dates[index];
              final selected = index == safeIdx;
              final count = ctrl.plannedMealsForDate(day).length;
              final topLabel = index == 0
                  ? 'Today'
                  : index == 1
                      ? 'Tmrw'
                      : DateFormat.E().format(day);

              return InkWell(
                onTap: () => setState(() => _selectedDayIndex = index),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 62,
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: selected
                        ? StewPotColors.terracotta
                        : StewPotColors.cardSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? StewPotColors.terracotta
                          : StewPotColors.border,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        topLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white.withValues(alpha: 0.9)
                              : StewPotColors.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${day.day}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: selected
                              ? Colors.white
                              : StewPotColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          count.clamp(0, 4),
                          (_) => Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected
                                  ? Colors.white
                                  : StewPotColors.sage,
                            ),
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
        const SizedBox(height: 14),

        // Planned day macro summary
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Planned Day Total',
                      style: TextStyle(
                        fontSize: 12,
                        color: StewPotColors.mutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${plannedMacros.calories.round()} / ${ctrl.targets.calories.round()} kcal',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${plannedMacros.proteinGrams.round()}g P • ${plannedMacros.carbsGrams.round()}g C • ${plannedMacros.fatGrams.round()}g F',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: StewPotColors.terracottaDeep,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Meal slots for selected day
        for (final slot in MealSlot.values) ...[
          _buildPlannerSlotSection(
            ctrl,
            selectedDate,
            slot,
            dayPlans.where((p) => p.slot == slot).toList(),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildPlannerSlotSection(
    StewPotController ctrl,
    DateTime date,
    MealSlot slot,
    List<PlannedMeal> items,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  slot.label,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _pickRecipeForSlot(date, slot),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Add'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: StewPotColors.terracottaDeep,
                  ),
                ),
              ],
            ),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 2),
                child: Text(
                  'No ${slot.label.toLowerCase()} planned yet.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: StewPotColors.mutedInk,
                  ),
                ),
              )
            else
              for (final planned in items) _buildPlannedMealRow(ctrl, planned),
          ],
        ),
      ),
    );
  }

  Widget _buildPlannedMealRow(StewPotController ctrl, PlannedMeal planned) {
    final recipe = ctrl.findRecipeById(planned.recipeId);
    if (recipe == null) return const SizedBox.shrink();
    final n = recipe.nutritionPerServing.scale(planned.servings);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: [
          Row(
            children: [
              InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RecipeDetailScreen(
                        controller: ctrl,
                        recipe: recipe,
                        initialSlot: planned.slot,
                      ),
                    ),
                  );
                },
                child: RecipeHeroImage(
                  imageUrl: recipe.imageUrl,
                  width: 58,
                  height: 58,
                  borderRadius: 12,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            recipe.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              decoration: planned.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (planned.isCompleted)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: StewPotColors.sageSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Made',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: StewPotColors.sage,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${planned.servings == planned.servings.roundToDouble() ? planned.servings.toInt() : planned.servings}x • ${n.calories.round()} kcal • ${n.proteinGrams.round()}g P',
                      style: const TextStyle(
                        fontSize: 12,
                        color: StewPotColors.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove from plan',
                onPressed: () => ctrl.removePlannedMeal(planned.id),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: StewPotColors.mutedInk,
                ),
              ),
            ],
          ),
          if (!planned.isCompleted) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RecipeDetailScreen(
                            controller: ctrl,
                            recipe: recipe,
                            initialSlot: planned.slot,
                          ),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('View & Cook'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      final res = await ctrl.completePlannedMeal(planned.id);
                      if (!mounted) return;
                      final msg = res == null
                          ? 'Logged "${recipe.title}" to Meal History!'
                          : res.success
                              ? 'Logged to History & sent nutrition to Health Connect!'
                              : 'Logged to History (${res.errorMessage ?? 'HC sync pending'}).';
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(msg)));
                    },
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('Mark Made'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHistoryTab(StewPotController ctrl) {
    final grouped = ctrl.mealHistoryByDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        MacroDashboardCard(
          consumed: ctrl.consumedToday,
          targets: ctrl.targets,
          onEditTargets: () => SettingsSheet.show(context, ctrl),
        ),
        const SizedBox(height: 18),
        const Text(
          'Meals You\'ve Made',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'Complete history with dates, times, macros & write-only Health Connect status.',
          style: TextStyle(fontSize: 12.5, color: StewPotColors.mutedInk),
        ),
        const SizedBox(height: 12),
        if (grouped.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'No meals logged yet. Finish cooking a recipe, quick-log from Recipes, or mark a planned meal as made to build your meal history!',
                style: TextStyle(color: StewPotColors.mutedInk),
              ),
            ),
          )
        else
          for (final entry in grouped.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Row(
                children: [
                  Text(
                    entry.key == today
                        ? 'Today • ${DateFormat.MMMd().format(entry.key)}'
                        : entry.key == yesterday
                            ? 'Yesterday • ${DateFormat.MMMd().format(entry.key)}'
                            : DateFormat.yMMMEd().format(entry.key),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: StewPotColors.terracottaDeep,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${entry.value.fold<double>(0, (s, e) => s + e.nutrition.calories).round()} kcal',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: StewPotColors.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
            for (final log in entry.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _HistoryMealCard(controller: ctrl, log: log),
              ),
          ],
      ],
    );
  }
}

class _HistoryMealCard extends StatelessWidget {
  const _HistoryMealCard({required this.controller, required this.log});

  final StewPotController controller;
  final MealLogEntry log;

  @override
  Widget build(BuildContext context) {
    final recipe = controller.findRecipeById(log.recipeId);
    final imageUrl = log.imageUrl ?? recipe?.imageUrl;
    final dateTimeLabel =
        DateFormat('MMM d • h:mm a').format(log.loggedAt);
    final n = log.nutrition;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: recipe == null
                  ? null
                  : () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RecipeDetailScreen(
                            controller: controller,
                            recipe: recipe,
                            initialSlot: log.slot,
                          ),
                        ),
                      );
                    },
              child: RecipeHeroImage(
                imageUrl: imageUrl,
                width: 60,
                height: 60,
                borderRadius: 12,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    log.recipeTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${log.slot.label} • Made $dateTimeLabel',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: StewPotColors.terracottaDeep,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${n.calories.round()} kcal • ${n.proteinGrams.round()}g P • ${n.carbsGrams.round()}g C • ${n.fatGrams.round()}g F',
                    style: const TextStyle(
                      fontSize: 12,
                      color: StewPotColors.mutedInk,
                    ),
                  ),
                  if (log.appliedSubstitutions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        'Swaps: ${log.appliedSubstitutions.join(', ')}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: StewPotColors.sage,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (log.healthConnectSynced)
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
            Column(
              children: [
                if (!log.healthConnectSynced)
                  IconButton(
                    tooltip: 'Send to Health Connect (Write-Only)',
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      final res =
                          await controller.syncMealLogToHealthConnect(log.id);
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
                      size: 20,
                      color: StewPotColors.sage,
                    ),
                  ),
                IconButton(
                  tooltip: 'Delete entry',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => controller.deleteMealLog(log.id),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 19,
                    color: StewPotColors.mutedInk,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: StewPotColors.terracottaDeep,
        ),
      ),
    );
  }
}

class _PickerRecipeTile extends StatelessWidget {
  const _PickerRecipeTile({
    required this.recipe,
    required this.subtitle,
    required this.onTap,
  });

  final Recipe recipe;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: RecipeHeroImage(
          imageUrl: recipe.imageUrl,
          width: 48,
          height: 48,
          borderRadius: 10,
        ),
        title: Text(
          recipe.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
        trailing: const Icon(
          Icons.add_circle_outline_rounded,
          color: StewPotColors.terracotta,
        ),
        onTap: onTap,
      ),
    );
  }
}
