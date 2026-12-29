import 'package:material_ui/material_ui.dart';

import '../theme/stew_pot_theme.dart';

class _TutorialStepData {
  const _TutorialStepData({
    required this.tabIndex,
    required this.tabLabel,
    required this.icon,
    required this.title,
    required this.description,
  });

  final int tabIndex;
  final String tabLabel;
  final IconData icon;
  final String title;
  final String description;
}

/// Short 4-step interactive walkthrough introducing the core function of each
/// navigation tab (Recipes, Pantry, Plan, Saved) while live-switching tabs.
class OnboardingTutorialOverlay extends StatelessWidget {
  const OnboardingTutorialOverlay({
    super.key,
    required this.currentStep,
    required this.onSelectStep,
    required this.onFinish,
  });

  final int currentStep;
  final ValueChanged<int> onSelectStep;
  final VoidCallback onFinish;

  static const List<_TutorialStepData> _steps = [
    _TutorialStepData(
      tabIndex: 0,
      tabLabel: 'Recipes',
      icon: Icons.menu_book_rounded,
      title: 'Browse & Search Recipes',
      description:
          'Search recipes, filter by ingredients you have, scale servings, pick substitutions, and start cooking.',
    ),
    _TutorialStepData(
      tabIndex: 1,
      tabLabel: 'Pantry',
      icon: Icons.kitchen_rounded,
      title: 'Track Your Pantry & Gear',
      description:
          'Add your ingredients and kitchen equipment. Stew Pot tracks freshness dates and highlights meals you can make.',
    ),
    _TutorialStepData(
      tabIndex: 2,
      tabLabel: 'Plan',
      icon: Icons.calendar_today_rounded,
      title: 'Plan Two Weeks Ahead',
      description:
          'Schedule meals up to 14 days out or tap Auto-Fill to build a balanced day for your macro goals.',
    ),
    _TutorialStepData(
      tabIndex: 3,
      tabLabel: 'Saved',
      icon: Icons.bookmark_rounded,
      title: 'Favorites & Meal History',
      description:
          'Keep favorite recipes bookmarked and view your Meal History, daily macros, and editable meal times.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final safeStep = currentStep.clamp(0, _steps.length - 1);
    final step = _steps[safeStep];
    final isFirst = safeStep == 0;
    final isLast = safeStep == _steps.length - 1;

    return Positioned.fill(
      child: Material(
        color: Colors.black.withValues(alpha: 0.42),
        child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  elevation: 8,
                  color: StewPotColors.cardSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                    side: const BorderSide(
                      color: StewPotColors.terracottaSoft,
                      width: 1.5,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: StewPotColors.terracottaSoft,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Step ${safeStep + 1} of ${_steps.length} • ${step.tabLabel}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: StewPotColors.terracottaDeep,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: onFinish,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                              child: const Text('Skip'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: StewPotColors.terracotta,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                step.icon,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    step.title,
                                    style: const TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                      color: StewPotColors.charcoal,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    step.description,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      height: 1.4,
                                      color: StewPotColors.mutedInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            for (int i = 0; i < _steps.length; i++)
                              GestureDetector(
                                onTap: () => onSelectStep(i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.only(right: 5),
                                  height: 7,
                                  width: i == safeStep ? 18 : 7,
                                  decoration: BoxDecoration(
                                    color: i == safeStep
                                        ? StewPotColors.terracotta
                                        : StewPotColors.border,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (!isFirst)
                                    OutlinedButton(
                                      onPressed: () =>
                                          onSelectStep(safeStep - 1),
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                      ),
                                      child: const Text('Back'),
                                    ),
                                  FilledButton(
                                    onPressed: isLast
                                        ? onFinish
                                        : () => onSelectStep(safeStep + 1),
                                    style: FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                    ),
                                    child: Text(isLast ? 'Get Started' : 'Next'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
