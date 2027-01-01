import 'dart:convert';

import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/providers/recipes_provider.dart';
import 'package:cheflab/core/services/export_service.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/utils/recipe_share_formatter.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/meal_planner/meal_planner_provider.dart';
import 'package:cheflab/features/pantry/pantry_provider.dart';
import 'package:cheflab/features/settings/settings_screen.dart';
import 'package:cheflab/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _EmptySearchRepo implements RecipeSearchRepository {
  @override
  Future<Recipe?> getRecipeById(String id) async => null;

  @override
  Future<List<Recipe>> getRandomRecipes({int limit = 10}) async => const [];

  @override
  Future<List<Recipe>> searchRecipes({
    String? query,
    String? category,
    Set<String>? dietTags,
    List<String>? pantryIngredients,
    int page = 1,
  }) async => const [];
}

class _FakeExportService extends ExportService {
  _FakeExportService({this.pickedJson});

  String? pickedJson;
  ChefLabBackupData? lastExportedBackup;

  @override
  Future<bool> shareBackupJson(ChefLabBackupData backup) async {
    lastExportedBackup = backup;
    return true;
  }

  @override
  Future<String?> pickBackupJsonFile() async => pickedJson;
}

const _backupRecipe = Recipe(
  id: 'custom_arepa_reina',
  title: 'Arepa Reina Pepiada',
  description: 'Arepa rellena de pollo desmechado y aguacate cremoso.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 2,
  prepTimeMinutes: 15,
  cookTimeMinutes: 15,
  category: 'Almuerzo',
  dietTags: ['alta_proteina'],
  ingredients: [
    Ingredient(
      name: 'Pechuga de pollo',
      amount: 1,
      unit: 'taza',
      metricAmount: 200,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Aguacate maduro',
      amount: 0.5,
      unit: 'unidad',
      metricAmount: 100,
      metricUnit: 'g',
      optional: false,
    ),
    Ingredient(
      name: 'Cilantro fresco',
      amount: 1,
      unit: 'cda',
      metricAmount: 5,
      metricUnit: 'g',
      optional: true,
    ),
  ],
  instructions: [
    'Hornea las arepas a 180 °C por 12 minutos.',
    'Mezcla el pollo con aguacate y rellena las arepas calientes.',
  ],
  nutrition: NutritionInfo(
    calories: 440,
    proteinG: 34.0,
    carbsG: 36.0,
    fatG: 18.0,
    fiberG: 6.0,
    sugarG: 2.0,
    sodiumMg: 460,
  ),
);

