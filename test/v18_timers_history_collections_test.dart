import 'package:cheflab/core/l10n/l10n_extension.dart';
import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/providers/collections_provider.dart';
import 'package:cheflab/core/providers/cooking_journal_provider.dart';
import 'package:cheflab/core/services/export_service.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/services/secure_storage_service.dart';
import 'package:cheflab/core/services/timer_notification_service.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/recipe_detail/cooking_mode_screen.dart';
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

class _SpyTimerNotificationService extends TimerNotificationService {
  final List<({int id, String title, String body, DateTime endTime})> scheduled =
      [];
  final List<int> cancelledIds = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<void> scheduleTimerNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledEndTime,
  }) async {
    scheduled.add((id: id, title: title, body: body, endTime: scheduledEndTime));
  }

  @override
  Future<void> cancelTimerNotification(int id) async {
    cancelledIds.add(id);
  }
}

const _multiTimerRecipe = Recipe(
  id: 'multi_timer_demo',
  title: 'Arroz con Pollo y Salsa',
  description: 'Receta con múltiples pasos cronometrados.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 2,
  prepTimeMinutes: 10,
  cookTimeMinutes: 25,
  category: 'Almuerzos',
  ingredients: [
    Ingredient(
      name: 'Arroz',
      amount: 1,
      unit: 'taza',
      metricAmount: 200,
      metricUnit: 'g',
    ),
  ],
  instructions: [
    'Cocina el arroz por 15 minutos y reduce la salsa durante 5 segundos.',
    'Deja reposar 3 minutos antes de servir.',
  ],
  nutrition: NutritionInfo(
    calories: 480,
    proteinG: 28,
    carbsG: 54,
    fatG: 14,
    fiberG: 4,
    sugarG: 3,
    sodiumMg: 420,
  ),
);

