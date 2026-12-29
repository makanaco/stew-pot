import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/ingredient_catalog.dart';
import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/ingredient_picture.dart';

class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key, required this.controller});

  final StewPotController controller;

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  IngredientCategory? _selectedCategory;
  bool _shelfView = true;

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

  void _showIngredientDetailSheet(PantryItem item) {
    final profile = IngredientCatalog.findByKey(item.ingredientKey);
    bool showPerServing = true;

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
          final current = widget.controller.pantry
              .cast<PantryItem?>()
              .firstWhere((p) => p?.id == item.id, orElse: () => null);
          if (current == null) {
            return const SizedBox.shrink();
          }

          return StatefulBuilder(
            builder: (context, setModalState) {
              final nutrition = profile == null
                  ? null
                  : (showPerServing
                      ? profile.nutritionPerServing
                      : profile.nutritionPer100g);
              final days = current.daysUntilExpiration();
              final qtyText = current.quantity == current.quantity.roundToDouble()
                  ? current.quantity.toInt().toString()
                  : current.quantity.toStringAsFixed(1);

              return Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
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
                          IngredientPicture(
                            ingredientKey: current.ingredientKey,
                            category: current.category,
                            size: 56,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  current.name,
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${current.category.label} • ${current.category.shelfName}',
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
                      const SizedBox(height: 16),

                      // Quantity & Dates Control Card
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'On Hand',
                                    style: TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  const Spacer(),
                                  IconButton.outlined(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      if (current.quantity <= 1) {
                                        widget.controller
                                            .removePantryItem(current.id);
                                        Navigator.of(sheetCtx).pop();
                                      } else {
                                        widget.controller
                                            .adjustPantryQuantity(current.id, -1);
                                      }
                                    },
                                    icon: const Icon(Icons.remove, size: 18),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      '$qtyText ${current.unit}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  IconButton.outlined(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => widget.controller
                                        .adjustPantryQuantity(current.id, 1),
                                    icon: const Icon(Icons.add, size: 18),
                                  ),
                                ],
                              ),
                              const Divider(height: 18),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Expiration Date',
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
                                        firstDate: DateTime.now()
                                            .subtract(const Duration(days: 30)),
                                        lastDate: DateTime.now()
                                            .add(const Duration(days: 1825)),
                                      );
                                      if (picked != null) {
                                        await widget.controller
                                            .updatePantryItem(
                                          current.copyWith(
                                            expirationDate: picked,
                                          ),
                                        );
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.edit_calendar_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Change'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // USDA Accurate Macros Card
                      if (profile != null && nutrition != null) ...[
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'USDA Nutrition & Macros',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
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
                                      const ButtonSegment(
                                        value: false,
                                        label: Text('Per 100g'),
                                      ),
                                    ],
                                    selected: {showPerServing},
                                    onSelectionChanged: (s) => setModalState(
                                      () => showPerServing = s.first,
                                    ),
                                    style: const ButtonStyle(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _MacroCell(
                                      'Calories',
                                      '${nutrition.calories.round()}',
                                      'kcal',
                                    ),
                                    _MacroCell(
                                      'Protein',
                                      nutrition.proteinGrams.toStringAsFixed(1),
                                      'g',
                                    ),
                                    _MacroCell(
                                      'Carbs',
                                      nutrition.carbsGrams.toStringAsFixed(1),
                                      'g',
                                    ),
                                    _MacroCell(
                                      'Fat',
                                      nutrition.fatGrams.toStringAsFixed(1),
                                      'g',
                                    ),
                                  ],
                                ),
                                const Divider(height: 20),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 6,
                                  children: [
                                    _MicroChip(
                                      'Fiber',
                                      '${nutrition.fiberGrams.toStringAsFixed(1)}g',
                                    ),
                                    _MicroChip(
                                      'Sugar',
                                      '${nutrition.sugarGrams.toStringAsFixed(1)}g',
                                    ),
                                    _MicroChip(
                                      'Sat Fat',
                                      '${nutrition.saturatedFatGrams.toStringAsFixed(1)}g',
                                    ),
                                    _MicroChip(
                                      'Sodium',
                                      '${nutrition.sodiumMg.round()}mg',
                                    ),
                                    if (nutrition.potassiumMg > 0)
                                      _MicroChip(
                                        'Potassium',
                                        '${nutrition.potassiumMg.round()}mg',
                                      ),
                                    if (nutrition.calciumMg > 0)
                                      _MicroChip(
                                        'Calcium',
                                        '${nutrition.calciumMg.round()}mg',
                                      ),
                                    if (nutrition.ironMg > 0)
                                      _MicroChip(
                                        'Iron',
                                        '${nutrition.ironMg.toStringAsFixed(1)}mg',
                                      ),
                                    if (nutrition.vitaminCMg > 0)
                                      _MicroChip(
                                        'Vit C',
                                        '${nutrition.vitaminCMg.toStringAsFixed(1)}mg',
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            widget.controller.removePantryItem(current.id);
                            Navigator.of(sheetCtx).pop();
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: StewPotColors.danger,
                            side: const BorderSide(color: StewPotColors.danger),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Remove from Pantry'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showAddIngredientSheet({IngredientCategory? initialCategory}) {
    String query = '';
    IngredientCategory? categoryFilter = initialCategory;
    IngredientProfile? selectedProfile;
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '2');
    final unitCtrl = TextEditingController(text: 'cup');
    DateTime expirationDate = DateTime.now().add(const Duration(days: 7));

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          final catalogMatches = IngredientCatalog.items.where((item) {
            if (categoryFilter != null && item.category != categoryFilter) {
              return false;
            }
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
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.82,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add to Pantry (${IngredientCatalog.items.length} USDA Ingredients)',
                    style: const TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'Search or Type Ingredient',
                      hintText: 'e.g., Smoked Paprika, Salmon, Mango...',
                    ),
                    onChanged: (v) {
                      setModalState(() {
                        query = v;
                        selectedProfile = null;
                      });
                    },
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
                          decoration:
                              const InputDecoration(labelText: 'Quantity'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: unitCtrl,
                          decoration: const InputDecoration(labelText: 'Unit'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: expirationDate,
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 7)),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 1825)),
                            );
                            if (picked != null) {
                              setModalState(() => expirationDate = picked);
                            }
                          },
                          child: InputDecorator(
                            decoration:
                                const InputDecoration(labelText: 'Expires'),
                            child: Text(
                              DateFormat.MMMd().format(expirationDate),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected: categoryFilter == null,
                          onSelected: (_) =>
                              setModalState(() => categoryFilter = null),
                        ),
                        for (final cat in IngredientCategory.values) ...[
                          const SizedBox(width: 6),
                          ChoiceChip(
                            label: Text(cat.label),
                            selected: categoryFilter == cat,
                            onSelected: (_) =>
                                setModalState(() => categoryFilter = cat),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisExtent: 118,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: catalogMatches.length,
                      itemBuilder: (context, index) {
                        final profile = catalogMatches[index];
                        final isSelected = selectedProfile?.key == profile.key;
                        final n100 = profile.nutritionPer100g;
                        return InkWell(
                          onTap: () {
                            setModalState(() {
                              selectedProfile = profile;
                              nameCtrl.text = profile.name;
                              unitCtrl.text = profile.defaultUnit;
                              expirationDate = DateTime.now().add(
                                Duration(days: profile.typicalShelfLifeDays),
                              );
                            });
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(7),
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
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IngredientPicture(
                                  ingredientKey: profile.key,
                                  category: profile.category,
                                  size: 38,
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  profile.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    height: 1.15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${n100.calories.round()} kcal • ${n100.proteinGrams.round()}P',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    color: StewPotColors.mutedInk,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (selectedProfile != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: StewPotColors.sageSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${selectedProfile!.servingLabel}: ${selectedProfile!.nutritionPerServing.calories.round()} kcal • ${selectedProfile!.nutritionPerServing.proteinGrams.toStringAsFixed(1)}g P • ${selectedProfile!.nutritionPerServing.carbsGrams.toStringAsFixed(1)}g C • ${selectedProfile!.nutritionPerServing.fatGrams.toStringAsFixed(1)}g F',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: StewPotColors.sage,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final rawName = nameCtrl.text.trim();
                        if (rawName.isEmpty) return;
                        final key = selectedProfile?.key ??
                            IngredientCatalog.matchIngredientKey(rawName);
                        final cat = selectedProfile?.category ??
                            categoryFilter ??
                            IngredientCatalog.inferCategory(key);
                        final qty = double.tryParse(qtyCtrl.text.trim()) ?? 1;
                        final item = PantryItem(
                          id: 'p_${DateTime.now().millisecondsSinceEpoch}',
                          ingredientKey: key,
                          name: rawName,
                          category: cat,
                          quantity: qty > 0 ? qty : 1,
                          unit: unitCtrl.text.trim().isEmpty
                              ? 'unit'
                              : unitCtrl.text.trim(),
                          addedDate: DateTime.now(),
                          expirationDate: expirationDate,
                        );
                        await widget.controller.addPantryItem(item);
                        if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                      },
                      child: const Text('Place on Pantry Shelf'),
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

  Future<void> _showAddEquipmentDialog() async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Add Cooking Equipment'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Equipment Name',
            hintText: 'e.g., Instant Pot, Cast Iron Griddle, Wok',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await widget.controller
                  .addCustomEquipment(ctrl.text, 'Custom Gear');
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
            },
            child: const Text('Add'),
          ),
        ],
      ),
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
              Tab(text: 'Ingredients (${ctrl.pantry.length})'),
              Tab(
                text:
                    'Equipment (${ctrl.equipment.where((e) => e.isOwned).length}/${ctrl.equipment.length})',
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildIngredientsTab(ctrl),
              _buildEquipmentTab(ctrl),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildIngredientsTab(StewPotController ctrl) {
    final allItems = ctrl.pantry;
    final expiringSoon = allItems.where((i) => i.isExpiringSoon()).length;
    final expired = allItems.where((i) => i.isExpired()).length;

    final filteredItems = _selectedCategory == null
        ? allItems
        : allItems.where((i) => i.category == _selectedCategory).toList();

    final grouped = <IngredientCategory, List<PantryItem>>{};
    for (final cat in IngredientCategory.values) {
      final catItems =
          filteredItems.where((item) => item.category == cat).toList();
      if (catItems.isNotEmpty) {
        grouped[cat] = catItems;
      }
    }

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
          children: [
            Row(
              children: [
                _CountBadge(
                  label: 'Total',
                  count: allItems.length,
                  bg: StewPotColors.cardSurface,
                  fg: StewPotColors.charcoal,
                ),
                const SizedBox(width: 8),
                _CountBadge(
                  label: 'Use Soon',
                  count: expiringSoon,
                  bg: StewPotColors.saffronSoft,
                  fg: StewPotColors.terracottaDeep,
                ),
                const SizedBox(width: 8),
                _CountBadge(
                  label: 'Expired',
                  count: expired,
                  bg: StewPotColors.dangerSoft,
                  fg: StewPotColors.danger,
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip:
                      _shelfView ? 'Switch to List View' : 'Switch to Shelves',
                  onPressed: () => setState(() => _shelfView = !_shelfView),
                  icon: Icon(
                    _shelfView
                        ? Icons.view_list_rounded
                        : Icons.shelves,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All Shelves'),
                    selected: _selectedCategory == null,
                    onSelected: (_) => setState(() => _selectedCategory = null),
                  ),
                  for (final cat in IngredientCategory.values) ...[
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text(cat.label),
                      selected: _selectedCategory == cat,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (filteredItems.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    _selectedCategory == null
                        ? 'Your pantry shelves are empty. Tap + Add Ingredient to stock them!'
                        : 'Nothing on your ${_selectedCategory!.label} shelf yet. Tap + Add Ingredient to add some!',
                    style: const TextStyle(color: StewPotColors.mutedInk),
                  ),
                ),
              )
            else if (_shelfView) ...[
              for (final entry in grouped.entries) ...[
                if (entry.key == IngredientCategory.spice)
                  _VirtualSpiceRackSection(
                    items: entry.value,
                    onTapItem: _showIngredientDetailSheet,
                    onAddHere: () => _showAddIngredientSheet(
                      initialCategory: IngredientCategory.spice,
                    ),
                  )
                else
                  _VirtualShelfSection(
                    category: entry.key,
                    items: entry.value,
                    onTapItem: _showIngredientDetailSheet,
                    onAddHere: () =>
                        _showAddIngredientSheet(initialCategory: entry.key),
                  ),
                const SizedBox(height: 18),
              ],
            ] else ...[
              for (final item in filteredItems)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _PantryListCard(
                    item: item,
                    onTap: () => _showIngredientDetailSheet(item),
                    onAdjust: (delta) =>
                        ctrl.adjustPantryQuantity(item.id, delta),
                  ),
                ),
            ],
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            onPressed: () =>
                _showAddIngredientSheet(initialCategory: _selectedCategory),
            backgroundColor: StewPotColors.terracotta,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Ingredient'),
          ),
        ),
      ],
    );
  }

  Widget _buildEquipmentTab(StewPotController ctrl) {
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
          children: [
            const Text(
              'Tap the cooking equipment you have available. Stew Pot automatically tailors daily meal suggestions to your kitchen gear.',
              style: TextStyle(fontSize: 13, color: StewPotColors.mutedInk),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 86,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: ctrl.equipment.length,
              itemBuilder: (context, index) {
                final gear = ctrl.equipment[index];
                return InkWell(
                  onTap: () => ctrl.toggleEquipment(gear.id),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: gear.isOwned
                          ? StewPotColors.sageSoft
                          : StewPotColors.cardSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: gear.isOwned
                            ? StewPotColors.sage
                            : StewPotColors.border,
                        width: gear.isOwned ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _equipmentIcon(gear.id),
                          size: 22,
                          color: gear.isOwned
                              ? StewPotColors.sage
                              : StewPotColors.mutedInk,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                gear.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                gear.isOwned ? 'Owned' : 'Not owned',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: gear.isOwned
                                      ? StewPotColors.sage
                                      : StewPotColors.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            onPressed: _showAddEquipmentDialog,
            backgroundColor: StewPotColors.sage,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Gear'),
          ),
        ),
      ],
    );
  }

  IconData _equipmentIcon(String id) {
    return switch (id) {
      'stew_pot' => Icons.soup_kitchen_rounded,
      'skillet' => Icons.local_fire_department_rounded,
      'oven' => Icons.kitchen_rounded,
      'air_fryer' => Icons.air_rounded,
      'blender' => Icons.blender_rounded,
      'microwave' => Icons.microwave_rounded,
      'grill' => Icons.outdoor_grill_rounded,
      'knife_board' => Icons.restaurant_rounded,
      _ => Icons.countertops_outlined,
    };
  }
}

