import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../state/stew_pot_controller.dart';
import '../theme/stew_pot_theme.dart';
import '../widgets/ingredient_detail_modal.dart';
import '../widgets/ingredient_picture.dart';
import '../widgets/log_meal_sheet.dart';

class CookingModeScreen extends StatefulWidget {
  const CookingModeScreen({
    super.key,
    required this.controller,
    required this.recipe,
    required this.mealSlot,
    required this.servings,
    this.scaleFactor = 1.0,
    required this.appliedSubstitutions,
  });

  final StewPotController controller;
  final Recipe recipe;
  final MealSlot mealSlot;
  final double servings;
  final double scaleFactor;
  final Map<String, SubstitutionOption> appliedSubstitutions;

  @override
  State<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends State<CookingModeScreen> {
  int _currentStep = 0;
  Timer? _timer;
  int _remainingSeconds = 0;
  bool _timerRunning = false;
  bool _logging = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer(int minutes) {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = minutes * 60;
      _timerRunning = true;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _timerRunning = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Timer finished! Ready for next step.')),
        );
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    setState(() => _timerRunning = false);
  }

  String _formatClock(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Future<void> _openSourceUrl() async {
    final raw = widget.recipe.sourceUrl;
    if (raw == null || raw.isEmpty) return;
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $raw')),
      );
    }
  }

  Future<void> _finishAndLog() async {
    setState(() => _logging = true);
    final result = await LogMealSheet.show(
      context,
      controller: widget.controller,
      recipe: widget.recipe,
      initialSlot: widget.mealSlot,
      appliedSubstitutions: widget.appliedSubstitutions,
    );
    if (!mounted) return;
    setState(() => _logging = false);

    // If user dismissed sheet without confirming, stay on final step.
    if (result == null &&
        !widget.controller.todayMealLogs.any(
          (e) =>
              e.recipeId == widget.recipe.id &&
              DateTime.now().difference(e.loggedAt).inSeconds < 10,
        )) {
      return;
    }

    final msg = result == null
        ? 'Logged ${widget.recipe.title}!'
        : result.success
            ? 'Logged & synced nutrition to Health Connect!'
            : 'Meal logged locally (${result.errorMessage ?? 'Health Connect not synced'}).';

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    Navigator.of(context).pop(true);
  }

  void _showIngredientsDrawer() {
    final servingsLabel = widget.servings == widget.servings.roundToDouble()
        ? widget.servings.toInt().toString()
        : widget.servings.toStringAsFixed(1);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: StewPotColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ingredients ($servingsLabel servings)',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.recipe.ingredients.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final ing = widget.recipe.ingredients[index];
                  final swap = widget.appliedSubstitutions[ing.ingredientKey];
                  final displayKey = swap?.substituteKey ?? ing.ingredientKey;
                  final displayName = swap?.substituteName ?? ing.name;
                  final scaledAmt =
                      ing.formattedAmountForScale(widget.scaleFactor);

                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onLongPress: () => IngredientDetailModal.show(
                      context,
                      controller: widget.controller,
                      ingredientKey: displayKey,
                      fallbackName: displayName,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          IngredientPicture(ingredientKey: displayKey, size: 38),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  swap != null
                                      ? '$scaledAmt • swap for ${ing.name}'
                                      : scaledAmt,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: StewPotColors.mutedInk,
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
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.recipe.steps;
    final step = steps[_currentStep];
    final isLast = _currentStep == steps.length - 1;
    final progress = (_currentStep + 1) / steps.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.recipe.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Ingredients',
            onPressed: _showIngredientsDrawer,
            icon: const Icon(Icons.kitchen_outlined),
          ),
          if (widget.recipe.sourceUrl != null &&
              widget.recipe.sourceUrl!.isNotEmpty)
            IconButton(
              tooltip: 'Open Full Recipe Source',
              onPressed: _openSourceUrl,
              icon: const Icon(Icons.open_in_new_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Step ${_currentStep + 1} of ${steps.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: StewPotColors.terracottaDeep,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _showIngredientsDrawer,
                    icon: const Icon(Icons.list_alt_rounded, size: 18),
                    label: Text(
                      widget.appliedSubstitutions.isEmpty
                          ? 'Ingredients'
                          : 'Ingredients (${widget.appliedSubstitutions.length} swap)',
                    ),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: StewPotColors.terracottaSoft,
                  valueColor:
                      const AlwaysStoppedAnimation(StewPotColors.terracotta),
                ),
              ),
              const SizedBox(height: 22),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: StewPotColors.terracottaSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              step.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: StewPotColors.terracottaDeep,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            step.instruction,
                            style: const TextStyle(
                              fontSize: 20,
                              height: 1.5,
                              fontWeight: FontWeight.w600,
                              color: StewPotColors.charcoal,
                            ),
                          ),
                          if (step.durationMinutes != null) ...[
                            const SizedBox(height: 24),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: StewPotColors.cream,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: StewPotColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.timer_outlined,
                                    color: StewPotColors.terracotta,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _timerRunning
                                          ? 'Timer: ${_formatClock(_remainingSeconds)}'
                                          : 'Suggested time: ${step.durationMinutes} min',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  if (_timerRunning)
                                    OutlinedButton(
                                      onPressed: _stopTimer,
                                      child: const Text('Stop'),
                                    )
                                  else
                                    FilledButton.tonal(
                                      onPressed: () =>
                                          _startTimer(step.durationMinutes!),
                                      child: const Text('Start Timer'),
                                    ),
                                ],
                              ),
                            ),
                          ],
                          if (widget.appliedSubstitutions.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: StewPotColors.sageSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Active Smart Substitutions',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                      color: StewPotColors.sage,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  for (final swap
                                      in widget.appliedSubstitutions.values)
                                    Text(
                                      '• Use ${swap.substituteName} (${swap.ratioText})',
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.recipe.sourceUrl != null &&
                  widget.recipe.sourceUrl!.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openSourceUrl,
                    icon: const Icon(Icons.public_rounded, size: 18),
                    label: Text(
                      'View Full Recipe on ${widget.recipe.sourceName}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (_currentStep > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          _stopTimer();
                          setState(() => _currentStep--);
                        },
                        child: const Text('Previous'),
                      ),
                    ),
                  if (_currentStep > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _logging
                          ? null
                          : () {
                              if (isLast) {
                                _finishAndLog();
                              } else {
                                _stopTimer();
                                setState(() => _currentStep++);
                              }
                            },
                      icon: Icon(
                        isLast
                            ? Icons.check_circle_outline_rounded
                            : Icons.arrow_forward_rounded,
                      ),
                      label: Text(
                        isLast
                            ? (_logging
                                ? 'Logging...'
                                : 'Finish & Log ${widget.mealSlot.label}')
                            : 'Next Step',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