void main() {
  group('CookTimer endTime math (unit)', () {
    test(
      'computes real remaining duration from endTime across pause, resume, and background expiration',
      () {
        final t0 = DateTime.utc(2026, 12, 27, 20, 0, 0);
        final timer = CookTimer.start(
          id: 1,
          label: 'Arroz',
          duration: const Duration(minutes: 10),
          now: t0,
        );

        expect(timer.endTime, DateTime.utc(2026, 12, 27, 20, 10, 0));
        expect(timer.remainingAt(t0), const Duration(minutes: 10));

        // 3 minutes 15 seconds pass (even if app was backgrounded) -> real diff is 6m 45s.
        final t1 = t0.add(const Duration(minutes: 3, seconds: 15));
        expect(
          timer.remainingAt(t1),
          const Duration(minutes: 6, seconds: 45),
        );
        expect(timer.hasExpiredAt(t1), isFalse);

        // Pause at t1 -> freezes at 6m 45s even 20 minutes later.
        final paused = timer.pause(t1);
        expect(paused.isRunning, isFalse);
        expect(paused.endTime, isNull);
        final t2 = t1.add(const Duration(minutes: 20));
        expect(
          paused.remainingAt(t2),
          const Duration(minutes: 6, seconds: 45),
        );

        // Resume at t2 -> new endTime is t2 + 6m 45s.
        final resumed = paused.resume(t2);
        expect(resumed.isRunning, isTrue);
        expect(
          resumed.endTime,
          t2.add(const Duration(minutes: 6, seconds: 45)),
        );

        // Returning after endTime -> remaining is 0 and syncWithClock marks finished.
        final tAfter = t2.add(const Duration(minutes: 8));
        expect(resumed.remainingAt(tAfter), Duration.zero);
        expect(resumed.hasExpiredAt(tAfter), isTrue);
        final synced = resumed.syncWithClock(tAfter);
        expect(synced.isFinished, isTrue);
        expect(synced.isRunning, isFalse);
      },
    );
  });

  group('CookingJournal, Collections & Backup JSON serialization (unit)', () {
    test(
      'persists cooking logs, personal notes/ratings, and collections locally and round-trips in JSON backup',
      () async {
        SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        final journalNotifier = container.read(cookingJournalProvider.notifier);
        final collectionsNotifier = container.read(collectionsProvider.notifier);

        final d1 = DateTime.utc(2026, 12, 20, 12, 0);
        final d2 = DateTime.utc(2026, 12, 27, 18, 30);
        journalNotifier.logCooked('tacos-al-pastor-caseros', at: d1);
        journalNotifier.logCooked('tacos-al-pastor-caseros', at: d2);
        journalNotifier.saveNote(
          recipeId: 'tacos-al-pastor-caseros',
          notes: 'Usar menos sal y dorar la piña 2 min extra.',
          rating: 5,
          now: d2,
        );

        final col = collectionsNotifier.createCollection(
          name: 'Almuerzos rápidos',
          emoji: '⚡',
          initialRecipeIds: const ['tacos-al-pastor-caseros'],
          now: d2,
        );

        // Reload in fresh container to confirm local persistence.
        final reloaded = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(reloaded.dispose);

        final reloadedJournal = reloaded.read(cookingJournalProvider);
        expect(reloadedJournal.cookCountFor('tacos-al-pastor-caseros'), 2);
        expect(reloadedJournal.lastCookedAt('tacos-al-pastor-caseros'), d2);
        expect(
          reloadedJournal.noteFor('tacos-al-pastor-caseros')?.notes,
          'Usar menos sal y dorar la piña 2 min extra.',
        );
        expect(
          reloadedJournal.noteFor('tacos-al-pastor-caseros')?.normalizedRating,
          5,
        );

        final reloadedCols = reloaded.read(collectionsProvider);
        expect(reloadedCols, hasLength(1));
        expect(reloadedCols.first.name, 'Almuerzos rápidos');
        expect(
          reloadedCols.first.containsRecipe('tacos-al-pastor-caseros'),
          isTrue,
        );

        // Serialize to JSON backup and restore via ExportService.
        const exportService = ExportService();
        final backup = exportService.createBackup(
          savedRecipes: const [],
          savedRecipeIds: const {'tacos-al-pastor-caseros'},
          mealPlanEntries: const [],
          savedWeeklyPlans: const [],
          pantryItems: const ['pollo'],
          cookingLogs: reloadedJournal.logs,
          recipeNotes: reloadedJournal.notesByRecipeId.values.toList(),
          collections: [col],
          exportedAt: d2,
        );

        final rawJson = exportService.serializeBackup(backup);
        final parsed = exportService.parseBackup(rawJson);

        expect(parsed.cookingLogs, hasLength(2));
        expect(parsed.recipeNotes, hasLength(1));
        expect(parsed.recipeNotes.first.rating, 5);
        expect(
          parsed.recipeNotes.first.notes,
          'Usar menos sal y dorar la piña 2 min extra.',
        );
        expect(parsed.collections, hasLength(1));
        expect(parsed.collections.first.name, 'Almuerzos rápidos');
        expect(
          parsed.collections.first.recipeIds,
          contains('tacos-al-pastor-caseros'),
        );
      },
    );
  });

  group('Multi-timer CookModeScreen, History/Notes & Collections (widget)', () {
    testWidgets(
      'CookModeScreen runs multiple simultaneous timers, schedules & cancels notifications, and resyncs real endTime on resume',
      (WidgetTester tester) async {
        final spyNotifications = _SpyTimerNotificationService();
        var currentNow = DateTime.utc(2026, 12, 27, 20, 0, 0);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: CookModeScreen(
              recipe: _multiTimerRecipe,
              targetServings: 2,
              activeUnit: MeasurementUnit.metric,
              initialCompletedSteps: const {},
              notificationService: spyNotifications,
              nowProvider: () => currentNow,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Start auto-detected 15 min timer (Rice) AND custom "Salsa" 2 min timer simultaneously.
        await tester.tap(find.byKey(const Key('cook_mode_timer_btn_0_900')));
        await tester.pump();
        expect(spyNotifications.scheduled, hasLength(1));
        expect(find.text('15:00'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('cook_mode_add_custom_timer_btn')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('cook_mode_custom_timer_label_field')),
          'Salsa',
        );
        await tester.enterText(
          find.byKey(const Key('cook_mode_custom_timer_min_field')),
          '2',
        );
        await tester.tap(
          find.byKey(const Key('cook_mode_custom_timer_start_btn')),
        );
        await tester.pumpAndSettle();

        expect(spyNotifications.scheduled, hasLength(2));
        expect(find.text('2 temporizadores activos'), findsOneWidget);
        expect(find.text('Salsa'), findsOneWidget);
        expect(find.text('02:00'), findsOneWidget);

        // Simulate app being backgrounded for 3 minutes -> Salsa finishes, Rice has 12:00 left!
        currentNow = currentNow.add(const Duration(minutes: 3));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        expect(find.text('12:00'), findsOneWidget);
        expect(find.text('¡Tiempo terminado!'), findsOneWidget);

        // Dismiss first timer -> cancels its scheduled notification.
        final firstId = spyNotifications.scheduled.first.id;
        await tester.tap(find.byKey(const Key('cook_mode_timer_dismiss_btn')));
        await tester.pump();
        expect(spyNotifications.cancelledIds, contains(firstId));
      },
    );

    testWidgets(
      'RecipeDetail logs "Ya la cociné", saves 1-5 rating & personal notes, and SavedRecipes filters by custom collections',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              secureKeyStorageProvider.overrideWithValue(
                InMemorySecureKeyStorage(),
              ),
              recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
            ],
            child: const ChefIaApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Navigate to Mis recetas -> create a new collection "Meal Prep".
        await tester.tap(find.text('Mis recetas'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byKey(const Key('saved_collections_bar')), findsOneWidget);
        await tester.tap(find.byKey(const Key('saved_new_collection_chip')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.enterText(
          find.byKey(const Key('create_collection_name_field')),
          'Meal Prep',
        );
        await tester.tap(
          find.byKey(const Key('create_collection_confirm_btn')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Newly created collection is selected and empty -> shows empty filter state.
        expect(
          find.text('Esta colección no tiene recetas aún'),
          findsOneWidget,
        );

        // Switch back to "Todas" and open first saved recipe detail.
        await tester.tap(find.byKey(const Key('saved_collection_filter_all')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final firstCardTitle = find.text(
          'Tacos al Pastor Caseros con Piña Asada',
        );
        await Scrollable.ensureVisible(
          tester.element(firstCardTitle),
          alignment: 0.3,
        );
        await tester.pump();
        await tester.tap(firstCardTitle);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Tap "Ya la cociné" -> badge shows "Cocinada 1 vez".
        final cookedBtn = find.byKey(const Key('detail_i_cooked_this_btn'));
        await Scrollable.ensureVisible(tester.element(cookedBtn), alignment: 0.4);
        await tester.pump();
        await tester.tap(cookedBtn);
        await tester.pump();
        expect(
          find.byKey(const Key('detail_cooked_history_badge')),
          findsOneWidget,
        );
        expect(find.textContaining('Cocinada 1 vez'), findsOneWidget);

        // Set 4-star rating & save personal note.
        final star4 = find.byKey(const Key('detail_rating_star_4'));
        await Scrollable.ensureVisible(tester.element(star4), alignment: 0.4);
        await tester.pump();
        await tester.tap(star4);
        await tester.pump();

        await tester.tap(find.byKey(const Key('detail_edit_note_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
          find.byKey(const Key('detail_note_field')),
          'Usar menos sal la próxima vez',
        );
        await tester.tap(find.byKey(const Key('detail_note_save_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Usar menos sal la próxima vez'), findsOneWidget);

        // Assign recipe to "Meal Prep" collection from Detail screen.
        final collectionsBtn = find.byKey(const Key('detail_collections_btn'));
        await Scrollable.ensureVisible(
          tester.element(collectionsBtn),
          alignment: 0.4,
        );
        await tester.pump();
        await tester.tap(collectionsBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Meal Prep'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Dismiss sheet, pop back to Mis recetas, filter by "Meal Prep" -> recipe appears!
        Navigator.of(tester.element(find.text('Meal Prep'))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        Navigator.of(tester.element(find.byKey(const Key('detail_collections_btn')))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.text('📚 Meal Prep (1)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text('Tacos al Pastor Caseros con Piña Asada'),
          findsOneWidget,
        );
      },
    );
  });
}
