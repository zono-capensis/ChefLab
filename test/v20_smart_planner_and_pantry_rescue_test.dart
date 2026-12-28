import 'dart:convert';
import 'dart:typed_data';

import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/services/secure_storage_service.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/importer/data/recipe_import_service.dart';
import 'package:cheflab/features/importer/importer_providers.dart';
import 'package:cheflab/features/meal_planner/data/smart_meal_planner_service.dart';
import 'package:cheflab/features/meal_planner/meal_planner_screen.dart';
import 'package:cheflab/features/pantry/pantry_rescue_service.dart';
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

class _FixedSearchRepo implements RecipeSearchRepository {
  const _FixedSearchRepo(this.recipes);

  final List<Recipe> recipes;

  @override
  Future<Recipe?> getRecipeById(String id) async {
    for (final r in recipes) {
      if (r.id == id) return r;
    }
    return null;
  }

  @override
  Future<List<Recipe>> getRandomRecipes({int limit = 10}) async => recipes;

  @override
  Future<List<Recipe>> searchRecipes({
    String? query,
    String? category,
    Set<String>? dietTags,
    List<String>? pantryIngredients,
    int page = 1,
  }) async => recipes;
}

class _FakePantrySuggestService extends RecipeImportService {
  List<String> lastPantryIngredients = const [];
  int callCount = 0;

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
    lastPantryIngredients = List<String>.from(pantryIngredients);
    return List<Recipe>.generate(
      5,
      (i) => Recipe(
        id: 'ai_pantry_${i + 1}',
        title: 'Receta Despensa IA ${i + 1}',
        description: 'Aprovecha los ingredientes que tienes en casa.',
        imageUrl: '',
        sourceUrl: '',
        sourcePlatform: SourcePlatform.api,
        servings: 2,
        prepTimeMinutes: 10,
        cookTimeMinutes: 15,
        category: 'Almuerzo',
        ingredients: const [
          Ingredient(
            name: 'Pollo',
            amount: 1,
            unit: 'taza',
            metricAmount: 200,
            metricUnit: 'g',
          ),
        ],
        instructions: const ['Saltea el pollo con arroz y tomate 12 minutos.'],
        nutrition: const NutritionInfo(
          calories: 380,
          proteinG: 32,
          carbsG: 34,
          fatG: 10,
          fiberG: 4,
          sugarG: 3,
          sodiumMg: 360,
        ),
        nutritionEstimatedByAi: true,
      ),
    );
  }
}

class _FakeSmartPlannerService extends SmartMealPlannerService {
  _FakeSmartPlannerService(this.draftToReturn);

  final SmartWeeklyPlanDraft draftToReturn;
  SmartMealPlanPreferences? lastPrefs;
  List<String> lastPantry = const [];

  @override
  Future<SmartWeeklyPlanDraft> generateWeeklyPlan({
    required String? apiKey,
    required SmartMealPlanPreferences preferences,
    required List<Recipe> savedRecipes,
    required List<String> pantryItems,
    String lang = 'es',
  }) async {
    lastPrefs = preferences;
    lastPantry = List<String>.from(pantryItems);
    return draftToReturn;
  }
}

const _recipeFullMatch = Recipe(
  id: 'rescue_full',
  title: 'Arroz con Pollo Casero',
  description: '100% con ingredientes de tu despensa.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 2,
  prepTimeMinutes: 10,
  cookTimeMinutes: 20,
  category: 'Almuerzo',
  ingredients: [
    Ingredient(
      name: 'Pechuga de pollo',
      amount: 1,
      unit: 'taza',
      metricAmount: 200,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Arroz blanco',
      amount: 1,
      unit: 'taza',
      metricAmount: 180,
      metricUnit: 'g',
    ),
  ],
  instructions: ['Cocina el arroz con el pollo.'],
  nutrition: NutritionInfo(
    calories: 430,
    proteinG: 34,
    carbsG: 46,
    fatG: 10,
    fiberG: 2,
    sugarG: 1,
    sodiumMg: 350,
  ),
);

