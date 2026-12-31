import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/pantry_screen.dart';
import 'screens/plan_screen.dart';
import 'screens/recipe_detail_screen.dart';
import 'screens/recipes_screen.dart';
import 'screens/saved_screen.dart';
import 'screens/settings_sheet.dart';
import 'services/deep_link_service.dart';
import 'state/stew_pot_controller.dart';
import 'theme/stew_pot_theme.dart';
import 'widgets/onboarding_tutorial_overlay.dart';
import 'widgets/pwa_install_banner.dart';

/// Enables smooth mouse and trackpad click-drag scrolling on desktop Web
/// across horizontal suggestion strips and filter chip bars.
class _StewPotScrollBehavior extends MaterialScrollBehavior {
  const _StewPotScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StewPotApp());
}

class StewPotApp extends StatefulWidget {
  const StewPotApp({super.key, this.controller});

  final StewPotController? controller;

  @override
  State<StewPotApp> createState() => _StewPotAppState();
}

class _StewPotAppState extends State<StewPotApp> {
  late final StewPotController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? StewPotController();
    if (!_controller.isInitialized) {
      _controller.initialize();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Stew Pot',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _StewPotScrollBehavior(),
      theme: StewPotTheme.light(),
      home: StewPotShell(controller: _controller),
    );
  }
}

class StewPotShell extends StatefulWidget {
  const StewPotShell({super.key, required this.controller});

  final StewPotController controller;

  @override
  State<StewPotShell> createState() => _StewPotShellState();
}

class _StewPotShellState extends State<StewPotShell> {
  static const _pwaDismissedKey = 'stew_pot_pwa_hint_dismissed_v1';

  int _selectedIndex = 0;
  bool _checkedInitialDeepLink = false;
  bool _pwaHintDismissed = true;

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.menu_book_outlined),
      selectedIcon: Icon(Icons.menu_book_rounded),
      label: 'Recipes',
    ),
    NavigationDestination(
      icon: Icon(Icons.kitchen_outlined),
      selectedIcon: Icon(Icons.kitchen_rounded),
      label: 'Pantry',
    ),
    NavigationDestination(
      icon: Icon(Icons.calendar_today_outlined),
      selectedIcon: Icon(Icons.calendar_today_rounded),
      label: 'Plan',
    ),
    NavigationDestination(
      icon: Icon(Icons.bookmark_outline_rounded),
      selectedIcon: Icon(Icons.bookmark_rounded),
      label: 'Saved',
    ),
  ];

  @override
  void initState() {
    super.initState();
    DeepLinkService.listen(_handleIncomingRecipeLink);
    widget.controller.addListener(_onControllerChanged);
    if (widget.controller.isInitialized) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkInitialDeepLink();
      });
    }
    _loadPwaHintState();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (widget.controller.isInitialized && !_checkedInitialDeepLink) {
      _checkInitialDeepLink();
    }
  }

  Future<void> _loadPwaHintState() async {
    if (!kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    final prefs = await SharedPreferences.getInstance();
    final dismissed = prefs.getBool(_pwaDismissedKey) ?? false;
    if (mounted) {
      setState(() => _pwaHintDismissed = dismissed);
    }
  }

  Future<void> _dismissPwaHint() async {
    setState(() => _pwaHintDismissed = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pwaDismissedKey, true);
  }

  Future<void> _checkInitialDeepLink() async {
    if (_checkedInitialDeepLink) return;
    _checkedInitialDeepLink = true;
    final initial = await DeepLinkService.getInitialLink();
    if (initial != null && mounted) {
      await _handleIncomingRecipeLink(initial);
    }
  }

  Future<void> _handleIncomingRecipeLink(String rawLink) async {
    final recipe = await widget.controller.openSharedRecipeLink(rawLink);
    if (recipe == null || !mounted) return;
    final eval = widget.controller.evaluateRecipe(recipe);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen(
          controller: widget.controller,
          recipe: recipe,
          initialSubstitutions: eval.recommendedSubstitutions,
        ),
      ),
    );
  }

  void _selectTab(int index) {
    setState(() => _selectedIndex = index.clamp(0, 3));
  }

  Future<void> _finishTutorial() async {
    await widget.controller.completeTutorial();
    if (mounted) {
      setState(() => _selectedIndex = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        if (!widget.controller.isInitialized) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: StewPotColors.terracotta),
            ),
          );
        }

        final viewportWidth = MediaQuery.of(context).size.width;
        final isWide = viewportWidth >= 760;
        final isExtraWide = viewportWidth >= 1120;
        final ctrl = widget.controller;
        final showTutorial = ctrl.shouldShowTutorial;
        final showIosPwaHint = kIsWeb &&
            defaultTargetPlatform == TargetPlatform.iOS &&
            !_pwaHintDismissed &&
            !showTutorial;

        final page = switch (_selectedIndex) {
          0 => RecipesScreen(controller: ctrl),
          1 => PantryScreen(controller: ctrl),
          2 => PlanScreen(controller: ctrl),
          _ => SavedScreen(controller: ctrl),
        };

        final contentWithPwaHint = Column(
          children: [
            if (showIosPwaHint) PwaInstallBanner(onDismiss: _dismissPwaHint),
            Expanded(child: page),
          ],
        );

        final bodyWithTutorial = Stack(
          children: [
            contentWithPwaHint,
            if (showTutorial)
              OnboardingTutorialOverlay(
                currentStep: _selectedIndex,
                onSelectStep: _selectTab,
                onFinish: _finishTutorial,
              ),
          ],
        );

        final appBar = AppBar(
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: StewPotColors.terracotta,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.soup_kitchen_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Text('Stew Pot'),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Settings',
              onPressed: () => SettingsSheet.show(context, ctrl),
              icon: const Icon(Icons.settings_outlined),
            ),
            const SizedBox(width: 4),
          ],
        );

        if (isWide) {
          return Scaffold(
            appBar: appBar,
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectTab,
                  extended: isExtraWide,
                  minExtendedWidth: 184,
                  labelType: isExtraWide
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  backgroundColor: StewPotColors.cardSurface,
                  indicatorColor: StewPotColors.terracottaSoft,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.menu_book_outlined),
                      selectedIcon: Icon(Icons.menu_book_rounded),
                      label: Text('Recipes'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.kitchen_outlined),
                      selectedIcon: Icon(Icons.kitchen_rounded),
                      label: Text('Pantry'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.calendar_today_outlined),
                      selectedIcon: Icon(Icons.calendar_today_rounded),
                      label: Text('Plan'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.bookmark_outline_rounded),
                      selectedIcon: Icon(Icons.bookmark_rounded),
                      label: Text('Saved'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1, color: StewPotColors.border),
                Expanded(
                  child: Stack(
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1180),
                          child: contentWithPwaHint,
                        ),
                      ),
                      if (showTutorial)
                        OnboardingTutorialOverlay(
                          currentStep: _selectedIndex,
                          onSelectStep: _selectTab,
                          onFinish: _finishTutorial,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: appBar,
          body: bodyWithTutorial,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _selectTab,
            destinations: _destinations,
          ),
        );
      },
    );
  }
}
