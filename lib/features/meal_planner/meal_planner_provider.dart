import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/providers/recipes_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/export_service.dart';
import '../../core/services/local_storage_service.dart';
import '../../core/utils/shopping_list_consolidator.dart';
import '../pantry/pantry_provider.dart';
import 'data/smart_meal_planner_service.dart';

/// Holds the active weekly meal plan (Monday–Sunday) and saved reusable weekly plans.
class MealPlannerState {
  const MealPlannerState({
    this.entries = const [],
    this.savedPlans = const [],
  });

  final List<MealPlanEntry> entries;
  final List<SavedWeeklyPlan> savedPlans;

  List<MealPlanEntry> entriesForDay(int dayOfWeek) =>
      entries.where((e) => e.dayOfWeek == dayOfWeek).toList();

  List<MealPlanEntry> entriesForDayAndSlot(int dayOfWeek, MealSlot slot) =>
      entries.where((e) => e.dayOfWeek == dayOfWeek && e.slot == slot).toList();

  int countForDay(int dayOfWeek) =>
      entries.where((e) => e.dayOfWeek == dayOfWeek).length;

  MealPlannerState copyWith({
    List<MealPlanEntry>? entries,
    List<SavedWeeklyPlan>? savedPlans,
  }) {
    return MealPlannerState(
      entries: entries ?? this.entries,
      savedPlans: savedPlans ?? this.savedPlans,
    );
  }
}

class MealPlannerNotifier extends Notifier<MealPlannerState> {
  int _idSeq = 0;

  @override
  MealPlannerState build() {
    final storage = ref.watch(localStorageServiceProvider);
    return MealPlannerState(
      entries: List<MealPlanEntry>.unmodifiable(storage.loadMealPlanEntries()),
      savedPlans: List<SavedWeeklyPlan>.unmodifiable(
        storage.loadSavedMealPlans(),
      ),
    );
  }

  /// Adds a recipe to [dayOfWeek] (`1..7`) and [slot] with [scaleFactor],
  /// ensuring the recipe is also persisted locally so the plan works 100% offline.
  MealPlanEntry addEntry({
    required int dayOfWeek,
    required MealSlot slot,
    required Recipe recipe,
    double scaleFactor = 1.0,
  }) {
    final localRecipes = ref.read(recipesProvider);
    if (!localRecipes.any((r) => r.id == recipe.id)) {
      ref.read(recipesProvider.notifier).addRecipe(recipe);
    }

    final entry = MealPlanEntry(
      id: 'mp_${DateTime.now().microsecondsSinceEpoch}_${_idSeq++}',
      dayOfWeek: dayOfWeek.clamp(1, 7),
      slot: slot,
      recipeId: recipe.id,
      scaleFactor: scaleFactor > 0 ? scaleFactor : 1.0,
      recipeTitleFallback: recipe.title,
    );

    final next = List<MealPlanEntry>.unmodifiable([...state.entries, entry]);
    state = state.copyWith(entries: next);
    ref.read(localStorageServiceProvider).saveMealPlanEntries(next);
    return entry;
  }

  void updateEntryScale(String entryId, double scaleFactor) {
    final safeScale = scaleFactor > 0 ? scaleFactor : 1.0;
    final next = state.entries
        .map(
          (entry) => entry.id == entryId
              ? entry.copyWith(scaleFactor: safeScale)
              : entry,
        )
        .toList();
    state = state.copyWith(entries: List<MealPlanEntry>.unmodifiable(next));
    ref.read(localStorageServiceProvider).saveMealPlanEntries(next);
  }

  void moveEntry(
    String entryId, {
    required int dayOfWeek,
    required MealSlot slot,
  }) {
    final clampedDay = dayOfWeek.clamp(1, 7);
    final next = state.entries
        .map(
          (entry) => entry.id == entryId
              ? entry.copyWith(dayOfWeek: clampedDay, slot: slot)
              : entry,
        )
        .toList();
    state = state.copyWith(entries: List<MealPlanEntry>.unmodifiable(next));
    ref.read(localStorageServiceProvider).saveMealPlanEntries(next);
  }

  void removeEntry(String entryId) {
    final next = state.entries.where((e) => e.id != entryId).toList();
    state = state.copyWith(entries: List<MealPlanEntry>.unmodifiable(next));
    ref.read(localStorageServiceProvider).saveMealPlanEntries(next);
  }

  void clearWeek() {
    if (state.entries.isEmpty) return;
    state = state.copyWith(entries: const []);
    ref.read(localStorageServiceProvider).saveMealPlanEntries(const []);
  }

  /// Applies a previewed [SmartWeeklyPlanDraft] (persisting any new AI recipes locally)
  /// either replacing or merging with the current weekly meal plan.
  int applySmartWeeklyPlan(
    SmartWeeklyPlanDraft draft, {
    required bool replaceCurrentWeek,
  }) {
    if (draft.items.isEmpty) return 0;

    final existingLocalIds = ref
        .read(recipesProvider)
        .map((r) => r.id)
        .toSet();
    for (final newRecipe in draft.newRecipes) {
      if (!existingLocalIds.contains(newRecipe.id)) {
        ref.read(recipesProvider.notifier).addRecipe(newRecipe);
        existingLocalIds.add(newRecipe.id);
      }
    }

    final baseEntries = replaceCurrentWeek
        ? <MealPlanEntry>[]
        : List<MealPlanEntry>.from(state.entries);

    for (final item in draft.items) {
      baseEntries.add(
        MealPlanEntry(
          id: 'mp_${DateTime.now().microsecondsSinceEpoch}_${_idSeq++}',
          dayOfWeek: item.dayOfWeek.clamp(1, 7),
          slot: item.slot,
          recipeId: item.recipe.id,
          scaleFactor: 1.0,
          recipeTitleFallback: item.recipe.title,
        ),
      );
    }

    final next = List<MealPlanEntry>.unmodifiable(baseEntries);
    state = state.copyWith(entries: next);
    ref.read(localStorageServiceProvider).saveMealPlanEntries(next);
    return draft.items.length;
  }

