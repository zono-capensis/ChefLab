import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../utils/text_normalizer.dart';

/// How an imported backup should be applied against existing local data.
enum BackupImportMode {
  merge,
  replace,
}

/// Typed validation errors for backup JSON parsing.
enum BackupValidationErrorKind {
  invalidJson,
  wrongApp,
  unsupportedSchema,
  emptyBackup,
}

class BackupValidationException implements Exception {
  const BackupValidationException(this.kind, [this.detail]);

  final BackupValidationErrorKind kind;
  final String? detail;

  @override
  String toString() => 'BackupValidationException($kind): ${detail ?? ''}';
}

/// Versioned local backup payload for ChefLab (`schemaVersion: 1`).
///
/// Intentionally excludes sensitive secrets such as the user's Gemini API key.
class ChefLabBackupData {
  const ChefLabBackupData({
    this.schemaVersion = currentSchemaVersion,
    this.app = expectedAppName,
    required this.exportedAt,
    required this.savedRecipes,
    required this.savedRecipeIds,
    required this.mealPlanEntries,
    this.savedWeeklyPlans = const [],
    required this.pantryItems,
    this.cookingLogs = const [],
    this.recipeNotes = const [],
    this.collections = const [],
  });

  static const int currentSchemaVersion = 1;
  static const String expectedAppName = 'ChefLab';

  final int schemaVersion;
  final String app;
  final DateTime exportedAt;
  final List<Recipe> savedRecipes;
  final List<String> savedRecipeIds;
  final List<MealPlanEntry> mealPlanEntries;
  final List<SavedWeeklyPlan> savedWeeklyPlans;
  final List<String> pantryItems;
  final List<CookingLogEntry> cookingLogs;
  final List<RecipePersonalNote> recipeNotes;
  final List<RecipeCollection> collections;