void main() {
  const exportService = ExportService();

  group('ExportService & ChefLabBackupData JSON serialization', () {
    test('round-trips versioned JSON backup cleanly and deduplicates IDs', () {
      final exportedAt = DateTime.utc(2026, 12, 23, 16, 30);
      final mealEntry = const MealPlanEntry(
        id: 'mp_1',
        dayOfWeek: DateTime.tuesday,
        slot: MealSlot.lunch,
        recipeId: 'custom_arepa_reina',
        scaleFactor: 2.0,
        recipeTitleFallback: 'Arepa Reina Pepiada',
      );
      final savedPlan = SavedWeeklyPlan(
        id: 'plan_1',
        name: 'Semana Latina',
        entries: [mealEntry],
        savedAt: exportedAt,
      );

      final backup = exportService.createBackup(
        savedRecipes: const [_backupRecipe],
        savedRecipeIds: const {'custom_arepa_reina'},
        mealPlanEntries: [mealEntry],
        savedWeeklyPlans: [savedPlan],
        pantryItems: const ['pollo', 'aguacate'],
        exportedAt: exportedAt,
      );

      expect(exportService.buildBackupFileName(exportedAt), 'cheflab_backup_20261223.json');

      final rawJson = exportService.serializeBackup(backup);
      final decodedMap = jsonDecode(rawJson) as Map<String, dynamic>;
      expect(decodedMap['schemaVersion'], 1);
      expect(decodedMap['app'], 'ChefLab');
      expect(decodedMap['exportedAt'], '2026-12-23T16:30:00.000Z');
      // Never contains Gemini API key fields.
      expect(rawJson.toLowerCase(), isNot(contains('apikey')));

      final restored = exportService.parseBackup(rawJson);
      expect(restored.schemaVersion, 1);
      expect(restored.app, 'ChefLab');
      expect(restored.savedRecipes.length, 1);
      expect(restored.savedRecipes.first.id, 'custom_arepa_reina');
      expect(restored.savedRecipeIds, contains('custom_arepa_reina'));
      expect(restored.mealPlanEntries.length, 1);
      expect(restored.mealPlanEntries.first.scaleFactor, 2.0);
      expect(restored.savedWeeklyPlans.length, 1);
      expect(restored.savedWeeklyPlans.first.name, 'Semana Latina');
      expect(restored.pantryItems, ['pollo', 'aguacate']);
    });

    test('validates malformed JSON, wrong app, unsupported schemaVersion, and empty backup', () {
      expect(
        () => exportService.parseBackup('not json {'),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.kind,
            'kind',
            BackupValidationErrorKind.invalidJson,
          ),
        ),
      );

      expect(
        () => exportService.parseBackup(
          jsonEncode({'schemaVersion': 1, 'app': 'OtherApp', 'pantryItems': ['sal']}),
        ),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.kind,
            'kind',
            BackupValidationErrorKind.wrongApp,
          ),
        ),
      );

      expect(
        () => exportService.parseBackup(
          jsonEncode({'schemaVersion': 99, 'app': 'ChefLab', 'pantryItems': ['sal']}),
        ),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.kind,
            'kind',
            BackupValidationErrorKind.unsupportedSchema,
          ),
        ),
      );

      expect(
        () => exportService.parseBackup(
          jsonEncode({'schemaVersion': 1, 'app': 'ChefLab'}),
        ),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.kind,
            'kind',
            BackupValidationErrorKind.emptyBackup,
          ),
        ),
      );
    });
  });

  group('formatRecipeAsMarkdown', () {
    test('formats clean Spanish & English Markdown respecting scaleMultiplier and Metric/Imperial units', () {
      // Spanish + Metric + 2x scaling
      final mdEs = formatRecipeAsMarkdown(
        recipe: _backupRecipe,
        servings: 4,
        scaleMultiplier: 2.0,
        unit: MeasurementUnit.metric,
        lang: 'es',
      );
      expect(mdEs, startsWith('# Arepa Reina Pepiada'));
      expect(mdEs, contains('**Porciones:** 4 (2x)'));
      expect(mdEs, contains('## Ingredientes'));
      expect(mdEs, contains('- **400 g** Pechuga de pollo'));
      expect(mdEs, contains('*(opcional)*'));
      expect(mdEs, contains('## Preparación'));
      expect(mdEs, contains('1. Hornea las arepas a 180 °C por 12 minutos.'));
      expect(mdEs, contains('## Nutrición (2x)'));
      expect(mdEs, contains('880 kcal'));
      expect(mdEs, endsWith('*Compartido desde ChefLab*'));

      // English + Imperial + 2x scaling (400 g -> 14.1 oz, 180 °C -> 350°F)
      final mdEn = formatRecipeAsMarkdown(
        recipe: _backupRecipe,
        servings: 4,
        scaleMultiplier: 2.0,
        unit: MeasurementUnit.imperial,
        lang: 'en',
      );
      expect(mdEn, contains('**Servings:** 4 (2x)'));
      expect(mdEn, contains('Imperial (oz / fl oz / °F)'));
      expect(mdEn, contains('## Ingredients'));
      expect(mdEn, contains('- **14.1 oz** Pechuga de pollo'));
      expect(mdEn, contains('*(optional)*'));
      expect(mdEn, contains('## Instructions'));
      expect(mdEn, contains('1. Hornea las arepas a 350°F por 12 minutos.'));
      expect(mdEn, contains('## Nutrition (2x)'));
      expect(mdEn, endsWith('*Shared from ChefLab*'));
    });
  });

  testWidgets(
    'Settings Data & Backup exports JSON and restores backup with Merge confirmation',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'chefia_locale_code_v1': 'es',
        'chefia_pantry_items_v1': ['arroz'],
      });
      final prefs = await SharedPreferences.getInstance();

      final incomingBackup = exportService.createBackup(
        savedRecipes: const [_backupRecipe],
        savedRecipeIds: const {'custom_arepa_reina'},
        mealPlanEntries: const [
          MealPlanEntry(
            id: 'mp_restored_1',
            dayOfWeek: DateTime.friday,
            slot: MealSlot.dinner,
            recipeId: 'custom_arepa_reina',
            scaleFactor: 1.5,
            recipeTitleFallback: 'Arepa Reina Pepiada',
          ),
        ],
        savedWeeklyPlans: const [],
        pantryItems: const ['aguacate'],
      );
      final fakeExport = _FakeExportService(
        pickedJson: exportService.serializeBackup(incomingBackup),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
            exportServiceProvider.overrideWithValue(fakeExport),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Navigate to Ajustes and scroll to Datos y respaldo.
      await tester.tap(find.text('Ajustes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final settingsScrollable = find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_import_backup_btn')),
        200,
        scrollable: settingsScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings_export_backup_btn')),
      );
      await tester.pump();

      expect(find.text('Datos y respaldo'), findsOneWidget);

      // 1. Export current library as JSON.
      await tester.tap(find.byKey(const Key('settings_export_backup_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(fakeExport.lastExportedBackup, isNotNull);
      expect(fakeExport.lastExportedBackup!.app, 'ChefLab');
      expect(fakeExport.lastExportedBackup!.schemaVersion, 1);
      expect(fakeExport.lastExportedBackup!.pantryItems, contains('arroz'));

      // 2. Import backup JSON -> confirm Merge -> restores recipe, meal plan & merges pantry.
      await tester.ensureVisible(
        find.byKey(const Key('settings_import_backup_btn')),
      );
      await tester.tap(find.byKey(const Key('settings_import_backup_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.byKey(const Key('settings_import_confirm_dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('settings_import_merge_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(
        container.read(savedRecipeIdsProvider),
        contains('custom_arepa_reina'),
      );
      expect(container.read(mealPlannerProvider).entries.length, 1);
      expect(
        container.read(pantryProvider),
        containsAll(['arroz', 'aguacate']),
      );
    },
  );

  group('RecipesNotifier.restoreFromBackup catalog edit round-trip', () {
    for (final mode in BackupImportMode.values) {
      test(
        'preserves user-edited built-in catalog recipe across backup round-trip and restart (${mode.name})',
        () async {
          const builtInId = 'tacos-al-pastor-caseros';

          // 1. Start with clean storage and edit a built-in catalog recipe.
          SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
          final initialPrefs = await SharedPreferences.getInstance();
          final sourceContainer = ProviderContainer(
            overrides: [sharedPreferencesProvider.overrideWithValue(initialPrefs)],
          );
          addTearDown(sourceContainer.dispose);

          final original = sourceContainer.read(recipeByIdProvider(builtInId))!;
          final edited = original.copyWith(
            title: 'Tacos al Pastor Editados por Usuario',
            servings: 6,
            instructions: [
              ...original.instructions,
              'Servir con salsa verde casera extra.',
            ],
          );
          sourceContainer.read(recipesProvider.notifier).updateRecipe(edited);
          sourceContainer.read(savedRecipeIdsProvider.notifier).save(builtInId);

          // 2. Export backup JSON.
          final exportedBackup = exportService.createBackup(
            savedRecipes: sourceContainer.read(savedRecipesProvider),
            savedRecipeIds: sourceContainer.read(savedRecipeIdsProvider),
            mealPlanEntries: const [],
            savedWeeklyPlans: const [],
            pantryItems: const [],
          );
          final backupJson = exportService.serializeBackup(exportedBackup);

          // 3. Clear state completely (simulating fresh install / wiped storage).
          SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
          final freshPrefs = await SharedPreferences.getInstance();
          final restoreContainer = ProviderContainer(
            overrides: [sharedPreferencesProvider.overrideWithValue(freshPrefs)],
          );
          addTearDown(restoreContainer.dispose);

          // Confirm built-in recipe is back to its original unedited title.
          expect(
            restoreContainer.read(recipeByIdProvider(builtInId))?.title,
            original.title,
          );

          // 4. Restore backup JSON in the tested mode.
          final parsed = exportService.parseBackup(backupJson);
          restoreContainer
              .read(recipesProvider.notifier)
              .restoreFromBackup(parsed.savedRecipes, mode: mode);
          restoreContainer
              .read(savedRecipeIdsProvider.notifier)
              .restoreFromBackup(parsed.savedRecipeIds, mode: mode);

          expect(
            restoreContainer.read(recipeByIdProvider(builtInId))?.title,
            'Tacos al Pastor Editados por Usuario',
          );

          // 5. Simulate full app restart (new ProviderContainer reading persisted storage).
          final restartedContainer = ProviderContainer(
            overrides: [sharedPreferencesProvider.overrideWithValue(freshPrefs)],
          );
          addTearDown(restartedContainer.dispose);

          final restoredAfterRestart = restartedContainer.read(
            recipeByIdProvider(builtInId),
          );
          expect(restoredAfterRestart, isNotNull);
          expect(
            restoredAfterRestart!.title,
            'Tacos al Pastor Editados por Usuario',
          );
          expect(restoredAfterRestart.servings, 6);
          expect(
            restoredAfterRestart.instructions.last,
            'Servir con salsa verde casera extra.',
          );
        },
      );
    }

    test(
      'merge restore of custom recipes does not wipe existing local built-in edits on restart',
      () async {
        const builtInId = 'tacos-al-pastor-caseros';

        SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        final original = container.read(recipeByIdProvider(builtInId))!;
        container.read(recipesProvider.notifier).updateRecipe(
          original.copyWith(title: 'Mi Edición Local de Tacos'),
        );

        // Merge an incoming backup containing only a custom recipe.
        container.read(recipesProvider.notifier).restoreFromBackup(
          const [_backupRecipe],
          mode: BackupImportMode.merge,
        );

        // Restart and verify BOTH the custom recipe and the local built-in edit survived.
        final restarted = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(restarted.dispose);

        expect(
          restarted.read(recipeByIdProvider(_backupRecipe.id))?.title,
          _backupRecipe.title,
        );
        expect(
          restarted.read(recipeByIdProvider(builtInId))?.title,
          'Mi Edición Local de Tacos',
        );
      },
    );
  });
}
