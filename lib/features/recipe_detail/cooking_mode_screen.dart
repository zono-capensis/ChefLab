import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/l10n/l10n_extension.dart';
import '../../core/models/models.dart';
import '../../core/services/unit_converter_service.dart';
import '../../core/utils/recipe_scaling_converter.dart';
import '../../core/utils/step_timer_parser.dart';

/// Alias matching the v1.2 Cook Mode screen name while preserving existing references.
typedef CookModeScreen = CookingModeScreen;

/// Distraction-free Cook Mode designed for busy hands in the kitchen:
/// - Keeps the screen awake via `wakelock_plus` (`enable` on enter, `disable` on dispose).
/// - Large step-by-step typography with `Step X of Y` progress and big Previous / Next controls.
/// - Quick checkable Ingredients panel to cross off used items.
/// - Auto-detected regex timers in step text with 1-tap countdown, pause/resume/reset,
///   and visual, audio, and haptic alerts on completion.
class CookingModeScreen extends StatefulWidget {
  const CookingModeScreen({
    super.key,
    required this.recipe,
    required this.targetServings,
    required this.activeUnit,
    required this.initialCompletedSteps,
    this.scaleMultiplier,
    this.initialCheckedIngredients = const {},
    this.onCheckedIngredientsChanged,
    this.converter = const UnitConverterService(),
  });

  final Recipe recipe;
  final int targetServings;
  final MeasurementUnit activeUnit;
  final Set<int> initialCompletedSteps;
  final double? scaleMultiplier;
  final Set<int> initialCheckedIngredients;
  final ValueChanged<Set<int>>? onCheckedIngredientsChanged;
  final UnitConverterService converter;

