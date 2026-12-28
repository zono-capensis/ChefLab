import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Synchronous access to SharedPreferences initialized in `main()` (or overridden in tests).
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in ProviderScope.',
  );
});

/// Persists offline app data (favorites, custom/imported recipes, pantry, and preferences).
class LocalStorageService {
  const LocalStorageService(this._prefs);

  final SharedPreferences _prefs;

  static const _savedRecipeIdsKey = 'chefia_saved_recipe_ids_v1';
  static const _customRecipesKey = 'chefia_custom_recipes_v1';
  static const _pantryItemsKey = 'chefia_pantry_items_v1';
  static const _themeModeKey = 'chefia_theme_mode_v1';
  static const _defaultUnitKey = 'chefia_default_unit_v1';
  static const _localeCodeKey = 'chefia_locale_code_v1';
  static const _importApiBaseUrlKey = 'chefia_import_api_base_url_v1';
  static const _migratedProdBackendUrlKey = 'chefia_migrated_prod_url_v1';
  static const _shoppingListKey = 'chefia_shopping_list_v1';
  static const _mealPlanEntriesKey = 'chefia_meal_plan_entries_v1';
  static const _savedMealPlansKey = 'chefia_saved_meal_plans_v1';
  static const _cookingLogsKey = 'chefia_cooking_logs_v1';
  static const _recipeNotesKey = 'chefia_recipe_notes_v1';
  static const _recipeCollectionsKey = 'chefia_recipe_collections_v1';

  // --- Saved/Favorite Recipe IDs ---

  /// Returns `null` if the user has never persisted favorites yet.
  Set<String>? loadSavedRecipeIds() {
    final stored = _prefs.getStringList(_savedRecipeIdsKey);
    if (stored == null) return null;
    return stored.toSet();
  }

  Future<void> saveSavedRecipeIds(Set<String> ids) async {
    await _prefs.setStringList(_savedRecipeIdsKey, ids.toList());
  }

  // --- Custom / Imported Recipes ---

