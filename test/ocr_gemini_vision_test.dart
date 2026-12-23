import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/services/secure_storage_service.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/importer/data/gemini_vision_service.dart';
import 'package:cheflab/features/importer/data/recipe_image_picker.dart';
import 'package:cheflab/features/importer/data/recipe_import_service.dart';
import 'package:cheflab/features/importer/importer_providers.dart';
import 'package:cheflab/features/importer/importer_screen.dart';
import 'package:cheflab/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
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

class _FakeImagePicker implements RecipeImagePicker {
  _FakeImagePicker(this.result);

  final PickedRecipeImage? result;
  ImageSource? lastSource;
  int pickCalls = 0;

  @override
  Future<PickedRecipeImage?> pickImage(ImageSource source) async {
    pickCalls += 1;
    lastSource = source;
    return result;
  }
}

class _FakeVisionService extends GeminiVisionService {
  _FakeVisionService({required this.completer});

  final Completer<Recipe> completer;
  int calls = 0;
  String? lastLang;

  @override
  Future<Recipe> extractRecipeFromImage({
    required String? apiKey,
    required Uint8List imageBytes,
    String mimeType = 'image/jpeg',
    String lang = 'es',
  }) async {
    calls += 1;
    lastLang = lang;
    return completer.future;
  }
}

const _ocrDemoRecipe = Recipe(
  id: 'ocr_demo_1',
  title: 'Arepa de Choclo Casera',
  description: 'Receta escaneada desde fotografía.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 4,
  prepTimeMinutes: 10,
  cookTimeMinutes: 15,
  category: 'Desayuno',
  ingredients: [
    Ingredient(
      name: 'Maíz tierno desgranado',
      amount: 2,
      unit: 'tazas',
      metricAmount: 300,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Queso campesino',
      amount: 1,
      unit: 'taza',
      metricAmount: 150,
      metricUnit: 'g',
    ),
  ],
  instructions: [
    'Licúa el maíz con un poco de leche hasta obtener una mezcla espesa.',
    'Asa en sartén engrasada 5 minutos por lado y sirve con queso.',
  ],
  nutrition: NutritionInfo(
    calories: 320,
    proteinG: 14,
    carbsG: 42,
    fatG: 11,
    fiberG: 4,
    sugarG: 8,
    sodiumMg: 340,
  ),
);

