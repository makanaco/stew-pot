import 'package:material_ui/material_ui.dart';

import 'screens/pantry_screen.dart';
import 'screens/plan_screen.dart';
import 'screens/recipes_screen.dart';
import 'screens/saved_screen.dart';
import 'screens/settings_sheet.dart';
import 'state/stew_pot_controller.dart';
import 'theme/stew_pot_theme.dart';
import 'widgets/onboarding_tutorial_overlay.dart';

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
  int _selectedIndex = 0;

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

        final isWide = MediaQuery.of(context).size.width >= 760;
        final ctrl = widget.controller;
        final showTutorial = ctrl.shouldShowTutorial;

        final page = switch (_selectedIndex) {
          0 => RecipesScreen(controller: ctrl),
          1 => PantryScreen(controller: ctrl),
          2 => PlanScreen(controller: ctrl),
          _ => SavedScreen(controller: ctrl),
        };

        final bodyWithTutorial = Stack(
          children: [
            page,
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
                  labelType: NavigationRailLabelType.all,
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
                          constraints: const BoxConstraints(maxWidth: 900),
                          child: page,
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
