import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/ingredient_micronutrients.dart';
import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/macro_dashboard_card.dart';
import '../widgets/plan_meal_sheet.dart';
import '../widgets/recipe_hero_image.dart';
import 'recipe_detail_screen.dart';
import 'settings_sheet.dart';

/// "Saved" tab providing:
/// 1. Saved Meals — running list of bookmarked/saved recipes
/// 2. Meal History — chronological log of meals made with exact date & time
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key, required this.controller});

  final StewPotController controller;

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
              Tab(text: 'History (${ctrl.mealLogs.length})'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildSavedMealsTab(ctrl),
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
                'Bookmark any recipe to keep it here.',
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
        final cals = HealthConnectNutrientEnricher.enrichRecipeNutrition(recipe)
            .calories
            .round();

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
                        '${recipe.totalMinutes} min • $cals kcal',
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
          'Meal History',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        if (grouped.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'No meals logged yet.',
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
    final dateTimeLabel = DateFormat('MMM d • h:mm a').format(log.loggedAt);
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
                    '${log.slot.label} • $dateTimeLabel',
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
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete',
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
      ),
    );
  }
}