/// Visual wooden pantry shelf displaying a category's ingredients seated on an oak plank.
class _VirtualShelfSection extends StatelessWidget {
  const _VirtualShelfSection({
    required this.category,
    required this.items,
    required this.onTapItem,
    required this.onAddHere,
  });

  final IngredientCategory category;
  final List<PantryItem> items;
  final ValueChanged<PantryItem> onTapItem;
  final VoidCallback onAddHere;

  @override
  Widget build(BuildContext context) {
    final isChilled = category == IngredientCategory.protein ||
        category == IngredientCategory.dairy ||
        category == IngredientCategory.vegetable;

    final shelfTopColor =
        isChilled ? const Color(0xFFE6EEF2) : const Color(0xFFD7B28A);
    final shelfEdgeColor =
        isChilled ? const Color(0xFFB5CBD6) : const Color(0xFF9F754C);
    final backdropColor =
        isChilled ? const Color(0xFFF3F8FA) : const Color(0xFFF7EFE6);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _categoryIcon(category),
              size: 18,
              color: StewPotColors.terracottaDeep,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: category.label,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: StewPotColors.charcoal,
                      ),
                    ),
                    TextSpan(
                      text: '  •  ${category.shelfName}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: StewPotColors.mutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Add to ${category.label}',
              onPressed: onAddHere,
              icon: const Icon(
                Icons.add_circle_outline_rounded,
                size: 20,
                color: StewPotColors.terracotta,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: backdropColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: StewPotColors.border),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 152,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) => _ShelfItemTile(
                    item: items[index],
                    onTap: () => onTapItem(items[index]),
                  ),
                ),
              ),
              // Visual wooden / chilled glass shelf plank
              Container(
                height: 14,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [shelfTopColor, shelfEdgeColor],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(17),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  IconData _categoryIcon(IngredientCategory cat) {
    return switch (cat) {
      IngredientCategory.fruit => Icons.eco_rounded,
      IngredientCategory.vegetable => Icons.grass_rounded,
      IngredientCategory.protein => Icons.set_meal_rounded,
      IngredientCategory.dairy => Icons.egg_alt_outlined,
      IngredientCategory.dryGoods => Icons.inventory_2_outlined,
      IngredientCategory.spice => Icons.auto_awesome_rounded,
      IngredientCategory.condiment => Icons.water_drop_outlined,
      IngredientCategory.liquid => Icons.soup_kitchen_outlined,
    };
  }
}

