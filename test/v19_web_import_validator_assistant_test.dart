import 'dart:convert';
import 'dart:typed_data';

import 'package:cheflab/core/l10n/l10n_extension.dart';
import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/utils/recipe_validator.dart';
import 'package:cheflab/features/importer/data/recipe_import_service.dart';
import 'package:cheflab/features/recipe_detail/cooking_mode_screen.dart';
import 'package:cheflab/features/recipe_detail/data/cooking_assistant_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

class _FakeAssistantService extends CookingAssistantService {
  String? lastQuestion;
  int? lastStepIndex;
  String? lastApiKey;

  @override
  Future<String> askQuestion({
    required String? apiKey,
    required Recipe recipe,
    required int currentStepIndex,
    required String question,
    String lang = 'es',
  }) async {
    lastApiKey = apiKey;
    lastStepIndex = currentStepIndex;
    lastQuestion = question;
    return 'Puedes sustituir la crema de leche por yogur griego natural en la misma proporción.';
  }
}

const _demoCookRecipe = Recipe(
  id: 'cook_assist_demo',
  title: 'Crema de Ahuyama',
  description: 'Crema suave y reconfortante.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 4,
  prepTimeMinutes: 10,
  cookTimeMinutes: 25,
  category: 'Almuerzos',
  ingredients: [
    Ingredient(
      name: 'Ahuyama en cubos',
      amount: 3,
      unit: 'tazas',
      metricAmount: 500,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Crema de leche',
      amount: 0.5,
      unit: 'taza',
      metricAmount: 120,
      metricUnit: 'ml',
    ),
  ],
  instructions: [
    'Sofríe la cebolla y el ajo 3 minutos hasta transparentar.',
    'Agrega la ahuyama y el caldo, cocina 20 minutos y licúa con la crema de leche.',
  ],
  nutrition: NutritionInfo(
    calories: 260,
    proteinG: 6,
    carbsG: 32,
    fatG: 12,
    fiberG: 5,
    sugarG: 8,
    sodiumMg: 380,
  ),
  nutritionEstimatedByAi: true,
);

