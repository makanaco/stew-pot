import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/ingredient_catalog.dart';
import '../data/ingredient_micronutrients.dart';
import '../models/models.dart';
import '../screens/recipe_detail_screen.dart';
import '../services/dietary_engine.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import 'ingredient_picture.dart';
import 'recipe_hero_image.dart';

/// Shared ingredient detail modal accessible from:
/// - Pantry shelf & list cards (tap or long-press)
/// - Pantry "Add Ingredients" search grid (long-press)
/// - Recipe ingredient rows & cards (long-press)
///
/// Displays pantry status, dietary/allergen tags, full 42-nutrient USDA/Health Connect
/// macros & micronutrients, and an endless-scroll list of recipes using this ingredient.
class IngredientDetailModal extends StatefulWidget {
  const IngredientDetailModal({
    super.key,
    required this.controller,
    required this.ingredientKey,
    this.fallbackName,
    this.pantryItemId,
  });

  final StewPotController controller;
  final String ingredientKey;
  final String? fallbackName;
  final String? pantryItemId;

  static Future<void> show(
    BuildContext context, {
    required StewPotController controller,
    required String ingredientKey,
    String? fallbackName,
    PantryItem? pantryItem,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => IngredientDetailModal(
        controller: controller,
        ingredientKey: ingredientKey,
        fallbackName: fallbackName ?? pantryItem?.name,
        pantryItemId: pantryItem?.id,
      ),
    );
  }

  @override
  State<IngredientDetailModal> createState() => _IngredientDetailModalState();
}

class _IngredientDetailModalState extends State<IngredientDetailModal> {
  static const int _pageSize = 20;

