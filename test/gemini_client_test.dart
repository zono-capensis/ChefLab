import 'dart:convert';
import 'dart:typed_data';

import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/services/gemini_client.dart';
import 'package:cheflab/features/importer/data/gemini_vision_service.dart';
import 'package:cheflab/features/importer/data/recipe_import_service.dart';
import 'package:cheflab/features/meal_planner/data/smart_meal_planner_service.dart';
import 'package:cheflab/features/recipe_detail/data/cooking_assistant_service.dart';
import 'package:cheflab/features/recipe_detail/data/ingredient_swap_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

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

ResponseBody _geminiJsonResponse(Object payload) {
  return ResponseBody.fromString(
    jsonEncode({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': jsonEncode(payload)},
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
}

const _sampleRecipe = Recipe(
  id: 'mealdb_52772',
  title: 'Teriyaki Chicken Casserole',
  description: 'Japanese chicken casserole with ginger and soy sauce.',
  imageUrl: 'https://cdn.example.com/teriyaki.jpg',
  sourceUrl: 'https://example.com/teriyaki',
  sourcePlatform: SourcePlatform.api,
  servings: 4,
  prepTimeMinutes: 15,
  cookTimeMinutes: 25,
  category: 'Almuerzo',
  region: 'Japan',
  ingredients: [
    Ingredient(
      name: 'Chicken breast',
      amount: 2,
      unit: 'cups',
      metricAmount: 400,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Soy sauce',
      amount: 3,
      unit: 'tbsp',
      metricAmount: 45,
      metricUnit: 'ml',
    ),
  ],
  instructions: [
    'Preheat oven to 180 C.',
    'Bake chicken with soy sauce for 25 minutes.',
  ],
  nutrition: NutritionInfo(
    calories: 480,
    proteinG: 38.0,
    carbsG: 32.0,
    fatG: 16.5,
    fiberG: 2.0,
    sugarG: 9.0,
    sodiumMg: 720,
  ),
);

void main() {
  group('GeminiClient (unified BYOK client)', () {
    test('uses single defaultModel constant (gemini-3.5-flash-lite) across all services', () {
      expect(GeminiClient.defaultModel, 'gemini-3.5-flash-lite');

      final expectedUrl =
          'https://generativelanguage.googleapis.com/v1beta/models/${GeminiClient.defaultModel}:generateContent';

      expect(GeminiClient().endpointUrl, expectedUrl);
      expect(CookingAssistantService().endpointUrl, expectedUrl);
      expect(SmartMealPlannerService().endpointUrl, expectedUrl);
      expect(GeminiVisionService().endpointUrl, expectedUrl);
      expect(IngredientSwapService().endpointUrl, expectedUrl);
    });

    test('retries transient 429 and 503 responses with backoff before succeeding', () async {
      var attempts = 0;
      final recordedDelays = <Duration>[];

      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          attempts++;
          if (attempts == 1) {
            return ResponseBody.fromString(
              jsonEncode({'error': {'message': 'Rate limit exceeded'}}),
              429,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          if (attempts == 2) {
            return ResponseBody.fromString(
              jsonEncode({'error': {'message': 'Service temporarily overloaded'}}),
              503,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          return ResponseBody.fromString(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'Respuesta exitosa tras reintentos.'},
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

      final client = GeminiClient(
        dio: dio,
        maxRetries: 2,
        retryDelays: const [
          Duration(milliseconds: 100),
          Duration(milliseconds: 200),
        ],
        delayFn: (delay) async => recordedDelays.add(delay),
      );

      final text = await client.generateText(
        apiKey: 'AIzaSyRetryTestKey',
        parts: const [
          {'text': 'Hola'},
        ],
      );

      expect(attempts, 3);
      expect(recordedDelays, const [
        Duration(milliseconds: 100),
        Duration(milliseconds: 200),
      ]);
      expect(text, 'Respuesta exitosa tras reintentos.');
    });

    test('does not retry non-transient 401/403 authentication errors', () async {
      var attempts = 0;
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          attempts++;
          return ResponseBody.fromString(
            jsonEncode({'error': {'message': 'API key not valid'}}),
            403,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

      final client = GeminiClient(
        dio: dio,
        maxRetries: 2,
        delayFn: (_) async {},
      );

      await expectLater(
        () => client.generateText(
          apiKey: 'bad-key',
          parts: const [
            {'text': 'Hola'},
          ],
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
      expect(attempts, 1);
    });

    test('fails fast when API key is missing and maps exhausted 429 cleanly', () async {
      var attempts = 0;
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          attempts++;
          return ResponseBody.fromString(
            jsonEncode({'error': {'message': 'Quota exceeded'}}),
            429,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

      final client = GeminiClient(
        dio: dio,
        maxRetries: 1,
        delayFn: (_) async {},
      );

      await expectLater(
        () => client.generateContent(
          apiKey: '   ',
          parts: const [
            {'text': 'Hola'},
          ],
        ),
        throwsA(
          isA<RecipeImportException>().having(
            (e) => e.kind,
            'kind',
            RecipeImportErrorKind.missingApiKey,
          ),
        ),
      );
      expect(attempts, 0);

      await expectLater(
        () => client.generateContent(
          apiKey: 'AIzaSyQuotaTest',
          parts: const [
            {'text': 'Hola'},
          ],
        ),
        throwsA(
          isA<RecipeImportException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having(
                (e) => e.kind,
                'kind',
                RecipeImportErrorKind.rateLimited,
              ),
        ),
      );
      expect(attempts, 2);
    });
  });

  group('GeminiClient client-side AI recipe methods (v2.2)', () {
    test('suggestRecipes/generateRecipes builds prompt with query, filters, pantry, excludeTitles and sanitizes/deduplicates results', () async {
      RequestOptions? captured;
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          captured = options;
          return _geminiJsonResponse({
            'recipes': [
              // Already excluded title -> must be dropped!
              {
                'title': 'Ceviche Clásico',
                'description': 'Duplicado excluido.',
                'servings': 2,
                'prepTimeMinutes': 10,
                'cookTimeMinutes': 10,
                'category': 'Almuerzo',
                'ingredients': [
                  {
                    'name': 'Chicharrón',
                    'amount': 1,
                    'unit': 'taza',
                    'metricAmount': 200,
                    'metricUnit': 'g',
                  },
                ],
                'instructions': ['Mezcla todo.'],
                'nutrition': {
                  'calories': 400,
                  'proteinG': 25,
                  'carbsG': 10,
                  'fatG': 28,
                  'fiberG': 2,
                  'sugarG': 2,
                  'sodiumMg': 500,
                },
              },
              {
                'title': '  Ceviche de Chicharrón con Mango  ',
                'description': 'Crujiente y cítrico.',
                'servings': 0, // dirty -> sanitized to 2
                'prepTimeMinutes': -10, // dirty -> clamped to 0
                'cookTimeMinutes': 15,
                'category': 'Almuerzo',
                'dietTags': ['alta_proteina'],
                'ingredients': [
                  {
                    'name': 'Chicharrón crocante',
                    'amount': 2,
                    'unit': 'tazas',
                    'metricAmount': 300,
                    'metricUnit': 'g',
                  },
                ],
                'instructions': ['1. Corta el chicharrón y mezcla con limón y mango.'],
                'nutrition': {
                  'calories': -20, // dirty -> clamped to 0
                  'proteinG': 30,
                  'carbsG': 18,
                  'fatG': 24,
                  'fiberG': 3,
                  'sugarG': 8,
                  'sodiumMg': 480,
                },
              },
              // Duplicate inside same batch -> dropped!
              {
                'title': 'ceviche de chicharron con mango',
                'description': 'Duplicado.',
                'servings': 2,
                'prepTimeMinutes': 10,
                'cookTimeMinutes': 15,
                'category': 'Almuerzo',
                'ingredients': [
                  {
                    'name': 'Chicharrón',
                    'amount': 1,
                    'unit': 'taza',
                    'metricAmount': 200,
                    'metricUnit': 'g',
                  },
                ],
                'instructions': ['Mezcla todo.'],
                'nutrition': {
                  'calories': 400,
                  'proteinG': 25,
                  'carbsG': 10,
                  'fatG': 28,
                  'fiberG': 2,
                  'sugarG': 2,
                  'sodiumMg': 500,
                },
              },
              {
                'title': 'Ceviche de Chicharrón con Aguacate',
                'description': 'Con aguacate cremoso y cilantro.',
                'servings': 2,
                'prepTimeMinutes': 12,
                'cookTimeMinutes': 15,
                'category': 'Almuerzo',
                'ingredients': [
                  {
                    'name': 'Aguacate',
                    'amount': 1,
                    'unit': 'unidad',
                    'metricAmount': 150,
                    'metricUnit': 'g',
                  },
                ],
                'instructions': ['Mezcla chicharrón con aguacate y limón.'],
                'nutrition': {
                  'calories': 460,
                  'proteinG': 28,
                  'carbsG': 14,
                  'fatG': 32,
                  'fiberG': 6,
                  'sugarG': 2,
                  'sodiumMg': 420,
                },
              },
            ],
          });
        });

      final client = GeminiClient(
        dio: dio,
        clock: () => DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );

      final recipes = await client.generateRecipes(
        apiKey: 'AIzaSyClientSuggestKey',
        query: 'ceviche de chicharrón',
        category: 'Almuerzo',
        dietTags: const {'alta_proteina'},
        pantryIngredients: const ['limón', 'aguacate'],
        excludeTitles: const ['Ceviche Clásico'],
        count: 5,
        lang: 'es',
      );

      expect(
        captured!.uri.toString(),
        contains('${GeminiClient.defaultModel}:generateContent'),
      );
      expect(captured!.uri.toString(), isNot(contains('onrender.com')));
      expect(captured!.headers['x-goog-api-key'], 'AIzaSyClientSuggestKey');

      final prompt =
          (((captured!.data as Map)['contents'] as List).first as Map)['parts'][0]
              ['text'] as String;
      expect(prompt, contains('ceviche de chicharrón'));
      expect(prompt, contains('alta_proteina'));
      expect(prompt, contains('limón, aguacate'));
      expect(prompt, contains('Ceviche Clásico'));

      expect(recipes, hasLength(2));
      expect(recipes[0].title, 'Ceviche de Chicharrón con Mango');
      expect(recipes[0].servings, 2);
      expect(recipes[0].prepTimeMinutes, 0);
      expect(recipes[0].nutrition.calories, 0);
      expect(recipes[0].nutritionEstimatedByAi, isTrue);
      expect(
        recipes[0].instructions.first,
        'Corta el chicharrón y mezcla con limón y mango.',
      );
      expect(recipes[1].title, 'Ceviche de Chicharrón con Aguacate');
    });

    test('generateRecipe handles valid recipes and rejects non-recipe queries cleanly', () async {
      final dioOk = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          return _geminiJsonResponse({
            'isRecipe': true,
            'title': 'Ajiaco Santafereño',
            'description': 'Sopa colombiana clásica.',
            'servings': 4,
            'prepTimeMinutes': 20,
            'cookTimeMinutes': 45,
            'category': 'Almuerzo',
            'ingredients': [
              {
                'name': 'Papa criolla',
                'amount': 2,
                'unit': 'tazas',
                'metricAmount': 350,
                'metricUnit': 'g',
              },
            ],
            'instructions': ['Cocina las papas con pollo y guascas.'],
            'nutrition': {
              'calories': 440,
              'proteinG': 30,
              'carbsG': 48,
              'fatG': 12,
              'fiberG': 6,
              'sugarG': 3,
              'sodiumMg': 520,
            },
          });
        });

      final recipe = await GeminiClient(dio: dioOk).generateRecipe(
        apiKey: 'AIzaSyGenKey',
        query: 'ajiaco',
        pantryIngredients: const ['pollo'],
        lang: 'es',
      );
      expect(recipe.title, 'Ajiaco Santafereño');
      expect(recipe.nutritionEstimatedByAi, isTrue);

      final dioNotRecipe = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          return _geminiJsonResponse({
            'isRecipe': false,
            'reason': 'No corresponde a un plato comestible.',
          });
        });
      await expectLater(
        () => GeminiClient(dio: dioNotRecipe).generateRecipe(
          apiKey: 'AIzaSyGenKey',
          query: 'asdfghjkl',
        ),
        throwsA(
          isA<RecipeImportException>()
              .having((e) => e.kind, 'kind', RecipeImportErrorKind.noRecipeFound)
              .having((e) => e.message, 'message', contains('comestible')),
        ),
      );
    });

    test('adaptRecipe parses feasible and infeasible diet adaptations directly via GeminiClient', () async {
      final dioFeasible = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          return _geminiJsonResponse({
            'feasible': true,
            'message': 'Adaptación lista.',
            'adaptationNote': 'Se reemplazó el pollo por tofu firme marinado.',
            'adaptedRecipe': {
              'title': 'Cazuela Vegana de Tofu Teriyaki',
              'description': 'Versión vegetal alta en sabor.',
              'servings': 4,
              'prepTimeMinutes': 15,
              'cookTimeMinutes': 20,
              'category': 'Almuerzo',
              'dietTags': ['vegana'],
              'ingredients': [
                {
                  'name': 'Tofu firme',
                  'amount': 2,
                  'unit': 'tazas',
                  'metricAmount': 400,
                  'metricUnit': 'g',
                },
              ],
              'instructions': ['Hornea el tofu con salsa teriyaki 20 minutos.'],
              'nutrition': {
                'calories': 360,
                'proteinG': 24,
                'carbsG': 30,
                'fatG': 14,
                'fiberG': 5,
                'sugarG': 6,
                'sodiumMg': 540,
              },
            },
          });
        });

      final feasible = await GeminiClient(dio: dioFeasible).adaptRecipe(
        apiKey: 'AIzaSyAdaptKey',
        recipe: _sampleRecipe,
        targetDiet: DietTag.vegana,
        lang: 'es',
      );
      expect(feasible.feasible, isTrue);
      expect(feasible.adaptedRecipe, isNotNull);
      expect(feasible.adaptedRecipe!.id, 'mealdb_52772_adapt_vegana');
      expect(feasible.adaptedRecipe!.dietTags, contains('vegana'));
      expect(feasible.adaptedRecipe!.imageUrl, _sampleRecipe.imageUrl);
      expect(feasible.adaptedRecipe!.nutritionEstimatedByAi, isTrue);

      final dioInfeasible = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          return _geminiJsonResponse({
            'feasible': false,
            'message': 'No recomendamos adaptarla a Keto.',
            'adaptationNote': null,
            'adaptedRecipe': null,
          });
        });

      final infeasible = await GeminiClient(dio: dioInfeasible).adaptRecipe(
        apiKey: 'AIzaSyAdaptKey',
        recipe: _sampleRecipe,
        targetDiet: DietTag.keto,
        lang: 'es',
      );
      expect(infeasible.feasible, isFalse);
      expect(infeasible.adaptedRecipe, isNull);
      expect(infeasible.message, contains('Keto'));
    });

    test('translateRecipe translates ES/EN text while strictly preserving quantities, units, and nutrition macros', () async {
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          return _geminiJsonResponse({
            'title': 'Cazuela de Pollo Teriyaki',
            'description': 'Pollo japonés horneado con jengibre y salsa de soya.',
            'category': 'Almuerzo',
            'ingredientNames': ['Pechuga de pollo', 'Salsa de soya'],
            'instructions': [
              'Precalienta el horno a 180 °C.',
              'Hornea el pollo con salsa de soya durante 25 minutos.',
            ],
          });
        });

      final translated = await GeminiClient(dio: dio).translateRecipe(
        apiKey: 'AIzaSyTranslateKey',
        recipe: _sampleRecipe,
        targetLang: 'es',
      );

      expect(translated.id, _sampleRecipe.id);
      expect(translated.title, 'Cazuela de Pollo Teriyaki');
      expect(translated.ingredients[0].name, 'Pechuga de pollo');
      // Quantities, units, and nutrition macros remain 100% intact!
      expect(translated.ingredients[0].amount, 2);
      expect(translated.ingredients[0].unit, 'cups');
      expect(translated.ingredients[0].metricAmount, 400);
      expect(translated.ingredients[0].metricUnit, 'g');
      expect(translated.ingredients[1].name, 'Salsa de soya');
      expect(translated.ingredients[1].metricAmount, 45);
      expect(translated.nutrition.calories, 480);
      expect(translated.nutrition.proteinG, 38.0);
      expect(translated.instructions.first, 'Precalienta el horno a 180 °C.');
    });
  });
}
