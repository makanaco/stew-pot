import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/ingredient_picture.dart';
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
                  'Paste any recipe page URL that includes Schema.org recipe metadata. Stew Pot extracts ingredients, basic cooking steps, macros, and keeps a direct link back to the source site.',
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
                                  Text('Imported "${recipe.title}" to library!'),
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

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            children: [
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
              const SizedBox(height: 10),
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
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No matching recipes found. Try clearing filters or importing a recipe URL.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: StewPotColors.mutedInk),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final recipe = filtered[index];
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
                                initialSubstitutions:
                                    eval.recommendedSubstitutions,
                              ),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      recipe.title,
                                      style: const TextStyle(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: eval.isReadyToCook
                                          ? StewPotColors.sageSoft
                                          : StewPotColors.cream,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      eval.readinessLabel,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: eval.isReadyToCook
                                            ? StewPotColors.sage
                                            : StewPotColors.mutedInk,
                                      ),
                                    ),
                                  ),
                                ],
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
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 6),
                                  itemBuilder: (_, i) => IngredientPicture(
                                    ingredientKey:
                                        recipe.ingredients[i].ingredientKey,
                                    size: 34,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
