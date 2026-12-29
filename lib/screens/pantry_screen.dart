import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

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

  void _showAddIngredientSheet() {
    String query = '';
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
            if (query.isEmpty) return true;
            return item.name.toLowerCase().contains(query.toLowerCase());
          }).toList();

          return Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              top: 16,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.78,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Add Dated Ingredient',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'Ingredient Name',
                      hintText: 'Pick below or type any ingredient...',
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
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: unitCtrl,
                          decoration: const InputDecoration(labelText: 'Unit'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: expirationDate,
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 7)),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 730)),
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
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Quick Pick from Visual Catalog',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: StewPotColors.mutedInk,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        childAspectRatio: 0.96,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: catalogMatches.length,
                      itemBuilder: (context, index) {
                        final profile = catalogMatches[index];
                        final isSelected =
                            selectedProfile?.key == profile.key;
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
                            padding: const EdgeInsets.all(8),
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
                                  size: 40,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  profile.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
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
                      child: const Text('Add to Pantry'),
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
    final items = ctrl.pantry;
    final expiringSoon = items.where((i) => i.isExpiringSoon()).length;
    final expired = items.where((i) => i.isExpired()).length;

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
          children: [
            Row(
              children: [
                _CountBadge(
                  label: 'Total',
                  count: items.length,
                  bg: StewPotColors.cardSurface,
                  fg: StewPotColors.charcoal,
                ),
                const SizedBox(width: 8),
                _CountBadge(
                  label: 'Use Soon (≤3d)',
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
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Your dated pantry is empty. Tap + Add Ingredient to start tracking expiration dates!',
                  ),
                ),
              )
            else
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _PantryItemCard(
                    item: item,
                    onAdjust: (delta) =>
                        ctrl.adjustPantryQuantity(item.id, delta),
                    onDelete: () => ctrl.removePantryItem(item.id),
                    onUpdateExpiry: (newDate) => ctrl.updatePantryItem(
                      item.copyWith(expirationDate: newDate),
                    ),
                  ),
                ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            onPressed: _showAddIngredientSheet,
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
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
                childAspectRatio: 2.15,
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
                    padding: const EdgeInsets.all(12),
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
                          color: gear.isOwned
                              ? StewPotColors.sage
                              : StewPotColors.mutedInk,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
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
                                ),
                              ),
                              Text(
                                gear.isOwned ? 'Owned' : 'Not owned',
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

class _PantryItemCard extends StatelessWidget {
  const _PantryItemCard({
    required this.item,
    required this.onAdjust,
    required this.onDelete,
    required this.onUpdateExpiry,
  });

  final PantryItem item;
  final ValueChanged<double> onAdjust;
  final VoidCallback onDelete;
  final ValueChanged<DateTime> onUpdateExpiry;

  @override
  Widget build(BuildContext context) {
    final days = item.daysUntilExpiration();
    final Color badgeBg;
    final Color badgeFg;
    final String expiryLabel;

    if (days < 0) {
      badgeBg = StewPotColors.dangerSoft;
      badgeFg = StewPotColors.danger;
      expiryLabel = 'Expired ${days.abs()}d ago';
    } else if (days == 0) {
      badgeBg = StewPotColors.dangerSoft;
      badgeFg = StewPotColors.danger;
      expiryLabel = 'Expires today';
    } else if (days <= 3) {
      badgeBg = StewPotColors.saffronSoft;
      badgeFg = StewPotColors.terracottaDeep;
      expiryLabel = 'Use in ${days}d';
    } else {
      badgeBg = StewPotColors.sageSoft;
      badgeFg = StewPotColors.sage;
      expiryLabel = DateFormat.MMMd().format(item.expirationDate);
    }

    final qtyText = item.quantity == item.quantity.roundToDouble()
        ? item.quantity.toInt().toString()
        : item.quantity.toStringAsFixed(1);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            IngredientPicture(
              ingredientKey: item.ingredientKey,
              category: item.category,
              size: 46,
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
                          item.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: item.expirationDate,
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 30)),
                            lastDate:
                                DateTime.now().add(const Duration(days: 730)),
                          );
                          if (picked != null) onUpdateExpiry(picked);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            expiryLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: badgeFg,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Added ${DateFormat.MMMd().format(item.addedDate)} • $qtyText ${item.unit}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: StewPotColors.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Decrease quantity',
              onPressed: () => onAdjust(-1),
              icon: const Icon(Icons.remove_circle_outline, size: 20),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Increase quantity',
              onPressed: () => onAdjust(1),
              icon: const Icon(Icons.add_circle_outline, size: 20),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Remove item',
              onPressed: onDelete,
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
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
