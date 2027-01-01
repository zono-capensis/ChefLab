import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mock_recipes.dart';
import '../models/models.dart';
import '../services/export_service.dart';
import '../services/local_storage_service.dart';
import '../services/unit_converter_service.dart';

/// Shared offline unit converter service.
final unitConverterProvider = Provider<UnitConverterService>(
  (ref) => const UnitConverterService(),
);

/// In-memory cache of remote recipes fetched during the current session so
/// RecipeDetailScreen can open them immediately without an extra network call.
class RemoteRecipesCacheNotifier extends Notifier<Map<String, Recipe>> {
  @override
  Map<String, Recipe> build() => const {};

  void putAll(Iterable<Recipe> recipes) {
    final next = Map<String, Recipe>.from(state);
    for (final recipe in recipes) {
      next[recipe.id] = recipe;
    }
    state = Map<String, Recipe>.unmodifiable(next);
  }

  void remove(String recipeId) {
    if (!state.containsKey(recipeId)) return;
    final next = Map<String, Recipe>.from(state)..remove(recipeId);
    state = Map<String, Recipe>.unmodifiable(next);
  }
}

final remoteRecipesCacheProvider =
    NotifierProvider<RemoteRecipesCacheNotifier, Map<String, Recipe>>(
      RemoteRecipesCacheNotifier.new,
    );

/// Holds all local recipes (persisted custom/imported/saved online recipes + built-in catalog).
class RecipesNotifier extends Notifier<List<Recipe>> {
  static final Set<String> _builtInIds = mockRecipes.map((r) => r.id).toSet();
  static final Map<String, Recipe> _builtInById = {
    for (final r in mockRecipes) r.id: r,
  };

  /// Returns `true` when [id] belongs to the bundled catalog.
  static bool isBuiltIn(String id) => _builtInIds.contains(id);

  static bool _isEditedBuiltIn(Recipe recipe) {
    final original = _builtInById[recipe.id];
    if (original == null) return false;
    return jsonEncode(recipe.toJson()) != jsonEncode(original.toJson());
  }

  final Set<String> _overriddenBuiltInIds = <String>{};

  @override
  List<Recipe> build() {
    final storage = ref.watch(localStorageServiceProvider);
    final customRecipes = storage.loadCustomRecipes();
    _overriddenBuiltInIds
      ..clear()
      ..addAll(
        customRecipes
            .map((r) => r.id)
            .where((id) => _builtInIds.contains(id)),
      );
    final customIds = customRecipes.map((r) => r.id).toSet();
    final builtInRemaining = mockRecipes
        .where((r) => !customIds.contains(r.id))
        .toList();
    return List<Recipe>.unmodifiable([...customRecipes, ...builtInRemaining]);
  }

  void _persistCustom(List<Recipe> current) {
    final customOnly = current
        .where(
          (item) =>
              !_builtInIds.contains(item.id) ||
              _overriddenBuiltInIds.contains(item.id),
        )
        .toList();
    ref.read(localStorageServiceProvider).saveCustomRecipes(customOnly);
  }

  /// Prepends a newly imported, created, or saved online recipe and persists it locally.
  void addRecipe(Recipe recipe) {
    if (_builtInIds.contains(recipe.id)) {
      _overriddenBuiltInIds.add(recipe.id);
    }
    final withoutDuplicate = state
        .where((item) => item.id != recipe.id)
        .toList();
    final updated = [recipe, ...withoutDuplicate];
    state = List<Recipe>.unmodifiable(updated);
    _persistCustom(updated);
  }

  /// Updates an existing recipe (custom, imported, or saved built-in) in place and persists locally.
  void updateRecipe(Recipe recipe) {
    if (_builtInIds.contains(recipe.id)) {
      _overriddenBuiltInIds.add(recipe.id);
    }
    final index = state.indexWhere((item) => item.id == recipe.id);
    final updated = List<Recipe>.from(state);
    if (index >= 0) {
      updated[index] = recipe;
    } else {
      updated.insert(0, recipe);
    }
    state = List<Recipe>.unmodifiable(updated);
    _persistCustom(updated);

    final remoteCache = ref.read(remoteRecipesCacheProvider);
    if (remoteCache.containsKey(recipe.id)) {
      ref.read(remoteRecipesCacheProvider.notifier).putAll([recipe]);
    }
  }

  /// Deletes a saved/imported recipe: removes it from saved IDs, deletes custom recipes
  /// from local storage, and clears any local override for built-in recipes.
  void deleteRecipe(String recipeId) {
    ref.read(savedRecipeIdsProvider.notifier).remove(recipeId);
    ref.read(remoteRecipesCacheProvider.notifier).remove(recipeId);

    if (_builtInIds.contains(recipeId)) {
      _overriddenBuiltInIds.remove(recipeId);
      final original = _builtInById[recipeId];
      final updated = state.map((item) {
        if (item.id == recipeId && original != null) return original;
        return item;
      }).toList();
      state = List<Recipe>.unmodifiable(updated);
      _persistCustom(updated);
      return;
    }

    final updated = state.where((item) => item.id != recipeId).toList();
    state = List<Recipe>.unmodifiable(updated);
    _persistCustom(updated);
  }