const _recipeHalfMatch = Recipe(
  id: 'rescue_half',
  title: 'Bowl de Pollo y Aguacate',
  description: 'Solo falta el aguacate.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 2,
  prepTimeMinutes: 10,
  cookTimeMinutes: 15,
  category: 'Cena',
  ingredients: [
    Ingredient(
      name: 'Pollo',
      amount: 1,
      unit: 'taza',
      metricAmount: 180,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Aguacate',
      amount: 1,
      unit: 'unidad',
      metricAmount: 150,
      metricUnit: 'g',
    ),
  ],
  instructions: ['Arma el bowl con pollo y aguacate.'],
  nutrition: NutritionInfo(
    calories: 410,
    proteinG: 30,
    carbsG: 18,
    fatG: 24,
    fiberG: 7,
    sugarG: 2,
    sodiumMg: 290,
  ),
);

const _recipeZeroMatch = Recipe(
  id: 'rescue_zero',
  title: 'Salmón con Espárragos',
  description: 'Ningún ingrediente coincide.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 2,
  prepTimeMinutes: 10,
  cookTimeMinutes: 15,
  category: 'Cena',
  ingredients: [
    Ingredient(
      name: 'Salmón fresco',
      amount: 2,
      unit: 'filetes',
      metricAmount: 300,
      metricUnit: 'g',
    ),
  ],
  instructions: ['Hornea el salmón 15 minutos.'],
  nutrition: NutritionInfo(
    calories: 460,
    proteinG: 38,
    carbsG: 4,
    fatG: 30,
    fiberG: 2,
    sugarG: 1,
    sodiumMg: 210,
  ),
);

