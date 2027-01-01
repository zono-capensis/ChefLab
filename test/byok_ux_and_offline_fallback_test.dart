import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cheflab/core/constants/api_config.dart';
import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/services/deep_link_handler.dart';
import 'package:cheflab/core/services/gemini_client.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/services/secure_storage_service.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/importer/data/recipe_import_service.dart';
import 'package:cheflab/features/importer/importer_providers.dart';
import 'package:cheflab/features/importer/importer_screen.dart';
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

class _FailingOfflineSearchRepo implements RecipeSearchRepository {
  @override
  Future<Recipe?> getRecipeById(String id) async => null;

  @override
  Future<List<Recipe>> getRandomRecipes({int limit = 10}) async {
    throw const RecipeSearchException(
      'Sin conexión a internet. Mostrando tus recetas locales y guardadas.',
      isNetworkError: true,
    );
  }

  @override
  Future<List<Recipe>> searchRecipes({
    String? query,
    String? category,
    Set<String>? dietTags,
    List<String>? pantryIngredients,
    int page = 1,
  }) async {
    throw const RecipeSearchException(
      'Sin conexión a internet. Mostrando tus recetas locales y guardadas.',
      isNetworkError: true,
    );
  }
}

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

class _TrackingImportService extends RecipeImportService {
  _TrackingImportService({
    this.extractCompleter,
  });

  final Completer<Recipe>? extractCompleter;

  int extractCalls = 0;

  @override
  Future<Recipe> extractRecipe({
    required String baseUrl,
    required String url,
  }) async {
    extractCalls += 1;
    if (extractCompleter != null) return extractCompleter!.future;
    return _generatedDemoRecipe;
  }
}

class _TrackingGeminiClient extends GeminiClient {
  _TrackingGeminiClient({this.generatedRecipe});

  final Recipe? generatedRecipe;
  int generateCalls = 0;

  @override
  Future<Recipe> generateRecipe({
    required String? apiKey,
    required String query,
    List<String> pantryIngredients = const [],
    String lang = 'es',
  }) async {
    generateCalls += 1;
    return generatedRecipe ?? _generatedDemoRecipe;
  }

  @override
  Future<List<Recipe>> suggestRecipes({
    required String? apiKey,
    String? query,
    String? category,
    Set<String> dietTags = const {},
    List<String> pantryIngredients = const [],
    List<String> excludeTitles = const [],
    int count = 5,
    String lang = 'es',
  }) async {
    generateCalls += 1;
    final primary = generatedRecipe ?? _generatedDemoRecipe;
    return [
      primary,
      for (var i = 2; i <= count; i++)
        Recipe(
          id: '${primary.id}_v$i',
          title: '${primary.title} Estilo $i',
          description: primary.description,
          imageUrl: primary.imageUrl,
          sourceUrl: primary.sourceUrl,
          sourcePlatform: primary.sourcePlatform,
          servings: primary.servings,
          prepTimeMinutes: primary.prepTimeMinutes,
          cookTimeMinutes: primary.cookTimeMinutes,
          category: primary.category,
          ingredients: primary.ingredients,
          instructions: primary.instructions,
          nutrition: primary.nutrition,
        ),
    ];
  }
}

const _generatedDemoRecipe = Recipe(
  id: 'ai_arepa_rellena_01',
  title: 'Arepa Rellena de Pollo y Aguacate',
  description: 'Receta generada con tu propia API key de Gemini.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.api,
  servings: 2,
  prepTimeMinutes: 10,
  cookTimeMinutes: 15,
  category: 'Desayuno',
  ingredients: [
    Ingredient(
      name: 'Harina de maíz precocida',
      amount: 1,
      unit: 'taza',
      metricAmount: 150,
      metricUnit: 'g',
    ),
  ],
  instructions: ['Forma las arepas, ásalas y rellena con pollo y aguacate.'],
  nutrition: NutritionInfo(
    calories: 410,
    proteinG: 26,
    carbsG: 42,
    fatG: 14,
    fiberG: 5,
    sugarG: 2,
    sodiumMg: 390,
  ),
);

