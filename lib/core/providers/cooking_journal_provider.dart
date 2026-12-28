import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../services/export_service.dart';
import '../services/local_storage_service.dart';

/// Local state holding cooking history ("I cooked this") and personal notes/ratings per recipe.
class CookingJournalState {
  const CookingJournalState({
    this.logs = const [],
    this.notesByRecipeId = const {},
  });

  /// Chronological cooking logs (newest first).
  final List<CookingLogEntry> logs;

  /// Personal notes & 1–5 star ratings keyed by `recipeId`.
  final Map<String, RecipePersonalNote> notesByRecipeId;

  List<CookingLogEntry> logsFor(String recipeId) {
    return logs.where((entry) => entry.recipeId == recipeId).toList();
  }

  int cookCountFor(String recipeId) {
    var count = 0;
    for (final entry in logs) {
      if (entry.recipeId == recipeId) count++;
    }
    return count;
  }

  DateTime? lastCookedAt(String recipeId) {
    DateTime? latest;
    for (final entry in logs) {
      if (entry.recipeId != recipeId) continue;
      if (latest == null || entry.cookedAt.isAfter(latest)) {
        latest = entry.cookedAt;
      }
    }
    return latest;
  }

  RecipePersonalNote? noteFor(String recipeId) => notesByRecipeId[recipeId];

  CookingJournalState copyWith({
    List<CookingLogEntry>? logs,
    Map<String, RecipePersonalNote>? notesByRecipeId,
  }) {
    return CookingJournalState(
      logs: logs ?? this.logs,
      notesByRecipeId: notesByRecipeId ?? this.notesByRecipeId,
    );
  }
}

class CookingJournalNotifier extends Notifier<CookingJournalState> {
  int _idCounter = 0;

  @override
  CookingJournalState build() {
    final storage = ref.watch(localStorageServiceProvider);
    final logs = List<CookingLogEntry>.from(storage.loadCookingLogs())
      ..sort((a, b) => b.cookedAt.compareTo(a.cookedAt));
    final notes = storage.loadRecipeNotes();
    return CookingJournalState(
      logs: List<CookingLogEntry>.unmodifiable(logs),
      notesByRecipeId: Map<String, RecipePersonalNote>.unmodifiable(notes),
    );
  }

  /// Logs a new "I cooked this" timestamp for [recipeId] and persists it locally.
  CookingLogEntry logCooked(String recipeId, {DateTime? at}) {
    final timestamp = (at ?? DateTime.now()).toUtc();
    _idCounter++;
    final entry = CookingLogEntry(
      id: 'cook_${timestamp.microsecondsSinceEpoch}_$_idCounter',
      recipeId: recipeId,
      cookedAt: timestamp,
    );
    final nextLogs = [entry, ...state.logs]
      ..sort((a, b) => b.cookedAt.compareTo(a.cookedAt));
    state = state.copyWith(logs: List<CookingLogEntry>.unmodifiable(nextLogs));
    ref.read(localStorageServiceProvider).saveCookingLogs(nextLogs);
    return entry;
  }

  /// Saves personal notes and/or 1–5 star rating for [recipeId] without modifying the original recipe.
  void saveNote({
    required String recipeId,
    required String notes,
    int? rating,
    bool preserveExistingRating = false,
    DateTime? now,
  }) {
    final cleanedNotes = notes.trim();
    final existing = state.notesByRecipeId[recipeId];
    final resolvedRating = preserveExistingRating
        ? existing?.normalizedRating
        : ((rating != null && rating >= 1 && rating <= 5) ? rating : null);

    final updated = RecipePersonalNote(
      recipeId: recipeId,
      notes: cleanedNotes,
      rating: resolvedRating,
      updatedAt: (now ?? DateTime.now()).toUtc(),
    );

    final nextNotes = Map<String, RecipePersonalNote>.from(
      state.notesByRecipeId,
    );
    if (updated.isEmpty) {
      nextNotes.remove(recipeId);
    } else {
      nextNotes[recipeId] = updated;
    }
    state = state.copyWith(
      notesByRecipeId: Map<String, RecipePersonalNote>.unmodifiable(nextNotes),
    );
    ref.read(localStorageServiceProvider).saveRecipeNotes(nextNotes);
  }

  /// Updates only the 1–5 star rating for [recipeId] (pass `null` to clear rating).
  void setRating({
    required String recipeId,
    required int? rating,
    DateTime? now,
  }) {
    final existing = state.notesByRecipeId[recipeId];
    saveNote(
      recipeId: recipeId,
      notes: existing?.notes ?? '',
      rating: rating,
      now: now,
    );
  }

  /// Restores cooking history and personal notes from a JSON backup.
  void restoreFromBackup({
    required List<CookingLogEntry> logs,
    required List<RecipePersonalNote> notes,
    required BackupImportMode mode,
  }) {
    final List<CookingLogEntry> nextLogs;
    if (mode == BackupImportMode.replace) {
      nextLogs = List<CookingLogEntry>.from(logs);
    } else {
      final seenIds = state.logs.map((e) => e.id).toSet();
      nextLogs = [
        ...state.logs,
        ...logs.where((e) => e.id.isNotEmpty && seenIds.add(e.id)),
      ];
    }
    nextLogs.sort((a, b) => b.cookedAt.compareTo(a.cookedAt));

    final Map<String, RecipePersonalNote> nextNotes;
    if (mode == BackupImportMode.replace) {
      nextNotes = {
        for (final n in notes)
          if (n.recipeId.isNotEmpty && !n.isEmpty) n.recipeId: n,
      };
    } else {
      nextNotes = Map<String, RecipePersonalNote>.from(state.notesByRecipeId);
      for (final incoming in notes) {
        if (incoming.recipeId.isEmpty || incoming.isEmpty) continue;
        final existing = nextNotes[incoming.recipeId];
        if (existing == null || incoming.updatedAt.isAfter(existing.updatedAt)) {
          nextNotes[incoming.recipeId] = incoming;
        }
      }
    }

    state = CookingJournalState(
      logs: List<CookingLogEntry>.unmodifiable(nextLogs),
      notesByRecipeId: Map<String, RecipePersonalNote>.unmodifiable(nextNotes),
    );
    final storage = ref.read(localStorageServiceProvider);
    storage.saveCookingLogs(nextLogs);
    storage.saveRecipeNotes(nextNotes);
  }
}

final cookingJournalProvider =
    NotifierProvider<CookingJournalNotifier, CookingJournalState>(
      CookingJournalNotifier.new,
    );
