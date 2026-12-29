import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/ingredient_picture.dart';
import '../widgets/plan_meal_sheet.dart';
import '../widgets/recipe_hero_image.dart';
import 'create_recipe_screen.dart';
import 'recipe_detail_screen.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key, required this.controller});

  final StewPotController controller;

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  MealSlot? _slotFilter;
  bool _onlyReady = false;
  MealSlot _suggestionSlot = _defaultSlotForTimeOfDay();

  static MealSlot _defaultSlotForTimeOfDay() {
    final hour = DateTime.now().hour;
    if (hour < 11) return MealSlot.breakfast;
    if (hour < 15) return MealSlot.lunch;
    if (hour < 21) return MealSlot.dinner;
    return MealSlot.snack;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showImportUrlDialog() async {
    final urlCtrl = TextEditingController();
    bool loading = false;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Import Recipe from Web URL'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Paste any recipe URL with Schema.org metadata. Stew Pot pulls the primary recipe photo, ingredients, basic cooking steps, macros, and keeps a direct link to the source site.',
                  style: TextStyle(fontSize: 13, color: StewPotColors.mutedInk),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Recipe URL',
                    hintText: 'https://www.budgetbytes.com/...',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: StewPotColors.danger,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed:
                    loading ? null : () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: loading
                    ? null
                    : () async {
                        setDialogState(() {
                          loading = true;
                          error = null;
                        });
                        try {
                          final recipe = await widget.controller
                              .importRecipeFromUrl(urlCtrl.text);
                          if (!dialogContext.mounted) return;
                          Navigator.of(dialogContext).pop();
                          if (!mounted) return;
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content:
                                  Text('Imported & saved "${recipe.title}"!'),
                            ),
                          );
                        } catch (e) {
                          setDialogState(() {
                            loading = false;
                            error = e.toString();
                          });
                        }
                      },
                child: Text(loading ? 'Importing...' : 'Import'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showImportSharedDialog() async {
    final textCtrl = TextEditingController();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Import Shared Stew Pot Recipe'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Paste recipe text shared from another Stew Pot user.',
                  style: TextStyle(fontSize: 13, color: StewPotColors.mutedInk),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: textCtrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    hintText: 'Paste shared recipe JSON or message here...',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: StewPotColors.danger,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  try {
                    final recipe = await widget.controller
                        .importSharedRecipeText(textCtrl.text);
                    if (!dialogContext.mounted) return;
                    Navigator.of(dialogContext).pop();
                    if (!mounted) return;
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        content: Text('Added shared recipe "${recipe.title}"!'),
                      ),
                    );
                  } catch (e) {
                    setDialogState(() => error = e.toString());
                  }
                },
                child: const Text('Import'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final suggestionsBySlot = ctrl.dailySuggestions;
    final slotSuggestions = suggestionsBySlot[_suggestionSlot] ?? [];
    final expiring = ctrl.expiringSoonPantryItems;

    final filtered = ctrl.recipes.where((recipe) {
      if (_slotFilter != null && !recipe.mealSlots.contains(_slotFilter)) {
        return false;
      }
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final matchesTitle = recipe.title.toLowerCase().contains(q);
        final matchesIngredient = recipe.ingredients
            .any((i) => i.name.toLowerCase().contains(q));
        final matchesTag =
            recipe.tags.any((t) => t.toLowerCase().contains(q));
        if (!matchesTitle && !matchesIngredient && !matchesTag) return false;
      }
      if (_onlyReady) {
        final eval = ctrl.evaluateRecipe(recipe);
        if (!eval.isReadyToCook) return false;
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // Search & Action Bar
        TextField(
          controller: _searchCtrl,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: 'Search recipes, ingredients, or tags...',
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  )
                : null,
          ),
          onChanged: (v) => setState(() => _query = v.trim()),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CreateRecipeScreen(controller: ctrl),
                    ),
                  );
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Create'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _showImportUrlDialog,
                icon: const Icon(Icons.link_rounded, size: 18),
                label: const Text('Import URL'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Paste Shared Recipe',
              onPressed: _showImportSharedDialog,
              icon: const Icon(Icons.content_paste_go_rounded, size: 20),
            ),
          ],
        ),

        // Expiring Pantry Alert + Smart Meal Suggestions when not actively searching
        if (_query.isEmpty) ...[
          if (expiring.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: StewPotColors.saffronSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: StewPotColors.saffron.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.hourglass_bottom_rounded,
                    size: 20,
                    color: StewPotColors.terracottaDeep,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Use soon: ${expiring.take(3).map((i) {
                        final d = i.daysUntilExpiration();
                        final tag = d < 0 ? 'expired' : d == 0 ? 'today' : '${d}d';
                        return '${i.name} ($tag)';
                      }).join(' • ')}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          const Text(
            'Suggested Meals for Today',
            style: TextStyle(
              fontSize: 17.5,
              fontWeight: FontWeight.w800,
              color: StewPotColors.charcoal,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'Matched to your dated pantry, owned gear, smart swaps & daily macros.',
            style: TextStyle(fontSize: 12.5, color: StewPotColors.mutedInk),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: MealSlot.values.map((slot) {
                final count = (suggestionsBySlot[slot] ?? [])
                    .where((s) => s.isReadyToCook)
                    .length;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      count > 0 ? '${slot.label} ($count ready)' : slot.label,
                    ),
                    selected: _suggestionSlot == slot,
                    onSelected: (_) => setState(() => _suggestionSlot = slot),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (slotSuggestions.isNotEmpty)
            SizedBox(
              height: 238,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: slotSuggestions.take(4).length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final s = slotSuggestions[index];
                  return _SuggestedCarouselCard(
                    controller: ctrl,
                    suggestion: s,
                  );
                },
              ),
            ),
        ],

        // Library Header + Filters
        const SizedBox(height: 18),
        const Text(
          'Recipe Library',
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
            color: StewPotColors.charcoal,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilterChip(
                label: const Text('Ready to Cook'),
                selected: _onlyReady,
                onSelected: (v) => setState(() => _onlyReady = v),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('All'),
                selected: _slotFilter == null,
                onSelected: (_) => setState(() => _slotFilter = null),
              ),
              for (final slot in MealSlot.values) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(slot.label),
                  selected: _slotFilter == slot,
                  onSelected: (_) => setState(() => _slotFilter = slot),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No matching recipes found. Try clearing filters or importing a recipe URL.',
                textAlign: TextAlign.center,
                style: TextStyle(color: StewPotColors.mutedInk),
              ),
            ),
          )
        else
          for (final recipe in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _RecipeLibraryCard(controller: ctrl, recipe: recipe),
            ),
      ],
    );
  }
}