  bool _showPerServing = true;
  final List<Recipe> _recipes = [];
  int _offset = 0;
  bool _isLoading = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    if (_isLoading || !_hasMore) return;
    setState(() => _isLoading = true);
    try {
      final page = await widget.controller.getRecipesUsingIngredient(
        widget.ingredientKey,
        limit: _pageSize,
        offset: _offset,
      );
      if (!mounted) return;
      final existingIds = _recipes.map((r) => r.id).toSet();
      setState(() {
        for (final r in page) {
          if (!existingIds.contains(r.id)) {
            _recipes.add(r);
          }
        }
        _offset += page.length;
        _hasMore = page.length == _pageSize;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasMore = false;
        _isLoading = false;
      });
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.metrics.pixels >=
        notification.metrics.maxScrollExtent - 260) {
      _loadNextPage();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final profile = IngredientCatalog.findByKey(widget.ingredientKey);

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final current = widget.controller.pantry
            .cast<PantryItem?>()
            .firstWhere(
              (p) =>
                  (widget.pantryItemId != null &&
                      p?.id == widget.pantryItemId) ||
                  p?.ingredientKey == widget.ingredientKey,
              orElse: () => null,
            );

        final displayName = current?.name ??
            profile?.name ??
            (widget.fallbackName?.trim().isNotEmpty == true
                ? widget.fallbackName!.trim()
                : widget.ingredientKey.replaceAll('_', ' '));
        final category = current?.category ??
            profile?.category ??
            IngredientCatalog.inferCategory(widget.ingredientKey);

        final nutrition = profile == null
            ? null
            : (_showPerServing
                ? HealthConnectNutrientEnricher.fullNutritionPerServing(profile)
                : HealthConnectNutrientEnricher.fullNutritionPer100g(profile));
        final dietaryLabels = DietaryEngine.dietaryLabelsForIngredient(
          widget.ingredientKey,
          nameOverride: displayName,
          categoryOverride: category,
        );

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.84,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (context, scrollController) =>
              NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: CustomScrollView(
              controller: scrollController,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  sliver: SliverToBoxAdapter(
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
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            IngredientPicture(
                              ingredientKey: widget.ingredientKey,
                              category: category,
                              size: 56,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${category.label} • ${category.shelfName}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: StewPotColors.mutedInk,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (dietaryLabels.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            children: dietaryLabels.take(6).map((label) {
                              final isAllergen = !label.endsWith('Friendly') &&
                                  label != 'Vegan' &&
                                  label != 'Vegetarian' &&
                                  label != 'Gluten-Free';
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isAllergen
                                      ? StewPotColors.terracottaSoft
                                      : StewPotColors.sageSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isAllergen
                                        ? StewPotColors.terracottaDeep
                                        : StewPotColors.sage,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: 14),

                        // Pantry status card (Stocked vs Quick-Add)
                        if (current != null)
                          _buildInPantryCard(context, current)
                        else
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.kitchen_outlined,
                                    size: 18,
                                    color: StewPotColors.mutedInk,
                                  ),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'Not currently in your Pantry',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  FilledButton.tonalIcon(
                                    onPressed: () async {
                                      await widget.controller
                                          .toggleIngredientInPantryByKey(
                                        widget.ingredientKey,
                                        fallbackName: displayName,
                                      );
                                    },
                                    icon: const Icon(Icons.add_rounded, size: 16),
                                    label: const Text('Add'),
                                    style: FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),

                        // Full 42-Nutrient USDA / Health Connect Macros Card
                        if (profile != null && nutrition != null) ...[
                          _buildNutritionCard(profile, nutrition),
                          const SizedBox(height: 14),
                        ],

                        if (current != null) ...[
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                widget.controller.removePantryItem(current.id);
                                Navigator.of(context).pop();
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: StewPotColors.danger,
                                side: const BorderSide(
                                  color: StewPotColors.danger,
                                ),
                              ),
                              icon: const Icon(Icons.delete_outline, size: 18),
                              label: const Text('Remove from Pantry'),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ] else
                          const SizedBox(height: 6),

                        // Endless-scroll recipes section header
                        Row(
                          children: [
                            const Icon(
                              Icons.restaurant_menu_rounded,
                              size: 18,
                              color: StewPotColors.terracottaDeep,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Recipes Using $displayName',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: StewPotColors.charcoal,
                                ),
                              ),
                            ),
                            if (_recipes.isNotEmpty)
                              Text(
                                _hasMore
                                    ? '${_recipes.length}+'
                                    : '${_recipes.length}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: StewPotColors.mutedInk,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),

                // Endless-scroll recipes list
                if (_recipes.isEmpty && !_isLoading)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                    sliver: SliverToBoxAdapter(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            'No recipes in your library currently use $displayName.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: StewPotColors.mutedInk,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    sliver: SliverList.builder(
                      itemCount: _recipes.length,
                      itemBuilder: (context, index) {
                        final recipe = _recipes[index];
                        final eval = widget.controller.evaluateRecipe(recipe);
                        final cals = HealthConnectNutrientEnricher
                                .enrichRecipeNutrition(recipe)
                            .calories
                            .round();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RecipeDetailScreen(
                                      controller: widget.controller,
                                      recipe: recipe,
                                      initialSubstitutions:
                                          eval.recommendedSubstitutions,
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(
                                  children: [
                                    RecipeHeroImage(
                                      imageUrl: recipe.imageUrl,
                                      width: 56,
                                      height: 56,
                                      borderRadius: 10,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            recipe.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${recipe.totalMinutes} min • $cals kcal',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: StewPotColors.mutedInk,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            eval.readinessLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: eval.isReadyToCook
                                                  ? StewPotColors.sage
                                                  : StewPotColors
                                                      .terracottaDeep,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: StewPotColors.mutedInk,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                // Endless-scroll loading indicator / footer
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                    child: _isLoading
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(10),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: StewPotColors.terracotta,
                              ),
                            ),
                          )
                        : _hasMore
                            ? OutlinedButton(
                                onPressed: _loadNextPage,
                                child: const Text('Load More Recipes'),
                              )
                            : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInPantryCard(BuildContext context, PantryItem current) {
    final days = current.daysUntilExpiration();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: StewPotColors.sage,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Stocked in Pantry',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: StewPotColors.sageSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'In Stock',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: StewPotColors.sage,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Freshness / Expiration Date',
                        style: TextStyle(
                          fontSize: 12,
                          color: StewPotColors.mutedInk,
                        ),
                      ),
                      Text(
                        '${DateFormat.yMMMd().format(current.expirationDate)} (${days < 0 ? 'Expired ${days.abs()}d ago' : days == 0 ? 'Today' : '${days}d left'})',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: days <= 0
                              ? StewPotColors.danger
                              : days <= 3
                                  ? StewPotColors.terracottaDeep
                                  : StewPotColors.sage,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: current.expirationDate,
                      firstDate:
                          DateTime.now().subtract(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 1825)),
                    );
                    if (picked != null) {
                      await widget.controller.updatePantryItem(
                        current.copyWith(expirationDate: picked),
                      );
                    }
                  },
                  icon: const Icon(Icons.edit_calendar_outlined, size: 16),
                  label: const Text('Change'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNutritionCard(IngredientProfile profile, NutritionInfo n) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nutrition Facts',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: true,
                    label: Text(
                      profile.servingLabel,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const ButtonSegment(value: false, label: Text('Per 100g')),
                ],
                selected: {_showPerServing},
                onSelectionChanged: (s) =>
                    setState(() => _showPerServing = s.first),
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _ModalMacroCell('Calories', '${n.calories.round()}', 'kcal'),
                _ModalMacroCell(
                  'Protein',
                  n.proteinGrams.toStringAsFixed(1),
                  'g',
                ),
                _ModalMacroCell('Carbs', n.carbsGrams.toStringAsFixed(1), 'g'),
                _ModalMacroCell('Fat', n.fatGrams.toStringAsFixed(1), 'g'),
              ],
            ),
            const Divider(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _ModalMicroChip('Fiber', '${n.fiberGrams.toStringAsFixed(1)}g'),
                _ModalMicroChip('Sugar', '${n.sugarGrams.toStringAsFixed(1)}g'),
                _ModalMicroChip(
                  'Sat Fat',
                  '${n.saturatedFatGrams.toStringAsFixed(1)}g',
                ),
                if (n.monounsaturatedFatGrams > 0)
                  _ModalMicroChip(
                    'Mono Fat',
                    '${n.monounsaturatedFatGrams.toStringAsFixed(1)}g',
                  ),
                if (n.polyunsaturatedFatGrams > 0)
                  _ModalMicroChip(
                    'Poly Fat',
                    '${n.polyunsaturatedFatGrams.toStringAsFixed(1)}g',
                  ),
                _ModalMicroChip('Sodium', '${n.sodiumMg.round()}mg'),
                if (n.potassiumMg > 0)
                  _ModalMicroChip('Potassium', '${n.potassiumMg.round()}mg'),
                if (n.calciumMg > 0)
                  _ModalMicroChip('Calcium', '${n.calciumMg.round()}mg'),
                if (n.ironMg > 0)
                  _ModalMicroChip('Iron', '${n.ironMg.toStringAsFixed(1)}mg'),
                if (n.caffeineMg > 0)
                  _ModalMicroChip('Caffeine', '${n.caffeineMg.round()}mg'),
              ],
            ),
            const SizedBox(height: 6),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(top: 4),
                dense: true,
                title: const Text(
                  'All Vitamins & Minerals',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: StewPotColors.terracottaDeep,
                  ),
                ),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (n.vitaminAMcg > 0)
                        _ModalMicroChip('Vit A', '${n.vitaminAMcg.round()}mcg'),
                      if (n.thiaminMg > 0)
                        _ModalMicroChip(
                          'B1 Thiamin',
                          '${n.thiaminMg.toStringAsFixed(2)}mg',
                        ),
                      if (n.riboflavinMg > 0)
                        _ModalMicroChip(
                          'B2 Riboflavin',
                          '${n.riboflavinMg.toStringAsFixed(2)}mg',
                        ),
                      if (n.niacinMg > 0)
                        _ModalMicroChip(
                          'B3 Niacin',
                          '${n.niacinMg.toStringAsFixed(1)}mg',
                        ),
                      if (n.pantothenicAcidMg > 0)
                        _ModalMicroChip(
                          'B5 Pantothenic',
                          '${n.pantothenicAcidMg.toStringAsFixed(2)}mg',
                        ),
                      if (n.vitaminB6Mg > 0)
                        _ModalMicroChip(
                          'Vit B6',
                          '${n.vitaminB6Mg.toStringAsFixed(2)}mg',
                        ),
                      if (n.biotinMcg > 0)
                        _ModalMicroChip(
                          'B7 Biotin',
                          '${n.biotinMcg.toStringAsFixed(1)}mcg',
                        ),
                      if (n.folateMcg > 0)
                        _ModalMicroChip('Folate', '${n.folateMcg.round()}mcg'),
                      if (n.vitaminB12Mcg > 0)
                        _ModalMicroChip(
                          'Vit B12',
                          '${n.vitaminB12Mcg.toStringAsFixed(2)}mcg',
                        ),
                      if (n.vitaminCMg > 0)
                        _ModalMicroChip(
                          'Vit C',
                          '${n.vitaminCMg.toStringAsFixed(1)}mg',
                        ),
                      if (n.vitaminDMcg > 0)
                        _ModalMicroChip(
                          'Vit D',
                          '${n.vitaminDMcg.toStringAsFixed(1)}mcg',
                        ),
                      if (n.vitaminEMg > 0)
                        _ModalMicroChip(
                          'Vit E',
                          '${n.vitaminEMg.toStringAsFixed(1)}mg',
                        ),
                      if (n.vitaminKMcg > 0)
                        _ModalMicroChip('Vit K', '${n.vitaminKMcg.round()}mcg'),
                      if (n.magnesiumMg > 0)
                        _ModalMicroChip(
                          'Magnesium',
                          '${n.magnesiumMg.round()}mg',
                        ),
                      if (n.phosphorusMg > 0)
                        _ModalMicroChip(
                          'Phosphorus',
                          '${n.phosphorusMg.round()}mg',
                        ),
                      if (n.zincMg > 0)
                        _ModalMicroChip('Zinc', '${n.zincMg.toStringAsFixed(1)}mg'),
                      if (n.seleniumMcg > 0)
                        _ModalMicroChip(
                          'Selenium',
                          '${n.seleniumMcg.toStringAsFixed(1)}mcg',
                        ),
                      if (n.copperMg > 0)
                        _ModalMicroChip(
                          'Copper',
                          '${n.copperMg.toStringAsFixed(2)}mg',
                        ),
                      if (n.manganeseMg > 0)
                        _ModalMicroChip(
                          'Manganese',
                          '${n.manganeseMg.toStringAsFixed(2)}mg',
                        ),
                      if (n.chlorideMg > 0)
                        _ModalMicroChip(
                          'Chloride',
                          '${n.chlorideMg.round()}mg',
                        ),
                      if (n.chromiumMcg > 0)
                        _ModalMicroChip(
                          'Chromium',
                          '${n.chromiumMcg.toStringAsFixed(1)}mcg',
                        ),
                      if (n.iodineMcg > 0)
                        _ModalMicroChip('Iodine', '${n.iodineMcg.round()}mcg'),
                      if (n.molybdenumMcg > 0)
                        _ModalMicroChip(
                          'Molybdenum',
                          '${n.molybdenumMcg.round()}mcg',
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
  }
}

class _ModalMacroCell extends StatelessWidget {
  const _ModalMacroCell(this.label, this.value, this.unit);
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$value$unit',
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: StewPotColors.mutedInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModalMicroChip extends StatelessWidget {
  const _ModalMicroChip(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: StewPotColors.cream,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}
