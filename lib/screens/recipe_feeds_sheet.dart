import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../services/recipe_ocr_service.dart';
import '../services/recipe_text_parser.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import 'create_recipe_screen.dart';

/// Unified modal with three focused options:
/// - **Sync**: check the single central Stew Pot recipe database
/// - **Link**: import a recipe from a web address
/// - **Scan**: scan a written recipe with the camera (or paste text), review, and save
class RecipeFeedsSheet extends StatefulWidget {
  const RecipeFeedsSheet({
    super.key,
    required this.controller,
    this.initialTab = 0,
  });

  final StewPotController controller;
  final int initialTab;

  static Future<void> show(
    BuildContext context,
    StewPotController controller, {
    int initialTab = 0,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RecipeFeedsSheet(
        controller: controller,
        initialTab: initialTab,
      ),
    );
  }

  @override
  State<RecipeFeedsSheet> createState() => _RecipeFeedsSheetState();
}

class _RecipeFeedsSheetState extends State<RecipeFeedsSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Link tab state
  final _recipeUrlCtrl = TextEditingController();
  bool _importingUrl = false;
  String? _importUrlError;

  // Scan tab state
  final _scanTextCtrl = TextEditingController();
  bool _scanning = false;
  String? _scanError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _recipeUrlCtrl.dispose();
    _scanTextCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSync() async {
    final report = await widget.controller.syncRecipeFeeds();
    if (!mounted) return;
    final msg = report.wasCancelled
        ? 'Sync paused — ${report.recipesAdded} ${_pluralRecipes(report.recipesAdded)} saved.'
        : report.errors.isNotEmpty && report.recipesAdded == 0
            ? 'Could not reach the recipe database right now. Please try again later.'
            : report.recipesAdded > 0
                ? 'Added ${report.recipesAdded} new ${_pluralRecipes(report.recipesAdded)}!'
                : 'Your recipe library is up to date.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _handleImportSingleUrl() async {
    final raw = _recipeUrlCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() => _importUrlError = 'Please enter a recipe link.');
      return;
    }
    setState(() {
      _importingUrl = true;
      _importUrlError = null;
    });
    try {
      final recipe = await widget.controller.importRecipeFromUrl(raw);
      if (!mounted) return;
      _recipeUrlCtrl.clear();
      setState(() => _importingUrl = false);
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported "${recipe.title}"!')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _importingUrl = false;
        _importUrlError =
            'Could not find a recipe at that link. Please double-check the address.';
      });
    }
  }

  Future<void> _handleScanImage(ImageSource source) async {
    setState(() {
      _scanning = true;
      _scanError = null;
    });
    try {
      final text = await RecipeOcrService.pickAndExtractText(source: source);
      if (!mounted) return;
      if (text == null) {
        setState(() => _scanning = false);
        return;
      }
      final cleaned = text.trim();
      if (cleaned.isEmpty) {
        setState(() {
          _scanning = false;
          _scanError =
              'No readable text was detected. Try better lighting or paste the text below.';
        });
        return;
      }
      _scanTextCtrl.text = cleaned;
      setState(() => _scanning = false);
      await _openDraftEditorFromText(cleaned);
    } on UnsupportedError catch (e) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanError =
            'Could not scan that photo. Please try another photo or paste the text below.';
      });
    }
  }

  Future<void> _handleFormatPastedText() async {
    final raw = _scanTextCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _scanError = 'Scan a recipe photo or paste recipe text first.';
      });
      return;
    }
    setState(() => _scanError = null);
    await _openDraftEditorFromText(raw);
  }

  Future<void> _openDraftEditorFromText(String rawText) async {
    final draft = RecipeTextParser.parseRecipeText(rawText);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final saved = await navigator.push<Object?>(
      MaterialPageRoute<Object?>(
        builder: (_) => CreateRecipeScreen(
          controller: widget.controller,
          initialRecipe: draft,
          isDraft: true,
        ),
      ),
    );
    if (saved != null && mounted) {
      _scanTextCtrl.clear();
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Saved your scanned recipe!')),
      );
    }
  }

  static String _pluralRecipes(int count) => count == 1 ? 'recipe' : 'recipes';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;

        return Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 14,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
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
                        'Recipe Sync & Import',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: StewPotColors.sageSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${NumberFormat.decimalPattern().format(ctrl.totalRecipeCount)} recipes',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: StewPotColors.sage,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TabBar(
                  controller: _tabController,
                  labelColor: StewPotColors.terracottaDeep,
                  unselectedLabelColor: StewPotColors.mutedInk,
                  indicatorColor: StewPotColors.terracotta,
                  tabs: const [
                    Tab(text: 'Sync'),
                    Tab(text: 'Link'),
                    Tab(text: 'Scan'),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildSyncTab(ctrl),
                      _buildImportLinkTab(),
                      _buildScanTab(),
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

  Widget _buildSyncTab(StewPotController ctrl) {
    final progress = ctrl.feedSyncProgress;
    final lastSync = ctrl.lastFeedAutoSync;
    final lastNew = ctrl.lastSyncNewRecipes;
    final wasPartial = ctrl.lastSyncWasPartial;

    return ListView(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Central Recipe Database',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Check Stew Pot\'s shared recipe library for newly added and updated recipes.',
                  style: TextStyle(
                    fontSize: 13,
                    color: StewPotColors.mutedInk,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: StewPotColors.cream,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: StewPotColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            lastSync == null
                                ? Icons.schedule_rounded
                                : wasPartial
                                    ? Icons.sync_problem_rounded
                                    : Icons.check_circle_outline_rounded,
                            size: 18,
                            color: lastSync == null
                                ? StewPotColors.mutedInk
                                : wasPartial
                                    ? StewPotColors.terracottaDeep
                                    : StewPotColors.sage,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              lastSync == null
                                  ? 'Not synced yet'
                                  : 'Last sync: ${DateFormat('MMM d, yyyy • h:mm a').format(lastSync)}${wasPartial ? ' (partial)' : ''}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (lastSync != null) ...[
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.only(left: 26),
                          child: Text(
                            '$lastNew new ${_pluralRecipes(lastNew)} from last sync',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: StewPotColors.mutedInk,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Auto-sync monthly on launch',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Checks quietly in the background at most once every 30 days.',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: ctrl.autoSyncFeeds,
                  onChanged: (v) => ctrl.setAutoSyncFeeds(v),
                ),
                if (ctrl.isSyncingFeeds) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress != null && progress.totalFeeds > 0
                        ? (progress.completedFeeds / progress.totalFeeds)
                            .clamp(0.04, 1.0)
                        : null,
                    color: StewPotColors.terracotta,
                    backgroundColor: StewPotColors.terracottaSoft,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    progress != null && progress.totalFeeds > 0
                        ? 'Syncing part ${progress.completedFeeds} of ${progress.totalFeeds}...'
                        : 'Checking for recipe updates...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: StewPotColors.terracottaDeep,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (ctrl.isSyncingFeeds)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => ctrl.cancelFeedSync(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: StewPotColors.danger,
                        side: const BorderSide(color: StewPotColors.danger),
                      ),
                      icon: const Icon(Icons.pause_circle_outline, size: 18),
                      label: const Text('Stop Sync'),
                    ),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _handleSync,
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('Sync Recipes'),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 20,
                  color: StewPotColors.sage,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'All recipes sync from one central database with no personal data sent. Recipes you create, edit, import, or scan stay saved privately on your device.',
                    style: TextStyle(
                      fontSize: 13,
                      color: StewPotColors.mutedInk,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImportLinkTab() {
    return ListView(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Import a Recipe',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Paste a link to any online recipe to save its photo, ingredients, steps, and nutrition.',
                  style: TextStyle(
                    fontSize: 13,
                    color: StewPotColors.mutedInk,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _recipeUrlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.link_rounded),
                    labelText: 'Recipe Link',
                    hintText: 'https://...',
                  ),
                ),
                if (_importUrlError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _importUrlError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: StewPotColors.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _importingUrl ? null : _handleImportSingleUrl,
                    icon: _importingUrl
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      _importingUrl ? 'Importing...' : 'Import Recipe',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScanTab() {
    final canUseCamera = RecipeOcrService.isSupported;

    return ListView(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Scan a Written Recipe',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  canUseCamera
                      ? 'Take a photo of a cookbook page or recipe card. Text is read directly on your device, formatted automatically, and opened for you to review and save.'
                      : 'On the web, paste written recipe text below to format its ingredients and steps, then review and save. Camera scanning is available in the mobile app.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: StewPotColors.mutedInk,
                    height: 1.4,
                  ),
                ),
                if (canUseCamera) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _scanning
                              ? null
                              : () => _handleScanImage(ImageSource.camera),
                          icon: _scanning
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.photo_camera_outlined, size: 18),
                          label: const Text('Take Photo'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _scanning
                              ? null
                              : () => _handleScanImage(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined, size: 18),
                          label: const Text('Choose Photo'),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _scanTextCtrl,
                  minLines: 5,
                  maxLines: 10,
                  decoration: InputDecoration(
                    labelText: canUseCamera
                        ? 'Or paste recipe text'
                        : 'Paste recipe text',
                    hintText:
                        'Title\nServes 4\n\nIngredients\n1 cup flour\n2 eggs\n\nDirections\n1. Mix well and bake...',
                    alignLabelWithHint: true,
                  ),
                ),
                if (_scanError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _scanError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: StewPotColors.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: _scanning ? null : _handleFormatPastedText,
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                    label: const Text('Format & Review Recipe'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
