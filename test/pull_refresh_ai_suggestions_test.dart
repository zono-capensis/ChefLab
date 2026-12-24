import 'dart:convert';
import 'dart:typed_data';

import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/providers/recipes_provider.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/services/secure_storage_service.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/importer/data/recipe_import_service.dart';
import 'package:cheflab/features/importer/importer_providers.dart';
import 'package:cheflab/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

class _CountingSearchRepo implements RecipeSearchRepository {
  int randomFetchCount = 0;
  int searchFetchCount = 0;

  @override
  Future<Recipe?> getRecipeById(String id) async => null;

  @override
  Future<List<Recipe>> getRandomRecipes({int limit = 10}) async {
    randomFetchCount++;
    return const [];
  }

  @override
  Future<List<Recipe>> searchRecipes({
    String? query,
    String? category,
    Set<String>? dietTags,
    List<String>? pantryIngredients,
    int page = 1,
  }) async {
    searchFetchCount++;
    return const [];
  }
}

Recipe _makeRecipe(String id, String title) {
  return Recipe(
    id: id,
    title: title,
    description: 'Variación de prueba para $title.',
    imageUrl: '',
    sourceUrl: 'https://cheflab.app/ai',
    sourcePlatform: SourcePlatform.manual,
    servings: 2,
    prepTimeMinutes: 10,
    cookTimeMinutes: 15,
    category: 'Almuerzos',
    ingredients: const [
      Ingredient(
        name: 'Chicharrón crocante',
        amount: 1,
        unit: 'taza',
        metricAmount: 200,
        metricUnit: 'g',
      ),
    ],
    instructions: const ['Cocina todo a fuego medio durante 10 minutos.'],
    nutrition: const NutritionInfo(
      calories: 380,
      proteinG: 32,
      carbsG: 28,
      fatG: 12,
      fiberG: 4,
      sugarG: 3,
      sodiumMg: 420,
    ),
  );
}

class _BatchSuggestImportService extends RecipeImportService {
  _BatchSuggestImportService();

  int callCount = 0;
  final List<String?> recordedQueries = [];
  final List<List<String>> recordedExcludeTitles = [];
  final List<String> recordedLangs = [];

  @override
  Future<List<Recipe>> suggestRecipes({
    required String baseUrl,
    String? query,
    String? category,
    Set<String> dietTags = const {},
    List<String> pantryIngredients = const [],
    List<String> excludeTitles = const [],
    int count = 5,
    String lang = 'es',
  }) async {
    callCount++;
    recordedQueries.add(query);
    recordedExcludeTitles.add(List<String>.from(excludeTitles));
    recordedLangs.add(lang);
    final batchIndex = callCount;
    final label = (query != null && query.trim().isNotEmpty)
        ? query.trim()
        : 'Sugerencia';
    return List<Recipe>.generate(
      count,
      (i) => _makeRecipe(
        'ai_batch_${batchIndex}_${i + 1}',
        '$label Estilo Lote $batchIndex #${i + 1}',
      ),
    );
  }
}

