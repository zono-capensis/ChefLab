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
    description: 'Receta de prueba para $title.',
    imageUrl: '',
    sourceUrl: 'https://cheflab.app/ai',
    sourcePlatform: SourcePlatform.manual,
    servings: 2,
    prepTimeMinutes: 10,
    cookTimeMinutes: 15,
    category: 'Almuerzos',
    ingredients: const [
      Ingredient(
        name: 'Pechuga de pollo',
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
    recordedExcludeTitles.add(List<String>.from(excludeTitles));
    recordedLangs.add(lang);
    final batchIndex = callCount;
    return List<Recipe>.generate(
      count,
      (i) => _makeRecipe(
        'ai_batch_${batchIndex}_${i + 1}',
        'Sugerencia IA Lote $batchIndex #${i + 1}',
      ),
    );
  }
}

void main() {
  group('RecipeImportService.suggestRecipes (unit)', () {
    test(
      'sends POST /suggest with BYOK header, count=5, excludeTitles, and parses 5 distinct recipes',
      () async {
        RequestOptions? capturedOptions;
        final dio = Dio();
        dio.httpClientAdapter = _StubAdapter((options) async {
          capturedOptions = options;
          final payload = {
            'recipes': [
              ...List.generate(
                5,
                (i) => _makeRecipe('ai_$i', 'Plato Sugerido ${i + 1}').toJson(),
              ),
              // Duplicate title that must be filtered out locally.
              _makeRecipe('ai_dup', 'plato sugerido 1').toJson(),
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
          query: 'pollo',
          category: 'Almuerzos',
          dietTags: {'alta_proteina'},
          pantryIngredients: ['pollo', 'arroz'],
          excludeTitles: ['Ajiaco Santafereño', 'Bandeja Paisa'],
          count: 5,
          lang: 'en',
        );

        expect(results, hasLength(5));
        expect(results.first.title, 'Plato Sugerido 1');
        expect(results.last.title, 'Plato Sugerido 5');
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
        expect(body['query'], 'pollo');
        expect(body['category'], 'Almuerzos');
        expect(body['dietTags'], ['alta_proteina']);
        expect(body['excludeTitles'], ['Ajiaco Santafereño', 'Bandeja Paisa']);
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

  group('AiSuggestionsNotifier session deduplication (unit)', () {
    test(
      'passes previous titles in excludeTitles on subsequent refreshes and caps history at 20',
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

        // Batch 1
        await notifier.refreshSuggestions();
        var state = container.read(aiSuggestionsProvider);
        expect(state.recipes, hasLength(5));
        expect(fakeService.recordedExcludeTitles.last, isEmpty);
        expect(state.excludeTitles, hasLength(5));
        expect(
          container.read(remoteRecipesCacheProvider).containsKey('ai_batch_1_1'),
          isTrue,
        );

        // Batch 2 -> must send Batch 1's 5 titles in excludeTitles
        await notifier.refreshSuggestions();
        state = container.read(aiSuggestionsProvider);
        expect(fakeService.recordedExcludeTitles.last, hasLength(5));
        expect(
          fakeService.recordedExcludeTitles.last,
          contains('Sugerencia IA Lote 1 #1'),
        );
        expect(state.recipes.first.title, 'Sugerencia IA Lote 2 #1');
        expect(state.excludeTitles, hasLength(10));

        // Batches 3, 4, 5 -> 25 total titles generated, rolling cap must stay 20
        await notifier.refreshSuggestions();
        await notifier.refreshSuggestions();
        await notifier.refreshSuggestions();
        state = container.read(aiSuggestionsProvider);
        expect(state.excludeTitles, hasLength(20));
        expect(
          state.excludeTitles,
          isNot(contains('Sugerencia IA Lote 1 #1')),
        );
        expect(state.excludeTitles, contains('Sugerencia IA Lote 5 #5'));
      },
    );
  });

  group('Explore & Saved pull-to-refresh and 5 AI suggestions (widget)', () {
    testWidgets(
      'Explore shows compact BYOK card when no Gemini key is set while keeping local recipes and pull-to-refresh working',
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

        expect(
          find.byKey(const Key('explore_ai_suggestions_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('explore_ai_suggestions_no_key_card')),
          findsOneWidget,
        );
        expect(find.text('Activa 5 sugerencias con IA'), findsOneWidget);
        expect(fakeService.callCount, 0);

        // Pull-to-refresh on Explore triggers remote search reload without calling AI when no key is set.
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

        // Navigate to My Recipes and verify RefreshIndicator + AlwaysScrollableScrollPhysics on empty state.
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
      'Explore always shows 5 AI suggestions alongside local recipes, and Refresh 5 + Pull-to-Refresh load 5 brand-new non-repeating recipes',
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

        // 5 AI suggestions loaded even though local mock recipes are already present!
        expect(fakeService.callCount, 1);
        expect(
          find.byKey(const Key('explore_ai_suggestions_list')),
          findsOneWidget,
        );
        expect(find.text('Sugerencia IA Lote 1 #1'), findsOneWidget);

        // Tap "Nuevas 5" button -> sends Batch 1 titles in excludeTitles and displays Batch 2.
        await tester.tap(find.byKey(const Key('explore_ai_refresh_5_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(fakeService.callCount, 2);
        expect(
          fakeService.recordedExcludeTitles.last,
          contains('Sugerencia IA Lote 1 #1'),
        );
        expect(find.text('Sugerencia IA Lote 2 #1'), findsOneWidget);
        expect(find.text('Sugerencia IA Lote 1 #1'), findsNothing);

        // Pull-to-refresh on Explore -> reloads both list and AI suggestions with Batch 3.
        final beforePullFetches = searchRepo.randomFetchCount;
        await tester.fling(
          find.byType(CustomScrollView).first,
          const Offset(0, 350),
          1000,
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        expect(searchRepo.randomFetchCount, greaterThan(beforePullFetches));
        expect(fakeService.callCount, 3);
        expect(fakeService.recordedExcludeTitles.last, hasLength(10));
        expect(find.text('Sugerencia IA Lote 3 #1'), findsOneWidget);
      },
    );
  });
}
