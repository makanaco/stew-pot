import 'package:material_ui/material_ui.dart';

import '../data/ingredient_catalog.dart';
import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/ingredient_picture.dart';

class CreateRecipeScreen extends StatefulWidget {
  const CreateRecipeScreen({super.key, required this.controller});

  final StewPotController controller;

  @override
  State<CreateRecipeScreen> createState() => _CreateRecipeScreenState();
}

class _CreateRecipeScreenState extends State<CreateRecipeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _sourceUrlCtrl = TextEditingController();
  final _imageUrlCtrl = TextEditingController();
  final _servingsCtrl = TextEditingController(text: '2');
  final _prepCtrl = TextEditingController(text: '10');
  final _cookCtrl = TextEditingController(text: '15');

  final _calCtrl = TextEditingController(text: '450');
  final _proCtrl = TextEditingController(text: '32');
  final _carbCtrl = TextEditingController(text: '42');
  final _fatCtrl = TextEditingController(text: '14');
  final _fiberCtrl = TextEditingController(text: '6');
  final _sodiumCtrl = TextEditingController(text: '420');

  final Set<MealSlot> _selectedSlots = {MealSlot.dinner};
  final Set<String> _selectedEquipment = {'skillet', 'knife_board'};
  final List<RecipeIngredient> _ingredients = [];
  final List<TextEditingController> _stepCtrls = [
    TextEditingController(text: 'Prep ingredients and heat cookware.'),
    TextEditingController(text: 'Cook until done, season to taste, and serve.'),
  ];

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
    _sodiumCtrl.dispose();
    for (final c in _stepCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _pickIngredient() {
    String query = '';
    final qtyCtrl = TextEditingController(text: '1');
    final unitCtrl = TextEditingController(text: 'cup');
    final customNameCtrl = TextEditingController();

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
            return item.name.toLowerCase().contains(query.toLowerCase());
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
                          decoration: const InputDecoration(labelText: 'Qty'),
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
                      hintText: 'Search catalog or type custom ingredient...',
                    ),
                    onChanged: (v) {
                      customNameCtrl.text = v;
                      setModalState(() => query = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length + (query.trim().isNotEmpty ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == filtered.length) {
                          final customName = query.trim();
                          return ListTile(
                            leading: IngredientPicture(
                              ingredientKey:
                                  IngredientCatalog.matchIngredientKey(
                                      customName),
                              size: 38,
                            ),
                            title: Text('Add "$customName"'),
                            subtitle: const Text('Custom ingredient'),
                            onTap: () {
                              setState(() {
                                _ingredients.add(
                                  RecipeIngredient(
                                    ingredientKey:
                                        IngredientCatalog.matchIngredientKey(
                                            customName),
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

    final recipe = Recipe(
      id: 'user_${DateTime.now().millisecondsSinceEpoch}',
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim().isEmpty
          ? 'Custom recipe created in Stew Pot.'
          : _descCtrl.text.trim(),
      mealSlots:
          _selectedSlots.isEmpty ? [MealSlot.dinner] : _selectedSlots.toList(),
      servings: int.tryParse(_servingsCtrl.text.trim()) ?? 2,
      prepMinutes: int.tryParse(_prepCtrl.text.trim()) ?? 10,
      cookMinutes: int.tryParse(_cookCtrl.text.trim()) ?? 15,
      ingredients: List.of(_ingredients),
      requiredEquipmentIds: _selectedEquipment.toList(),
      steps: steps.isEmpty
          ? const [
              CookingStep(
                stepNumber: 1,
                title: 'Prepare & cook',
                instruction: 'Combine ingredients and cook until ready.',
              ),
            ]
          : steps,
      nutritionPerServing: NutritionInfo(
        calories: double.tryParse(_calCtrl.text.trim()) ?? 400,
        proteinGrams: double.tryParse(_proCtrl.text.trim()) ?? 25,
        carbsGrams: double.tryParse(_carbCtrl.text.trim()) ?? 40,
        fatGrams: double.tryParse(_fatCtrl.text.trim()) ?? 14,
        fiberGrams: double.tryParse(_fiberCtrl.text.trim()) ?? 5,
        sodiumMg: double.tryParse(_sodiumCtrl.text.trim()) ?? 400,
      ),
      sourceName: 'My Kitchen',
      sourceUrl: _sourceUrlCtrl.text.trim().isEmpty
          ? null
          : _sourceUrlCtrl.text.trim(),
      imageUrl: _imageUrlCtrl.text.trim().isEmpty
          ? null
          : _imageUrlCtrl.text.trim(),
      tags: const ['Custom'],
      isUserCreated: true,
      createdAt: DateTime.now(),
    );

    await widget.controller.addRecipe(recipe, saveToFavorites: true);
    if (mounted) {
      Navigator.of(context).pop(recipe);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Recipe'),
        actions: [
          TextButton(
            onPressed: _saveRecipe,
            child: const Text(
              'Save',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            TextFormField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Recipe Title *',
                hintText: 'e.g., Hearty Turkey & Spinach Stew',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Short Description',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _sourceUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Optional Source URL',
                hintText: 'https://...',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _imageUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Optional Primary Image URL',
                hintText: 'https://.../photo.jpg',
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Meal Types',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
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
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _servingsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Servings'),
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
            const SizedBox(height: 18),
            Row(
              children: [
                const Text(
                  'Ingredients',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const Spacer(),
                FilledButton.tonalIcon(
                  onPressed: _pickIngredient,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Ingredient'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_ingredients.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'No ingredients added yet. Tap "Add Ingredient" to pick with visual icons.',
                    style: TextStyle(color: StewPotColors.mutedInk),
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (int i = 0; i < _ingredients.length; i++)
                      ListTile(
                        leading: IngredientPicture(
                          ingredientKey: _ingredients[i].ingredientKey,
                          size: 38,
                        ),
                        title: Text(_ingredients[i].name),
                        subtitle: Text(_ingredients[i].formattedAmount),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () =>
                              setState(() => _ingredients.removeAt(i)),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            const Text(
              'Nutrition Per Serving',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _calCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Calories'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _proCtrl,
                    keyboardType: TextInputType.number,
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
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Carbs (g)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _fatCtrl,
                    keyboardType: TextInputType.number,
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
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Fiber (g)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _sodiumCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Sodium (mg)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Equipment Needed',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: widget.controller.equipment.map((eq) {
                final selected = _selectedEquipment.contains(eq.id);
                return FilterChip(
                  label: Text(eq.name),
                  selected: selected,
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _selectedEquipment.add(eq.id);
                      } else {
                        _selectedEquipment.remove(eq.id);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Text(
                  'Basic Cooking Steps',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(
                    () => _stepCtrls.add(TextEditingController()),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Step'),
                ),
              ],
            ),
            for (int i = 0; i < _stepCtrls.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextFormField(
                  controller: _stepCtrls[i],
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Step ${i + 1}',
                    suffixIcon: _stepCtrls.length > 1
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () {
                              setState(() {
                                _stepCtrls[i].dispose();
                                _stepCtrls.removeAt(i);
                              });
                            },
                          )
                        : null,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saveRecipe,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Save Recipe to Library'),
            ),
          ],
        ),
      ),
    );
  }
}