  bool get isEmpty =>
      savedRecipes.isEmpty &&
      savedRecipeIds.isEmpty &&
      mealPlanEntries.isEmpty &&
      savedWeeklyPlans.isEmpty &&
      pantryItems.isEmpty &&
      cookingLogs.isEmpty &&
      recipeNotes.isEmpty &&
      collections.isEmpty;

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'app': app,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'savedRecipes': savedRecipes.map((r) => r.toJson()).toList(),
    'savedRecipeIds': savedRecipeIds,
    'mealPlanEntries': mealPlanEntries.map((e) => e.toJson()).toList(),
    'savedWeeklyPlans': savedWeeklyPlans.map((p) => p.toJson()).toList(),
    'pantryItems': pantryItems,
    'cookingLogs': cookingLogs.map((l) => l.toJson()).toList(),
    'recipeNotes': recipeNotes.map((n) => n.toJson()).toList(),
    'collections': collections.map((c) => c.toJson()).toList(),
  };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Parses and validates a ChefLab JSON backup string.
  factory ChefLabBackupData.fromJsonString(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const BackupValidationException(
        BackupValidationErrorKind.invalidJson,
        'Empty JSON payload.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw const BackupValidationException(
        BackupValidationErrorKind.invalidJson,
        'Malformed JSON syntax.',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const BackupValidationException(
        BackupValidationErrorKind.invalidJson,
        'Root JSON value must be an object.',
      );
    }

    final rawApp = (decoded['app'] as String? ?? '').trim();
    if (rawApp.toLowerCase() != expectedAppName.toLowerCase()) {
      throw BackupValidationException(
        BackupValidationErrorKind.wrongApp,
        'Expected app "$expectedAppName", got "$rawApp".',
      );
    }

    final rawSchema = decoded['schemaVersion'];
    final schemaVersion = rawSchema is num ? rawSchema.toInt() : -1;
    if (schemaVersion < 1 || schemaVersion > currentSchemaVersion) {
      throw BackupValidationException(
        BackupValidationErrorKind.unsupportedSchema,
        'Unsupported schemaVersion: $rawSchema',
      );
    }

    final exportedAt =
        DateTime.tryParse(decoded['exportedAt'] as String? ?? '') ??
        DateTime.now().toUtc();

    // Parse & deduplicate recipes by ID.
    final rawRecipes = decoded['savedRecipes'] as List<dynamic>? ?? const [];
    final seenRecipeIds = <String>{};
    final recipes = <Recipe>[];
    for (final item in rawRecipes) {
      if (item is! Map<String, dynamic>) continue;
      final recipe = Recipe.fromJson(item);
      if (recipe.id.isNotEmpty &&
          recipe.title.isNotEmpty &&
          seenRecipeIds.add(recipe.id)) {
        recipes.add(recipe);
      }
    }

    // Parse & deduplicate saved recipe IDs (always include IDs from savedRecipes).
    final rawSavedIds = decoded['savedRecipeIds'] as List<dynamic>? ?? const [];
    final savedIds = <String>{
      ...rawSavedIds
          .map((e) => e.toString().trim())
          .where((id) => id.isNotEmpty),
      ...recipes.map((r) => r.id),
    }.toList();

    // Parse & deduplicate meal plan entries by ID.
    final rawEntries = decoded['mealPlanEntries'] as List<dynamic>? ?? const [];
    final seenEntryIds = <String>{};
    final entries = <MealPlanEntry>[];
    for (final item in rawEntries) {
      if (item is! Map<String, dynamic>) continue;
      final entry = MealPlanEntry.fromJson(item);
      if (entry.id.isNotEmpty &&
          entry.recipeId.isNotEmpty &&
          seenEntryIds.add(entry.id)) {
        entries.add(entry);
      }
    }

    // Parse & deduplicate saved weekly plans by ID.
    final rawPlans = decoded['savedWeeklyPlans'] as List<dynamic>? ?? const [];
    final seenPlanIds = <String>{};
    final plans = <SavedWeeklyPlan>[];
    for (final item in rawPlans) {
      if (item is! Map<String, dynamic>) continue;
      final plan = SavedWeeklyPlan.fromJson(item);
      if (plan.id.isNotEmpty &&
          plan.name.isNotEmpty &&
          seenPlanIds.add(plan.id)) {
        plans.add(plan);
      }
    }

    // Parse & normalize pantry items.
    final rawPantry = decoded['pantryItems'] as List<dynamic>? ?? const [];
    final pantry = <String>[];
    final seenPantry = <String>{};
    for (final item in rawPantry) {
      final normalized = TextNormalizer.normalize(item.toString());
      if (normalized.isNotEmpty && seenPantry.add(normalized)) {
        pantry.add(normalized);
      }
    }

    // Parse & deduplicate cooking logs by ID (v1.8+).
    final rawLogs = decoded['cookingLogs'] as List<dynamic>? ?? const [];
    final seenLogIds = <String>{};
    final cookingLogs = <CookingLogEntry>[];
    for (final item in rawLogs) {
      if (item is! Map<String, dynamic>) continue;
      final log = CookingLogEntry.fromJson(item);
      if (log.id.isNotEmpty &&
          log.recipeId.isNotEmpty &&
          seenLogIds.add(log.id)) {
        cookingLogs.add(log);
      }
    }

    // Parse & deduplicate personal notes by recipeId (v1.8+).
    final rawNotes = decoded['recipeNotes'] as List<dynamic>? ?? const [];
    final seenNoteIds = <String>{};
    final recipeNotes = <RecipePersonalNote>[];
    for (final item in rawNotes) {
      if (item is! Map<String, dynamic>) continue;
      final note = RecipePersonalNote.fromJson(item);
      if (note.recipeId.isNotEmpty &&
          !note.isEmpty &&
          seenNoteIds.add(note.recipeId)) {
        recipeNotes.add(note);
      }
    }

    // Parse & deduplicate custom collections by ID (v1.8+).
    final rawCollections =
        decoded['collections'] as List<dynamic>? ?? const [];
    final seenCollectionIds = <String>{};
    final collections = <RecipeCollection>[];
    for (final item in rawCollections) {
      if (item is! Map<String, dynamic>) continue;
      final col = RecipeCollection.fromJson(item);
      if (col.id.isNotEmpty &&
          col.name.isNotEmpty &&
          seenCollectionIds.add(col.id)) {
        collections.add(col);
      }
    }

    final data = ChefLabBackupData(
      schemaVersion: schemaVersion,
      app: expectedAppName,
      exportedAt: exportedAt,
      savedRecipes: List<Recipe>.unmodifiable(recipes),
      savedRecipeIds: List<String>.unmodifiable(savedIds),
      mealPlanEntries: List<MealPlanEntry>.unmodifiable(entries),
      savedWeeklyPlans: List<SavedWeeklyPlan>.unmodifiable(plans),
      pantryItems: List<String>.unmodifiable(pantry),
      cookingLogs: List<CookingLogEntry>.unmodifiable(cookingLogs),
      recipeNotes: List<RecipePersonalNote>.unmodifiable(recipeNotes),
      collections: List<RecipeCollection>.unmodifiable(collections),
    );

    if (data.isEmpty) {
      throw const BackupValidationException(
        BackupValidationErrorKind.emptyBackup,
        'Backup contains no recipes, meal plans, or pantry items.',
      );
    }

    return data;
  }
}

