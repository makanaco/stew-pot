import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/ingredient_catalog.dart';
import '../data/ingredient_micronutrients.dart';
import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/ingredient_detail_modal.dart';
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
  final _searchFocusNode = FocusNode();
  final _scrollCtrl = ScrollController();
  Timer? _searchDebounce;
  MealSlot _suggestionSlot = _defaultSlotForTimeOfDay();

  static MealSlot _defaultSlotForTimeOfDay() {
    final hour = DateTime.now().hour;
    if (hour < 11) return MealSlot.breakfast;
    if (hour < 15) return MealSlot.lunch;
    if (hour < 21) return MealSlot.dinner;
    return MealSlot.snack;
  }

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = widget.controller.searchQuery;
    _scrollCtrl.addListener(_onScroll);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && _searchFocusNode.hasFocus) {
      _searchFocusNode.unfocus();
      return true;
    }

    final primaryFocus = FocusManager.instance.primaryFocus;
    final isTypingInEditable =
        primaryFocus?.context?.widget is EditableText;

    final isCmdOrCtrlK = key == LogicalKeyboardKey.keyK &&
        (HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed);
    final isSlash = key == LogicalKeyboardKey.slash && !isTypingInEditable;

    if (isCmdOrCtrlK || isSlash) {
      _searchFocusNode.requestFocus();
      _searchCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _searchCtrl.text.length,
      );
      return true;
    }
    return false;
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 380) {
      widget.controller.loadMoreRecipes();
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      widget.controller.updateRecipeFilter(query: value);
    });
  }

  void _showIngredientFilterSheet() {
    final ctrl = widget.controller;
    final selected = Set<String>.from(ctrl.selectedIngredientKeys);
    final pickerSearchCtrl = TextEditingController();
    String query = '';
    IngredientCategory? categoryFilter;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          final matches = IngredientCatalog.items.where((item) {
            if (categoryFilter != null && item.category != categoryFilter) {
              return false;
            }
            if (query.isEmpty) return true;
            final q = query.toLowerCase();
            return item.name.toLowerCase().contains(q) ||
                item.aliases.any((a) => a.toLowerCase().contains(q));
          }).toList()
            ..sort((a, b) {
              final aSel = selected.contains(a.key);
              final bSel = selected.contains(b.key);
              if (aSel != bSel) return aSel ? -1 : 1;
              return a.name.compareTo(b.name);
            });

          final pantryKeys = {
            for (final item in ctrl.pantry)
              if (!item.isExpired() && item.quantity > 0) item.ingredientKey,
          };

          return Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              top: 14,
              bottom: MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.82,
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
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Filter by Ingredients',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (selected.isNotEmpty)
                        TextButton(
                          onPressed: () => setModalState(selected.clear),
                          child: const Text('Clear'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (pantryKeys.isNotEmpty) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => setModalState(() {
                              selected
                                ..clear()
                                ..addAll(pantryKeys);
                            }),
                            icon: const Icon(
                              Icons.kitchen_rounded,
                              size: 16,
                            ),
                            label: Text(
                              'Use My Pantry (${pantryKeys.length})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: pickerSearchCtrl,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Search ingredients to include...',
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                pickerSearchCtrl.clear();
                                setModalState(() => query = '');
                              },
                            )
                          : null,
                    ),
                    onChanged: (v) => setModalState(() => query = v.trim()),
                  ),
                  const SizedBox(height: 8),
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
                        mainAxisExtent: 108,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final profile = matches[index];
                        final isSelected = selected.contains(profile.key);
                        final inPantry = pantryKeys.contains(profile.key);

                        return InkWell(
                          onTap: () {
                            setModalState(() {
                              if (isSelected) {
                                selected.remove(profile.key);
                              } else {
                                selected.add(profile.key);
                              }
                            });
                          },
                          onLongPress: () => IngredientDetailModal.show(
                            context,
                            controller: ctrl,
                            ingredientKey: profile.key,
                            fallbackName: profile.name,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? StewPotColors.terracottaSoft
                                  : StewPotColors.cardSurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? StewPotColors.terracotta
                                    : StewPotColors.border,
                                width: isSelected ? 1.6 : 1,
                              ),
                            ),
                            child: Stack(
                              children: [
                                Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      IngredientPicture(
                                        ingredientKey: profile.key,
                                        category: profile.category,
                                        size: 36,
                                      ),
                                      const SizedBox(height: 4),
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
                                      if (inPantry)
                                        const Text(
                                          'In Pantry',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: StewPotColors.sage,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  const Positioned(
                                    top: 0,
                                    right: 0,
                                    child: Icon(
                                      Icons.check_circle_rounded,
                                      size: 16,
                                      color: StewPotColors.terracotta,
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
                    child: FilledButton.icon(
                      onPressed: () {
                        ctrl.updateRecipeFilter(ingredientKeys: selected);
                        Navigator.of(sheetCtx).pop();
                      },
                      icon: const Icon(Icons.filter_alt_rounded, size: 18),
                      label: Text(
                        selected.isEmpty
                            ? 'Show All Recipes'
                            : selected.length == 1
                                ? 'Filter by 1 Ingredient'
                                : 'Filter by ${selected.length} Ingredients',
                      ),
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

  void _showAllTagsSheet() {
    final ctrl = widget.controller;
    String tagQuery = '';
    final tagSearchCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          final filteredTags = ctrl.availableTags.where((entry) {
            if (tagQuery.isEmpty) return true;
            return entry.key.toLowerCase().contains(tagQuery.toLowerCase());
          }).toList();

          return Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              top: 14,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.72,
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
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Browse Recipe Tags',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (ctrl.selectedTag != null)
                        TextButton(
                          onPressed: () {
                            ctrl.updateRecipeFilter(clearTag: true);
                            Navigator.of(sheetCtx).pop();
                          },
                          child: const Text('Clear Tag'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: tagSearchCtrl,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.tag_rounded),
                      hintText: 'Search tags (e.g., Italian, High Protein)...',
                      suffixIcon: tagQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                tagSearchCtrl.clear();
                                setModalState(() => tagQuery = '');
                              },
                            )
                          : null,
                    ),
                    onChanged: (v) => setModalState(() => tagQuery = v.trim()),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filteredTags.isEmpty
                        ? const Center(
                            child: Text(
                              'No matching tags found.',
                              style: TextStyle(color: StewPotColors.mutedInk),
                            ),
                          )
                        : SingleChildScrollView(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: filteredTags.map((entry) {
                                final isSelected =
                                    ctrl.selectedTag == entry.key;
                                return ChoiceChip(
                                  label: Text('${entry.key} (${entry.value})'),
                                  selected: isSelected,
                                  onSelected: (_) {
                                    if (isSelected) {
                                      ctrl.updateRecipeFilter(clearTag: true);
                                    } else {
                                      ctrl.updateRecipeFilter(tag: entry.key);
                                    }
                                    Navigator.of(sheetCtx).pop();
                                  },
                                );
                              }).toList(),
                            ),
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

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final suggestionsBySlot = ctrl.dailySuggestions;
    final slotSuggestions = suggestionsBySlot[_suggestionSlot] ?? [];
    final expiring = ctrl.expiringSoonPantryItems;
    final visible = ctrl.visibleRecipes;
    final query = ctrl.searchQuery;
    final slotFilter = ctrl.searchSlot;
    final selectedTag = ctrl.selectedTag;
    final selectedIngredients = ctrl.selectedIngredientKeys;
    final isIngredientFilter = ctrl.isIngredientFilterActive;
    final filterResult = ctrl.ingredientFilterResult;
    final onlyReady = ctrl.onlyReadyFilter;
    final showSuggestions =
        query.isEmpty && selectedTag == null && !isIngredientFilter;

    return LayoutBuilder(
      builder: (context, constraints) {
        final gridColumns = constraints.maxWidth >= 920
            ? 3
            : constraints.maxWidth >= 600
                ? 2
                : 1;
        final showKeyHint = kIsWeb && constraints.maxWidth >= 700;

        Widget buildCardsSliver({
          required int count,
          required Widget Function(int index) cardBuilder,
          double gridHeight = 258,
        }) {
          if (gridColumns <= 1) {
            return SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverList.builder(
                itemCount: count,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: cardBuilder(index),
                ),
              ),
            );
          }
          return SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: gridColumns,
                mainAxisExtent: gridHeight,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
              ),
              itemCount: count,
              itemBuilder: (context, index) => cardBuilder(index),
            ),
          );
        }

        return CustomScrollView(
      controller: _scrollCtrl,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search Bar (FTS5) + Multi-Ingredient Filter Button
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        focusNode: _searchFocusNode,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search_rounded),
                          hintText:
                              'Search recipes, ingredients, tags, or cuisines...',
                          suffixIcon: query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    ctrl.updateRecipeFilter(query: '');
                                  },
                                )
                              : showKeyHint
                                  ? Padding(
                                      padding: const EdgeInsets.only(right: 10),
                                      child: Center(
                                        widthFactor: 1,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: StewPotColors.cream,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: StewPotColors.border,
                                            ),
                                          ),
                                          child: const Text(
                                            '/',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: StewPotColors.mutedInk,
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                  : null,
                        ),
                        onChanged: _onSearchChanged,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Filter by Ingredients',
                      child: Material(
                        color: isIngredientFilter
                            ? StewPotColors.terracotta
                            : StewPotColors.cardSurface,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: _showIngredientFilterSheet,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isIngredientFilter
                                    ? StewPotColors.terracotta
                                    : StewPotColors.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.tune_rounded,
                                  size: 20,
                                  color: isIngredientFilter
                                      ? Colors.white
                                      : StewPotColors.charcoal,
                                ),
                                if (isIngredientFilter) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '${selectedIngredients.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Active selected ingredients chips bar
                if (isIngredientFilter) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.close_rounded, size: 15),
                          label: const Text(
                            'Clear',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () =>
                              ctrl.updateRecipeFilter(clearIngredients: true),
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text(
                            'Edit',
                            style: TextStyle(fontSize: 12),
                          ),
                          onPressed: _showIngredientFilterSheet,
                        ),
                        const SizedBox(width: 6),
                        for (final key in selectedIngredients) ...[
                          InputChip(
                            visualDensity: VisualDensity.compact,
                            avatar: IngredientPicture(
                              ingredientKey: key,
                              size: 20,
                            ),
                            label: Text(
                              IngredientCatalog.findByKey(key)?.name ??
                                  key.replaceAll('_', ' '),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onDeleted: () => ctrl.toggleFilterIngredient(key),
                            backgroundColor: StewPotColors.terracottaSoft,
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),

                // Clean Create Recipe action (Import & Feeds lives exclusively in Settings)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              CreateRecipeScreen(controller: ctrl),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Create Recipe'),
                  ),
                ),

                // Expiring Pantry Alert + Smart Suggestions when not filtering
                if (showSuggestions) ...[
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
                    'Suggested for Today',
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                      color: StewPotColors.charcoal,
                    ),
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
                              count > 0
                                  ? '${slot.label} ($count ready)'
                                  : slot.label,
                            ),
                            selected: _suggestionSlot == slot,
                            onSelected: (_) =>
                                setState(() => _suggestionSlot = slot),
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
                        itemCount: slotSuggestions.take(6).length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) => _SuggestedCarouselCard(
                          controller: ctrl,
                          suggestion: slotSuggestions[index],
                        ),
                      ),
                    ),
                ],

                // Library Header + Slot & Standardized Tag Filter Chips
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isIngredientFilter
                            ? 'Ingredient Matches'
                            : 'Recipe Library',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: StewPotColors.charcoal,
                        ),
                      ),
                    ),
                    if (ctrl.isDefaultUnfilteredFeed)
                      TextButton.icon(
                        onPressed: () => ctrl.reshuffleDefaultFeed(),
                        icon: const Icon(Icons.shuffle_rounded, size: 16),
                        label: const Text('Shuffle'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: StewPotColors.terracottaDeep,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Ready to Cook'),
                        selected: onlyReady,
                        onSelected: (v) =>
                            ctrl.updateRecipeFilter(onlyReady: v),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('All'),
                        selected: slotFilter == null,
                        onSelected: (_) =>
                            ctrl.updateRecipeFilter(clearSlot: true),
                      ),
                      for (final slot in MealSlot.values) ...[
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(slot.label),
                          selected: slotFilter == slot,
                          onSelected: (_) =>
                              ctrl.updateRecipeFilter(slot: slot),
                        ),
                      ],
                    ],
                  ),
                ),

                // Standardized Recipe Tags filter row
                if (ctrl.availableTags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        if (selectedTag != null &&
                            !ctrl.availableTags
                                .take(10)
                                .any((e) => e.key == selectedTag)) ...[
                          InputChip(
                            visualDensity: VisualDensity.compact,
                            label: Text('#$selectedTag'),
                            selected: true,
                            onDeleted: () =>
                                ctrl.updateRecipeFilter(clearTag: true),
                          ),
                          const SizedBox(width: 6),
                        ],
                        for (final entry in ctrl.availableTags.take(10)) ...[
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(entry.key),
                            selected: selectedTag == entry.key,
                            onSelected: (sel) {
                              if (sel) {
                                ctrl.updateRecipeFilter(tag: entry.key);
                              } else {
                                ctrl.updateRecipeFilter(clearTag: true);
                              }
                            },
                          ),
                          const SizedBox(width: 6),
                        ],
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.tag_rounded, size: 15),
                          label: const Text('All Tags'),
                          onPressed: _showAllTagsSheet,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),

        // 3-Tier Grouped Results when Multi-Ingredient Filter is active
        if (isIngredientFilter) ...[
          if (ctrl.isLoadingRecipes)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: StewPotColors.terracotta,
                  ),
                ),
              ),
            )
          else if (filterResult.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No recipes match these selected ingredients. Try adding a few more ingredients or clearing other filters.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: StewPotColors.mutedInk),
                    ),
                  ),
                ),
              ),
            )
          else ...[
            // Tier 1: Uses ONLY selected ingredients
            if (filterResult.exactOnlyMatches.isNotEmpty) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: _TierHeader(
                    title: 'Uses Only Selected Ingredients',
                    count: filterResult.exactOnlyMatches.length,
                    accentColor: StewPotColors.sage,
                    backgroundColor: StewPotColors.sageSoft,
                    icon: Icons.check_circle_rounded,
                  ),
                ),
              ),
              buildCardsSliver(
                count: filterResult.exactOnlyMatches.length,
                gridHeight: 356,
                cardBuilder: (index) => _RecipeLibraryCard(
                  controller: ctrl,
                  recipe: filterResult.exactOnlyMatches[index].recipe,
                  ingredientMatch: filterResult.exactOnlyMatches[index],
                  isGrid: gridColumns > 1,
                ),
              ),
            ],

            // Tier 2: Selected ingredients + Smart Swaps
            if (filterResult.smartSwapMatches.isNotEmpty) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: _TierHeader(
                    title: 'With Substitutions',
                    count: filterResult.smartSwapMatches.length,
                    accentColor: StewPotColors.terracottaDeep,
                    backgroundColor: StewPotColors.terracottaSoft,
                    icon: Icons.swap_horiz_rounded,
                  ),
                ),
              ),
              buildCardsSliver(
                count: filterResult.smartSwapMatches.length,
                gridHeight: 368,
                cardBuilder: (index) => _RecipeLibraryCard(
                  controller: ctrl,
                  recipe: filterResult.smartSwapMatches[index].recipe,
                  ingredientMatch: filterResult.smartSwapMatches[index],
                  isGrid: gridColumns > 1,
                ),
              ),
            ],

            // Tier 3: Selected ingredients + Additional ingredients grouped by +1, +2, +3...
            for (final entry
                in filterResult.additionalMatchesByCount.entries) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: _TierHeader(
                    title: entry.key == 1
                        ? '+1 Additional Ingredient'
                        : '+${entry.key} Additional Ingredients',
                    count: entry.value.length,
                    accentColor: StewPotColors.charcoal,
                    backgroundColor: StewPotColors.saffronSoft,
                    icon: Icons.add_shopping_cart_rounded,
                  ),
                ),
              ),
              buildCardsSliver(
                count: entry.value.length,
                gridHeight: 374,
                cardBuilder: (index) => _RecipeLibraryCard(
                  controller: ctrl,
                  recipe: entry.value[index].recipe,
                  ingredientMatch: entry.value[index],
                  isGrid: gridColumns > 1,
                ),
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],
        ] else ...[
          // Standard Lazy SliverList / SliverGrid for smooth 60fps scrolling at 10,000+ recipes
          if (visible.isEmpty && !ctrl.isLoadingRecipes)
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No matching recipes found. Try clearing filters or syncing online feeds.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: StewPotColors.mutedInk),
                    ),
                  ),
                ),
              ),
            )
          else
            buildCardsSliver(
              count: visible.length,
              gridHeight: ctrl.dietaryPreferences.isNotEmpty ? 364 : 336,
              cardBuilder: (index) => _RecipeLibraryCard(
                controller: ctrl,
                recipe: visible[index],
                isGrid: gridColumns > 1,
              ),
            ),

          // Pagination footer
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: ctrl.isLoadingRecipes
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: StewPotColors.terracotta,
                        ),
                      ),
                    )
                  : ctrl.hasMoreRecipes
                      ? OutlinedButton(
                          onPressed: () => ctrl.loadMoreRecipes(),
                          child: const Text('Load More Recipes'),
                        )
                      : const SizedBox.shrink(),
            ),
          ),
        ],
      ],
    );
      },
    );
  }
}