  @override
  State<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends State<CookingModeScreen> {
  late final PageController _pageController;
  late Set<int> _completedSteps;
  late Set<int> _checkedIngredients;
  int _currentStep = 0;
  bool _keepScreenOn = true;

  // Integrated countdown timer state (persists while swiping between steps).
  Timer? _countdownTimer;
  Duration? _activeTimerTotal;
  Duration _remainingDuration = Duration.zero;
  int? _activeTimerStepNumber;
  String? _activeTimerLabel;
  bool _isTimerRunning = false;
  bool _isTimerFinished = false;

  @override
  void initState() {
    super.initState();
    _completedSteps = Set<int>.from(widget.initialCompletedSteps);
    _checkedIngredients = Set<int>.from(widget.initialCheckedIngredients);
    // Start at the first uncompleted step if possible.
    final firstPending = List<int>.generate(
      widget.recipe.instructions.length,
      (i) => i,
    ).firstWhere((i) => !_completedSteps.contains(i), orElse: () => 0);
    _currentStep = firstPending;
    _pageController = PageController(initialPage: firstPending);
    _applyWakelock(true);
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _applyWakelock(false);
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _applyWakelock(bool enable) async {
    try {
      if (enable) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } on MissingPluginException {
      // Safe fallback on environments without native wakelock channel (e.g. widget tests).
    } on PlatformException {
      // Ignore platform wakelock restrictions gracefully.
    }
  }

  Future<void> _playTimerFinishedFeedback() async {
    try {
      await SystemSound.play(SystemSoundType.alert);
    } on MissingPluginException {
      // Ignore in headless test environments.
    } on PlatformException {
      // Ignore platform sound restrictions.
    }
    try {
      await HapticFeedback.heavyImpact();
      await HapticFeedback.vibrate();
    } on MissingPluginException {
      // Ignore in headless test environments.
    } on PlatformException {
      // Ignore platform haptic restrictions.
    }
  }

  void _startDetectedTimer({
    required DetectedStepTimer detected,
    required int stepNumber,
  }) {
    _countdownTimer?.cancel();
    setState(() {
      _activeTimerTotal = detected.duration;
      _remainingDuration = detected.duration;
      _activeTimerStepNumber = stepNumber;
      _activeTimerLabel = detected.compactLabel;
      _isTimerRunning = true;
      _isTimerFinished = false;
    });
    _startPeriodicTicker();
  }

  void _startPeriodicTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final nextSeconds = _remainingDuration.inSeconds - 1;
      if (nextSeconds <= 0) {
        timer.cancel();
        setState(() {
          _remainingDuration = Duration.zero;
          _isTimerRunning = false;
          _isTimerFinished = true;
        });
        _onTimerCompleted();
      } else {
        setState(() {
          _remainingDuration = Duration(seconds: nextSeconds);
        });
      }
    });
  }

  void _onTimerCompleted() {
    _playTimerFinishedFeedback();
    if (!mounted) return;
    final l10n = context.l10n;
    final stepNum = _activeTimerStepNumber ?? (_currentStep + 1);
    final label = _activeTimerLabel ?? '';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            '${l10n.cookingModeTimerDoneTitle} '
            '${l10n.cookingModeTimerDoneBody(stepNum, label)}',
          ),
        ),
      );
  }

  void _toggleTimerPause() {
    if (_activeTimerTotal == null) return;
    if (_isTimerFinished) {
      _resetActiveTimer(autoStart: true);
      return;
    }
    if (_isTimerRunning) {
      _countdownTimer?.cancel();
      setState(() => _isTimerRunning = false);
    } else {
      setState(() => _isTimerRunning = true);
      _startPeriodicTicker();
    }
  }

  void _resetActiveTimer({bool autoStart = false}) {
    final total = _activeTimerTotal;
    if (total == null) return;
    _countdownTimer?.cancel();
    setState(() {
      _remainingDuration = total;
      _isTimerFinished = false;
      _isTimerRunning = autoStart;
    });
    if (autoStart) {
      _startPeriodicTicker();
    }
  }

  void _dismissActiveTimer() {
    _countdownTimer?.cancel();
    setState(() {
      _activeTimerTotal = null;
      _remainingDuration = Duration.zero;
      _activeTimerStepNumber = null;
      _activeTimerLabel = null;
      _isTimerRunning = false;
      _isTimerFinished = false;
    });
  }

  void _toggleScreenOn() {
    final l10n = context.l10n;
    final next = !_keepScreenOn;
    setState(() => _keepScreenOn = next);
    _applyWakelock(next);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            next
                ? l10n.cookingModeScreenOnSnack
                : l10n.cookingModeScreenOffSnack,
          ),
        ),
      );
  }

  void _toggleStepCompleted(int index) {
    setState(() {
      if (_completedSteps.contains(index)) {
        _completedSteps.remove(index);
      } else {
        _completedSteps.add(index);
      }
    });
  }

  void _toggleIngredientChecked(int index) {
    setState(() {
      if (_checkedIngredients.contains(index)) {
        _checkedIngredients.remove(index);
      } else {
        _checkedIngredients.add(index);
      }
    });
    widget.onCheckedIngredientsChanged?.call(
      Set<int>.from(_checkedIngredients),
    );
  }

  void _clearCheckedIngredients() {
    setState(() => _checkedIngredients.clear());
    widget.onCheckedIngredientsChanged?.call(const <int>{});
  }

  void _goToStep(int index) {
    if (index < 0 || index >= widget.recipe.instructions.length) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  double get _effectiveMultiplier {
    final explicit = widget.scaleMultiplier;
    if (explicit != null && explicit > 0) return explicit;
    if (widget.recipe.servings <= 0) return 1.0;
    return widget.targetServings / widget.recipe.servings;
  }

  void _showIngredientsSheet() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final multiplier = _effectiveMultiplier;
    final scaledServings = widget.recipe.servings > 0
        ? widget.recipe.servings * multiplier
        : widget.targetServings.toDouble();
    final isScaled = (multiplier - 1.0).abs() > 0.01;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final sheetL10n = context.l10n;
            final totalIngredients = widget.recipe.ingredients.length;
            final doneIngredients = _checkedIngredients.length;
            final formattedServings = formatServingsValue(scaledServings);
            final servingsText = scaledServings == 1.0
                ? sheetL10n.recipeCardServingsOne
                : sheetL10n.detailServingsDecimalCount(formattedServings);
            final headerScope = isScaled
                ? '${formatScaleMultiplier(multiplier)} · $servingsText'
                : servingsText;

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.65,
              maxChildSize: 0.88,
              builder: (context, scrollController) {
                return ListView.separated(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  itemCount: totalIngredients + 1,
                  separatorBuilder: (context, index) =>
                      index == 0 ? const SizedBox(height: 8) : const Divider(height: 1),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${sheetL10n.detailIngredientsTitle} ($headerScope)',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    sheetL10n.cookingModeIngredientsProgress(
                                      doneIngredients,
                                      totalIngredients,
                                    ),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (doneIngredients > 0)
                              TextButton(
                                onPressed: () {
                                  _clearCheckedIngredients();
                                  setSheetState(() {});
                                },
                                child: Text(sheetL10n.cookingModeIngredientsReset),
                              ),
                          ],
                        ),
                      );
                    }

                    final ingredientIndex = index - 1;
                    final ingredient = widget.recipe.ingredients[ingredientIndex];
                    final isChecked = _checkedIngredients.contains(
                      ingredientIndex,
                    );
                    final qty = widget.converter.formatIngredient(
                      ingredient,
                      preferredUnit: widget.activeUnit,
                      baseServings: widget.recipe.servings,
                      targetServings: widget.targetServings,
                      scaleMultiplier: multiplier,
                    );

                    return CheckboxListTile(
                      value: isChecked,
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      onChanged: (_) {
                        _toggleIngredientChecked(ingredientIndex);
                        setSheetState(() {});
                      },
                      title: Text(
                        ingredient.name,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: isChecked
                              ? TextDecoration.lineThrough
                              : null,
                          color: isChecked
                              ? colorScheme.onSurfaceVariant
                              : colorScheme.onSurface,
                        ),
                      ),
                      secondary: Text(
                        qty,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: isChecked
                              ? colorScheme.onSurfaceVariant
                              : colorScheme.primary,
                          fontWeight: FontWeight.w800,
                          decoration: isChecked
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final steps = widget.recipe.instructions;
    final total = steps.length;
    final isLast = _currentStep >= total - 1;
    final isCurrentDone = _completedSteps.contains(_currentStep);

    return PopScope<Set<int>>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.of(context).pop(_completedSteps);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: l10n.cookingModeExitTooltip,
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(_completedSteps),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.cookingModeTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                widget.recipe.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: l10n.cookingModeViewIngredients,
              onPressed: _showIngredientsSheet,
              icon: const Icon(Icons.checklist_rounded),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton.filledTonal(
                tooltip: _keepScreenOn
                    ? l10n.cookingModeScreenOnTooltip
                    : l10n.cookingModeScreenOffTooltip,
                onPressed: _toggleScreenOn,
                style: IconButton.styleFrom(
                  backgroundColor: _keepScreenOn
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerHigh,
                  foregroundColor: _keepScreenOn
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurfaceVariant,
                ),
                icon: Icon(
                  _keepScreenOn
                      ? Icons.wb_sunny_rounded
                      : Icons.wb_sunny_outlined,
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.cookingModeStepOf(_currentStep + 1, total),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _keepScreenOn
                                  ? Icons.visibility_rounded
                                  : Icons.visibility_off_outlined,
                              size: 14,
                              color: _keepScreenOn
                                  ? colorScheme.secondary
                                  : colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _keepScreenOn
                                  ? l10n.cookingModeScreenOnLabel
                                  : l10n.cookingModeScreenNormalLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: _keepScreenOn
                                    ? colorScheme.secondary
                                    : colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  ActionChip(
                    key: const Key('cook_mode_ingredients_chip'),
                    avatar: Icon(
                      Icons.checklist_rounded,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    label: Text(
                      l10n.cookingModeIngredientsChip(
                        _checkedIngredients.length,
                        widget.recipe.ingredients.length,
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onPressed: _showIngredientsSheet,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : _completedSteps.length / total,
                  minHeight: 7,
                  backgroundColor: colorScheme.surfaceContainerHigh,
                  color: colorScheme.secondary,
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: total,
                onPageChanged: (page) {
                  setState(() => _currentStep = page);
                },
                itemBuilder: (context, index) {
                  final stepText = convertTemperaturesInText(
                    steps[index],
                    targetUnit: widget.activeUnit,
                  );
                  final stepDone = _completedSteps.contains(index);
                  final detectedTimers = detectStepTimers(stepText);

                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                    child: Card(
                      color: stepDone
                          ? colorScheme.secondaryContainer.withValues(
                              alpha: 0.4,
                            )
                          : null,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: stepDone
                                        ? colorScheme.secondary
                                        : colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    l10n.cookingModeStepBadge(index + 1),
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: stepDone
                                          ? colorScheme.onSecondary
                                          : colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                                if (stepDone) ...[
                                  const SizedBox(width: 10),
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: colorScheme.secondary,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 22),
                            Text(
                              stepText,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontSize: 23,
                                height: 1.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (detectedTimers.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              const Divider(),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Icon(
                                    Icons.timer_outlined,
                                    size: 18,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    l10n.cookingModeDetectedTimers,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final detected in detectedTimers)
                                    FilledButton.tonalIcon(
                                      key: Key(
                                        'cook_mode_timer_btn_${index}_${detected.duration.inSeconds}',
                                      ),
                                      onPressed: () => _startDetectedTimer(
                                        detected: detected,
                                        stepNumber: index + 1,
                                      ),
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 46),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 20,
                                      ),
                                      label: Text(
                                        l10n.cookingModeStartTimer(
                                          detected.compactLabel,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_activeTimerTotal != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: _ActiveCookTimerCard(
                  totalDuration: _activeTimerTotal!,
                  remainingDuration: _remainingDuration,
                  stepNumber: _activeTimerStepNumber ?? (_currentStep + 1),
                  timerLabel: _activeTimerLabel ?? '',
                  isRunning: _isTimerRunning,
                  isFinished: _isTimerFinished,
                  onTogglePause: _toggleTimerPause,
                  onReset: () => _resetActiveTimer(autoStart: false),
                  onDismiss: _dismissActiveTimer,
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: isCurrentDone
                          ? FilledButton.tonalIcon(
                              onPressed: () =>
                                  _toggleStepCompleted(_currentStep),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 52),
                              ),
                              icon: const Icon(Icons.check_circle_rounded),
                              label: Text(l10n.cookingModeStepDone),
                            )
                          : FilledButton.icon(
                              onPressed: () {
                                _toggleStepCompleted(_currentStep);
                                if (!isLast) {
                                  _goToStep(_currentStep + 1);
                                }
                              },
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 52),
                              ),
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                              ),
                              label: Text(
                                isLast
                                    ? l10n.cookingModeMarkLastDone
                                    : l10n.cookingModeCompleteAndNext,
                              ),
                            ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _currentStep > 0
                                ? () => _goToStep(_currentStep - 1)
                                : null,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 50),
                            ),
                            icon: const Icon(Icons.arrow_back_rounded),
                            label: Text(l10n.cookingModePrevious),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isLast
                                ? () =>
                                      Navigator.of(context).pop(_completedSteps)
                                : () => _goToStep(_currentStep + 1),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 50),
                            ),
                            icon: Icon(
                              isLast
                                  ? Icons.celebration_outlined
                                  : Icons.arrow_forward_rounded,
                            ),
                            label: Text(
                              isLast
                                  ? l10n.cookingModeFinish
                                  : l10n.cookingModeNext,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveCookTimerCard extends StatelessWidget {
  const _ActiveCookTimerCard({
    required this.totalDuration,
    required this.remainingDuration,
    required this.stepNumber,
    required this.timerLabel,
    required this.isRunning,
    required this.isFinished,
    required this.onTogglePause,
    required this.onReset,
    required this.onDismiss,
  });

  final Duration totalDuration;
  final Duration remainingDuration;
  final int stepNumber;
  final String timerLabel;
  final bool isRunning;
  final bool isFinished;
  final VoidCallback onTogglePause;
  final VoidCallback onReset;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final progress = totalDuration.inSeconds <= 0
        ? 0.0
        : (remainingDuration.inSeconds / totalDuration.inSeconds).clamp(
            0.0,
            1.0,
          );

    final containerColor = isFinished
        ? colorScheme.errorContainer
        : colorScheme.primaryContainer.withValues(alpha: 0.72);
    final foregroundColor = isFinished
        ? colorScheme.onErrorContainer
        : colorScheme.onPrimaryContainer;

    return Card(
      key: const Key('cook_mode_active_timer_card'),
      color: containerColor,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isFinished
                      ? Icons.notifications_active_rounded
                      : Icons.timer_rounded,
                  color: foregroundColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isFinished
                            ? l10n.cookingModeTimerDoneTitle
                            : l10n.cookingModeTimerRunningForStep(stepNumber),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: foregroundColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (isFinished)
                        Text(
                          l10n.cookingModeTimerDoneBody(stepNumber, timerLabel),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: foregroundColor.withValues(alpha: 0.9),
                          ),
                        )
                      else if (!isRunning)
                        Text(
                          l10n.cookingModeTimerPaused,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: foregroundColor.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  formatCountdownClock(remainingDuration),
                  key: const Key('cook_mode_timer_clock'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: foregroundColor,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: isFinished ? 1.0 : progress,
                minHeight: 5,
                backgroundColor: foregroundColor.withValues(alpha: 0.16),
                color: foregroundColor,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  key: const Key('cook_mode_timer_pause_resume_btn'),
                  onPressed: onTogglePause,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  icon: Icon(
                    isFinished
                        ? Icons.replay_rounded
                        : isRunning
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 18,
                  ),
                  label: Text(
                    isFinished
                        ? l10n.cookingModeTimerReset
                        : isRunning
                        ? l10n.cookingModeTimerPause
                        : l10n.cookingModeTimerResume,
                  ),
                ),
                if (!isFinished)
                  OutlinedButton.icon(
                    key: const Key('cook_mode_timer_reset_btn'),
                    onPressed: onReset,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: Text(l10n.cookingModeTimerReset),
                  ),
                TextButton.icon(
                  key: const Key('cook_mode_timer_dismiss_btn'),
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: Text(l10n.cookingModeTimerDismiss),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