void main() {
  group('RecipeImportService.suggestRecipes (unit)', () {
    test(
      'sends POST /suggest with BYOK header, exact query, count=5, excludeTitles, and parses 5 distinct recipes',
      () async {
        RequestOptions? capturedOptions;
        final dio = Dio();
        dio.httpClientAdapter = _StubAdapter((options) async {
          capturedOptions = options;
          final payload = {
            'recipes': [
              ...List.generate(
                5,
                (i) => _makeRecipe(
                  'ai_$i',
                  'Ceviche de Chicharrón Estilo ${i + 1}',
                ).toJson(),
              ),
              // Duplicate title that must be filtered out locally.
              _makeRecipe(
                'ai_dup',
                'ceviche de chicharrón estilo 1',
              ).toJson(),
            ],
          };
          return ResponseBody.fromString(
            jsonEncode(payload),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        final service = RecipeImportService(
          dio: dio,
          geminiApiKeyProvider: () => 'AIzaTestKey123',
        );

        final results = await service.suggestRecipes(
          baseUrl: 'https://chefia-iodb.onrender.com/',
          query: 'ceviche de chicharrón',
          category: 'Almuerzos',
          dietTags: {'alta_proteina'},
          pantryIngredients: ['chicharrón', 'limón'],
          excludeTitles: ['Ceviche de Chicharrón Clásico'],
          count: 5,
          lang: 'en',
        );

        expect(results, hasLength(5));
        expect(results.first.title, 'Ceviche de Chicharrón Estilo 1');
        expect(results.last.title, 'Ceviche de Chicharrón Estilo 5');
        expect(
          capturedOptions?.uri.toString(),
          'https://chefia-iodb.onrender.com/suggest',
        );
        expect(
          capturedOptions?.headers[RecipeImportService.geminiApiKeyHeader],
          'AIzaTestKey123',
        );
        final body = capturedOptions?.data as Map<String, dynamic>;
        expect(body['count'], 5);
        expect(body['lang'], 'en');
        expect(body['query'], 'ceviche de chicharrón');
        expect(body['category'], 'Almuerzos');
        expect(body['dietTags'], ['alta_proteina']);
        expect(body['excludeTitles'], ['Ceviche de Chicharrón Clásico']);
      },
    );

    test(
      'fails fast with missingApiKey without network request when BYOK key is empty',
      () async {
        var httpCalled = false;
        final dio = Dio();
        dio.httpClientAdapter = _StubAdapter((options) async {
          httpCalled = true;
          return ResponseBody.fromString('{}', 401);
        });

        final service = RecipeImportService(
          dio: dio,
          geminiApiKeyProvider: () => null,
        );

        await expectLater(
          () => service.suggestRecipes(
            baseUrl: 'https://chefia-iodb.onrender.com',
            query: 'ceviche de chicharrón',
          ),
          throwsA(
            isA<RecipeImportException>()
                .having((e) => e.kind, 'kind', RecipeImportErrorKind.missingApiKey)
                .having((e) => e.isAuthError, 'isAuthError', isTrue),
          ),
        );
        expect(httpCalled, isFalse);
      },
    );
  });

  group('AiSuggestionsNotifier query-scoped session deduplication (unit)', () {
    test(
      'tracks excludeTitles per active query (capped at 20) and resets cleanly when query changes',
      () async {
        SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
        final prefs = await SharedPreferences.getInstance();
        final fakeService = _BatchSuggestImportService();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(
              InMemorySecureKeyStorage(initialKey: 'AIzaTestSessionKey'),
            ),
            recipeImportServiceProvider.overrideWithValue(fakeService),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(aiSuggestionsProvider.notifier);

        // Batch 1 for "ceviche de chicharrón"
        await notifier.generateFiveForQuery('ceviche de chicharrón');
        var state = container.read(aiSuggestionsProvider);
        expect(state.activeQuery, 'ceviche de chicharrón');
        expect(state.recipes, hasLength(5));
        expect(fakeService.recordedQueries.last, 'ceviche de chicharrón');
        expect(fakeService.recordedExcludeTitles.last, isEmpty);
        expect(state.excludeTitles, hasLength(5));
        expect(
          container.read(remoteRecipesCacheProvider).containsKey('ai_batch_1_1'),
          isTrue,
        );

        // Batch 2 for SAME query -> sends Batch 1's 5 titles in excludeTitles
        await notifier.generateFiveForQuery('ceviche de chicharrón');
        state = container.read(aiSuggestionsProvider);
        expect(fakeService.recordedQueries.last, 'ceviche de chicharrón');
        expect(fakeService.recordedExcludeTitles.last, hasLength(5));
        expect(
          fakeService.recordedExcludeTitles.last,
          contains('ceviche de chicharrón Estilo Lote 1 #1'),
        );
        expect(
          state.recipes.first.title,
          'ceviche de chicharrón Estilo Lote 2 #1',
        );
        expect(state.excludeTitles, hasLength(10));

        // Batches 3, 4, 5 for SAME query -> 25 total titles, rolling cap stays 20
        await notifier.generateFiveForQuery('ceviche de chicharrón');
        await notifier.generateFiveForQuery('ceviche de chicharrón');
        await notifier.generateFiveForQuery('ceviche de chicharrón');
        state = container.read(aiSuggestionsProvider);
        expect(state.excludeTitles, hasLength(20));
        expect(
          state.excludeTitles,
          isNot(contains('ceviche de chicharrón Estilo Lote 1 #1')),
        );
        expect(
          state.excludeTitles,
          contains('ceviche de chicharrón Estilo Lote 5 #5'),
        );

        // Switching to a NEW query resets excludeTitles so prior dish does not leak!
        await notifier.generateFiveForQuery('lomo saltado');
        state = container.read(aiSuggestionsProvider);
        expect(state.activeQuery, 'lomo saltado');
        expect(fakeService.recordedQueries.last, 'lomo saltado');
        expect(fakeService.recordedExcludeTitles.last, isEmpty);
        expect(state.excludeTitles, hasLength(5));
        expect(state.recipes.first.title, 'lomo saltado Estilo Lote 6 #1');
      },
    );
  });

  group('Explore & Saved pull-to-refresh and search-scoped 5 AI recipes (widget)', () {
    testWidgets(
      'Explore hides random AI suggestions when search bar is empty and shows compact BYOK card when searching without API key',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
        final prefs = await SharedPreferences.getInstance();
        final searchRepo = _CountingSearchRepo();
        final fakeService = _BatchSuggestImportService();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              secureKeyStorageProvider.overrideWithValue(
                InMemorySecureKeyStorage(),
              ),
              recipeSearchRepositoryProvider.overrideWithValue(searchRepo),
              recipeImportServiceProvider.overrideWithValue(fakeService),
            ],
            child: const ChefIaApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Search bar is empty -> NO random AI suggestions section and ZERO AI calls.
        expect(
          find.byKey(const Key('explore_ai_suggestions_section')),
          findsNothing,
        );
        expect(fakeService.callCount, 0);

        // Pull-to-refresh on Explore with empty search reloads catalog without calling AI.
        final initialFetches = searchRepo.randomFetchCount;
        await tester.fling(
          find.byType(CustomScrollView).first,
          const Offset(0, 350),
          1000,
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(searchRepo.randomFetchCount, greaterThan(initialFetches));
        expect(fakeService.callCount, 0);

        // Typing a query matching local recipes without API key shows compact BYOK card scoped to query.
        await tester.enterText(find.byType(TextField).first, 'pollo');
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.byKey(const Key('explore_ai_suggestions_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('explore_ai_suggestions_no_key_card')),
          findsOneWidget,
        );
        expect(find.text('5 variaciones distintas para "pollo"'), findsOneWidget);
        expect(fakeService.callCount, 0);

        // Navigate to My Recipes and verify RefreshIndicator on empty state.
        await tester.tap(find.text('Mis recetas'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.byKey(const Key('saved_refresh_indicator')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Explore generates 5 query-focused AI variations (never random), supports Refresh 5 + Pull-to-Refresh with excludeTitles, and hides when cleared',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
        final prefs = await SharedPreferences.getInstance();
        final searchRepo = _CountingSearchRepo();
        final fakeService = _BatchSuggestImportService();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              secureKeyStorageProvider.overrideWithValue(
                InMemorySecureKeyStorage(initialKey: 'AIzaValidKeyForExplore'),
              ),
              recipeSearchRepositoryProvider.overrideWithValue(searchRepo),
              recipeImportServiceProvider.overrideWithValue(fakeService),
            ],
            child: const ChefIaApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Empty search bar -> no random AI recipes loaded automatically on launch!
        expect(fakeService.callCount, 0);
        expect(
          find.byKey(const Key('explore_ai_suggestions_section')),
          findsNothing,
        );

        // Search for "ceviche de chicharrón" (0 local matches).
        await tester.enterText(
          find.byType(TextField).first,
          'ceviche de chicharrón',
        );
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 200));

        final generateBtn = find.text(
          'Generar 5 recetas con IA para "ceviche de chicharrón"',
        );
        expect(generateBtn, findsOneWidget);

        // Tap generate -> sends exact query and displays 5 variations of ceviche de chicharrón.
        await tester.ensureVisible(generateBtn);
        await tester.pump();
        await tester.tap(generateBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 200));

        expect(fakeService.callCount, 1);
        expect(fakeService.recordedQueries.last, 'ceviche de chicharrón');
        expect(fakeService.recordedExcludeTitles.last, isEmpty);
        expect(
          find.byKey(const Key('explore_ai_suggestions_list')),
          findsOneWidget,
        );
        expect(
          find.text('ceviche de chicharrón Estilo Lote 1 #1'),
          findsOneWidget,
        );

        // Tap "Nuevas 5" -> requests 5 MORE variations of same query excluding Batch 1 titles.
        final refreshFiveBtn = find.byKey(const Key('explore_ai_refresh_5_btn'));
        await tester.ensureVisible(refreshFiveBtn);
        await tester.pump();
        await tester.tap(refreshFiveBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(fakeService.callCount, 2);
        expect(fakeService.recordedQueries.last, 'ceviche de chicharrón');
        expect(
          fakeService.recordedExcludeTitles.last,
          contains('ceviche de chicharrón Estilo Lote 1 #1'),
        );
        expect(
          find.text('ceviche de chicharrón Estilo Lote 2 #1'),
          findsOneWidget,
        );
        expect(
          find.text('ceviche de chicharrón Estilo Lote 1 #1'),
          findsNothing,
        );

        // Pull-to-refresh while search is active -> reloads search + 5 more non-repeating variations!
        final beforePullSearches = searchRepo.searchFetchCount;
        await tester.drag(
          find.text('Sugerencias con IA'),
          const Offset(0, 320),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));

        expect(searchRepo.searchFetchCount, greaterThan(beforePullSearches));
        expect(fakeService.callCount, 3);
        expect(fakeService.recordedQueries.last, 'ceviche de chicharrón');
        expect(fakeService.recordedExcludeTitles.last, hasLength(10));
        expect(
          find.text('ceviche de chicharrón Estilo Lote 3 #1'),
          findsOneWidget,
        );

        // Clearing search bar immediately hides AI suggestions (never mixes stale results).
        await tester.tap(find.byTooltip('Limpiar búsqueda'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('explore_ai_suggestions_section')),
          findsNothing,
        );
      },
    );
  });
}