class _TierHeader extends StatelessWidget {
  const _TierHeader({
    required this.title,
    required this.count,
    required this.accentColor,
    required this.backgroundColor,
    required this.icon,
  });

  final String title;
  final int count;
  final Color accentColor;
  final Color backgroundColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: accentColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: accentColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: accentColor,
              ),
            ),
          ),
        ],
      ),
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
    final cals = HealthConnectNutrientEnricher.enrichRecipeNutrition(recipe)
        .calories
        .round();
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
                        '${recipe.totalMinutes} min • $cals kcal',
                        style: const TextStyle(
                          fontSize: 12,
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

class _RecipeLibraryCard extends StatefulWidget {
  const _RecipeLibraryCard({
    required this.controller,
    required this.recipe,
    this.ingredientMatch,
    this.isGrid = false,
  });

  final StewPotController controller;
  final Recipe recipe;
  final IngredientFilterMatch? ingredientMatch;
  final bool isGrid;

  @override
  State<_RecipeLibraryCard> createState() => _RecipeLibraryCardState();
}

class _RecipeLibraryCardState extends State<_RecipeLibraryCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final recipe = widget.recipe;
    final eval = controller.evaluateRecipe(recipe);
    final cals = HealthConnectNutrientEnricher.enrichRecipeNutrition(recipe)
        .calories
        .round();
    final isSaved = controller.isRecipeSaved(recipe.id);
    final match = widget.ingredientMatch;

    final bodyContent = Padding(
      padding: EdgeInsets.all(widget.isGrid ? 12 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: widget.isGrid ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Text(
            recipe.title,
            maxLines: widget.isGrid ? 2 : null,
            overflow: widget.isGrid ? TextOverflow.ellipsis : null,
            style: TextStyle(
              fontSize: widget.isGrid ? 15.5 : 16.5,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${recipe.totalMinutes} min • $cals kcal',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              color: StewPotColors.mutedInk,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (match != null && match.swapsUsed.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${match.swapsUsed.length} ${match.swapsUsed.length == 1 ? 'substitution' : 'substitutions'}: ${match.swapsUsed.entries.map((e) {
                final orig = IngredientCatalog.findByKey(e.key)?.name ?? e.key.replaceAll('_', ' ');
                return '${e.value.substituteName} replaces $orig';
              }).take(2).join(', ')}',
              maxLines: widget.isGrid ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: StewPotColors.terracottaDeep,
              ),
            ),
          ] else if (controller.dietaryPreferences.isNotEmpty) ...[
            Builder(
              builder: (context) {
                final dietEval = controller.evaluateDietaryForRecipe(recipe);
                if (!dietEval.requiresSwaps) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Diet substitution: ${dietEval.requiredSwaps.entries.map((e) {
                      final orig = IngredientCatalog.findByKey(e.key)?.name ?? e.key.replaceAll('_', ' ');
                      return '${e.value.substituteName} replaces $orig';
                    }).take(2).join(', ')}',
                    maxLines: widget.isGrid ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: StewPotColors.sage,
                    ),
                  ),
                );
              },
            ),
          ],
          if (match != null && match.additionalIngredients.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Also needs: ${match.additionalIngredients.map((i) => i.name).take(4).join(', ')}${match.additionalIngredients.length > 4 ? ' +${match.additionalIngredients.length - 4} more' : ''}',
              maxLines: widget.isGrid ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: StewPotColors.mutedInk,
              ),
            ),
          ],
          if (recipe.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            if (widget.isGrid)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final tag in recipe.tags.take(3)) ...[
                      InkWell(
                        onTap: () => controller.updateRecipeFilter(tag: tag),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: StewPotColors.cream,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: StewPotColors.border),
                          ),
                          child: Text(
                            tag,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: StewPotColors.mutedInk,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: recipe.tags.take(3).map((tag) {
                  return InkWell(
                    onTap: () => controller.updateRecipeFilter(tag: tag),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: StewPotColors.cream,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: StewPotColors.border),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: StewPotColors.mutedInk,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
          ],
          if (widget.isGrid) const Spacer() else const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recipe.ingredients.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final ing = recipe.ingredients[i];
                return GestureDetector(
                  onLongPress: () => IngredientDetailModal.show(
                    context,
                    controller: controller,
                    ingredientKey: ing.ingredientKey,
                    fallbackName: ing.name,
                  ),
                  child: IngredientPicture(
                    ingredientKey: ing.ingredientKey,
                    size: 34,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: StewPotColors.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _hovered
              ? StewPotColors.terracotta.withValues(alpha: 0.45)
              : StewPotColors.border,
          width: 1,
        ),
        boxShadow: _hovered
            ? [
                BoxShadow(
                  color: StewPotColors.charcoal.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : const [],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onHover: (hover) {
            if (_hovered != hover) setState(() => _hovered = hover);
          },
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RecipeDetailScreen(
                  controller: controller,
                  recipe: recipe,
                  initialSubstitutions: match != null && match.swapsUsed.isNotEmpty
                      ? match.swapsUsed
                      : eval.recommendedSubstitutions,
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
                    height: widget.isGrid ? 148 : 155,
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
                          tooltip: 'Plan Meal',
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
              if (widget.isGrid) Expanded(child: bodyContent) else bodyContent,
            ],
          ),
        ),
      ),
    );
  }
}
