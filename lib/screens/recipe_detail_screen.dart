import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/ingredient_catalog.dart';
import '../data/ingredient_micronutrients.dart';
import '../data/substitution_engine.dart';
import '../models/models.dart';
import '../services/shared_catalog_sync_service.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/ingredient_detail_modal.dart';
import '../widgets/ingredient_picture.dart';
import '../widgets/log_meal_sheet.dart';
import '../widgets/plan_meal_sheet.dart';
import '../widgets/recipe_hero_image.dart';
import 'cooking_mode_screen.dart';
import 'create_recipe_screen.dart';

class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({
    super.key,
    required this.controller,
    required this.recipe,
    this.initialSlot,
    this.initialSubstitutions = const {},
  });

  final StewPotController controller;
  final Recipe recipe;
  final MealSlot? initialSlot;
  final Map<String, SubstitutionOption> initialSubstitutions;

  /// Formats a recipe as clean human-readable plain text (no JSON) with
  /// recipe name, link (if present), ingredients, and basic cooking steps.
  static String buildShareText(
    Recipe recipe, {
    double scaleFactor = 1.0,
    Map<String, SubstitutionOption> appliedSubstitutions = const {},
  }) {
    final summary = StringBuffer()..writeln(recipe.title);
    final url = recipe.sourceUrl?.trim();
    if (url != null && url.isNotEmpty) {
      summary.writeln(url);
    }

    summary
      ..writeln('')
      ..writeln('Ingredients:');
    for (final ing in recipe.ingredients) {
      final sub = appliedSubstitutions[ing.ingredientKey];
      final amount = ing.formattedAmountForScale(scaleFactor);
      if (sub != null) {
        summary.writeln(
          '- $amount ${sub.substituteName} (replaces ${ing.name})',
        );
      } else {
        summary.writeln('- $amount ${ing.name}');
      }
    }

    if (recipe.steps.isNotEmpty) {
      summary
        ..writeln('')
        ..writeln('Cooking Steps:');
      for (int idx = 0; idx < recipe.steps.length; idx++) {
        final step = recipe.steps[idx];
        summary.writeln('${idx + 1}. ${step.instruction}');
      }
    }

    return summary.toString().trimRight();
  }

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  late Recipe _recipe;
  late MealSlot _defaultSlot;
  late int _targetServings;
  late Map<String, SubstitutionOption> _appliedSubstitutions;

  Recipe get _currentRecipe =>
      widget.controller.findRecipeById(_recipe.id) ?? _recipe;

  int get _baseServings =>
      _currentRecipe.servings > 0 ? _currentRecipe.servings : 2;

  double get _recipeScaleFactor => _targetServings / _baseServings;

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe;
    _defaultSlot = widget.initialSlot ?? _currentRecipe.defaultMealSlot;
    _targetServings = _baseServings;
    _appliedSubstitutions = Map.of(widget.initialSubstitutions);
  }

  NutritionInfo _effectivePerServingNutrition() {
    var base = HealthConnectNutrientEnricher.enrichRecipeNutrition(
      _currentRecipe,
    );
    for (final sub in _appliedSubstitutions.values) {
      base = base.applyDelta(
        caloriesDelta: sub.caloriesDelta,
        proteinDelta: sub.proteinDelta,
        carbsDelta: sub.carbsDelta,
        fatDelta: sub.fatDelta,
      );
    }
    return base;
  }

  Future<void> _openEditRecipe() async {
    final current = _currentRecipe;
    final edited = await Navigator.of(context).push<Recipe>(
      MaterialPageRoute<Recipe>(
        builder: (_) => CreateRecipeScreen(
          controller: widget.controller,
          initialRecipe: current,
        ),
      ),
    );
    if (edited != null && mounted) {
      setState(() {
        _recipe = edited;
        _targetServings = edited.servings > 0 ? edited.servings : 2;
        _defaultSlot = edited.defaultMealSlot;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved changes to "${edited.title}".')),
      );
    }
  }

  Future<void> _openSourceUrl() async {
    final raw = _currentRecipe.sourceUrl;
    if (raw == null || raw.isEmpty) return;
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $raw')),
      );
    }
  }

  Future<void> _shareAsPlainText() async {
    final recipe = _currentRecipe;
    final text = RecipeDetailScreen.buildShareText(
      recipe,
      scaleFactor: _recipeScaleFactor,
      appliedSubstitutions: _appliedSubstitutions,
    );

    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: recipe.title,
      ),
    );
  }

  Future<void> _shareAsWebLink() async {
    final recipe = _currentRecipe;
    String? link;
    if (!recipe.isUserCreated) {
      link = SharedCatalogSyncService.buildRecipeWebUrl(recipe.id);
    } else {
      link = await SharedCatalogSyncService.publishAnonymousShareLink(recipe);
    }
    if (link == null || link.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sharing as text while offline.'),
          ),
        );
      }
      await _shareAsPlainText();
      return;
    }

    await SharePlus.instance.share(
      ShareParams(
        text: '${recipe.title}\n$link',
        subject: recipe.title,
      ),
    );
  }

  Future<void> _shareRecipe() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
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
              const SizedBox(height: 12),
              const Text(
                'Share Recipe',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.notes_rounded,
                    color: StewPotColors.terracottaDeep,
                  ),
                  title: const Text(
                    'Share as Text',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Name, link, ingredients, and basic steps',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _shareAsPlainText();
                  },
                ),
              ),
              const SizedBox(height: 6),
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.link_rounded,
                    color: StewPotColors.sage,
                  ),
                  title: const Text(
                    'Share Link',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Opens on Android, iPhone, or Web',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _shareAsWebLink();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSubstitutionsPicker(RecipeIngredient ingredient) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final ctrl = widget.controller;
          final options = SubstitutionEngine.findSubstitutions(
            ingredientKey: ingredient.ingredientKey,
            pantry: ctrl.pantry,
          );
          final applied = _appliedSubstitutions[ingredient.ingredientKey];
          final origInPantry =
              ctrl.isIngredientInPantry(ingredient.ingredientKey);

          Widget buildMiniPantryToggle({
            required String key,
            required String label,
            required bool inPantry,
          }) {
            return InkWell(
              onTap: () => ctrl.toggleIngredientInPantryByKey(
                key,
                fallbackName: label,
              ),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: inPantry
                      ? StewPotColors.sageSoft
                      : StewPotColors.cardSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: inPantry ? StewPotColors.sage : StewPotColors.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      inPantry
                          ? Icons.check_circle_rounded
                          : Icons.add_circle_outline_rounded,
                      size: 13,
                      color: inPantry
                          ? StewPotColors.sage
                          : StewPotColors.terracottaDeep,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      inPantry ? 'In Pantry' : 'Pantry',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: inPantry
                            ? StewPotColors.sage
                            : StewPotColors.charcoal,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.78,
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
                    const SizedBox(height: 12),
                    const Text(
                      'Substitutions',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Intended (original) ingredient at the top, distinctly formatted
                    InkWell(
                      onTap: () {
                        setState(() {
                          _appliedSubstitutions
                              .remove(ingredient.ingredientKey);
                        });
                        Navigator.of(sheetCtx).pop();
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: applied == null
                              ? StewPotColors.saffronSoft
                              : StewPotColors.cardSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: applied == null
                                ? StewPotColors.terracotta
                                : StewPotColors.saffron,
                            width: applied == null ? 1.8 : 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            IngredientPicture(
                              ingredientKey: ingredient.ingredientKey,
                              size: 38,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: StewPotColors.terracottaDeep
                                                .withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: const Text(
                                            'Intended',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color:
                                                  StewPotColors.terracottaDeep,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (applied == null) ...[
                                        const SizedBox(width: 5),
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          size: 14,
                                          color: StewPotColors.terracotta,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    ingredient.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  if (ingredient.formattedAmount.isNotEmpty)
                                    Text(
                                      ingredient.formattedAmount,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: StewPotColors.mutedInk,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            buildMiniPantryToggle(
                              key: ingredient.ingredientKey,
                              label: ingredient.name,
                              inPantry: origInPantry,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Text(
                      'Potential Substitutions',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: StewPotColors.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 8),

                    if (options.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No substitutions available for this ingredient yet.',
                          style: TextStyle(color: StewPotColors.mutedInk),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: options.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final opt = options[index];
                            final isSelected =
                                applied?.substituteKey == opt.substituteKey;
                            final subInPantry =
                                ctrl.isIngredientInPantry(opt.substituteKey);

                            return InkWell(
                              onTap: () {
                                setState(() {
                                  _appliedSubstitutions[
                                      ingredient.ingredientKey] = opt;
                                });
                                Navigator.of(sheetCtx).pop();
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? StewPotColors.terracottaSoft
                                      : StewPotColors.cardSurface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? StewPotColors.terracotta
                                        : StewPotColors.border,
                                    width: isSelected ? 1.8 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    IngredientPicture(
                                      ingredientKey: opt.substituteKey,
                                      size: 40,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  opt.substituteName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              ),
                                              if (isSelected)
                                                const Padding(
                                                  padding:
                                                      EdgeInsets.only(left: 4),
                                                  child: Icon(
                                                    Icons.check_circle_rounded,
                                                    size: 16,
                                                    color: StewPotColors
                                                        .terracotta,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${opt.ratioText} • ${opt.macroDeltaLabel}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  StewPotColors.terracottaDeep,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    buildMiniPantryToggle(
                                      key: opt.substituteKey,
                                      label: opt.substituteName,
                                      inPantry: subInPantry,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openLogMealModal() async {
    final recipe = _currentRecipe;
    final beforeCount = widget.controller.mealLogs.length;
    await LogMealSheet.show(
      context,
      controller: widget.controller,
      recipe: recipe,
      initialSlot: _defaultSlot,
      appliedSubstitutions: _appliedSubstitutions,
    );
    if (!mounted) return;
    if (widget.controller.mealLogs.length <= beforeCount) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Logged ${recipe.title}!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final recipe = _currentRecipe;
        final nutrition = _effectivePerServingNutrition();
        final ownedGear = {
          for (final g in ctrl.equipment)
            if (g.isOwned) g.id,
        };
        final activePantryKeys = {
          for (final p in ctrl.pantry)
            if (!p.isExpired() && p.quantity > 0) p.ingredientKey,
        };
        final isSaved = ctrl.isRecipeSaved(recipe.id);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Recipe Details'),
            actions: [
              IconButton(
                tooltip: 'Edit Recipe',
                onPressed: _openEditRecipe,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: isSaved ? 'Remove from Saved' : 'Save Recipe',
                onPressed: () => ctrl.toggleSavedRecipe(recipe.id),
                icon: Icon(
                  isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isSaved ? StewPotColors.terracotta : null,
                ),
              ),
              IconButton(
                tooltip: 'Plan Meal',
                onPressed: () async {
                  final planned = await PlanMealSheet.show(
                    context,
                    controller: ctrl,
                    recipe: recipe,
                    initialSlot: _defaultSlot,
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
                icon: const Icon(Icons.calendar_today_outlined),
              ),
              IconButton(
                tooltip: 'Share Recipe',
                onPressed: _shareRecipe,
                icon: const Icon(Icons.share_outlined),
              ),
              if (recipe.sourceUrl != null && recipe.sourceUrl!.isNotEmpty)
                IconButton(
                  tooltip: 'Open Source Site',
                  onPressed: _openSourceUrl,
                  icon: const Icon(Icons.open_in_new_rounded),
                ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 720;
              final heroImageWidget = RecipeHeroImage(
                imageUrl: recipe.imageUrl,
                width: double.infinity,
                height: isWide ? 260 : 205,
                borderRadius: 18,
              );

              final titleAndDescriptionSection = <Widget>[
                Text(
                  recipe.title,
                  style: TextStyle(
                    fontSize: isWide ? 28 : 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                if (recipe.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    recipe.description,
                    style: TextStyle(
                      fontSize: isWide ? 15 : 14.5,
                      color: StewPotColors.mutedInk,
                      height: 1.45,
                    ),
                  ),
                ],
              ];

              final tagsAndMetaSection = <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _InfoChip(
                      icon: Icons.schedule_rounded,
                      label: '${recipe.totalMinutes} min total',
                    ),
                    _InfoChip(
                      icon: Icons.public_rounded,
                      label: recipe.sourceName,
                    ),
                    for (final tag in recipe.tags)
                      _InfoChip(icon: Icons.local_offer_outlined, label: tag),
                  ],
                ),
              ];

              final servingsSection = <Widget>[
                // Servings Scaler Bar (intelligently updates all ingredient measurements)
                Card(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.restaurant_menu_rounded,
                          size: 18,
                          color: StewPotColors.terracottaDeep,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Servings',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                _targetServings == _baseServings
                                    ? 'Original recipe yield'
                                    : 'Scaled ${_recipeScaleFactor == _recipeScaleFactor.roundToDouble() ? '${_recipeScaleFactor.toInt()}x' : '${_recipeScaleFactor.toStringAsFixed(1)}x'} (was $_baseServings)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: StewPotColors.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_targetServings != _baseServings)
                          TextButton(
                            onPressed: () =>
                                setState(() => _targetServings = _baseServings),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                            ),
                            child: const Text('Reset'),
                          ),
                        IconButton.outlined(
                          tooltip: 'Decrease servings',
                          visualDensity: VisualDensity.compact,
                          onPressed: _targetServings > 1
                              ? () => setState(() => _targetServings--)
                              : null,
                          icon: const Icon(Icons.remove, size: 17),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            '$_targetServings',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton.outlined(
                          tooltip: 'Increase servings',
                          visualDensity: VisualDensity.compact,
                          onPressed: _targetServings < 24
                              ? () => setState(() => _targetServings++)
                              : null,
                          icon: const Icon(Icons.add, size: 17),
                        ),
                      ],
                    ),
                  ),
                ),
              ];

              final equipmentSection = <Widget>[
                if (recipe.requiredEquipmentIds.isNotEmpty) ...[
                  const Text(
                    'Required Equipment',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: recipe.requiredEquipmentIds.map((id) {
                      final hasGear = ownedGear.contains(id);
                      final name =
                          IngredientCatalog.equipmentNameById(id, ctrl.equipment);
                      return Chip(
                        avatar: Icon(
                          hasGear
                              ? Icons.check_circle_rounded
                              : Icons.warning_amber_rounded,
                          size: 18,
                          color: hasGear
                              ? StewPotColors.sage
                              : StewPotColors.saffron,
                        ),
                        label: Text(hasGear ? name : '$name (not in gear)'),
                        backgroundColor: hasGear
                            ? StewPotColors.sageSoft
                            : StewPotColors.saffronSoft,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],
              ];

              final ingredientsSection = <Widget>[
                // Ingredients with Pictures & Intelligent Substitutions
                Row(
                  children: [
                    const Text(
                      'Ingredients',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '1-tap pantry & substitutions',
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12, color: StewPotColors.mutedInk),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: [
                      for (int i = 0; i < recipe.ingredients.length; i++) ...[
                        if (i > 0)
                          const Divider(height: 1, color: StewPotColors.border),
                        _buildIngredientRow(
                          recipe.ingredients[i],
                          activePantryKeys,
                        ),
                      ],
                    ],
                  ),
                ),
              ];

              final stepsSection = <Widget>[
                // Basic Cooking Steps Preview
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Basic Cooking Steps',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isWide ? 19 : 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (recipe.sourceUrl != null && recipe.sourceUrl!.isNotEmpty)
                      TextButton.icon(
                        onPressed: _openSourceUrl,
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('Full Source'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(isWide ? 18 : 14),
                    child: Column(
                      children: [
                        for (int i = 0; i < recipe.steps.length; i++) ...[
                          if (i > 0 && isWide)
                            const Divider(
                              height: 22,
                              color: StewPotColors.border,
                            ),
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: isWide
                                  ? 0
                                  : (i < recipe.steps.length - 1 ? 12 : 0),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: isWide ? 15 : 13,
                                  backgroundColor: StewPotColors.terracottaSoft,
                                  child: Text(
                                    '${recipe.steps[i].stepNumber}',
                                    style: TextStyle(
                                      fontSize: isWide ? 13 : 12,
                                      fontWeight: FontWeight.w800,
                                      color: StewPotColors.terracottaDeep,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        recipe.steps[i].durationMinutes != null
                                            ? '${recipe.steps[i].title} (${recipe.steps[i].durationMinutes} min)'
                                            : recipe.steps[i].title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: isWide ? 15 : 14,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        recipe.steps[i].instruction,
                                        style: TextStyle(
                                          fontSize: isWide ? 14 : 13,
                                          color: StewPotColors.mutedInk,
                                          height: isWide ? 1.5 : 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (recipe.sourceUrl != null && recipe.sourceUrl!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Card(
                    color: StewPotColors.cardSurface,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.public_rounded,
                            size: 20,
                            color: StewPotColors.terracottaDeep,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  recipe.sourceName.isNotEmpty
                                      ? 'Original recipe from ${recipe.sourceName}'
                                      : 'Original recipe source',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Text(
                                  'Open the publisher page for full instructions and notes.',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: StewPotColors.mutedInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonalIcon(
                            onPressed: _openSourceUrl,
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 15,
                            ),
                            label: const Text('Visit Site'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ];

              final nutritionSection = <Widget>[
                // Detailed Nutrition
                const Text(
                  'Nutrition Facts',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<bool>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(value: false, label: Text('Recipe')),
                              ButtonSegment(
                                value: true,
                                label: Text('From Ingredients'),
                              ),
                            ],
                            selected: {recipe.useCalculatedNutrition},
                            onSelectionChanged: (selection) async {
                              final useCalc = selection.first;
                              final updated = await ctrl.setRecipeNutritionMode(
                                recipe.id,
                                useCalculatedNutrition: useCalc,
                              );
                              if (updated != null && mounted) {
                                setState(() => _recipe = updated);
                              }
                            },
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _MacroBigStat(
                                label: 'Calories',
                                value: '${nutrition.calories.round()}',
                                unit: 'kcal',
                              ),
                            ),
                            Expanded(
                              child: _MacroBigStat(
                                label: 'Protein',
                                value: '${nutrition.proteinGrams.round()}',
                                unit: 'g',
                              ),
                            ),
                            Expanded(
                              child: _MacroBigStat(
                                label: 'Carbs',
                                value: '${nutrition.carbsGrams.round()}',
                                unit: 'g',
                              ),
                            ),
                            Expanded(
                              child: _MacroBigStat(
                                label: 'Fat',
                                value: '${nutrition.fatGrams.round()}',
                                unit: 'g',
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 22),
                        _NutrientRow('Dietary Fiber',
                            '${nutrition.fiberGrams.toStringAsFixed(1)} g'),
                        _NutrientRow('Total Sugars',
                            '${nutrition.sugarGrams.toStringAsFixed(1)} g'),
                        _NutrientRow('Saturated Fat',
                            '${nutrition.saturatedFatGrams.toStringAsFixed(1)} g'),
                        _NutrientRow('Unsaturated Fat',
                            '${nutrition.unsaturatedFatGrams.toStringAsFixed(1)} g'),
                        if (nutrition.monounsaturatedFatGrams > 0 ||
                            nutrition.polyunsaturatedFatGrams > 0)
                          _NutrientRow(
                            'Mono / Poly Fat',
                            '${nutrition.monounsaturatedFatGrams.toStringAsFixed(1)} g / ${nutrition.polyunsaturatedFatGrams.toStringAsFixed(1)} g',
                          ),
                        _NutrientRow(
                            'Sodium', '${nutrition.sodiumMg.round()} mg'),
                        _NutrientRow('Cholesterol',
                            '${nutrition.cholesterolMg.round()} mg'),
                        _NutrientRow(
                            'Potassium', '${nutrition.potassiumMg.round()} mg'),
                        _NutrientRow('Calcium / Iron',
                            '${nutrition.calciumMg.round()} mg / ${nutrition.ironMg.toStringAsFixed(1)} mg'),
                        if (nutrition.hasExtendedMicronutrients)
                          Theme(
                            data: Theme.of(context)
                                .copyWith(dividerColor: Colors.transparent),
                            child: ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              dense: true,
                              title: const Text(
                                'All Vitamins & Minerals',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: StewPotColors.terracottaDeep,
                                ),
                              ),
                              children: [
                                _NutrientRow('Vitamin A / C',
                                    '${nutrition.vitaminAMcg.round()} mcg / ${nutrition.vitaminCMg.toStringAsFixed(1)} mg'),
                                _NutrientRow('Vitamin D / E / K',
                                    '${nutrition.vitaminDMcg.toStringAsFixed(1)} mcg / ${nutrition.vitaminEMg.toStringAsFixed(1)} mg / ${nutrition.vitaminKMcg.round()} mcg'),
                                _NutrientRow('B1 / B2 / B3',
                                    '${nutrition.thiaminMg.toStringAsFixed(2)} / ${nutrition.riboflavinMg.toStringAsFixed(2)} / ${nutrition.niacinMg.toStringAsFixed(1)} mg'),
                                _NutrientRow('B5 / B6 / B7',
                                    '${nutrition.pantothenicAcidMg.toStringAsFixed(2)} mg / ${nutrition.vitaminB6Mg.toStringAsFixed(2)} mg / ${nutrition.biotinMcg.toStringAsFixed(1)} mcg'),
                                _NutrientRow('Folate / Vit B12',
                                    '${nutrition.folateMcg.round()} mcg / ${nutrition.vitaminB12Mcg.toStringAsFixed(2)} mcg'),
                                _NutrientRow('Magnesium / Phosphorus',
                                    '${nutrition.magnesiumMg.round()} mg / ${nutrition.phosphorusMg.round()} mg'),
                                _NutrientRow('Zinc / Selenium',
                                    '${nutrition.zincMg.toStringAsFixed(1)} mg / ${nutrition.seleniumMcg.toStringAsFixed(1)} mcg'),
                                _NutrientRow('Copper / Manganese',
                                    '${nutrition.copperMg.toStringAsFixed(2)} mg / ${nutrition.manganeseMg.toStringAsFixed(2)} mg'),
                                _NutrientRow('Chloride / Iodine',
                                    '${nutrition.chlorideMg.round()} mg / ${nutrition.iodineMcg.round()} mcg'),
                                _NutrientRow('Chromium / Molybdenum',
                                    '${nutrition.chromiumMcg.toStringAsFixed(1)} mcg / ${nutrition.molybdenumMcg.round()} mcg'),
                                if (nutrition.caffeineMg > 0)
                                  _NutrientRow('Caffeine',
                                      '${nutrition.caffeineMg.round()} mg'),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ];

              if (isWide) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 110),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1180),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ...titleAndDescriptionSection,
                          const SizedBox(height: 18),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    heroImageWidget,
                                    const SizedBox(height: 16),
                                    ...ingredientsSection,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                flex: constraints.maxWidth >= 1020 ? 6 : 5,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ...tagsAndMetaSection,
                                    const SizedBox(height: 14),
                                    ...servingsSection,
                                    const SizedBox(height: 16),
                                    ...equipmentSection,
                                    ...stepsSection,
                                    const SizedBox(height: 16),
                                    ...nutritionSection,
                                  ],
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

              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
                children: [
                  heroImageWidget,
                  const SizedBox(height: 14),
                  ...titleAndDescriptionSection,
                  const SizedBox(height: 12),
                  ...tagsAndMetaSection,
                  const SizedBox(height: 16),
                  ...servingsSection,
                  const SizedBox(height: 16),
                  ...equipmentSection,
                  ...ingredientsSection,
                  const SizedBox(height: 16),
                  ...stepsSection,
                  const SizedBox(height: 16),
                  ...nutritionSection,
                ],
              );
            },
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: StewPotColors.cardSurface,
                border: Border(top: BorderSide(color: StewPotColors.border)),
              ),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _openLogMealModal,
                          icon: const Icon(Icons.add_task_rounded, size: 18),
                          label: const Text('Log Meal'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => CookingModeScreen(
                                  controller: widget.controller,
                                  recipe: recipe,
                                  mealSlot: _defaultSlot,
                                  servings: _targetServings.toDouble(),
                                  scaleFactor: _recipeScaleFactor,
                                  appliedSubstitutions: _appliedSubstitutions,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.soup_kitchen_rounded, size: 20),
                          label: const Text('Start Cooking'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildIngredientRow(
    RecipeIngredient ingredient,
    Set<String> activePantryKeys,
  ) {
    final appliedSwap = _appliedSubstitutions[ingredient.ingredientKey];
    final availableSwaps = SubstitutionEngine.findSubstitutions(
      ingredientKey: ingredient.ingredientKey,
      pantry: widget.controller.pantry,
    );
    final hasSwaps = availableSwaps.isNotEmpty;
    final displayKey = appliedSwap?.substituteKey ?? ingredient.ingredientKey;
    final displayName = appliedSwap?.substituteName ?? ingredient.name;
    final inPantry = activePantryKeys.contains(displayKey);
    final scaledAmount = ingredient.formattedAmountForScale(_recipeScaleFactor);

    return InkWell(
      onLongPress: () => IngredientDetailModal.show(
        context,
        controller: widget.controller,
        ingredientKey: displayKey,
        fallbackName: displayName,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            IngredientPicture(ingredientKey: displayKey, size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: appliedSwap != null
                          ? StewPotColors.terracottaDeep
                          : StewPotColors.charcoal,
                    ),
                  ),
                  Text(
                    appliedSwap != null
                        ? '$scaledAmount • replaces ${ingredient.name}'
                        : '$scaledAmount${ingredient.note.isNotEmpty ? ' • ${ingredient.note}' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: StewPotColors.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
            if (hasSwaps) ...[
              const SizedBox(width: 6),
              // Compact Swap icon directly to the left of the Pantry button;
              // highlighted in warm terracotta when a swap is applied.
              Tooltip(
                message: appliedSwap != null
                    ? 'Substitution applied — tap to change or revert'
                    : 'Substitutions',
                child: InkWell(
                  onTap: () => _showSubstitutionsPicker(ingredient),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 34,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: appliedSwap != null
                          ? StewPotColors.terracotta
                          : StewPotColors.cream,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: appliedSwap != null
                            ? StewPotColors.terracottaDeep
                            : StewPotColors.border,
                        width: appliedSwap != null ? 1.5 : 1,
                      ),
                    ),
                    child: Icon(
                      Icons.swap_horiz_rounded,
                      size: 18,
                      color: appliedSwap != null
                          ? Colors.white
                          : StewPotColors.terracottaDeep,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 6),
            // One-click add/remove pantry button
            InkWell(
              onTap: () async {
                final added = await widget.controller
                    .toggleIngredientInPantryByKey(
                  displayKey,
                  fallbackName: displayName,
                );
                if (!mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(
                        added
                            ? 'Added $displayName to Pantry.'
                            : 'Removed $displayName from Pantry.',
                      ),
                      action: SnackBarAction(
                        label: 'Undo',
                        onPressed: () {
                          widget.controller.toggleIngredientInPantryByKey(
                            displayKey,
                            fallbackName: displayName,
                          );
                        },
                      ),
                    ),
                  );
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: inPantry ? StewPotColors.sageSoft : StewPotColors.cream,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: inPantry ? StewPotColors.sage : StewPotColors.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      inPantry
                          ? Icons.check_circle_rounded
                          : Icons.add_circle_outline_rounded,
                      size: 15,
                      color: inPantry
                          ? StewPotColors.sage
                          : StewPotColors.terracottaDeep,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      inPantry ? 'In Pantry' : 'Pantry',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: inPantry
                            ? StewPotColors.sage
                            : StewPotColors.charcoal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: StewPotColors.cardSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: StewPotColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: StewPotColors.mutedInk),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroBigStat extends StatelessWidget {
  const _MacroBigStat({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$value$unit',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: StewPotColors.charcoal,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: StewPotColors.mutedInk),
        ),
      ],
    );
  }
}

class _NutrientRow extends StatelessWidget {
  const _NutrientRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