/// Service handling versioned JSON backup export/import via `share_plus` and `file_picker`.
class ExportService {
  const ExportService();

  ChefLabBackupData createBackup({
    required List<Recipe> savedRecipes,
    required Set<String> savedRecipeIds,
    required List<MealPlanEntry> mealPlanEntries,
    required List<SavedWeeklyPlan> savedWeeklyPlans,
    required List<String> pantryItems,
    List<CookingLogEntry> cookingLogs = const [],
    List<RecipePersonalNote> recipeNotes = const [],
    List<RecipeCollection> collections = const [],
    DateTime? exportedAt,
  }) {
    return ChefLabBackupData(
      schemaVersion: ChefLabBackupData.currentSchemaVersion,
      app: ChefLabBackupData.expectedAppName,
      exportedAt: (exportedAt ?? DateTime.now()).toUtc(),
      savedRecipes: List<Recipe>.unmodifiable(savedRecipes),
      savedRecipeIds: List<String>.unmodifiable(savedRecipeIds),
      mealPlanEntries: List<MealPlanEntry>.unmodifiable(mealPlanEntries),
      savedWeeklyPlans: List<SavedWeeklyPlan>.unmodifiable(savedWeeklyPlans),
      pantryItems: List<String>.unmodifiable(pantryItems),
      cookingLogs: List<CookingLogEntry>.unmodifiable(cookingLogs),
      recipeNotes: List<RecipePersonalNote>.unmodifiable(recipeNotes),
      collections: List<RecipeCollection>.unmodifiable(collections),
    );
  }

  String serializeBackup(ChefLabBackupData backup) => backup.toPrettyJson();

  ChefLabBackupData parseBackup(String rawJson) =>
      ChefLabBackupData.fromJsonString(rawJson);

  String buildBackupFileName([DateTime? timestamp]) {
    final dt = (timestamp ?? DateTime.now()).toUtc();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return 'cheflab_backup_$y$m$d.json';
  }

  /// Exports [backup] as a shareable `.json` file via `share_plus` (falls back
  /// to copying JSON to clipboard if running in a headless test environment).
  Future<bool> shareBackupJson(ChefLabBackupData backup) async {
    final jsonString = serializeBackup(backup);
    final fileName = buildBackupFileName(backup.exportedAt);

    try {
      final xFile = XFile.fromData(
        Uint8List.fromList(utf8.encode(jsonString)),
        mimeType: 'application/json',
        name: fileName,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          subject: 'ChefLab Backup ($fileName)',
        ),
      );
      return true;
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: jsonString));
      return false;
    }
  }

  /// Opens the native file picker to select a `.json` backup file and returns its contents.
  /// Returns `null` if the user cancels.
  Future<String?> pickBackupJsonFile() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) return null;
    return utf8.decode(bytes);
  }
}

final exportServiceProvider = Provider<ExportService>(
  (ref) => const ExportService(),
);
