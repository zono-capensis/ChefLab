import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/l10n/l10n_extension.dart';
import '../../core/models/models.dart';
import '../../core/services/timer_notification_service.dart';
import '../../core/services/unit_converter_service.dart';
import '../../core/utils/recipe_scaling_converter.dart';
import '../../core/utils/step_timer_parser.dart';
import '../importer/data/recipe_import_service.dart';
import 'data/cooking_assistant_service.dart';

/// Alias matching the v1.2 Cook Mode screen name while preserving existing references.
typedef CookModeScreen = CookingModeScreen;

/// Distraction-free Cook Mode designed for busy hands in the kitchen:
/// - Keeps the screen awake via `wakelock_plus` (`enable` on enter, `disable` on dispose).
/// - Large step-by-step typography with `Step X of Y` progress and big Previous / Next controls.
/// - Quick checkable Ingredients panel to cross off used items.
/// - Multiple simultaneous timers anchored to real wall-clock `endTime` timestamps,
///   with scheduled local notifications (`flutter_local_notifications`) so alerts fire
///   even when ChefLab is backgrounded or the screen is locked.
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
    this.notificationService,
    this.nowProvider,
    this.assistantService,
    this.apiKeyProvider,
    this.onRequestConfigureKey,
    this.onOpenSettings,
    this.languageCode,
  });

  final Recipe recipe;
  final int targetServings;
  final MeasurementUnit activeUnit;
  final Set<int> initialCompletedSteps;
  final double? scaleMultiplier;
  final Set<int> initialCheckedIngredients;
  final ValueChanged<Set<int>>? onCheckedIngredientsChanged;
  final UnitConverterService converter;
  final TimerNotificationService? notificationService;
  final DateTime Function()? nowProvider;
  final CookingAssistantService? assistantService;
  final String? Function()? apiKeyProvider;
  final Future<bool> Function(BuildContext context)? onRequestConfigureKey;
  final VoidCallback? onOpenSettings;
  final String? languageCode;

  @override
  State<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends State<CookingModeScreen>
    with WidgetsBindingObserver {
  late final PageController _pageController;
  late Set<int> _completedSteps;
  late Set<int> _checkedIngredients;
  int _currentStep = 0;
  bool _keepScreenOn = true;

  // Multi-timer engine backed by real wall-clock `endTime` timestamps.
  final List<CookTimer> _timers = [];
  Timer? _uiTicker;
  int _nextTimerId = 1001;

  TimerNotificationService get _notifications =>
      widget.notificationService ?? defaultTimerNotificationService;

  DateTime _now() => widget.nowProvider?.call() ?? clock.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _completedSteps = Set<int>.from(widget.initialCompletedSteps);
    _checkedIngredients = Set<int>.from(widget.initialCheckedIngredients);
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
    WidgetsBinding.instance.removeObserver(this);
    _uiTicker?.cancel();
    _applyWakelock(false);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _timers.isNotEmpty) {
      _syncTimersWithClock();
    }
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

  void _scheduleNotificationFor(CookTimer timer) {
    final endTime = timer.endTime;
    if (endTime == null || !mounted) return;
    final l10n = context.l10n;
    final body = timer.stepNumber != null && timer.durationTag.isNotEmpty
        ? l10n.cookingModeTimerDoneBody(timer.stepNumber!, timer.durationTag)
        : l10n.cookingModeTimerNotificationBody(timer.label);
    unawaited(
      _notifications.scheduleTimerNotification(
        id: timer.id,
        title: l10n.cookingModeTimerDoneTitle,
        body: body,
        scheduledEndTime: endTime,
      ),
    );
  }

  void _ensureTickerRunning() {
    final hasRunning = _timers.any((t) => t.isRunning && !t.isFinished);
    if (!hasRunning) {
      _uiTicker?.cancel();
      _uiTicker = null;
      return;
    }
    _uiTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _uiTicker?.cancel();
        _uiTicker = null;
        return;
      }
      _syncTimersWithClock();
    });
  }

  void _syncTimersWithClock() {
    final now = _now();
    final newlyFinished = <CookTimer>[];

    setState(() {
      for (var i = 0; i < _timers.length; i++) {
        final current = _timers[i];
        if (current.isRunning && current.hasExpiredAt(now)) {
          final finished = current.markFinished();
          _timers[i] = finished;
          newlyFinished.add(finished);
        }
      }
    });

    _ensureTickerRunning();

    if (newlyFinished.isNotEmpty) {
      for (final timer in newlyFinished) {
        _onTimerCompleted(timer);
      }
    }
  }

  void _startDetectedTimer({
    required DetectedStepTimer detected,
    required int stepNumber,
  }) {
    final l10n = context.l10n;
    final id = _nextTimerId++;
    final timer = CookTimer.start(
      id: id,
      label: l10n.cookingModeTimerRunningForStep(stepNumber),
      duration: detected.duration,
      now: _now(),
      stepNumber: stepNumber,
      durationTag: detected.compactLabel,
    );

    setState(() => _timers.add(timer));
    _scheduleNotificationFor(timer);
    _ensureTickerRunning();
  }

  Future<void> _showAddCustomTimerDialog() async {
    final fallbackLabel = context.l10n.cookingModeTimerRunningForStep(
      _currentStep + 1,
    );
    final created = await showDialog<({String label, Duration duration})>(
      context: context,
      builder: (_) => _CustomTimerDialog(fallbackLabel: fallbackLabel),
    );

    if (created == null || !mounted) return;
    final id = _nextTimerId++;
    final timer = CookTimer.start(
      id: id,
      label: created.label,
      duration: created.duration,
      now: _now(),
      durationTag: formatCountdownClock(created.duration),
    );
    setState(() => _timers.add(timer));
    _scheduleNotificationFor(timer);
    _ensureTickerRunning();
  }

  void _onTimerCompleted(CookTimer timer) {
    _playTimerFinishedFeedback();
    if (!mounted) return;
    final l10n = context.l10n;
    final detail = timer.stepNumber != null
        ? l10n.cookingModeTimerDoneBody(timer.stepNumber!, timer.durationTag)
        : l10n.cookingModeTimerNotificationBody(timer.label);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text('${l10n.cookingModeTimerDoneTitle} $detail'),
        ),
      );
  }

  void _toggleTimerPause(int timerId) {
    final index = _timers.indexWhere((t) => t.id == timerId);
    if (index < 0) return;
    final current = _timers[index];
    final now = _now();

    if (current.isFinished) {
      _resetTimer(timerId, autoStart: true);
      return;
    }

    if (current.isRunning) {
      final paused = current.pause(now);
      setState(() => _timers[index] = paused);
      unawaited(_notifications.cancelTimerNotification(timerId));
    } else {
      final resumed = current.resume(now);
      setState(() => _timers[index] = resumed);
      _scheduleNotificationFor(resumed);
    }
    _ensureTickerRunning();
  }

  void _resetTimer(int timerId, {bool autoStart = false}) {
    final index = _timers.indexWhere((t) => t.id == timerId);
    if (index < 0) return;
    final updated = _timers[index].reset(now: _now(), autoStart: autoStart);
    setState(() => _timers[index] = updated);
    unawaited(_notifications.cancelTimerNotification(timerId));
    if (autoStart) {
      _scheduleNotificationFor(updated);
    }
    _ensureTickerRunning();
  }

  void _dismissTimer(int timerId) {
    unawaited(_notifications.cancelTimerNotification(timerId));
    setState(() => _timers.removeWhere((t) => t.id == timerId));
    _ensureTickerRunning();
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

  void _showAssistantSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CookingAssistantSheet(
        recipe: widget.recipe,
        currentStepIndex: _currentStep,
        assistantService:
            widget.assistantService ?? defaultCookingAssistantService,
        apiKeyProvider: widget.apiKeyProvider,
        onRequestConfigureKey: widget.onRequestConfigureKey,
        onOpenSettings: widget.onOpenSettings,
        languageCode: widget.languageCode ?? context.l10n.localeName,
      ),
    );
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
                      index == 0
                          ? const SizedBox(height: 8)
                          : const Divider(height: 1),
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
    final now = _now();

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
              key: const Key('cook_mode_assistant_btn'),
              tooltip: l10n.cookingModeAskAssistantTooltip,
              onPressed: _showAssistantSheet,
              icon: const Icon(Icons.auto_awesome_rounded),
            ),
            IconButton(
              key: const Key('cook_mode_add_custom_timer_btn'),
              tooltip: l10n.cookingModeAddTimerTitle,
              onPressed: _showAddCustomTimerDialog,
              icon: const Icon(Icons.add_alarm_rounded),
            ),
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
            if (_timers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_timers.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Icon(
                              Icons.timer_outlined,
                              size: 15,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.cookingModeActiveTimersCount(_timers.length),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 230),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _timers.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final timer = _timers[index];
                          final isPrimary = index == 0;
                          return KeyedSubtree(
                            key: Key('cook_mode_timer_item_${timer.id}'),
                            child: _ActiveCookTimerCard(
                              timer: timer,
                              now: now,
                              usePrimaryCompatKeys: isPrimary,
                              onTogglePause: () => _toggleTimerPause(timer.id),
                              onReset: () =>
                                  _resetTimer(timer.id, autoStart: false),
                              onDismiss: () => _dismissTimer(timer.id),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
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
    required this.timer,
    required this.now,
    required this.usePrimaryCompatKeys,
    required this.onTogglePause,
    required this.onReset,
    required this.onDismiss,
  });

  final CookTimer timer;
  final DateTime now;
  final bool usePrimaryCompatKeys;
  final VoidCallback onTogglePause;
  final VoidCallback onReset;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final remainingDuration = timer.remainingAt(now);
    final progress = timer.remainingProgressAt(now);
    final isFinished = timer.isFinished;
    final isRunning = timer.isRunning;

    final containerColor = isFinished
        ? colorScheme.errorContainer
        : colorScheme.primaryContainer.withValues(alpha: 0.72);
    final foregroundColor = isFinished
        ? colorScheme.onErrorContainer
        : colorScheme.onPrimaryContainer;

    final doneSubtitle = timer.stepNumber != null
        ? l10n.cookingModeTimerDoneBody(timer.stepNumber!, timer.durationTag)
        : l10n.cookingModeTimerNotificationBody(timer.label);

    return Card(
      key: usePrimaryCompatKeys
          ? const Key('cook_mode_active_timer_card')
          : Key('cook_mode_timer_card_${timer.id}'),
      color: containerColor,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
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
                        isFinished ? l10n.cookingModeTimerDoneTitle : timer.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: foregroundColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (isFinished)
                        Text(
                          doneSubtitle,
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
                  key: usePrimaryCompatKeys
                      ? const Key('cook_mode_timer_clock')
                      : Key('cook_mode_timer_clock_${timer.id}'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: foregroundColor,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: isFinished ? 1.0 : progress,
                minHeight: 5,
                backgroundColor: foregroundColor.withValues(alpha: 0.16),
                color: foregroundColor,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonalIcon(
                  key: usePrimaryCompatKeys
                      ? const Key('cook_mode_timer_pause_resume_btn')
                      : Key('cook_mode_timer_pause_${timer.id}'),
                  onPressed: onTogglePause,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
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
                    key: usePrimaryCompatKeys
                        ? const Key('cook_mode_timer_reset_btn')
                        : Key('cook_mode_timer_reset_${timer.id}'),
                    onPressed: onReset,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                    ),
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: Text(l10n.cookingModeTimerReset),
                  ),
                TextButton.icon(
                  key: usePrimaryCompatKeys
                      ? const Key('cook_mode_timer_dismiss_btn')
                      : Key('cook_mode_timer_dismiss_${timer.id}'),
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


class _CustomTimerDialog extends StatefulWidget {
  const _CustomTimerDialog({required this.fallbackLabel});

  final String fallbackLabel;

  @override
  State<_CustomTimerDialog> createState() => _CustomTimerDialogState();
}

class _CustomTimerDialogState extends State<_CustomTimerDialog> {
  final TextEditingController _labelController = TextEditingController();
  final TextEditingController _minutesController = TextEditingController(
    text: '5',
  );
  final TextEditingController _secondsController = TextEditingController(
    text: '0',
  );

  @override
  void dispose() {
    _labelController.dispose();
    _minutesController.dispose();
    _secondsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      key: const Key('cook_mode_custom_timer_dialog'),
      title: Text(l10n.cookingModeAddTimerTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('cook_mode_custom_timer_label_field'),
            controller: _labelController,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.cookingModeTimerLabelField,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('cook_mode_custom_timer_min_field'),
                  controller: _minutesController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.cookingModeTimerMinutesField,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('cook_mode_custom_timer_sec_field'),
                  controller: _secondsController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.cookingModeTimerSecondsField,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('cook_mode_custom_timer_start_btn'),
          onPressed: () {
            final mins = int.tryParse(_minutesController.text.trim()) ?? 0;
            final secs = int.tryParse(_secondsController.text.trim()) ?? 0;
            final totalSeconds = (mins.clamp(0, 600) * 60) + secs.clamp(0, 59);
            if (totalSeconds <= 0) return;
            final rawLabel = _labelController.text.trim();
            Navigator.of(context).pop((
              label: rawLabel.isEmpty ? widget.fallbackLabel : rawLabel,
              duration: Duration(seconds: totalSeconds),
            ));
          },
          child: Text(l10n.cookingModeTimerAddAction),
        ),
      ],
    );
  }
}


class _AssistantChatMessage {
  const _AssistantChatMessage({
    required this.isUser,
    required this.text,
  });

  final bool isUser;
  final String text;
}

class _CookingAssistantSheet extends StatefulWidget {
  const _CookingAssistantSheet({
    required this.recipe,
    required this.currentStepIndex,
    required this.assistantService,
    this.apiKeyProvider,
    this.onRequestConfigureKey,
    this.onOpenSettings,
    required this.languageCode,
  });

  final Recipe recipe;
  final int currentStepIndex;
  final CookingAssistantService assistantService;
  final String? Function()? apiKeyProvider;
  final Future<bool> Function(BuildContext context)? onRequestConfigureKey;
  final VoidCallback? onOpenSettings;
  final String languageCode;

  @override
  State<_CookingAssistantSheet> createState() => _CookingAssistantSheetState();
}

class _CookingAssistantSheetState extends State<_CookingAssistantSheet> {
  final TextEditingController _questionController = TextEditingController();
  final List<_AssistantChatMessage> _messages = [];
  bool _isLoading = false;
  String? _errorMessage;
  bool _isAuthError = false;

  @override
  void dispose() {
    _questionController.dispose();
    super.dispose();
  }

  String? get _activeApiKey => widget.apiKeyProvider?.call()?.trim();
  bool get _hasApiKey => _activeApiKey != null && _activeApiKey!.isNotEmpty;

  Future<void> _sendQuestion(String rawQuestion) async {
    final question = rawQuestion.trim();
    if (question.isEmpty || _isLoading) return;

    if (!_hasApiKey) {
      setState(() {
        _isAuthError = true;
        _errorMessage = context.l10n.cookingModeAssistantNoKeyBody;
      });
      return;
    }

    _questionController.clear();
    setState(() {
      _messages.add(_AssistantChatMessage(isUser: true, text: question));
      _isLoading = true;
      _errorMessage = null;
      _isAuthError = false;
    });

    try {
      final answer = await widget.assistantService.askQuestion(
        apiKey: _activeApiKey,
        recipe: widget.recipe,
        currentStepIndex: widget.currentStepIndex,
        question: question,
        lang: widget.languageCode,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(_AssistantChatMessage(isUser: false, text: answer));
        _isLoading = false;
      });
    } on RecipeImportException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isAuthError = error.isAuthError;
        _errorMessage =
            error.kind.localizedMessage(context.l10n) ?? error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isAuthError = false;
        _errorMessage = context.l10n.backendWakingOrUnavailable;
      });
    }
  }

  Future<void> _handleConfigureKey() async {
    final callback = widget.onRequestConfigureKey;
    if (callback == null) return;
    final saved = await callback(context);
    if (!mounted || !saved) return;
    setState(() {
      _errorMessage = null;
      _isAuthError = false;
    });
  }

  void _handleOpenSettings() {
    Navigator.of(context).pop();
    widget.onOpenSettings?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final totalSteps = widget.recipe.instructions.length;
    final quickPrompts = [
      (
        key: const Key('assistant_chip_substitute'),
        label: l10n.cookingModeAssistantQuickSub,
      ),
      (
        key: const Key('assistant_chip_technique'),
        label: l10n.cookingModeAssistantQuickTechnique,
      ),
      (
        key: const Key('assistant_chip_done'),
        label: l10n.cookingModeAssistantQuickDone,
      ),
      (
        key: const Key('assistant_chip_texture'),
        label: l10n.cookingModeAssistantQuickTexture,
      ),
    ];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            key: const Key('cook_mode_assistant_sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 18,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.cookingModeAskAssistantTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          l10n.cookingModeAskAssistantSubtitle(
                            widget.currentStepIndex + 1,
                            totalSteps,
                            widget.recipe.title,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!_hasApiKey)
                Card(
                  key: const Key('assistant_no_key_card'),
                  color: colorScheme.secondaryContainer.withValues(alpha: 0.6),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.cookingModeAssistantNoKeyBody,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (widget.onRequestConfigureKey != null)
                              FilledButton.tonalIcon(
                                key: const Key('assistant_configure_key_btn'),
                                onPressed: _handleConfigureKey,
                                icon: const Icon(Icons.key_rounded, size: 17),
                                label: Text(l10n.byokConfigureKeyBtn),
                              ),
                            if (widget.onOpenSettings != null)
                              OutlinedButton.icon(
                                key: const Key('assistant_go_settings_btn'),
                                onPressed: _handleOpenSettings,
                                icon: const Icon(
                                  Icons.settings_outlined,
                                  size: 17,
                                ),
                                label: Text(l10n.importerGoToSettings),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final chip in quickPrompts)
                      ActionChip(
                        key: chip.key,
                        label: Text(
                          chip.label,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        onPressed: _isLoading
                            ? null
                            : () => _sendQuestion(chip.label),
                      ),
                  ],
                ),
                if (_messages.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _messages.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final msg = _messages[index];
                        return Align(
                          alignment: msg.isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: msg.isUser
                                  ? colorScheme.primaryContainer
                                  : colorScheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              msg.text,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: msg.isUser
                                    ? colorScheme.onPrimaryContainer
                                    : colorScheme.onSurface,
                                height: 1.35,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                if (_isLoading) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.cookingModeAssistantThinking,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (_errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorMessage!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_isAuthError && widget.onOpenSettings != null) ...[
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: _handleOpenSettings,
                      icon: const Icon(Icons.settings_outlined, size: 17),
                      label: Text(l10n.importerGoToSettings),
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('assistant_question_field'),
                        controller: _questionController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _sendQuestion,
                        decoration: InputDecoration(
                          hintText: l10n.cookingModeAssistantInputHint,
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      key: const Key('assistant_send_btn'),
                      tooltip: l10n.cookingModeAssistantSendTooltip,
                      onPressed: _isLoading
                          ? null
                          : () => _sendQuestion(_questionController.text),
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