void main() {
  group('BYOK pre-flight detection & Render error mapping', () {
    test(
      'blocks AI request before hitting network when injected key provider has no key',
      () async {
        var httpCalls = 0;
        final dio = Dio();
        dio.httpClientAdapter = _StubAdapter((options) async {
          httpCalls += 1;
          return ResponseBody.fromString('{}', 401);
        });

        final service = RecipeImportService(
          dio: dio,
          geminiApiKeyProvider: () => null,
        );

        await expectLater(
          () => service.generateRecipe(
            baseUrl: ApiConfig.defaultImportApiBaseUrl,
            query: 'ajiaco',
          ),
          throwsA(
            isA<RecipeImportException>()
                .having((e) => e.isAuthError, 'isAuthError', true)
                .having((e) => e.isMissingApiKey, 'isMissingApiKey', true)
                .having(
                  (e) => e.kind,
                  'kind',
                  RecipeImportErrorKind.missingApiKey,
                ),
          ),
        );
        expect(httpCalls, 0);
      },
    );

    test(
      'maps Render 502/503/504 and timeouts to friendly waking-up / unavailable error',
      () async {
        for (final status in [502, 503, 504]) {
          final dio = Dio();
          dio.httpClientAdapter = _StubAdapter((options) async {
            return ResponseBody.fromString('Service Unavailable', status);
          });

          final service = RecipeImportService(dio: dio);
          await expectLater(
            () => service.generateRecipe(
              baseUrl: ApiConfig.defaultImportApiBaseUrl,
              query: 'bandeja paisa',
            ),
            throwsA(
              isA<RecipeImportException>()
                  .having(
                    (e) => e.isServiceUnavailable,
                    'isServiceUnavailable',
                    true,
                  )
                  .having(
                    (e) => e.kind,
                    'kind',
                    RecipeImportErrorKind.serviceUnavailable,
                  )
                  .having(
                    (e) => e.message,
                    'message',
                    contains('no está disponible o está despertando'),
                  ),
            ),
          );
        }

        final timeoutDio = Dio();
        timeoutDio.httpClientAdapter = _StubAdapter((options) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.receiveTimeout,
          );
        });
        final timeoutService = RecipeImportService(dio: timeoutDio);
        await expectLater(
          () => timeoutService.extractRecipe(
            baseUrl: ApiConfig.defaultImportApiBaseUrl,
            url: 'https://www.youtube.com/watch?v=demo123',
          ),
          throwsA(
            isA<RecipeImportException>()
                .having(
                  (e) => e.kind,
                  'kind',
                  RecipeImportErrorKind.serviceUnavailable,
                )
                .having(
                  (e) => e.message,
                  'message',
                  contains('despertando'),
                ),
          ),
        );
      },
    );

    test(
      'maps raw 401 Unauthorized without exposing dry technical error text',
      () async {
        final dio = Dio();
        dio.httpClientAdapter = _StubAdapter((options) async {
          return ResponseBody.fromString(
            jsonEncode({'detail': 'Unauthorized'}),
            401,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        final service = RecipeImportService(
          dio: dio,
          geminiApiKeyProvider: () => 'AIzaInvalidKey',
        );
        await expectLater(
          () => service.generateRecipe(
            baseUrl: ApiConfig.defaultImportApiBaseUrl,
            query: 'ajiaco',
          ),
          throwsA(
            isA<RecipeImportException>()
                .having((e) => e.isAuthError, 'isAuthError', true)
                .having(
                  (e) => e.kind,
                  'kind',
                  RecipeImportErrorKind.invalidApiKey,
                )
                .having(
                  (e) => e.message,
                  'message',
                  isNot(contains('401 Unauthorized')),
                ),
          ),
        );
      },
    );
  });

  testWidgets(
    'Explore detects missing API key before calling backend, opens friendly onboarding dialog, saves key, and continues generation',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
      final prefs = await SharedPreferences.getInstance();
      final secureStorage = InMemorySecureKeyStorage();
      final trackingClient = _TrackingGeminiClient(
        generatedRecipe: _generatedDemoRecipe,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(secureStorage),
            recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
            geminiClientProvider.overrideWithValue(trackingClient),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Search a dish with zero local matches to reveal the AI Generate button.
      await tester.enterText(find.byType(TextField).first, 'arepa rellena');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 200));

      final generateBtn = find.text(
        'Generar 5 recetas con IA para "arepa rellena"',
      );
      expect(generateBtn, findsOneWidget);

      await tester.ensureVisible(generateBtn);
      await tester.pump();
      await tester.tap(generateBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Must NOT have called Gemini yet; must show friendly onboarding dialog.
      expect(trackingClient.generateCalls, 0);
      expect(find.byKey(const Key('byok_onboarding_dialog')), findsOneWidget);
      expect(find.text('Privacidad total'), findsOneWidget);
      expect(find.text('Costo cero'), findsOneWidget);
      expect(find.byKey(const Key('byok_open_ai_studio_btn')), findsOneWidget);

      // Trying to save empty key displays friendly validation error.
      await tester.tap(find.byKey(const Key('byok_save_continue_btn')));
      await tester.pump();
      expect(
        find.text('Pega tu clave de Gemini antes de guardar.'),
        findsOneWidget,
      );
      expect(trackingClient.generateCalls, 0);

      // Paste/enter key and save -> persists locally and immediately generates 5 variations.
      await tester.enterText(
        find.byKey(const Key('byok_onboarding_key_field')),
        'AIzaSyOnboardedKey123',
      );
      await tester.tap(find.byKey(const Key('byok_save_continue_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(await secureStorage.readGeminiApiKey(), 'AIzaSyOnboardedKey123');
      expect(trackingClient.generateCalls, 1);
      expect(
        find.byKey(const Key('explore_ai_suggestions_list')),
        findsOneWidget,
      );
      expect(find.text('Arepa Rellena de Pollo y Aguacate'), findsOneWidget);
    },
  );

  testWidgets(
    'App works in degraded mode without API key or backend: local/saved recipes and cheflab://recipes deep link remain usable',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
      final prefs = await SharedPreferences.getInstance();
      final secureStorage = InMemorySecureKeyStorage(); // No API key configured.
      final uriController = StreamController<Uri>.broadcast();
      addTearDown(uriController.close);

      final testDeepLinkHandler = DeepLinkHandler(
        initialLinkLoader: () async => null,
        uriStreamProvider: () => uriController.stream,
      );
      addTearDown(testDeepLinkHandler.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(secureStorage),
            recipeSearchRepositoryProvider.overrideWithValue(
              _FailingOfflineSearchRepo(),
            ),
            deepLinkHandlerProvider.overrideWithValue(testDeepLinkHandler),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // 1. Saved recipes work completely offline without any API key.
      await tester.tap(find.text('Mis recetas'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.text('Tacos al Pastor Caseros con Piña Asada'),
        findsOneWidget,
      );

      // 2. Incoming FormLab deep link cheflab://recipes works without API key or network.
      uriController.add(
        Uri.parse(
          'cheflab://recipes?filter=high_protein&post_workout=true&kcal_burned=350',
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Post-entreno: ~350 kcal quemadas'), findsOneWidget);
      final highProteinChip = tester.widget<FilterChip>(
        find.widgetWithText(FilterChip, '💪 Alta en proteína'),
      );
      expect(highProteinChip.selected, isTrue);
    },
  );

  testWidgets(
    'Importer shows waking-up hint on slow Render response and clear fallback status when Render is unavailable',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
      final prefs = await SharedPreferences.getInstance();
      final completer = Completer<Recipe>();
      final trackingService = _TrackingImportService(
        extractCompleter: completer,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(
              InMemorySecureKeyStorage(initialKey: 'AIzaSyActiveKey'),
            ),
            recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
            recipeImportServiceProvider.overrideWithValue(trackingService),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Importar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.enterText(
        find
            .descendant(
              of: find.byType(ImporterScreen),
              matching: find.byType(TextField),
            )
            .first,
        'https://www.youtube.com/watch?v=slowrender',
      );
      await tester.pump();

      final importBtn = find.byIcon(Icons.download_for_offline_outlined);
      await tester.ensureVisible(importBtn);
      await tester.tap(importBtn);
      await tester.pump();

      // Advance past coldStartNoticeDelay (6s) -> waking-up hint renders.
      await tester.pump(const Duration(seconds: 7));
      final importerScrollable = find
          .descendant(
            of: find.byType(ImporterScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.textContaining('El servicio de IA está despertando'),
        150,
        scrollable: importerScrollable,
      );
      expect(
        find.textContaining('El servicio de IA está despertando'),
        findsOneWidget,
      );

      // Backend ultimately fails with serviceUnavailable -> clear status + local fallback note.
      completer.completeError(
        const RecipeImportException(
          RecipeImportService.serviceUnavailableMessage,
          isConnectionError: true,
          kind: RecipeImportErrorKind.serviceUnavailable,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.text(
          'El servicio de IA no está disponible o está despertando, intenta en unos segundos.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('tus recetas locales, guardadas'),
        findsOneWidget,
      );
    },
  );
}