void main() {
  group('Pantry Rescue ranking (unit)', () {
    test(
      'ranks local recipes by highest pantry percentage, reports missing ingredients, and excludes 0-match recipes',
      () {
        final matches = rankRecipesForPantryRescue(
          recipes: [_recipeZeroMatch, _recipeHalfMatch, _recipeFullMatch],
          pantryItems: const ['pollo', 'arroz'],
        );

        expect(matches, hasLength(2));
        expect(matches[0].recipe.id, 'rescue_full');
        expect(matches[0].matchPercentage, 100);
        expect(matches[0].hasEverything, isTrue);
        expect(matches[0].missingCount, 0);

        expect(matches[1].recipe.id, 'rescue_half');
        expect(matches[1].matchPercentage, 50);
        expect(matches[1].hasEverything, isFalse);
        expect(matches[1].missingCount, 1);
        expect(matches[1].missingIngredients, ['Aguacate']);
      },
    );

    test('buildPantryRescueQuery builds localized ES and EN prompts', () {
      expect(
        buildPantryRescueQuery(const ['pollo', 'arroz'], lang: 'es'),
        'recetas aprovechando Pollo, Arroz',
      );
      expect(
        buildPantryRescueQuery(const ['pollo', 'arroz'], lang: 'en'),
        'recipes using Pollo, Arroz',
      );
    });
  });

  group('SmartMealPlannerService (unit)', () {
    test(
      'makes a single client-side BYOK Gemini call, mixes saved + sanitized new recipes, and rejects missing API key',
      () async {
        var requestCount = 0;
        RequestOptions? captured;

        final geminiPayload = {
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'plan': [
                        {
                          'dayOfWeek': DateTime.monday,
                          'slot': 'lunch',
                          'savedRecipeId': _recipeFullMatch.id,
                          'newRecipe': null,
                        },
                        {
                          'dayOfWeek': DateTime.monday,
                          'slot': 'dinner',
                          'savedRecipeId': null,
                          'newRecipe': {
                            'title': '  Sopa Rápida de Verduras  ',
                            'description': 'Cena ligera de despensa.',
                            'servings': 0, // dirty -> sanitized to 2
                            'prepTimeMinutes': -5, // dirty -> sanitized to 0
                            'cookTimeMinutes': 15,
                            'category': 'Cena',
                            'dietTags': ['vegetariana'],
                            'ingredients': [
                              {
                                'name': 'Tomate',
                                'amount': 2,
                                'unit': 'unidades',
                                'metricAmount': 200,
                                'metricUnit': 'g',
                              },
                            ],
                            'instructions': [
                              '1. Cocina los tomates en caldo 15 minutos.',
                            ],
                            'nutrition': {
                              'calories': -50, // dirty -> clamped to 0
                              'proteinG': 6,
                              'carbsG': 18,
                              'fatG': 3,
                              'fiberG': 4,
                              'sugarG': 6,
                              'sodiumMg': 280,
                            },
                          },
                        },
                      ],
                    }),
                  },
                ],
              },
            },
          ],
        };

        final dio = Dio()
          ..httpClientAdapter = _StubAdapter((options) async {
            requestCount++;
            captured = options;
            return ResponseBody.fromString(
              jsonEncode(geminiPayload),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          });

        final service = SmartMealPlannerService(
          dio: dio,
          clock: () => DateTime(2026, 12, 27, 12, 0),
        );

        // Pre-flight check: empty API key fails before network.
        await expectLater(
          () => service.generateWeeklyPlan(
            apiKey: '',
            preferences: const SmartMealPlanPreferences(
              selectedDays: {DateTime.monday},
              selectedSlots: {MealSlot.lunch, MealSlot.dinner},
            ),
            savedRecipes: const [_recipeFullMatch],
            pantryItems: const ['pollo', 'tomate'],
          ),
          throwsA(
            isA<RecipeImportException>().having(
              (e) => e.kind,
              'kind',
              RecipeImportErrorKind.missingApiKey,
            ),
          ),
        );
        expect(requestCount, 0);

        // Real BYOK call: exactly 1 POST directly to Gemini API.
        final draft = await service.generateWeeklyPlan(
          apiKey: 'AIzaSySmartPlannerKey',
          preferences: const SmartMealPlanPreferences(
            selectedDays: {DateTime.monday},
            selectedSlots: {MealSlot.lunch, MealSlot.dinner},
            dietTags: {'alta_proteina'},
            prioritizePantry: true,
            mixSavedRecipes: true,
          ),
          savedRecipes: const [_recipeFullMatch],
          pantryItems: const ['pollo', 'tomate'],
          lang: 'es',
        );

        expect(requestCount, 1);
        expect(
          captured!.uri.toString(),
          startsWith('https://generativelanguage.googleapis.com/v1beta/models/'),
        );
        expect(captured!.headers['x-goog-api-key'], 'AIzaSySmartPlannerKey');

        final promptText =
            (((captured!.data as Map)['contents'] as List).first
                    as Map)['parts'][0]['text']
                as String;
        expect(promptText, contains('pollo, tomate'));
        expect(promptText, contains(_recipeFullMatch.id));

        expect(draft.items, hasLength(2));
        expect(draft.items[0].slot, MealSlot.lunch);
        expect(draft.items[0].isFromSavedLibrary, isTrue);
        expect(draft.items[0].recipe.id, _recipeFullMatch.id);

        expect(draft.items[1].slot, MealSlot.dinner);
        expect(draft.items[1].isFromSavedLibrary, isFalse);
        expect(draft.items[1].recipe.title, 'Sopa Rápida de Verduras');
        // Verified RecipeValidator.sanitize ran on the new AI recipe:
        expect(draft.items[1].recipe.servings, 2);
        expect(draft.items[1].recipe.prepTimeMinutes, 0);
        expect(draft.items[1].recipe.nutrition.calories, 0);
        expect(draft.items[1].recipe.nutritionEstimatedByAi, isTrue);
        expect(
          draft.items[1].recipe.instructions.first,
          'Cocina los tomates en caldo 15 minutos.',
        );
      },
    );
  });

  testWidgets(
    'PantryScreen opens Pantry Rescue sheet with local % matches and generates 5 BYOK AI pantry recipes',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'chefia_locale_code_v1': 'es',
        'chefia_pantry_items_v1': ['pollo', 'arroz'],
        'chefia_custom_recipes_v1': [
          jsonEncode(_recipeFullMatch.toJson()),
          jsonEncode(_recipeHalfMatch.toJson()),
        ],
      });
      final prefs = await SharedPreferences.getInstance();
      final fakeSuggest = _FakePantrySuggestService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(
              InMemorySecureKeyStorage(initialKey: 'AIzaSyPantryRescueTest'),
            ),
            recipeSearchRepositoryProvider.overrideWithValue(
              const _FixedSearchRepo([]),
            ),
            recipeImportServiceProvider.overrideWithValue(fakeSuggest),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Navigate to Mi despensa tab.
      await tester.tap(find.byIcon(Icons.kitchen_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Tap "¿Qué puedo cocinar con esto?".
      final rescueBtn = find.byKey(const Key('pantry_cook_with_this_btn'));
      expect(rescueBtn, findsOneWidget);
      await tester.tap(rescueBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('pantry_rescue_sheet')), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);

      // Tap BYOK AI button to fetch 5 pantry recipes.
      final aiBtn = find.byKey(const Key('pantry_rescue_ai_btn'));
      await Scrollable.ensureVisible(
        tester.element(aiBtn),
        alignment: 0.4,
      );
      await tester.pump();
      await tester.tap(aiBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(fakeSuggest.callCount, 1);
      expect(fakeSuggest.lastPantryIngredients, containsAll(['pollo', 'arroz']));
      expect(find.text('Receta Despensa IA 1'), findsOneWidget);
      expect(find.text('Receta Despensa IA 5'), findsOneWidget);
    },
  );

  testWidgets(
    'MealPlannerScreen opens AI Weekly Plan preferences, previews saved+new recipes, and applies plan',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'chefia_locale_code_v1': 'es',
        'chefia_pantry_items_v1': ['pollo', 'arroz'],
        'chefia_custom_recipes_v1': [
          jsonEncode(_recipeFullMatch.toJson()),
        ],
      });
      final prefs = await SharedPreferences.getInstance();

      final aiDinner = Recipe(
        id: 'ai_week_dinner_1',
        title: 'Crema Casera de Tomate IA',
        description: 'Generada para el menú semanal.',
        imageUrl: '',
        sourceUrl: '',
        sourcePlatform: SourcePlatform.api,
        servings: 2,
        prepTimeMinutes: 10,
        cookTimeMinutes: 15,
        category: 'Cena',
        ingredients: const [
          Ingredient(
            name: 'Tomate',
            amount: 3,
            unit: 'unidades',
            metricAmount: 250,
            metricUnit: 'g',
          ),
        ],
        instructions: const ['Cocina los tomates y licúa.'],
        nutrition: const NutritionInfo(
          calories: 240,
          proteinG: 8,
          carbsG: 28,
          fatG: 9,
          fiberG: 5,
          sugarG: 8,
          sodiumMg: 310,
        ),
        nutritionEstimatedByAi: true,
      );

      final fakePlanner = _FakeSmartPlannerService(
        SmartWeeklyPlanDraft(
          items: [
            const GeneratedMealSlotDraft(
              dayOfWeek: DateTime.monday,
              slot: MealSlot.lunch,
              recipe: _recipeFullMatch,
              isFromSavedLibrary: true,
            ),
            GeneratedMealSlotDraft(
              dayOfWeek: DateTime.monday,
              slot: MealSlot.dinner,
              recipe: aiDinner,
              isFromSavedLibrary: false,
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(
              InMemorySecureKeyStorage(initialKey: 'AIzaSyWeeklyPlanTest'),
            ),
            recipeSearchRepositoryProvider.overrideWithValue(
              const _FixedSearchRepo([]),
            ),
            smartMealPlannerServiceProvider.overrideWithValue(fakePlanner),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Navigate to Mis recetas -> Plan semanal.
      await tester.tap(find.text('Mis recetas'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const Key('saved_open_meal_planner_chip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(MealPlannerScreen), findsOneWidget);

      // Tap "Generar semana con IA".
      final aiWeekBtn = find.byKey(const Key('meal_planner_ai_week_btn'));
      expect(aiWeekBtn, findsOneWidget);
      await tester.tap(aiWeekBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('ai_weekly_plan_dialog')), findsOneWidget);

      // Confirm generation.
      await tester.tap(find.byKey(const Key('ai_weekly_plan_confirm_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(fakePlanner.lastPrefs, isNotNull);
      expect(fakePlanner.lastPantry, containsAll(['pollo', 'arroz']));

      // Preview sheet displays both Saved and New AI badges.
      expect(
        find.byKey(const Key('ai_weekly_plan_preview_sheet')),
        findsOneWidget,
      );
      expect(find.text('Arroz con Pollo Casero'), findsOneWidget);
      expect(find.text('Crema Casera de Tomate IA'), findsOneWidget);
      expect(find.text('Guardada'), findsOneWidget);
      expect(find.text('Nueva IA'), findsOneWidget);

      // Apply & replace current week.
      await tester.tap(find.byKey(const Key('ai_weekly_plan_replace_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Both meals are now rendered inside MealPlannerScreen for Monday.
      expect(find.text('Arroz con Pollo Casero'), findsOneWidget);
      expect(find.text('Crema Casera de Tomate IA'), findsOneWidget);
    },
  );
}