void main() {
  final sampleBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);

  group('GeminiVisionService', () {
    test('fails fast with missingApiKey without calling network when key is empty', () async {
      var httpCalls = 0;
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        httpCalls += 1;
        return ResponseBody.fromString('{}', 200);
      });

      final service = GeminiVisionService(dio: dio);
      await expectLater(
        () => service.extractRecipeFromImage(
          apiKey: '',
          imageBytes: sampleBytes,
        ),
        throwsA(
          isA<RecipeImportException>()
              .having((e) => e.isAuthError, 'isAuthError', true)
              .having(
                (e) => e.kind,
                'kind',
                RecipeImportErrorKind.missingApiKey,
              ),
        ),
      );
      expect(httpCalls, 0);
    });

    test('calls Gemini REST API directly with inline_data Base64, x-goog-api-key, and parses fenced JSON with fraction strings', () async {
      String? capturedUrl;
      String? capturedApiKey;
      Map<String, dynamic>? capturedBody;

      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        capturedUrl = options.path;
        capturedApiKey = options.headers['x-goog-api-key'] as String?;
        capturedBody = Map<String, dynamic>.from(options.data as Map);

        final payload = {
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': '''```json
{
  "isRecipe": true,
  "title": "Blueberry Oat Pancakes",
  "description": "Fluffy breakfast pancakes scanned from photo.",
  "servings": 2,
  "prepTimeMinutes": 10,
  "cookTimeMinutes": 12,
  "category": "Breakfast",
  "dietTags": ["vegetariana", "alta_proteina"],
  "ingredients": [
    {
      "name": "Rolled oats",
      "amount": "1 1/2",
      "unit": "cups",
      "metricAmount": 135,
      "metricUnit": "g"
    }
  ],
  "instructions": [
    "Blend oats and milk until smooth.",
    "Cook on griddle 3 minutes per side."
  ],
  "nutrition": {
    "calories": 360,
    "proteinG": 18,
    "carbsG": 52,
    "fatG": 9,
    "fiberG": 7,
    "sugarG": 8,
    "sodiumMg": 280
  }
}
```''',
                  },
                ],
              },
            },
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

      final service = GeminiVisionService(
        dio: dio,
        clock: () => DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
      final recipe = await service.extractRecipeFromImage(
        apiKey: 'AIzaSyClientVisionKey',
        imageBytes: sampleBytes,
        mimeType: 'image/png',
        lang: 'en',
      );

      expect(
        capturedUrl,
        startsWith('https://generativelanguage.googleapis.com/v1beta/models/'),
      );
      expect(capturedUrl, isNot(contains('onrender.com')));
      expect(capturedApiKey, 'AIzaSyClientVisionKey');

      final parts =
          ((capturedBody!['contents'] as List).first as Map)['parts'] as List;
      expect((parts[0] as Map)['text'], contains('natural English'));
      final inlineData = (parts[1] as Map)['inline_data'] as Map;
      expect(inlineData['mime_type'], 'image/png');
      expect(inlineData['data'], base64Encode(sampleBytes));

      expect(recipe.id, 'ocr_1700000000000');
      expect(recipe.title, 'Blueberry Oat Pancakes');
      expect(recipe.category, 'Desayuno');
      expect(recipe.ingredients.first.amount, 1.5);
      expect(recipe.ingredients.first.metricAmount, 135);
      expect(recipe.dietTags, containsAll(['vegetariana', 'alta_proteina']));
      expect(recipe.nutrition.calories, 360);
    });

    test('maps 401/403, network errors, non-recipe photos, and malformed JSON cleanly', () async {
      // 403 invalid API key
      final dio403 = Dio();
      dio403.httpClientAdapter = _StubAdapter((options) async {
        return ResponseBody.fromString(
          jsonEncode({
            'error': {'message': 'API key not valid'},
          }),
          403,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      await expectLater(
        () => GeminiVisionService(dio: dio403).extractRecipeFromImage(
          apiKey: 'bad-key',
          imageBytes: sampleBytes,
        ),
        throwsA(
          isA<RecipeImportException>()
              .having((e) => e.isAuthError, 'isAuthError', true)
              .having(
                (e) => e.kind,
                'kind',
                RecipeImportErrorKind.invalidApiKey,
              ),
        ),
      );

      // Network error
      final dioOffline = Dio();
      dioOffline.httpClientAdapter = _StubAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      await expectLater(
        () => GeminiVisionService(dio: dioOffline).extractRecipeFromImage(
          apiKey: 'AIzaValid',
          imageBytes: sampleBytes,
        ),
        throwsA(
          isA<RecipeImportException>().having(
            (e) => e.kind,
            'kind',
            RecipeImportErrorKind.ocrNetworkError,
          ),
        ),
      );

      // Non-recipe image
      final dioNotRecipe = Dio();
      dioNotRecipe.httpClientAdapter = _StubAdapter((options) async {
        return ResponseBody.fromString(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'isRecipe': false,
                        'reason': 'La foto muestra un paisaje, no una receta.',
                      }),
                    },
                  ],
                },
              },
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      await expectLater(
        () => GeminiVisionService(dio: dioNotRecipe).extractRecipeFromImage(
          apiKey: 'AIzaValid',
          imageBytes: sampleBytes,
        ),
        throwsA(
          isA<RecipeImportException>()
              .having((e) => e.kind, 'kind', RecipeImportErrorKind.noRecipeFound)
              .having((e) => e.message, 'message', contains('paisaje')),
        ),
      );

      // Malformed JSON
      final dioMalformed = Dio();
      dioMalformed.httpClientAdapter = _StubAdapter((options) async {
        return ResponseBody.fromString(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'not valid json {{{'},
                  ],
                },
              },
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      await expectLater(
        () => GeminiVisionService(dio: dioMalformed).extractRecipeFromImage(
          apiKey: 'AIzaValid',
          imageBytes: sampleBytes,
        ),
        throwsA(
          isA<RecipeImportException>().having(
            (e) => e.kind,
            'kind',
            RecipeImportErrorKind.malformedResponse,
          ),
        ),
      );
    });
  });

  testWidgets(
    'Importer OCR opens friendly BYOK dialog with Ir a Ajustes when key is missing, then scans from Gallery into editable preview and saves',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
      final prefs = await SharedPreferences.getInstance();
      final secureStorage = InMemorySecureKeyStorage();
      final fakePicker = _FakeImagePicker(
        PickedRecipeImage(bytes: sampleBytes, mimeType: 'image/jpeg'),
      );
      final completer = Completer<Recipe>();
      final fakeVision = _FakeVisionService(completer: completer);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(secureStorage),
            recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
            recipeImagePickerProvider.overrideWithValue(fakePicker),
            geminiVisionServiceProvider.overrideWithValue(fakeVision),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Go to Importar tab.
      await tester.tap(find.text('Importar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final importerScrollable = find
          .descendant(
            of: find.byType(ImporterScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      await tester.scrollUntilVisible(
        find.byKey(const Key('importer_scan_gallery_btn')),
        150,
        scrollable: importerScrollable,
      );
      await tester.pump();

      expect(find.text('Escanear foto o captura'), findsOneWidget);
      expect(find.text('Cámara'), findsOneWidget);
      expect(find.text('Galería'), findsOneWidget);

      // 1. Tapping Galería without API key opens friendly onboarding dialog with "Ir a Ajustes"
      // without invoking picker or Gemini Vision.
      await tester.tap(find.byKey(const Key('importer_scan_gallery_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(fakePicker.pickCalls, 0);
      expect(fakeVision.calls, 0);
      expect(find.byKey(const Key('byok_onboarding_dialog')), findsOneWidget);
      expect(find.byKey(const Key('byok_open_settings_btn')), findsOneWidget);

      // Save key inline in onboarding dialog -> automatically proceeds to pick & analyze image!
      await tester.enterText(
        find.byKey(const Key('byok_onboarding_key_field')),
        'AIzaSyOcrTestKey',
      );
      await tester.tap(find.byKey(const Key('byok_save_continue_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(fakePicker.pickCalls, 1);
      expect(fakePicker.lastSource, ImageSource.gallery);
      expect(fakeVision.calls, 1);
      expect(fakeVision.lastLang, 'es');

      // 2. While Gemini Vision processes the image, OCR loading card renders.
      await tester.scrollUntilVisible(
        find.byKey(const Key('importer_ocr_progress_card')),
        150,
        scrollable: importerScrollable,
      );
      expect(
        find.text('Analizando imagen con Gemini Vision...'),
        findsOneWidget,
      );

      // 3. Complete OCR -> opens editable preview card and saves to Mis Recetas.
      completer.complete(_ocrDemoRecipe);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.scrollUntilVisible(
        find.widgetWithText(TextField, 'Arepa de Choclo Casera'),
        200,
        scrollable: importerScrollable,
      );
      expect(
        find.widgetWithText(TextField, 'Arepa de Choclo Casera'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.text('Guardar en Mis Recetas'),
        250,
        scrollable: importerScrollable,
      );
      await tester.ensureVisible(find.text('Guardar en Mis Recetas'));
      await tester.pump();
      await tester.tap(find.text('Guardar en Mis Recetas'));
      await tester.pump();

      await tester.tap(find.text('Mis recetas'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Arepa de Choclo Casera'), findsOneWidget);
    },
  );
}