  /// Restores recipes from a backup using [BackupImportMode.merge] (deduplicating by ID)
  /// or [BackupImportMode.replace] (replacing custom recipes while keeping built-in catalog).
  ///
  /// Preserves user-edited overrides of built-in catalog recipes across restarts via
  /// [_overriddenBuiltInIds] and [_persistCustom].
  void restoreFromBackup(
    List<Recipe> incoming, {
    required BackupImportMode mode,
  }) {
    final incomingById = <String, Recipe>{
      for (final r in incoming)
        if (r.id.isNotEmpty) r.id: r,
    };

    if (mode == BackupImportMode.replace) {
      _overriddenBuiltInIds.clear();
      for (final recipe in incomingById.values) {
        if (_builtInIds.contains(recipe.id) && _isEditedBuiltIn(recipe)) {
          _overriddenBuiltInIds.add(recipe.id);
        }
      }
      final builtInRemaining = mockRecipes
          .where((r) => !incomingById.containsKey(r.id))
          .toList();
      final updated = [...incomingById.values, ...builtInRemaining];
      state = List<Recipe>.unmodifiable(updated);
      _persistCustom(updated);
      return;
    }

    // Merge mode: preserve existing custom recipes and local built-in overrides,
    // prepend missing custom recipes, and restore edited built-in overrides when
    // the local catalog entry has not been overridden yet.
    final existingIds = state.map((r) => r.id).toSet();
    final updated = List<Recipe>.from(state);
    final newCustom = <Recipe>[];
    var changed = false;

    for (final recipe in incomingById.values) {
      if (_builtInIds.contains(recipe.id)) {
        if (_isEditedBuiltIn(recipe) &&
            !_overriddenBuiltInIds.contains(recipe.id)) {
          final existingIndex = updated.indexWhere((r) => r.id == recipe.id);
          if (existingIndex >= 0) {
            updated[existingIndex] = recipe;
          } else {
            updated.insert(0, recipe);
          }
          _overriddenBuiltInIds.add(recipe.id);
          changed = true;
        }
      } else if (!existingIds.contains(recipe.id)) {
        newCustom.add(recipe);
        changed = true;
      }
    }

    if (!changed) return;

    if (newCustom.isNotEmpty) {
      updated.insertAll(0, newCustom);
    }
    state = List<Recipe>.unmodifiable(updated);
    _persistCustom(updated);
  }
}

final recipesProvider = NotifierProvider<RecipesNotifier, List<Recipe>>(
  RecipesNotifier.new,
);

/// Holds the set of saved/favorite recipe IDs persisted locally.
class SavedRecipeIdsNotifier extends Notifier<Set<String>> {
  static const Set<String> _defaultFavorites = {
    'tacos-al-pastor-caseros',
    'avena-nocturna-mango-chia',
  };

  @override
  Set<String> build() {
    final storage = ref.watch(localStorageServiceProvider);
    return storage.loadSavedRecipeIds() ?? _defaultFavorites;
  }

  void toggle(String recipeId) {
    final next = Set<String>.from(state);
    if (!next.add(recipeId)) {
      next.remove(recipeId);
    }
    state = next;
    ref.read(localStorageServiceProvider).saveSavedRecipeIds(next);
  }

  /// Toggles saving a [Recipe], automatically persisting remote recipes locally
  /// so they remain available offline in Mis Recetas.
  void toggleRecipe(Recipe recipe) {
    final isCurrentlySaved = state.contains(recipe.id);
    if (!isCurrentlySaved) {
      final localRecipes = ref.read(recipesProvider);
      final alreadyStoredLocally = localRecipes.any((r) => r.id == recipe.id);
      if (!alreadyStoredLocally) {
        ref.read(recipesProvider.notifier).addRecipe(recipe);
      }
      save(recipe.id);
    } else {
      toggle(recipe.id);
    }
  }

  void save(String recipeId) {
    if (state.contains(recipeId)) return;
    final next = {...state, recipeId};
    state = next;
    ref.read(localStorageServiceProvider).saveSavedRecipeIds(next);
  }

  void remove(String recipeId) {
    if (!state.contains(recipeId)) return;
    final next = Set<String>.from(state)..remove(recipeId);
    state = next;
    ref.read(localStorageServiceProvider).saveSavedRecipeIds(next);
  }

  void restoreFromBackup(
    Iterable<String> incomingIds, {
    required BackupImportMode mode,
  }) {
    final cleaned = incomingIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet();
    final next = mode == BackupImportMode.replace
        ? cleaned
        : {...state, ...cleaned};
    state = next;
    ref.read(localStorageServiceProvider).saveSavedRecipeIds(next);
  }
}

final savedRecipeIdsProvider =
    NotifierProvider<SavedRecipeIdsNotifier, Set<String>>(
      SavedRecipeIdsNotifier.new,
    );

/// Derived list of saved recipes preserving catalog order.
final savedRecipesProvider = Provider<List<Recipe>>((ref) {
  final allRecipes = ref.watch(recipesProvider);
  final savedIds = ref.watch(savedRecipeIdsProvider);
  return allRecipes.where((r) => savedIds.contains(r.id)).toList();
});

/// Finds a recipe by ID across persisted local recipes and the online session cache.
final recipeByIdProvider = Provider.family<Recipe?, String>((ref, id) {
  final localRecipes = ref.watch(recipesProvider);
  for (final recipe in localRecipes) {
    if (recipe.id == id) return recipe;
  }
  final remoteCache = ref.watch(remoteRecipesCacheProvider);
  return remoteCache[id];
});