class _SuggestedCarouselCard extends StatelessWidget {
  const _SuggestedCarouselCard({
    required this.controller,
    required this.suggestion,
  });

  final StewPotController controller;
  final MealSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final recipe = suggestion.recipe;
    final n = recipe.nutritionPerServing;
    final isSaved = controller.isRecipeSaved(recipe.id);

    return SizedBox(
      width: 248,
      child: Card(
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  RecipeHeroImage(
                    imageUrl: recipe.imageUrl,
                    width: double.infinity,
                    height: 112,
                    borderRadius: 0,
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: suggestion.isReadyToCook
                            ? StewPotColors.sage
                            : Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${suggestion.matchScore.round()}% match',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.88),
                      ),
                      onPressed: () => controller.toggleSavedRecipe(recipe.id),
                      icon: Icon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        size: 18,
                        color: isSaved
                            ? StewPotColors.terracotta
                            : StewPotColors.charcoal,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${n.calories.round()} kcal • ${n.proteinGrams.round()}g P • ${recipe.totalMinutes}m',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: StewPotColors.mutedInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        suggestion.expiringSoonMatches.isNotEmpty
                            ? 'Uses: ${suggestion.expiringSoonMatches.first}'
                            : suggestion.readinessLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: suggestion.isReadyToCook
                              ? StewPotColors.sage
                              : StewPotColors.terracottaDeep,
                        ),
                      ),
                    ],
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

class _RecipeLibraryCard extends StatelessWidget {
  const _RecipeLibraryCard({
    required this.controller,
    required this.recipe,
  });

  final StewPotController controller;
  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final eval = controller.evaluateRecipe(recipe);
    final n = recipe.nutritionPerServing;
    final isSaved = controller.isRecipeSaved(recipe.id);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RecipeDetailScreen(
                controller: controller,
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
                  height: 155,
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
                      color: eval.isReadyToCook
                          ? StewPotColors.sage
                          : Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      eval.readinessLabel,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Plan Meal (Next 2 Weeks)',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.9),
                        ),
                        onPressed: () async {
                          final planned = await PlanMealSheet.show(
                            context,
                            controller: controller,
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
                          size: 18,
                          color: StewPotColors.charcoal,
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton.filledTonal(
                        tooltip: isSaved ? 'Remove from Saved' : 'Save Recipe',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.9),
                        ),
                        onPressed: () =>
                            controller.toggleSavedRecipe(recipe.id),
                        icon: Icon(
                          isSaved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 20,
                          color: isSaved
                              ? StewPotColors.terracotta
                              : StewPotColors.charcoal,
                        ),
                      ),
                    ],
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
                    '${recipe.sourceName} • ${recipe.totalMinutes} min • ${n.calories.round()} kcal • ${n.proteinGrams.round()}g P / ${n.carbsGrams.round()}g C / ${n.fatGrams.round()}g F',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: StewPotColors.mutedInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: recipe.ingredients.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (_, i) => IngredientPicture(
                        ingredientKey: recipe.ingredients[i].ingredientKey,
                        size: 34,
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
  }
}
