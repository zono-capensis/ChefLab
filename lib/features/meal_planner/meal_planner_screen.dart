import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n_extension.dart';
import '../../core/models/models.dart';
import '../../core/providers/gemini_key_provider.dart';
import '../../core/providers/recipes_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/recipe_scaling_converter.dart';
import '../../core/utils/text_normalizer.dart';
import '../../core/widgets/gemini_key_onboarding_dialog.dart';
import '../importer/data/recipe_import_service.dart';
import '../pantry/pantry_provider.dart';
import '../pantry/pantry_rescue_sheet.dart';
import '../shopping_list/shopping_list_provider.dart';
import 'data/smart_meal_planner_service.dart';
import 'meal_planner_provider.dart';

class MealPlannerScreen extends ConsumerStatefulWidget {
  const MealPlannerScreen({super.key});

  @override
  ConsumerState<MealPlannerScreen> createState() => _MealPlannerScreenState();
}

class _MealPlannerScreenState extends ConsumerState<MealPlannerScreen> {
  static const List<double> _scalePresets = [0.5, 1.0, 2.0, 3.0];

  int _selectedDay = DateTime.monday;
  bool _isGeneratingAiWeek = false;

  Future<void> _openAiWeeklyPlanFlow() async {
    if (_isGeneratingAiWeek) return;
    final pantryItems = ref.read(pantryProvider);

    final prefs = await showDialog<SmartMealPlanPreferences>(
      context: context,
      builder: (_) => _AiWeeklyPlanPrefsDialog(pantryCount: pantryItems.length),
    );
    if (prefs == null || !mounted) return;

    final keyReady = await ensureGeminiApiKeyConfigured(
      context,
      ref,
      onOpenSettings: () => context.go('/settings'),
    );
    if (!mounted || !keyReady) return;

    setState(() => _isGeneratingAiWeek = true);

    final apiKey = await ref.read(geminiApiKeyProvider.notifier).ensureLoaded();
    if (!mounted) return;

    final savedRecipes = ref.read(savedRecipesProvider);
    final lang = ref.read(settingsProvider).effectiveLanguageCode;
    final service = ref.read(smartMealPlannerServiceProvider);

    SmartWeeklyPlanDraft? draft;
    String? errorMsg;
    try {
      draft = await service.generateWeeklyPlan(
        apiKey: apiKey,
        preferences: prefs,
        savedRecipes: savedRecipes,
        pantryItems: pantryItems,
        lang: lang,
      );
    } on RecipeImportException catch (error) {
      errorMsg = mounted
          ? (error.kind.localizedMessage(context.l10n) ?? error.message)
          : error.message;
    } catch (_) {
      errorMsg = mounted ? context.l10n.backendWakingOrUnavailable : null;
    }

    if (!mounted) return;
    setState(() => _isGeneratingAiWeek = false);

    if (draft == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 4),
            content: Text(errorMsg ?? context.l10n.backendWakingOrUnavailable),
          ),
        );
      return;
    }

    final applyMode = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AiWeeklyPlanPreviewSheet(
        draft: draft!,
        hasExistingEntries: ref.read(mealPlannerProvider).entries.isNotEmpty,
      ),
    );
    if (applyMode == null || !mounted) return;

    final count = ref
        .read(mealPlannerProvider.notifier)
        .applySmartWeeklyPlan(draft, replaceCurrentWeek: applyMode);
    if (!mounted) return;
    setState(() => _selectedDay = draft!.items.first.dayOfWeek);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(context.l10n.smartPlanAppliedSnack(count)),
        ),
      );
  }

  Future<void> _openRecipePicker({
    required int dayOfWeek,
    required MealSlot slot,
  }) async {
    final savedRecipes = ref.read(savedRecipesProvider);
    final allLocalRecipes = ref.read(recipesProvider);
    final savedIds = savedRecipes.map((r) => r.id).toSet();
    final otherRecipes = allLocalRecipes
        .where((r) => !savedIds.contains(r.id))
        .toList();

    final selected = await showModalBottomSheet<({Recipe recipe, double scale})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return _RecipePickerSheet(
          savedRecipes: savedRecipes,
          otherRecipes: otherRecipes,
          scalePresets: _scalePresets,
        );
      },
    );

    if (selected == null || !mounted) return;
    ref
        .read(mealPlannerProvider.notifier)
        .addEntry(
          dayOfWeek: dayOfWeek,
          slot: slot,
          recipe: selected.recipe,
          scaleFactor: selected.scale,
        );
  }

  Future<void> _openMoveEntryDialog(MealPlanEntry entry) async {
    var targetDay = entry.dayOfWeek;
    var targetSlot = entry.slot;

    final moved = await showDialog<({int day, MealSlot slot})>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final l10n = context.l10n;
            return AlertDialog(
              title: Text(l10n.mealPlannerMoveDialogTitle),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var day = 1; day <= 7; day++)
                          ChoiceChip(
                            label: Text(localizedWeekdayShort(day, l10n)),
                            selected: targetDay == day,
                            onSelected: (_) =>
                                setDialogState(() => targetDay = day),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final slot in MealSlot.values)
                          ChoiceChip(
                            label: Text(
                              '${slot.emoji} ${slot.localizedLabel(l10n)}',
                            ),
                            selected: targetSlot == slot,
                            onSelected: (_) =>
                                setDialogState(() => targetSlot = slot),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop((
                    day: targetDay,
                    slot: targetSlot,
                  )),
                  child: Text(l10n.mealPlannerMoveAction),
                ),
              ],
            );
          },
        );
      },
    );

    if (moved == null || !mounted) return;
    ref
        .read(mealPlannerProvider.notifier)
        .moveEntry(entry.id, dayOfWeek: moved.day, slot: moved.slot);
    setState(() => _selectedDay = moved.day);
  }

  Future<void> _openScaleDialog(MealPlanEntry entry) async {
    var chosenScale = entry.scaleFactor;
    final updated = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final l10n = context.l10n;
            return AlertDialog(
              title: Text(l10n.mealPlannerAdjustScaleAction),
              content: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in _scalePresets)
                    ChoiceChip(
                      label: Text(formatScaleMultiplier(preset)),
                      selected: (chosenScale - preset).abs() < 0.01,
                      onSelected: (_) =>
                          setDialogState(() => chosenScale = preset),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(chosenScale),
                  child: Text(l10n.importerApplyBtn),
                ),
              ],
            );
          },
        );
      },
    );

    if (updated == null || !mounted) return;
    ref.read(mealPlannerProvider.notifier).updateEntryScale(entry.id, updated);
  }

  Future<void> _openSavedPlansSheet() async {
    final nameController = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, _) {
            final l10n = context.l10n;
            final theme = Theme.of(context);
            final colorScheme = theme.colorScheme;
            final planner = sheetRef.watch(mealPlannerProvider);

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.mealPlannerSavedPlansTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (planner.entries.isNotEmpty) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('meal_plan_save_name_field'),
                              controller: nameController,
                              decoration: InputDecoration(
                                hintText: l10n.mealPlannerSavePlanNameHint,
                                prefixIcon: const Icon(
                                  Icons.bookmark_add_outlined,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            key: const Key('meal_plan_save_template_btn'),
                            onPressed: () {
                              final saved = sheetRef
                                  .read(mealPlannerProvider.notifier)
                                  .saveCurrentWeekAsTemplate(
                                    nameController.text,
                                  );
                              if (saved == null) return;
                              nameController.clear();
                              ScaffoldMessenger.of(this.context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      l10n.mealPlannerPlanSavedSnack(
                                        saved.name,
                                      ),
                                    ),
                                  ),
                                );
                            },
                            child: Text(l10n.settingsGeminiSaveBtn),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (planner.savedPlans.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          l10n.mealPlannerNoSavedPlans,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      for (final plan in planner.savedPlans)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              Icons.calendar_month_rounded,
                              color: colorScheme.primary,
                            ),
                            title: Text(
                              plan.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              l10n.mealPlannerPlanMealsCount(
                                plan.entries.length,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FilledButton.tonal(
                                  onPressed: () {
                                    sheetRef
                                        .read(mealPlannerProvider.notifier)
                                        .loadSavedPlan(plan.id);
                                    Navigator.of(sheetContext).pop();
                                    ScaffoldMessenger.of(this.context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            l10n.mealPlannerPlanLoadedSnack(
                                              plan.name,
                                            ),
                                          ),
                                        ),
                                      );
                                  },
                                  child: Text(l10n.mealPlannerLoadBtn),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    sheetRef
                                        .read(mealPlannerProvider.notifier)
                                        .deleteSavedPlan(plan.id);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    nameController.dispose();
  }

  Future<void> _openGenerateShoppingSheet() async {
    final selectedDays = <int>{1, 2, 3, 4, 5, 6, 7};
    var skipPantry = true;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final l10n = context.l10n;
            final theme = Theme.of(context);
            final colorScheme = theme.colorScheme;
            final preview = ref
                .read(mealPlannerProvider.notifier)
                .previewConsolidatedShoppingList(selectedDays: selectedDays);
            final inPantryCount = preview.where((i) => i.inPantry).length;
            final toBuyCount = skipPantry
                ? preview.length - inPantryCount
                : preview.length;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.mealPlannerGenerateSheetTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.mealPlannerGenerateSheetSubtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        FilterChip(
                          label: Text(l10n.mealPlannerSelectAllDays),
                          selected: selectedDays.length == 7,
                          onSelected: (_) {
                            setSheetState(() {
                              if (selectedDays.length == 7) {
                                selectedDays
                                  ..clear()
                                  ..add(_selectedDay);
                              } else {
                                selectedDays.addAll(const [1, 2, 3, 4, 5, 6, 7]);
                              }
                            });
                          },
                        ),
                        for (var day = 1; day <= 7; day++)
                          FilterChip(
                            label: Text(localizedWeekdayShort(day, l10n)),
                            selected: selectedDays.contains(day),
                            onSelected: (selected) {
                              setSheetState(() {
                                if (selected) {
                                  selectedDays.add(day);
                                } else if (selectedDays.length > 1) {
                                  selectedDays.remove(day);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.mealPlannerSkipPantryOption),
                      subtitle: inPantryCount > 0
                          ? Text(l10n.mealPlannerSkipPantryHint(inPantryCount))
                          : null,
                      value: skipPantry,
                      onChanged: (value) =>
                          setSheetState(() => skipPantry = value),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('meal_planner_confirm_generate_btn'),
                        onPressed: toBuyCount <= 0
                            ? null
                            : () => Navigator.of(sheetContext).pop(true),
                        icon: const Icon(Icons.shopping_cart_checkout_rounded),
                        label: Text(
                          l10n.mealPlannerGenerateShoppingCount(toBuyCount),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) return;
    final consolidated = ref
        .read(mealPlannerProvider.notifier)
        .previewConsolidatedShoppingList(selectedDays: selectedDays);
    final added = ref
        .read(shoppingListProvider.notifier)
        .addConsolidatedItems(consolidated, excludeInPantry: skipPantry);

    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(context.l10n.mealPlannerGeneratedSnack(added)),
        ),
      );
    context.push('/shopping-list');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final planner = ref.watch(mealPlannerProvider);
    final pantryCount = ref.watch(pantryProvider.select((list) => list.length));
    final totalEntries = planner.entries.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.mealPlannerTitle),
        actions: [
          IconButton(
            key: const Key('meal_planner_saved_plans_btn'),
            tooltip: l10n.mealPlannerSavedPlansTooltip,
            onPressed: _openSavedPlansSheet,
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          if (totalEntries > 0)
            IconButton(
              tooltip: l10n.mealPlannerClearWeekTooltip,
              onPressed: () {
                ref.read(mealPlannerProvider.notifier).clearWeek();
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text(l10n.mealPlannerClearedSnack)),
                  );
              },
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  key: const Key('meal_planner_ai_week_btn'),
                  onPressed: _isGeneratingAiWeek ? null : _openAiWeeklyPlanFlow,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: _isGeneratingAiWeek
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(
                    _isGeneratingAiWeek
                        ? l10n.smartPlanGenerating
                        : l10n.smartPlanBtn,
                  ),
                ),
                if (pantryCount > 0)
                  OutlinedButton.icon(
                    key: const Key('meal_planner_pantry_rescue_btn'),
                    onPressed: () => showPantryRescueSheet(context, ref),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: const Icon(Icons.kitchen_rounded, size: 17),
                    label: Text(l10n.pantryRescueBtn),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 58,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final day = index + 1;
                final count = planner.countForDay(day);
                final selected = _selectedDay == day;
                return ChoiceChip(
                  key: Key('meal_planner_day_$day'),
                  selected: selected,
                  label: Text(
                    count > 0
                        ? '${localizedWeekdayShort(day, l10n)} ($count)'
                        : localizedWeekdayShort(day, l10n),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onSelected: (_) => setState(() => _selectedDay = day),
                );
              },
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              children: [
                Text(
                  localizedWeekdayFull(_selectedDay, l10n),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                for (final slot in MealSlot.values) ...[
                  _MealSlotSection(
                    dayOfWeek: _selectedDay,
                    slot: slot,
                    entries: planner.entriesForDayAndSlot(_selectedDay, slot),
                    onAdd: () => _openRecipePicker(
                      dayOfWeek: _selectedDay,
                      slot: slot,
                    ),
                    onOpenRecipe: (recipeId) => context.push('/recipe/$recipeId'),
                    onAdjustScale: _openScaleDialog,
                    onMove: _openMoveEntryDialog,
                    onRemove: (entry) => ref
                        .read(mealPlannerProvider.notifier)
                        .removeEntry(entry.id),
                  ),
                  const SizedBox(height: 12),
                ],
                if (totalEntries == 0)
                  Card(
                    color: colorScheme.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 32,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.mealPlannerEmptyWeekTitle,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.mealPlannerEmptyWeekBody,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('meal_planner_generate_btn'),
                  onPressed: totalEntries > 0
                      ? _openGenerateShoppingSheet
                      : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 50),
                  ),
                  icon: const Icon(Icons.shopping_cart_checkout_rounded),
                  label: Text(
                    totalEntries > 0
                        ? l10n.mealPlannerGenerateShoppingCount(totalEntries)
                        : l10n.mealPlannerGenerateShoppingBtn,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MealSlotSection extends ConsumerWidget {
  const _MealSlotSection({
    required this.dayOfWeek,
    required this.slot,
    required this.entries,
    required this.onAdd,
    required this.onOpenRecipe,
    required this.onAdjustScale,
    required this.onMove,
    required this.onRemove,
  });

  final int dayOfWeek;
  final MealSlot slot;
  final List<MealPlanEntry> entries;
  final VoidCallback onAdd;
  final ValueChanged<String> onOpenRecipe;
  final ValueChanged<MealPlanEntry> onAdjustScale;
  final ValueChanged<MealPlanEntry> onMove;
  final ValueChanged<MealPlanEntry> onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(slot.emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    slot.localizedLabel(l10n),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: Key('meal_slot_add_${dayOfWeek}_${slot.name}'),
                  onPressed: onAdd,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.mealPlannerAddRecipe),
                ),
              ],
            ),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l10n.mealPlannerEmptySlot,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (final entry in entries) ...[
                const Divider(height: 16),
                Builder(
                  builder: (context) {
                    final recipe = ref.watch(
                      recipeByIdProvider(entry.recipeId),
                    );
                    final title = recipe?.title ?? entry.recipeTitleFallback;
                    final scaleText = formatScaleMultiplier(entry.scaleFactor);
                    final baseServings = recipe?.servings ?? 1;
                    final scaledServings = formatServingsValue(
                      baseServings * entry.scaleFactor,
                    );
                    final scaledCalories = recipe != null
                        ? (recipe.nutrition.calories * entry.scaleFactor)
                              .round()
                        : null;

                    return Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: recipe != null
                                ? () => onOpenRecipe(recipe.id)
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      scaleText,
                                      l10n.detailServingsDecimalCount(
                                        scaledServings,
                                      ),
                                      if (scaledCalories != null)
                                        '$scaledCalories kcal',
                                    ].join(' · '),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (action) {
                            switch (action) {
                              case 'scale':
                                onAdjustScale(entry);
                              case 'move':
                                onMove(entry);
                              case 'remove':
                                onRemove(entry);
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'scale',
                              child: Text(l10n.mealPlannerAdjustScaleAction),
                            ),
                            PopupMenuItem(
                              value: 'move',
                              child: Text(l10n.mealPlannerMoveAction),
                            ),
                            PopupMenuItem(
                              value: 'remove',
                              child: Text(l10n.mealPlannerRemoveAction),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _RecipePickerSheet extends StatefulWidget {
  const _RecipePickerSheet({
    required this.savedRecipes,
    required this.otherRecipes,
    required this.scalePresets,
  });

  final List<Recipe> savedRecipes;
  final List<Recipe> otherRecipes;
  final List<double> scalePresets;

  @override
  State<_RecipePickerSheet> createState() => _RecipePickerSheetState();
}

class _RecipePickerSheetState extends State<_RecipePickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  double _selectedScale = 1.0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Recipe> _filter(List<Recipe> source) {
    final query = TextNormalizer.normalize(_searchController.text);
    if (query.isEmpty) return source;
    return source
        .where(
          (r) =>
              TextNormalizer.normalize(r.title).contains(query) ||
              TextNormalizer.normalize(r.category).contains(query),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final savedFiltered = _filter(widget.savedRecipes);
    final otherFiltered = _filter(widget.otherRecipes);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.mealPlannerPickRecipeTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.mealPlannerPickRecipeSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    l10n.mealPlannerScaleLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final preset in widget.scalePresets)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(formatScaleMultiplier(preset)),
                                selected: (_selectedScale - preset).abs() < 0.01,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) =>
                                    setState(() => _selectedScale = preset),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    if (savedFiltered.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          l10n.mealPlannerMyRecipesSection,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      for (final recipe in savedFiltered)
                        ListTile(
                          dense: true,
                          title: Text(
                            recipe.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${recipe.totalTimeMinutes} min · ${recipe.nutrition.calories} kcal',
                          ),
                          trailing: const Icon(Icons.add_circle_outline_rounded),
                          onTap: () => Navigator.of(context).pop((
                            recipe: recipe,
                            scale: _selectedScale,
                          )),
                        ),
                    ],
                    if (otherFiltered.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          l10n.mealPlannerCatalogSection,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      for (final recipe in otherFiltered)
                        ListTile(
                          dense: true,
                          title: Text(
                            recipe.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${recipe.totalTimeMinutes} min · ${recipe.nutrition.calories} kcal',
                          ),
                          trailing: const Icon(Icons.add_circle_outline_rounded),
                          onTap: () => Navigator.of(context).pop((
                            recipe: recipe,
                            scale: _selectedScale,
                          )),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}


class _AiWeeklyPlanPrefsDialog extends StatefulWidget {
  const _AiWeeklyPlanPrefsDialog({required this.pantryCount});

  final int pantryCount;

  @override
  State<_AiWeeklyPlanPrefsDialog> createState() =>
      _AiWeeklyPlanPrefsDialogState();
}

class _AiWeeklyPlanPrefsDialogState extends State<_AiWeeklyPlanPrefsDialog> {
  final Set<int> _days = {
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  };
  final Set<MealSlot> _slots = {
    MealSlot.breakfast,
    MealSlot.lunch,
    MealSlot.dinner,
  };
  final Set<String> _diets = {};
  bool _prioritizePantry = true;
  bool _mixSaved = true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    return AlertDialog(
      key: const Key('ai_weekly_plan_dialog'),
      title: Text(l10n.smartPlanDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.smartPlanDialogSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.smartPlanDaysLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    key: Key('ai_plan_day_$day'),
                    label: Text(localizedWeekdayShort(day, l10n)),
                    selected: _days.contains(day),
                    visualDensity: VisualDensity.compact,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _days.add(day);
                        } else if (_days.length > 1) {
                          _days.remove(day);
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n.smartPlanSlotsLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final slot in MealSlot.values)
                  FilterChip(
                    key: Key('ai_plan_slot_${slot.name}'),
                    label: Text('${slot.emoji} ${slot.localizedLabel(l10n)}'),
                    selected: _slots.contains(slot),
                    visualDensity: VisualDensity.compact,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _slots.add(slot);
                        } else if (_slots.length > 1) {
                          _slots.remove(slot);
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n.smartPlanDietsLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final diet in DietTag.values)
                  FilterChip(
                    label: Text('${diet.emoji} ${diet.localizedLabel(l10n)}'),
                    selected: _diets.contains(diet.key),
                    visualDensity: VisualDensity.compact,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _diets.add(diet.key);
                        } else {
                          _diets.remove(diet.key);
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.smartPlanPrioritizePantry),
              subtitle: widget.pantryCount > 0
                  ? Text(l10n.smartPlanPrioritizePantrySub(widget.pantryCount))
                  : null,
              value: _prioritizePantry,
              onChanged: (v) => setState(() => _prioritizePantry = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.smartPlanMixSaved),
              value: _mixSaved,
              onChanged: (v) => setState(() => _mixSaved = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton.icon(
          key: const Key('ai_weekly_plan_confirm_btn'),
          onPressed: () {
            Navigator.of(context).pop(
              SmartMealPlanPreferences(
                selectedDays: Set<int>.unmodifiable(_days),
                selectedSlots: Set<MealSlot>.unmodifiable(_slots),
                dietTags: Set<String>.unmodifiable(_diets),
                prioritizePantry: _prioritizePantry,
                mixSavedRecipes: _mixSaved,
              ),
            );
          },
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: Text(l10n.smartPlanGenerateAction),
        ),
      ],
    );
  }
}

class _AiWeeklyPlanPreviewSheet extends StatelessWidget {
  const _AiWeeklyPlanPreviewSheet({
    required this.draft,
    required this.hasExistingEntries,
  });

  final SmartWeeklyPlanDraft draft;
  final bool hasExistingEntries;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            key: const Key('ai_weekly_plan_preview_sheet'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.smartPlanPreviewTitle(draft.items.length),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  itemCount: draft.items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = draft.items[index];
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: Text(
                          item.slot.emoji,
                          style: const TextStyle(fontSize: 22),
                        ),
                        title: Text(
                          item.recipe.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${localizedWeekdayFull(item.dayOfWeek, l10n)} · ${item.slot.localizedLabel(l10n)}',
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: item.isFromSavedLibrary
                                ? colorScheme.secondaryContainer
                                : colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.isFromSavedLibrary
                                ? l10n.smartPlanSavedBadge
                                : l10n.smartPlanNewAiBadge,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: item.isFromSavedLibrary
                                  ? colorScheme.onSecondaryContainer
                                  : colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (hasExistingEntries) ...[
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('ai_weekly_plan_merge_btn'),
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(l10n.smartPlanMergeBtn),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('ai_weekly_plan_replace_btn'),
                      onPressed: () => Navigator.of(context).pop(true),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(l10n.smartPlanReplaceBtn),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