class _ShelfItemTile extends StatelessWidget {
  const _ShelfItemTile({required this.item, required this.onTap});

  final PantryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final profile = IngredientCatalog.findByKey(item.ingredientKey);
    final days = item.daysUntilExpiration();
    final qtyText = item.quantity == item.quantity.roundToDouble()
        ? item.quantity.toInt().toString()
        : item.quantity.toStringAsFixed(1);

    final Color badgeColor;
    final String badgeText;
    if (days < 0) {
      badgeColor = StewPotColors.danger;
      badgeText = 'Exp';
    } else if (days == 0) {
      badgeColor = StewPotColors.danger;
      badgeText = 'Today';
    } else if (days <= 3) {
      badgeColor = StewPotColors.saffron;
      badgeText = '${days}d';
    } else {
      badgeColor = StewPotColors.sage;
      badgeText = '${days}d';
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 112,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: StewPotColors.cardSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: days <= 3
                ? badgeColor.withValues(alpha: 0.55)
                : StewPotColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$qtyText ${item.unit}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: StewPotColors.mutedInk,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            IngredientPicture(
              ingredientKey: item.ingredientKey,
              category: item.category,
              size: 40,
            ),
            Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                height: 1.12,
              ),
            ),
            if (profile != null)
              Text(
                '${profile.nutritionPer100g.calories.round()} kcal',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: StewPotColors.mutedInk,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dedicated visual Virtual Spice Rack with wooden backboard, metal rail, and glass spice jars.
class _VirtualSpiceRackSection extends StatelessWidget {
  const _VirtualSpiceRackSection({
    required this.items,
    required this.onTapItem,
    required this.onAddHere,
  });

  final List<PantryItem> items;
  final ValueChanged<PantryItem> onTapItem;
  final VoidCallback onAddHere;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.auto_awesome_rounded,
              size: 18,
              color: StewPotColors.terracottaDeep,
            ),
            const SizedBox(width: 7),
            const Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Spices',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: StewPotColors.charcoal,
                      ),
                    ),
                    TextSpan(
                      text: '  •  Virtual Spice Rack',
                      style: TextStyle(
                        fontSize: 12,
                        color: StewPotColors.mutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Add Spice',
              onPressed: onAddHere,
              icon: const Icon(
                Icons.add_circle_outline_rounded,
                size: 20,
                color: StewPotColors.terracotta,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF5A4030), Color(0xFF3E2A1E)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF2D1D14), width: 1.5),
          ),
          child: Column(
            children: [
              Stack(
                children: [
                  SizedBox(
                    height: 124,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) => _SpiceJarTile(
                        item: items[index],
                        onTap: () => onTapItem(items[index]),
                      ),
                    ),
                  ),
                  // Subtle metal spice rack guardrail bar across bottom third
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 18,
                    child: IgnorePointer(
                      child: Container(
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD5C4A1).withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                height: 12,
                decoration: const BoxDecoration(
                  color: Color(0xFF7B563E),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SpiceJarTile extends StatelessWidget {
  const _SpiceJarTile({required this.item, required this.onTap});

  final PantryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final spiceColor = IngredientPicture.spiceColorForKey(item.ingredientKey);
    final shortName = item.name
        .replaceFirst('Ground ', '')
        .replaceFirst('Dried ', '')
        .replaceFirst('Crushed ', '');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            // Wooden / cork shaker lid
            Container(
              width: 42,
              height: 13,
              decoration: BoxDecoration(
                color: const Color(0xFFC69C6D),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(5),
                ),
                border: Border.all(color: const Color(0xFF8F6A43)),
              ),
            ),
            // Glass spice jar body
            Expanded(
              child: Container(
                width: 66,
                decoration: BoxDecoration(
                  color: spiceColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                    bottom: Radius.circular(12),
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.45),
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: Container(
                    width: 56,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF6F0).withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          shortName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: StewPotColors.charcoal,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PantryListCard extends StatelessWidget {
  const _PantryListCard({
    required this.item,
    required this.onTap,
    required this.onAdjust,
  });

  final PantryItem item;
  final VoidCallback onTap;
  final ValueChanged<double> onAdjust;

  @override
  Widget build(BuildContext context) {
    final profile = IngredientCatalog.findByKey(item.ingredientKey);
    final days = item.daysUntilExpiration();
    final qtyText = item.quantity == item.quantity.roundToDouble()
        ? item.quantity.toInt().toString()
        : item.quantity.toStringAsFixed(1);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              IngredientPicture(
                ingredientKey: item.ingredientKey,
                category: item.category,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      '${item.category.label} • $qtyText ${item.unit} • ${days < 0 ? 'Expired' : '${days}d left'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: StewPotColors.mutedInk,
                      ),
                    ),
                    if (profile != null)
                      Text(
                        '${profile.nutritionPer100g.calories.round()} kcal • ${profile.nutritionPer100g.proteinGrams.round()}g P • ${profile.nutritionPer100g.carbsGrams.round()}g C • ${profile.nutritionPer100g.fatGrams.round()}g F / 100g',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: StewPotColors.sage,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => onAdjust(-1),
                icon: const Icon(Icons.remove_circle_outline, size: 20),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => onAdjust(1),
                icon: const Icon(Icons.add_circle_outline, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MacroCell extends StatelessWidget {
  const _MacroCell(this.label, this.value, this.unit);
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$value$unit',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: StewPotColors.mutedInk),
        ),
      ],
    );
  }
}

class _MicroChip extends StatelessWidget {
  const _MicroChip(this.label, this.value);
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

class _CountBadge extends StatelessWidget {
  const _CountBadge({
    required this.label,
    required this.count,
    required this.bg,
    required this.fg,
  });

  final String label;
  final int count;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: StewPotColors.border),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: StewPotColors.mutedInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
