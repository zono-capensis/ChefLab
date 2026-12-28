import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../services/export_service.dart';
import '../services/local_storage_service.dart';

/// Manages user-created local recipe collections / cookbooks.
class CollectionsNotifier extends Notifier<List<RecipeCollection>> {
  int _idCounter = 0;

  @override
  List<RecipeCollection> build() {
    final storage = ref.watch(localStorageServiceProvider);
    return List<RecipeCollection>.unmodifiable(storage.loadRecipeCollections());
  }

  void _persist(List<RecipeCollection> next) {
    state = List<RecipeCollection>.unmodifiable(next);
    ref.read(localStorageServiceProvider).saveRecipeCollections(next);
  }

  /// Creates a new custom collection and persists it locally.
  RecipeCollection createCollection({
    required String name,
    String emoji = '📚',
    Iterable<String> initialRecipeIds = const [],
    DateTime? now,
  }) {
    final cleanedName = name.trim();
    final cleanedEmoji = emoji.trim().isEmpty ? '📚' : emoji.trim();
    final ts = (now ?? DateTime.now()).toUtc();
    _idCounter++;
    final collection = RecipeCollection(
      id: 'col_${ts.microsecondsSinceEpoch}_$_idCounter',
      name: cleanedName,
      emoji: cleanedEmoji,
      recipeIds: List<String>.unmodifiable(initialRecipeIds.toSet()),
      createdAt: ts,
    );
    _persist([...state, collection]);
    return collection;
  }

  /// Renames or updates the emoji of an existing collection.
  void renameCollection(String collectionId, String newName, {String? emoji}) {
    final cleanedName = newName.trim();
    if (cleanedName.isEmpty) return;
    final next = state.map((col) {
      if (col.id != collectionId) return col;
      return col.copyWith(
        name: cleanedName,
        emoji: (emoji != null && emoji.trim().isNotEmpty) ? emoji.trim() : null,
      );
    }).toList();
    _persist(next);
  }

  /// Deletes a collection without deleting the recipes themselves.
  void deleteCollection(String collectionId) {
    final next = state.where((col) => col.id != collectionId).toList();
    _persist(next);
  }

  /// Toggles membership of [recipeId] inside [collectionId].
  void toggleRecipeInCollection({
    required String collectionId,
    required String recipeId,
  }) {
    final next = state.map((col) {
      if (col.id != collectionId) return col;
      final ids = List<String>.from(col.recipeIds);
      if (ids.contains(recipeId)) {
        ids.remove(recipeId);
      } else {
        ids.add(recipeId);
      }
      return col.copyWith(recipeIds: List<String>.unmodifiable(ids));
    }).toList();
    _persist(next);
  }

  /// Restores custom collections from a JSON backup using Merge or Replace mode.
  void restoreFromBackup(
    List<RecipeCollection> incoming, {
    required BackupImportMode mode,
  }) {
    if (mode == BackupImportMode.replace) {
      _persist(incoming);
      return;
    }

    final byId = <String, RecipeCollection>{
      for (final c in state) c.id: c,
    };
    for (final col in incoming) {
      if (col.id.isEmpty || col.name.isEmpty) continue;
      final existing = byId[col.id];
      if (existing == null) {
        byId[col.id] = col;
      } else {
        final mergedIds = {...existing.recipeIds, ...col.recipeIds}.toList();
        byId[col.id] = existing.copyWith(
          recipeIds: List<String>.unmodifiable(mergedIds),
        );
      }
    }
    _persist(byId.values.toList());
  }
}

final collectionsProvider =
    NotifierProvider<CollectionsNotifier, List<RecipeCollection>>(
      CollectionsNotifier.new,
    );