void main() {
  group('RecipeValidator.sanitize (unit)', () {
    test(
      'sanitizes invalid servings, negative/excessive times, duplicate/empty ingredients, numbered steps, and negative nutrition',
      () {
        const dirty = Recipe(
          id: '  ai_dirty_01  ',
          title: '  Bandeja   Paisa  ',
          description: '   ',
          imageUrl: '',
          sourceUrl: '',
          sourcePlatform: SourcePlatform.api,
          servings: 0,
          prepTimeMinutes: -15,
          cookTimeMinutes: 9999,
          category: 'Almuerzo',
          dietTags: ['alta_proteina', 'invalid_diet_xyz', 'ALTA_PROTEINA'],
          ingredients: [
            Ingredient(
              name: '   ',
              amount: 1,
              unit: 'taza',
              metricAmount: 100,
              metricUnit: 'g',
            ),
            Ingredient(
              name: 'Fríjoles cargamanto',
              amount: -2,
              unit: '  ',
              metricAmount: -50,
              metricUnit: 'invalid',
            ),
            Ingredient(
              name: 'Fríjoles cargamanto',
              amount: 1,
              unit: 'al gusto',
              metricAmount: 250,
              metricUnit: 'g',
            ),
            Ingredient(
              name: 'Arroz blanco',
              amount: 1,
              unit: 'taza',
              metricAmount: 200,
              metricUnit: 'g',
            ),
          ],
          instructions: [
            '   ',
            '1. Remoja los fríjoles toda la noche.',
            'Paso 2: Cocina los fríjoles con plátano verde.',
            'Cocina los fríjoles con plátano verde.',
          ],
          nutrition: NutritionInfo(
            calories: -120,
            proteinG: double.nan,
            carbsG: -10,
            fatG: 24.5,
            fiberG: double.infinity,
            sugarG: -1,
            sodiumMg: -400,
          ),
        );

        final clean = RecipeValidator.sanitize(
          dirty,
          markNutritionEstimatedByAi: true,
        );

        expect(clean.id, 'ai_dirty_01');
        expect(clean.title, 'Bandeja Paisa');
        expect(clean.description, isNotEmpty);
        expect(clean.servings, RecipeValidator.defaultServings);
        expect(clean.prepTimeMinutes, 0);
        expect(clean.cookTimeMinutes, RecipeValidator.maxCookMinutes);
        expect(clean.dietTags, ['alta_proteina']);
        // Empty ingredient dropped & duplicate frijoles merged keeping richer metricAmount=250g!
        expect(clean.ingredients, hasLength(2));
        expect(clean.ingredients.first.name, 'Fríjoles cargamanto');
        expect(clean.ingredients.first.metricAmount, 250.0);
        expect(clean.ingredients.first.metricUnit, 'g');
        // Leading numbering stripped and consecutive duplicate step removed.
        expect(clean.instructions, [
          'Remoja los fríjoles toda la noche.',
          'Cocina los fríjoles con plátano verde.',
        ]);
        // Nutrition clamped non-negative and flagged as AI-estimated.
        expect(clean.nutrition.calories, 0);
        expect(clean.nutrition.proteinG, 0.0);
        expect(clean.nutrition.carbsG, 0.0);
        expect(clean.nutrition.fatG, 24.5);
        expect(clean.nutrition.fiberG, 0.0);
        expect(clean.nutrition.sodiumMg, 0);
        expect(clean.nutritionEstimatedByAi, isTrue);
      },
    );

    test('throws RecipeValidationException when title, ingredients, or steps are empty', () {
      expect(
        () => RecipeValidator.sanitize(
          _demoCookRecipe.copyWith(title: '   '),
        ),
        throwsA(isA<RecipeValidationException>()),
      );
      expect(
        () => RecipeValidator.sanitize(
          _demoCookRecipe.copyWith(ingredients: const []),
        ),
        throwsA(isA<RecipeValidationException>()),
      );
      expect(
        () => RecipeValidator.sanitize(
          _demoCookRecipe.copyWith(instructions: const ['   ']),
        ),
        throwsA(isA<RecipeValidationException>()),
      );
    });
  });

  group('SourcePlatform.detectFromUrl for web/blogs & SSRF safety (unit)', () {
    test('detects video platforms and public web/blogs while blocking credentials and private URLs', () {
      expect(
        SourcePlatform.detectFromUrl('https://www.youtube.com/watch?v=123'),
        SourcePlatform.youtube,
      );
      expect(
        SourcePlatform.detectFromUrl('https://cocinacasera.com/receta-arepas'),
        SourcePlatform.web,
      );
      expect(
        SourcePlatform.detectFromUrl('http://youtube.com:80@example.org/x'),
        isNull,
      );
      expect(SourcePlatform.detectFromUrl('http://localhost:8000/r'), isNull);
      expect(SourcePlatform.detectFromUrl('file:///etc/passwd'), isNull);
    });
  });

  group('CookingAssistantService (unit)', () {
    test(
      'sends recipe + active step context directly to Gemini REST API with BYOK header',
      () async {
        RequestOptions? captured;
        final dio = Dio();
        dio.httpClientAdapter = _StubAdapter((options) async {
          captured = options;
          return ResponseBody.fromString(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text':
                            'Sabrás que está lista cuando la ahuyama se pinche fácil con un tenedor.',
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

        final service = CookingAssistantService(dio: dio);
        final reply = await service.askQuestion(
          apiKey: 'AIzaSyClientAssistantKey999',
          recipe: _demoCookRecipe,
          currentStepIndex: 1,
          question: '¿Cómo sé si ya está listo?',
          lang: 'es',
        );

        expect(reply, contains('ahuyama'));
        expect(
          captured?.uri.toString(),
          startsWith('https://generativelanguage.googleapis.com/v1beta/models/'),
        );
        expect(
          captured?.headers['x-goog-api-key'],
          'AIzaSyClientAssistantKey999',
        );
        final bodyJson = jsonEncode(captured?.data);
        expect(bodyJson, contains('Crema de Ahuyama'));
        expect(bodyJson, contains('Paso actual (2 de 2)'));
        expect(bodyJson, contains('Ahuyama en cubos'));
      },
    );

    test('fails fast with missingApiKey when no BYOK key is set', () async {
      final service = CookingAssistantService();
      await expectLater(
        () => service.askQuestion(
          apiKey: null,
          recipe: _demoCookRecipe,
          currentStepIndex: 0,
          question: '¿Cómo sustituyo la crema?',
        ),
        throwsA(
          isA<RecipeImportException>().having(
            (e) => e.kind,
            'kind',
            RecipeImportErrorKind.missingApiKey,
          ),
        ),
      );
    });
  });

  group('CookModeScreen contextual assistant sheet (widget)', () {
    testWidgets(
      'shows no-key card with direct Settings action when Gemini API key is missing',
      (WidgetTester tester) async {
        var openedSettings = false;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: CookModeScreen(
              recipe: _demoCookRecipe,
              targetServings: 4,
              activeUnit: MeasurementUnit.metric,
              initialCompletedSteps: const {},
              apiKeyProvider: () => null,
              onOpenSettings: () => openedSettings = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('cook_mode_assistant_btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('assistant_no_key_card')), findsOneWidget);
        await tester.tap(find.byKey(const Key('assistant_go_settings_btn')));
        await tester.pumpAndSettle();
        expect(openedSettings, isTrue);
      },
    );

    testWidgets(
      'displays 4 quick chips and answers contextual questions directly via BYOK assistant',
      (WidgetTester tester) async {
        final fakeAssistant = _FakeAssistantService();
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: CookModeScreen(
              recipe: _demoCookRecipe,
              targetServings: 4,
              activeUnit: MeasurementUnit.metric,
              initialCompletedSteps: const {},
              assistantService: fakeAssistant,
              apiKeyProvider: () => 'AIzaSyCookModeTestKey',
              languageCode: 'es',
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('cook_mode_assistant_btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('assistant_chip_substitute')), findsOneWidget);
        expect(find.byKey(const Key('assistant_chip_technique')), findsOneWidget);
        expect(find.byKey(const Key('assistant_chip_done')), findsOneWidget);
        expect(find.byKey(const Key('assistant_chip_texture')), findsOneWidget);

        await tester.tap(find.byKey(const Key('assistant_chip_substitute')));
        await tester.pumpAndSettle();

        expect(fakeAssistant.lastApiKey, 'AIzaSyCookModeTestKey');
        expect(fakeAssistant.lastStepIndex, 0);
        expect(fakeAssistant.lastQuestion, '¿Cómo sustituyo un ingrediente?');
        expect(
          find.textContaining('yogur griego natural'),
          findsOneWidget,
        );
      },
    );
  });
}