  List<Recipe> loadCustomRecipes() {
    final rawList = _prefs.getStringList(_customRecipesKey);
    if (rawList == null || rawList.isEmpty) return const [];

    final recipes = <Recipe>[];
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final recipe = Recipe.fromJson(decoded);
          if (recipe.id.isNotEmpty) {
            recipes.add(recipe);
          }
        }
      } catch (_) {
        // Ignore malformed local entries rather than crashing startup.
      }
    }
    return recipes;
  }

  Future<void> saveCustomRecipes(List<Recipe> recipes) async {
    final encoded = recipes.map((recipe) => jsonEncode(recipe.toJson())).toList();
    await _prefs.setStringList(_customRecipesKey, encoded);
  }

  // --- Pantry Items ---

  List<String> loadPantryItems() {
    return List<String>.from(_prefs.getStringList(_pantryItemsKey) ?? const []);
  }

  Future<void> savePantryItems(List<String> items) async {
    await _prefs.setStringList(_pantryItemsKey, items);
  }

  // --- Settings ---

  ThemeMode loadThemeMode() {
    final raw = _prefs.getString(_themeModeKey);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == raw,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    await _prefs.setString(_themeModeKey, mode.name);
  }

  MeasurementUnit loadDefaultUnit() {
    final raw = _prefs.getString(_defaultUnitKey);
    return MeasurementUnit.values.firstWhere(
      (unit) => unit.name == raw,
      orElse: () => MeasurementUnit.cups,
    );
  }

  Future<void> saveDefaultUnit(MeasurementUnit unit) async {
    await _prefs.setString(_defaultUnitKey, unit.name);
  }

  /// Returns saved language preference (`'es'`, `'en'`), or `null` for System default.
  String? loadLocaleCode() {
    final raw = _prefs.getString(_localeCodeKey)?.trim().toLowerCase();
    if (raw == 'es' || raw == 'en') return raw;
    return null;
  }

  Future<void> saveLocaleCode(String? code) async {
    final cleaned = code?.trim().toLowerCase();
    if (cleaned == 'es' || cleaned == 'en') {
      await _prefs.setString(_localeCodeKey, cleaned!);
    } else {
      await _prefs.remove(_localeCodeKey);
    }
  }

  /// Returns a custom backend URL saved in Settings, or `null` if using the build default.
  String? loadImportApiBaseUrl() {
    final stored = _prefs.getString(_importApiBaseUrlKey)?.trim();
    if (stored == null || stored.isEmpty) return null;
    return stored;
  }

  Future<void> saveImportApiBaseUrl(String? url) async {
    final cleaned = url?.trim() ?? '';
    if (cleaned.isEmpty) {
      await _prefs.remove(_importApiBaseUrlKey);
    } else {
      await _prefs.setString(_importApiBaseUrlKey, cleaned);
    }
  }

  bool hasMigratedProdBackendUrl() {
    return _prefs.getBool(_migratedProdBackendUrlKey) ?? false;
  }

  Future<void> markMigratedProdBackendUrl() async {
    await _prefs.setBool(_migratedProdBackendUrlKey, true);
  }

  // --- Shopping List ---

  List<Map<String, dynamic>> loadShoppingListRaw() {
    final rawList = _prefs.getStringList(_shoppingListKey);
    if (rawList == null || rawList.isEmpty) return const [];
    final items = <Map<String, dynamic>>[];
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          items.add(decoded);
        }
      } catch (_) {
        // Ignore malformed local shopping list rows.
      }
    }
    return items;
  }

  Future<void> saveShoppingListRaw(List<Map<String, dynamic>> items) async {
    final encoded = items.map(jsonEncode).toList();
    await _prefs.setStringList(_shoppingListKey, encoded);
  }

  // --- Weekly Meal Planner ---

  List<MealPlanEntry> loadMealPlanEntries() {
    final rawList = _prefs.getStringList(_mealPlanEntriesKey);
    if (rawList == null || rawList.isEmpty) return const [];
    final entries = <MealPlanEntry>[];
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final entry = MealPlanEntry.fromJson(decoded);
          if (entry.id.isNotEmpty && entry.recipeId.isNotEmpty) {
            entries.add(entry);
          }
        }
      } catch (_) {
        // Ignore malformed local meal plan entries gracefully.
      }
    }
    return entries;
  }

  Future<void> saveMealPlanEntries(List<MealPlanEntry> entries) async {
    final encoded = entries.map((e) => jsonEncode(e.toJson())).toList();
    await _prefs.setStringList(_mealPlanEntriesKey, encoded);
  }

  List<SavedWeeklyPlan> loadSavedMealPlans() {
    final rawList = _prefs.getStringList(_savedMealPlansKey);
    if (rawList == null || rawList.isEmpty) return const [];
    final plans = <SavedWeeklyPlan>[];
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final plan = SavedWeeklyPlan.fromJson(decoded);
          if (plan.id.isNotEmpty && plan.name.isNotEmpty) {
            plans.add(plan);
          }
        }
      } catch (_) {
        // Ignore malformed saved weekly plans gracefully.
      }
    }
    return plans;
  }

  Future<void> saveSavedMealPlans(List<SavedWeeklyPlan> plans) async {
    final encoded = plans.map((p) => jsonEncode(p.toJson())).toList();
    await _prefs.setStringList(_savedMealPlansKey, encoded);
  }

  // --- Cooking History ("I cooked this") ---

  List<CookingLogEntry> loadCookingLogs() {
    final rawList = _prefs.getStringList(_cookingLogsKey);
    if (rawList == null || rawList.isEmpty) return const [];
    final entries = <CookingLogEntry>[];
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final entry = CookingLogEntry.fromJson(decoded);
          if (entry.id.isNotEmpty && entry.recipeId.isNotEmpty) {
            entries.add(entry);
          }
        }
      } catch (_) {
        // Ignore malformed local cooking log entries.
      }
    }
    return entries;
  }

  Future<void> saveCookingLogs(List<CookingLogEntry> logs) async {
    final encoded = logs.map((e) => jsonEncode(e.toJson())).toList();
    await _prefs.setStringList(_cookingLogsKey, encoded);
  }

  // --- Personal Notes & Ratings ---

  Map<String, RecipePersonalNote> loadRecipeNotes() {
    final rawList = _prefs.getStringList(_recipeNotesKey);
    if (rawList == null || rawList.isEmpty) return const {};
    final map = <String, RecipePersonalNote>{};
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final note = RecipePersonalNote.fromJson(decoded);
          if (note.recipeId.isNotEmpty && !note.isEmpty) {
            map[note.recipeId] = note;
          }
        }
      } catch (_) {
        // Ignore malformed local note entries.
      }
    }
    return map;
  }

  Future<void> saveRecipeNotes(Map<String, RecipePersonalNote> notes) async {
    final encoded = notes.values
        .where((n) => n.recipeId.isNotEmpty && !n.isEmpty)
        .map((n) => jsonEncode(n.toJson()))
        .toList();
    await _prefs.setStringList(_recipeNotesKey, encoded);
  }

  // --- Custom Recipe Collections ---

  List<RecipeCollection> loadRecipeCollections() {
    final rawList = _prefs.getStringList(_recipeCollectionsKey);
    if (rawList == null || rawList.isEmpty) return const [];
    final collections = <RecipeCollection>[];
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final col = RecipeCollection.fromJson(decoded);
          if (col.id.isNotEmpty && col.name.isNotEmpty) {
            collections.add(col);
          }
        }
      } catch (_) {
        // Ignore malformed local collections.
      }
    }
    return collections;
  }

  Future<void> saveRecipeCollections(List<RecipeCollection> collections) async {
    final encoded = collections.map((c) => jsonEncode(c.toJson())).toList();
    await _prefs.setStringList(_recipeCollectionsKey, encoded);
  }
}

final localStorageServiceProvider = Provider<LocalStorageService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return LocalStorageService(prefs);
});
