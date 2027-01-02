import 'package:material_ui/material_ui.dart';

import '../data/ingredient_catalog.dart';
import '../data/ingredient_micronutrients.dart';
import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/ingredient_picture.dart';
import '../widgets/recipe_hero_image.dart';

/// Unified screen for creating a new recipe OR editing any existing recipe
/// (including imported and built-in recipes).
class CreateRecipeScreen extends StatefulWidget {
  const CreateRecipeScreen({
    super.key,
    required this.controller,
    this.initialRecipe,
    this.isDraft = false,
  });

  final StewPotController controller;
  final Recipe? initialRecipe;
  final bool isDraft;

  bool get isEditing => initialRecipe != null && !isDraft;

  @override
  State<CreateRecipeScreen> createState() => _CreateRecipeScreenState();
}

class _CreateRecipeScreenState extends State<CreateRecipeScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _sourceUrlCtrl;
  late final TextEditingController _imageUrlCtrl;
  late final TextEditingController _servingsCtrl;
  late final TextEditingController _prepCtrl;
  late final TextEditingController _cookCtrl;

  late final TextEditingController _calCtrl;
  late final TextEditingController _proCtrl;
  late final TextEditingController _carbCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _fiberCtrl;
  late final TextEditingController _sugarCtrl;
  late final TextEditingController _satFatCtrl;
  late final TextEditingController _sodiumCtrl;

  late final Set<MealSlot> _selectedSlots;
  late final Set<String> _selectedEquipment;
  late final List<RecipeIngredient> _ingredients;
  late final List<TextEditingController> _stepCtrls;
  late bool _useCalculatedNutrition;

  @override
  void initState() {
    super.initState();
    final r = widget.initialRecipe;
    final n = r?.nutritionPerServing;

    _titleCtrl = TextEditingController(text: r?.title ?? '');
    _descCtrl = TextEditingController(text: r?.description ?? '');
    _sourceUrlCtrl = TextEditingController(text: r?.sourceUrl ?? '');
    _imageUrlCtrl = TextEditingController(text: r?.imageUrl ?? '');
    _servingsCtrl = TextEditingController(text: '${r?.servings ?? 2}');
    _prepCtrl = TextEditingController(text: '${r?.prepMinutes ?? 10}');
    _cookCtrl = TextEditingController(text: '${r?.cookMinutes ?? 15}');

    _calCtrl = TextEditingController(
      text: n != null ? _fmtNum(n.calories) : '450',
    );
    _proCtrl = TextEditingController(
      text: n != null ? _fmtNum(n.proteinGrams) : '32',
    );
    _carbCtrl = TextEditingController(
      text: n != null ? _fmtNum(n.carbsGrams) : '42',
    );
    _fatCtrl = TextEditingController(
      text: n != null ? _fmtNum(n.fatGrams) : '14',
    );
    _fiberCtrl = TextEditingController(
      text: n != null ? _fmtNum(n.fiberGrams) : '6',
    );
    _sugarCtrl = TextEditingController(
      text: n != null ? _fmtNum(n.sugarGrams) : '4',
    );
    _satFatCtrl = TextEditingController(
      text: n != null ? _fmtNum(n.saturatedFatGrams) : '3',
    );
    _sodiumCtrl = TextEditingController(
      text: n != null ? _fmtNum(n.sodiumMg) : '420',
    );

    _selectedSlots = r != null && r.mealSlots.isNotEmpty
        ? Set<MealSlot>.from(r.mealSlots)
        : {MealSlot.dinner};
    _selectedEquipment = r != null && r.requiredEquipmentIds.isNotEmpty
        ? Set<String>.from(r.requiredEquipmentIds)
        : {'skillet', 'knife_board'};
    _ingredients = r != null
        ? List<RecipeIngredient>.from(r.ingredients)
        : <RecipeIngredient>[];
    _stepCtrls = r != null && r.steps.isNotEmpty
        ? r.steps
            .map((s) => TextEditingController(text: s.instruction))
            .toList()
        : [
            TextEditingController(text: 'Prep ingredients and heat cookware.'),
            TextEditingController(
              text: 'Cook until done, season to taste, and serve.',
            ),
          ];
    _useCalculatedNutrition = r?.useCalculatedNutrition ?? false;
  }

  static String _fmtNum(double v) {
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(1);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _sourceUrlCtrl.dispose();
    _imageUrlCtrl.dispose();
    _servingsCtrl.dispose();
    _prepCtrl.dispose();
    _cookCtrl.dispose();
    _calCtrl.dispose();
    _proCtrl.dispose();
    _carbCtrl.dispose();
    _fatCtrl.dispose();
    _fiberCtrl.dispose();
    _sugarCtrl.dispose();
    _satFatCtrl.dispose();
    _sodiumCtrl.dispose();
    for (final c in _stepCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  NutritionInfo _previewCalculatedNutrition() {
    final servings = int.tryParse(_servingsCtrl.text.trim()) ?? 1;
    return HealthConnectNutrientEnricher.calculateFromIngredients(
      _ingredients,
      servings: servings > 0 ? servings : 1,
    );
  }

  void _pickIngredient() {
    String query = '';
    final qtyCtrl = TextEditingController(text: '1');
    final unitCtrl = TextEditingController(text: 'cup');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final filtered = IngredientCatalog.items.where((item) {
            if (query.isEmpty) return true;
            final q = query.toLowerCase();
            return item.name.toLowerCase().contains(q) ||
                item.aliases.any((a) => a.toLowerCase().contains(q));
          }).toList();

          return Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              top: 16,
              bottom: MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Add Ingredient',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(labelText: 'Amount'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: unitCtrl,
                          decoration: const InputDecoration(labelText: 'Unit'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search or type an ingredient...',
                    ),
                    onChanged: (v) => setModalState(() => query = v),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      itemCount:
                          filtered.length + (query.trim().isNotEmpty ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == filtered.length) {
                          final customName = query.trim();
                          return ListTile(
                            leading: IngredientPicture(
                              ingredientKey:
                                  IngredientCatalog.matchIngredientKey(
                                customName,
                              ),
                              size: 38,
                            ),
                            title: Text('Add "$customName"'),
                            onTap: () {
                              setState(() {
                                _ingredients.add(
                                  RecipeIngredient(
                                    ingredientKey:
                                        IngredientCatalog.matchIngredientKey(
                                      customName,
                                    ),
                                    name: customName,
                                    quantity:
                                        double.tryParse(qtyCtrl.text.trim()) ??
                                            1,
                                    unit: unitCtrl.text.trim(),
                                  ),
                                );
                              });
                              Navigator.of(context).pop();
                            },
                          );
                        }
                        final profile = filtered[index];
                        return ListTile(
                          leading: IngredientPicture(
                            ingredientKey: profile.key,
                            size: 38,
                          ),
                          title: Text(profile.name),
                          subtitle: Text(profile.category.label),
                          onTap: () {
                            setState(() {
                              _ingredients.add(
                                RecipeIngredient(
                                  ingredientKey: profile.key,
                                  name: profile.name,
                                  quantity:
                                      double.tryParse(qtyCtrl.text.trim()) ?? 1,
                                  unit: unitCtrl.text.trim().isEmpty
                                      ? profile.defaultUnit
                                      : unitCtrl.text.trim(),
                                ),
                              );
                            });
                            Navigator.of(context).pop();
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _editIngredientAt(int index) {
    final current = _ingredients[index];
    final nameCtrl = TextEditingController(text: current.name);
    final qtyCtrl = TextEditingController(text: _fmtNum(current.quantity));
    final unitCtrl = TextEditingController(text: current.unit);

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Edit Ingredient'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Ingredient Name'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Amount'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: unitCtrl,
                    decoration: const InputDecoration(labelText: 'Unit'),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final cleanName = nameCtrl.text.trim();
              if (cleanName.isEmpty) return;
              final newKey = cleanName.toLowerCase() ==
                      current.name.toLowerCase()
                  ? current.ingredientKey
                  : IngredientCatalog.matchIngredientKey(cleanName);
              setState(() {
                _ingredients[index] = RecipeIngredient(
                  ingredientKey: newKey,
                  name: cleanName,
                  quantity:
                      double.tryParse(qtyCtrl.text.trim()) ?? current.quantity,
                  unit: unitCtrl.text.trim(),
                  note: current.note,
                  optional: current.optional,
                );
              });
              Navigator.of(dialogCtx).pop();
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveRecipe() async {
    if (!_formKey.currentState!.validate()) return;
    if (_ingredients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one ingredient.')),
      );
      return;
    }

    final steps = <CookingStep>[];
    for (int i = 0; i < _stepCtrls.length; i++) {
      final text = _stepCtrls[i].text.trim();
      if (text.isNotEmpty) {
        steps.add(
          CookingStep(
            stepNumber: steps.length + 1,
            title: 'Step ${steps.length + 1}',
            instruction: text,
          ),
        );
      }
    }

    final existing = widget.initialRecipe;
    final existingMicros = existing?.nutritionPerServing ?? NutritionInfo.zero;
    final editedNutrition = NutritionInfo(
      calories: double.tryParse(_calCtrl.text.trim()) ?? 0,
      proteinGrams: double.tryParse(_proCtrl.text.trim()) ?? 0,
      carbsGrams: double.tryParse(_carbCtrl.text.trim()) ?? 0,
      fatGrams: double.tryParse(_fatCtrl.text.trim()) ?? 0,
      fiberGrams: double.tryParse(_fiberCtrl.text.trim()) ?? 0,
      sugarGrams: double.tryParse(_sugarCtrl.text.trim()) ?? 0,
      saturatedFatGrams: double.tryParse(_satFatCtrl.text.trim()) ?? 0,
      sodiumMg: double.tryParse(_sodiumCtrl.text.trim()) ?? 0,
    ).mergeMissingFrom(existingMicros);

    final servings = (int.tryParse(_servingsCtrl.text.trim()) ?? 2).clamp(1, 50);
    final prepMinutes =
        (int.tryParse(_prepCtrl.text.trim()) ?? 10).clamp(0, 600);
    final cookMinutes =
        (int.tryParse(_cookCtrl.text.trim()) ?? 15).clamp(0, 1440);
    final cleanSourceUrl = _sourceUrlCtrl.text.trim();
    final cleanImageUrl = _imageUrlCtrl.text.trim();
    final resolvedSteps = steps.isEmpty
        ? const [
            CookingStep(
              stepNumber: 1,
              title: 'Prepare & cook',
              instruction: 'Combine ingredients and cook until ready.',
            ),
          ]
        : steps;

    if (widget.isEditing && existing != null) {
      final updated = existing.copyWith(
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        mealSlots: _selectedSlots.isEmpty
            ? [MealSlot.dinner]
            : _selectedSlots.toList(),
        servings: servings,
        prepMinutes: prepMinutes,
        cookMinutes: cookMinutes,
        ingredients: List.of(_ingredients),
        requiredEquipmentIds: _selectedEquipment.toList(),
        steps: resolvedSteps,
        nutritionPerServing: editedNutrition,
        sourceUrl: cleanSourceUrl.isEmpty ? null : cleanSourceUrl,
        clearSourceUrl: cleanSourceUrl.isEmpty,
        imageUrl: cleanImageUrl.isEmpty ? null : cleanImageUrl,
        clearImageUrl: cleanImageUrl.isEmpty,
        useCalculatedNutrition: _useCalculatedNutrition,
      );
      final persisted = await widget.controller.updateRecipe(updated);
      if (mounted) {
        Navigator.of(context).pop(persisted);
      }
      return;
    }

    final recipe = Recipe(
      id: 'user_${DateTime.now().millisecondsSinceEpoch}',
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim().isEmpty
          ? 'Custom recipe created in Stew Pot.'
          : _descCtrl.text.trim(),
      mealSlots:
          _selectedSlots.isEmpty ? [MealSlot.dinner] : _selectedSlots.toList(),
      servings: servings,
      prepMinutes: prepMinutes,
      cookMinutes: cookMinutes,
      ingredients: List.of(_ingredients),
      requiredEquipmentIds: _selectedEquipment.toList(),
      steps: resolvedSteps,
      nutritionPerServing: editedNutrition,
      sourceName: widget.isDraft && existing != null
          ? existing.sourceName
          : 'My Kitchen',
      sourceUrl: cleanSourceUrl.isEmpty ? null : cleanSourceUrl,
      imageUrl: cleanImageUrl.isEmpty ? null : cleanImageUrl,
      tags: widget.isDraft && existing != null && existing.tags.isNotEmpty
          ? existing.tags
          : const ['Custom'],
      isUserCreated: true,
      useCalculatedNutrition: _useCalculatedNutrition,
      createdAt: DateTime.now(),
    );

    await widget.controller.addRecipe(recipe, saveToFavorites: true);
    if (mounted) {
      Navigator.of(context).pop(recipe);
    }
  }

  @override
  Widget build(BuildContext context) {
    final previewCalc = _previewCalculatedNutrition();
    final imagePreviewUrl = _imageUrlCtrl.text.trim();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing
              ? 'Edit Recipe'
              : widget.isDraft
                  ? 'Review Scanned Recipe'
                  : 'Create Recipe',
        ),
        actions: [
          TextButton(
            onPressed: _saveRecipe,
            child: Text(
              widget.isEditing ? 'Save Changes' : 'Save',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            // Live Image Preview
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: RecipeHeroImage(
                imageUrl: imagePreviewUrl.isEmpty ? null : imagePreviewUrl,
                width: double.infinity,
                height: 150,
                borderRadius: 16,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _imageUrlCtrl,
              decoration: InputDecoration(
                labelText: 'Photo Link',
                hintText: 'https://...',
                suffixIcon: imagePreviewUrl.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear photo',
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _imageUrlCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Recipe Name *',
                hintText: 'e.g., Hearty Turkey & Spinach Stew',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a recipe name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _sourceUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Source Website Link (optional)',
                hintText: 'https://...',
              ),
            ),
            const SizedBox(height: 16),

            // Meal Slots
            const Text(
              'Meal Type',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: MealSlot.values.map((slot) {
                final selected = _selectedSlots.contains(slot);
                return FilterChip(
                  label: Text(slot.label),
                  selected: selected,
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _selectedSlots.add(slot);
                      } else if (_selectedSlots.length > 1) {
                        _selectedSlots.remove(slot);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Servings, Prep, Cook
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _servingsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Servings'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _prepCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Prep (min)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _cookCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Cook (min)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Ingredients
            Row(
              children: [
                const Text(
                  'Ingredients',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _pickIngredient,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
            if (_ingredients.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Tap Add to include ingredients.',
                    style: TextStyle(color: StewPotColors.mutedInk),
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (int i = 0; i < _ingredients.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, color: StewPotColors.border),
                      ListTile(
                        dense: true,
                        leading: IngredientPicture(
                          ingredientKey: _ingredients[i].ingredientKey,
                          size: 36,
                        ),
                        title: Text(
                          _ingredients[i].name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(_ingredients[i].formattedAmount),
                        onTap: () => _editIngredientAt(i),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit measurement',
                              onPressed: () => _editIngredientAt(i),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                            ),
                            IconButton(
                              tooltip: 'Remove ingredient',
                              onPressed: () =>
                                  setState(() => _ingredients.removeAt(i)),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: StewPotColors.mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 20),

            // Cooking Steps
            Row(
              children: [
                const Text(
                  'Cooking Steps',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(
                    () => _stepCtrls.add(TextEditingController()),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Step'),
                ),
              ],
            ),
            for (int i = 0; i < _stepCtrls.length; i++) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: StewPotColors.terracottaSoft,
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: StewPotColors.terracottaDeep,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _stepCtrls[i],
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: 'Step ${i + 1} instruction...',
                        ),
                      ),
                    ),
                    if (_stepCtrls.length > 1)
                      IconButton(
                        onPressed: () {
                          final removed = _stepCtrls.removeAt(i);
                          removed.dispose();
                          setState(() {});
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: StewPotColors.mutedInk,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            // Nutrition Mode & Recipe-Level Nutrition
            const Text(
              'Nutrition (Per Serving)',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Recipe')),
                  ButtonSegment(value: true, label: Text('From Ingredients')),
                ],
                selected: {_useCalculatedNutrition},
                onSelectionChanged: (s) =>
                    setState(() => _useCalculatedNutrition = s.first),
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
            if (_ingredients.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: _useCalculatedNutrition
                      ? StewPotColors.sageSoft
                      : StewPotColors.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _useCalculatedNutrition
                        ? StewPotColors.sage
                        : StewPotColors.border,
                  ),
                ),
                child: Text(
                  'Ingredient total: ${previewCalc.calories.round()} kcal • ${previewCalc.proteinGrams.round()}g P • ${previewCalc.carbsGrams.round()}g C • ${previewCalc.fatGrams.round()}g F',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: StewPotColors.charcoal,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _calCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Calories'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _proCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Protein (g)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _carbCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Carbs (g)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _fatCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Fat (g)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _fiberCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Fiber (g)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _sugarCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Sugar (g)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _satFatCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Sat Fat (g)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _sodiumCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Sodium (mg)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saveRecipe,
                icon: const Icon(Icons.check_rounded, size: 19),
                label: Text(
                  widget.isEditing ? 'Save Changes' : 'Save Recipe',
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