  /// Saves the current weekly entries as a named reusable plan offline.
  SavedWeeklyPlan? saveCurrentWeekAsTemplate(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty || state.entries.isEmpty) return null;

    final template = SavedWeeklyPlan(
      id: 'plan_${DateTime.now().microsecondsSinceEpoch}_${_idSeq++}',
      name: name,
      entries: List<MealPlanEntry>.unmodifiable(state.entries),
      savedAt: DateTime.now(),
    );
    final nextPlans = List<SavedWeeklyPlan>.unmodifiable([
      template,
      ...state.savedPlans,
    ]);
    state = state.copyWith(savedPlans: nextPlans);
    ref.read(localStorageServiceProvider).saveSavedMealPlans(nextPlans);
    return template;
  }

  /// Replaces the current week's entries with a previously saved reusable plan.
  bool loadSavedPlan(String planId) {
    final match = state.savedPlans.where((p) => p.id == planId).firstOrNull;
    if (match == null) return false;
    final copied = match.entries
        .map(
          (e) => e.copyWith(
            id: 'mp_${DateTime.now().microsecondsSinceEpoch}_${_idSeq++}',
          ),
        )
        .toList();
    final immutable = List<MealPlanEntry>.unmodifiable(copied);
    state = state.copyWith(entries: immutable);
    ref.read(localStorageServiceProvider).saveMealPlanEntries(immutable);
    return true;
  }

  void deleteSavedPlan(String planId) {
    final nextPlans = state.savedPlans.where((p) => p.id != planId).toList();
    state = state.copyWith(
      savedPlans: List<SavedWeeklyPlan>.unmodifiable(nextPlans),
    );
    ref.read(localStorageServiceProvider).saveSavedMealPlans(nextPlans);
  }

  /// Restores meal plan entries and saved weekly templates from a backup.
  void restoreFromBackup({
    required List<MealPlanEntry> entries,
    required List<SavedWeeklyPlan> savedPlans,
    required BackupImportMode mode,
  }) {
    final List<MealPlanEntry> nextEntries;
    final List<SavedWeeklyPlan> nextPlans;

    if (mode == BackupImportMode.replace) {
      nextEntries = List<MealPlanEntry>.unmodifiable(entries);
      nextPlans = List<SavedWeeklyPlan>.unmodifiable(savedPlans);
    } else {
      final existingEntryIds = state.entries.map((e) => e.id).toSet();
      final mergedEntries = [
        ...state.entries,
        ...entries.where((e) => !existingEntryIds.contains(e.id)),
      ];
      final existingPlanIds = state.savedPlans.map((p) => p.id).toSet();
      final mergedPlans = [
        ...state.savedPlans,
        ...savedPlans.where((p) => !existingPlanIds.contains(p.id)),
      ];
      nextEntries = List<MealPlanEntry>.unmodifiable(mergedEntries);
      nextPlans = List<SavedWeeklyPlan>.unmodifiable(mergedPlans);
    }

    state = state.copyWith(entries: nextEntries, savedPlans: nextPlans);
    final storage = ref.read(localStorageServiceProvider);
    storage.saveMealPlanEntries(nextEntries);
    storage.saveSavedMealPlans(nextPlans);
  }

  /// Resolves and consolidates all ingredients for entries matching [selectedDays]
  /// (defaults to all 7 days), summing compatible quantities and flagging pantry matches.
  List<ConsolidatedShoppingItem> previewConsolidatedShoppingList({
    Set<int>? selectedDays,
  }) {
    final days = selectedDays ?? const {1, 2, 3, 4, 5, 6, 7};
    final matchingEntries = state.entries
        .where((e) => days.contains(e.dayOfWeek))
        .toList();
    if (matchingEntries.isEmpty) return const [];

    final plannedInputs = <PlannedRecipeInput>[];
    for (final entry in matchingEntries) {
      final recipe = ref.read(recipeByIdProvider(entry.recipeId));
      if (recipe != null) {
        plannedInputs.add(
          PlannedRecipeInput(recipe: recipe, scaleFactor: entry.scaleFactor),
        );
      }
    }

    final pantryItems = ref.read(pantryProvider);
    final preferredUnit = ref.read(settingsProvider).defaultUnit;
    final converter = ref.read(unitConverterProvider);

    return consolidateShoppingList(
      plannedRecipes: plannedInputs,
      pantryItems: pantryItems,
      preferredUnit: preferredUnit,
      converter: converter,
    );
  }
}

final mealPlannerProvider =
    NotifierProvider<MealPlannerNotifier, MealPlannerState>(
      MealPlannerNotifier.new,
    );

/// Total number of scheduled recipes in the active weekly plan.
final mealPlanCountProvider = Provider<int>((ref) {
  return ref.watch(mealPlannerProvider.select((state) => state.entries.length));
});
