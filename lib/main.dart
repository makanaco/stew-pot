import 'package:material_ui/material_ui.dart';

import 'screens/pantry_screen.dart';
import 'screens/recipes_screen.dart';
import 'screens/saved_screen.dart';
import 'screens/settings_sheet.dart';
import 'services/health_connect_service.dart';
import 'state/stew_pot_controller.dart';
import 'theme/stew_pot_theme.dart';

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
      icon: Icon(Icons.bookmark_outline_rounded),
      selectedIcon: Icon(Icons.bookmark_rounded),
      label: 'Saved',
    ),
  ];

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
        final hcConnected =
            ctrl.healthAvailability == HealthConnectAvailability.available &&
                ctrl.hasHealthWritePermission;

        final page = switch (_selectedIndex) {
          0 => RecipesScreen(controller: ctrl),
          1 => PantryScreen(controller: ctrl),
          _ => SavedScreen(controller: ctrl),
        };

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
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: ActionChip(
                avatar: Icon(
                  hcConnected
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 16,
                  color: hcConnected
                      ? StewPotColors.sage
                      : StewPotColors.terracottaDeep,
                ),
                label: Text(
                  hcConnected ? 'HC Write-Only' : 'Health Connect',
                  style: const TextStyle(fontSize: 12),
                ),
                backgroundColor: hcConnected
                    ? StewPotColors.sageSoft
                    : StewPotColors.cardSurface,
                onPressed: () => SettingsSheet.show(context, ctrl),
              ),
            ),
          ],
        );

        if (isWide) {
          return Scaffold(
            appBar: appBar,
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedIndex = i),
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
                      icon: Icon(Icons.bookmark_outline_rounded),
                      selectedIcon: Icon(Icons.bookmark_rounded),
                      label: Text('Saved'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1, color: StewPotColors.border),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: page,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: appBar,
          body: page,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (i) => setState(() => _selectedIndex = i),
            destinations: _destinations,
          ),
        );
      },
    );
  }
}
