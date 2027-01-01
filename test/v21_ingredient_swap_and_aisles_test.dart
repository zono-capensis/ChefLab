import 'dart:convert';
import 'dart:typed_data';

import 'package:cheflab/core/l10n/l10n_extension.dart';
import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/providers/recipes_provider.dart';
import 'package:cheflab/core/services/gemini_client.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/services/secure_storage_service.dart';
import 'package:cheflab/core/utils/shopping_aisle_classifier.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/importer/data/recipe_import_service.dart';
import 'package:cheflab/features/recipe_detail/data/ingredient_swap_service.dart';
import 'package:cheflab/features/recipe_detail/recipe_detail_screen.dart';
import 'package:cheflab/features/settings/settings_screen.dart';
import 'package:cheflab/features/shopping_list/shopping_list_provider.dart';
import 'package:cheflab/features/shopping_list/shopping_list_screen.dart';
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

class _FakeSwapService extends IngredientSwapService {
  _FakeSwapService(this.resultToReturn);

  final IngredientSwapResult resultToReturn;
  List<IngredientSwapPair> lastSwaps = const [];
  String? lastApiKey;

  @override
  Future<IngredientSwapResult> adaptByIngredientSwap({
    required String? apiKey,
    required Recipe recipe,
    required List<IngredientSwapPair> swaps,
    String lang = 'es',
  }) async {
    lastApiKey = apiKey;
    lastSwaps = List<IngredientSwapPair>.from(swaps);
    return resultToReturn;
  }
}

const _beefMushroomPasta = Recipe(
  id: 'pasta_res_champinones',
  title: 'Pasta con Carne de Res y Champiñones',
  description: 'Pasta cremosa salteada con carne de res y champiñones.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 2,
  prepTimeMinutes: 10,
  cookTimeMinutes: 20,
  category: 'Almuerzo',
  ingredients: [
    Ingredient(
      name: 'Carne de res en tiras',
      amount: 1,
      unit: 'taza',
      metricAmount: 250,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Champiñones frescos',
      amount: 1,
      unit: 'taza',
      metricAmount: 150,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Pasta penne',
      amount: 2,
      unit: 'tazas',
      metricAmount: 200,
      metricUnit: 'g',
    ),
  ],
  instructions: [
    'Sella la carne de res a fuego alto 4 minutos.',
    'Agrega los champiñones y cocina 5 minutos antes de mezclar con la pasta.',
  ],
  nutrition: NutritionInfo(
    calories: 540,
    proteinG: 34,
    carbsG: 52,
    fatG: 20,
    fiberG: 4,
    sugarG: 4,
    sodiumMg: 510,
  ),
);

const _porkMushroomPasta = Recipe(
  id: 'swap_pasta_res_champinones_1700000000000',
  title: 'Pasta con Champiñones y Cerdo',
  description: 'Versión adaptada con lomo de cerdo bien cocido y champiñones.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 2,
  prepTimeMinutes: 12,
  cookTimeMinutes: 25,
  category: 'Almuerzo',
  ingredients: [
    Ingredient(
      name: 'Lomo de cerdo en tiras',
      amount: 1,
      unit: 'taza',
      metricAmount: 250,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Champiñones frescos',
      amount: 1,
      unit: 'taza',
      metricAmount: 150,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Pasta penne',
      amount: 2,
      unit: 'tazas',
      metricAmount: 200,
      metricUnit: 'g',
    ),
  ],
  instructions: [
    'Cocina el lomo de cerdo a fuego medio-alto durante 8 minutos hasta alcanzar cocción completa (71 °C).',
    'Agrega los champiñones, saltea 5 minutos y mezcla con la pasta al dente.',
  ],
  nutrition: NutritionInfo(
    calories: 510,
    proteinG: 32,
    carbsG: 52,
    fatG: 18,
    fiberG: 4,
    sugarG: 4,
    sodiumMg: 490,
  ),
  nutritionEstimatedByAi: true,
);

void main() {
  group('ShoppingAisleClassifier (ES & EN)', () {
    test('classifies Spanish and English ingredients into the correct grocery aisles', () {
      // Produce
      expect(classifyShoppingAisle('Tomate chonto'), ShoppingAisle.produce);
      expect(classifyShoppingAisle('Cebolla larga'), ShoppingAisle.produce);
      expect(classifyShoppingAisle('Champiñones frescos'), ShoppingAisle.produce);
      expect(classifyShoppingAisle('Dientes de ajo'), ShoppingAisle.produce);
      expect(classifyShoppingAisle('Red bell pepper'), ShoppingAisle.produce);
      expect(classifyShoppingAisle('Fresh spinach'), ShoppingAisle.produce);
      expect(classifyShoppingAisle('Lime juice'), ShoppingAisle.produce);

      // Meat & Protein
      expect(classifyShoppingAisle('Pechuga de pollo'), ShoppingAisle.meatAndProtein);
      expect(classifyShoppingAisle('Carne de res molida'), ShoppingAisle.meatAndProtein);
      expect(classifyShoppingAisle('Lomo de cerdo'), ShoppingAisle.meatAndProtein);
      expect(classifyShoppingAisle('Salmón fresco'), ShoppingAisle.meatAndProtein);
      expect(classifyShoppingAisle('Tofu firme'), ShoppingAisle.meatAndProtein);
      expect(classifyShoppingAisle('Chicken breast'), ShoppingAisle.meatAndProtein);
      expect(classifyShoppingAisle('Shrimp'), ShoppingAisle.meatAndProtein);

      // Dairy & Eggs
      expect(classifyShoppingAisle('Leche entera'), ShoppingAisle.dairyAndEggs);
      expect(classifyShoppingAisle('Queso campesino'), ShoppingAisle.dairyAndEggs);
      expect(classifyShoppingAisle('Crema de leche'), ShoppingAisle.dairyAndEggs);
      expect(classifyShoppingAisle('Huevos criollos'), ShoppingAisle.dairyAndEggs);
      expect(classifyShoppingAisle('Greek yogurt'), ShoppingAisle.dairyAndEggs);
      expect(classifyShoppingAisle('Heavy cream'), ShoppingAisle.dairyAndEggs);

      // Pantry & Grains
      expect(classifyShoppingAisle('Arroz blanco'), ShoppingAisle.pantryAndGrains);
      expect(classifyShoppingAisle('Pasta penne'), ShoppingAisle.pantryAndGrains);
      expect(classifyShoppingAisle('Fríjoles cargamanto'), ShoppingAisle.pantryAndGrains);
      expect(classifyShoppingAisle('Pasta de tomate'), ShoppingAisle.pantryAndGrains);
      expect(classifyShoppingAisle('Leche de coco'), ShoppingAisle.pantryAndGrains);
      expect(classifyShoppingAisle('Peanut butter'), ShoppingAisle.pantryAndGrains);
      expect(classifyShoppingAisle('Rolled oats'), ShoppingAisle.pantryAndGrains);

      // Condiments & Oils (including disambiguated compounds)
      expect(classifyShoppingAisle('Aceite de oliva'), ShoppingAisle.condimentsAndOils);
      expect(classifyShoppingAisle('Caldo de pollo'), ShoppingAisle.condimentsAndOils);
      expect(classifyShoppingAisle('Salsa de soya'), ShoppingAisle.condimentsAndOils);
      expect(classifyShoppingAisle('Ajo en polvo'), ShoppingAisle.condimentsAndOils);
      expect(classifyShoppingAisle('Vinagre de manzana'), ShoppingAisle.condimentsAndOils);
      expect(classifyShoppingAisle('Olive oil'), ShoppingAisle.condimentsAndOils);
      expect(classifyShoppingAisle('Chicken broth'), ShoppingAisle.condimentsAndOils);
      expect(classifyShoppingAisle('Garlic powder'), ShoppingAisle.condimentsAndOils);

      // Other fallback
      expect(classifyShoppingAisle('Papel aluminio'), ShoppingAisle.other);
      expect(classifyShoppingAisle('Parchment paper'), ShoppingAisle.other);
      expect(classifyShoppingAisle('   '), ShoppingAisle.other);
    });

    test('groupByShoppingAisle groups in canonical aisle order and skips empty aisles', () {
      const items = [
        'Aceite de oliva',
        'Pechuga de pollo',
        'Tomate',
        'Arroz blanco',
        'Leche entera',
        'Aguacate',
      ];
      final groups = groupByShoppingAisle(items, (s) => s);

      expect(
        groups.map((g) => g.aisle).toList(),
        const [
          ShoppingAisle.produce,
          ShoppingAisle.meatAndProtein,
          ShoppingAisle.dairyAndEggs,
          ShoppingAisle.pantryAndGrains,
          ShoppingAisle.condimentsAndOils,
        ],
      );
      expect(groups.first.items, const ['Tomate', 'Aguacate']);
    });
  });

  group('IngredientSwapService payload & BYOK GeminiClient execution', () {
    test('normalizes swaps and builds structured Gemini request payload with recipe & substitutions', () {
      final swaps = IngredientSwapService.normalizeSwaps(const [
        IngredientSwapPair(
          originalIngredient: '  Carne de res en tiras  ',
          replacementIngredient: ' carne de cerdo ',
        ),
        // Duplicate original ignored:
        IngredientSwapPair(
          originalIngredient: 'carne de res en tiras',
          replacementIngredient: 'pollo',
        ),
        // Empty / identical no-op ignored:
        IngredientSwapPair(
          originalIngredient: 'Sal',
          replacementIngredient: '   ',
        ),
        IngredientSwapPair(
          originalIngredient: 'Champiñones',
          replacementIngredient: 'champinones',
        ),
        IngredientSwapPair(
          originalIngredient: 'Champiñones frescos',
          replacementIngredient: 'berenjena',
        ),
      ]);

      expect(swaps, hasLength(2));
      expect(swaps[0].originalIngredient, 'Carne de res en tiras');
      expect(swaps[0].replacementIngredient, 'carne de cerdo');
      expect(swaps[1].originalIngredient, 'Champiñones frescos');
      expect(swaps[1].replacementIngredient, 'berenjena');

      final payload = IngredientSwapService.buildSwapPayload(
        recipe: _beefMushroomPasta,
        swaps: swaps,
        lang: 'es',
      );
      expect(payload['lang'], 'es');
      expect((payload['swaps'] as List), hasLength(2));
      expect((payload['recipe'] as Map)['title'], _beefMushroomPasta.title);

      final requestBody = IngredientSwapService.buildGeminiRequestBody(
        recipe: _beefMushroomPasta,
        swaps: swaps,
        lang: 'es',
      );
      final promptText =
          (((requestBody['contents'] as List).first as Map)['parts'] as List)
                  .first['text']
              as String;
      expect(promptText, contains('Carne de res en tiras'));
      expect(promptText, contains('carne de cerdo'));
      expect(promptText, contains('berenjena'));
      expect(promptText, contains('cookTimeMinutes'));
      expect(promptText, contains('nutrition'));
      expect(
        (requestBody['generationConfig'] as Map)['responseMimeType'],
        'application/json',
      );
    });

    test('calls unified GeminiClient, validates response with RecipeValidator, and flags AI nutrition', () async {
      RequestOptions? captured;
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          captured = options;
          return ResponseBody.fromString(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'title': '  Pasta con Champiñones y Cerdo  ',
                          'description': 'Versión adaptada con lomo de cerdo.',
                          'adaptationNote':
                              'Se reemplazó res por cerdo y se amplió la cocción a 25 min.',
                          'servings': 0, // dirty -> sanitized to 2
                          'prepTimeMinutes': -3, // dirty -> clamped to 0
                          'cookTimeMinutes': 25,
                          'category': 'Almuerzo',
                          'ingredients': [
                            {
                              'name': 'Lomo de cerdo',
                              'amount': 1,
                              'unit': 'taza',
                              'metricAmount': 250,
                              'metricUnit': 'g',
                            },
                          ],
                          'instructions': [
                            '1. Cocina el cerdo completamente durante 8 minutos.',
                          ],
                          'nutrition': {
                            'calories': -10, // dirty -> clamped to 0
                            'proteinG': 32,
                            'carbsG': 50,
                            'fatG': 16,
                            'fiberG': 4,
                            'sugarG': 3,
                            'sodiumMg': 480,
                          },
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

      final service = IngredientSwapService(
        client: GeminiClient(dio: dio),
        clock: () => DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );

      // Missing key fails fast before hitting network.
      await expectLater(
        () => service.adaptByIngredientSwap(
          apiKey: '',
          recipe: _beefMushroomPasta,
          swaps: const [
            IngredientSwapPair(
              originalIngredient: 'Carne de res en tiras',
              replacementIngredient: 'Lomo de cerdo',
            ),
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
      expect(captured, isNull);

      final result = await service.adaptByIngredientSwap(
        apiKey: 'AIzaSySwapClientKey',
        recipe: _beefMushroomPasta,
        swaps: const [
          IngredientSwapPair(
            originalIngredient: 'Carne de res en tiras',
            replacementIngredient: 'Lomo de cerdo',
          ),
        ],
        lang: 'es',
      );

      expect(
        captured!.uri.toString(),
        contains('${GeminiClient.defaultModel}:generateContent'),
      );
      expect(captured!.headers['x-goog-api-key'], 'AIzaSySwapClientKey');
      expect(result.adaptedRecipe.id, isNot(_beefMushroomPasta.id));
      expect(result.adaptedRecipe.title, 'Pasta con Champiñones y Cerdo');
      expect(result.adaptedRecipe.servings, 2);
      expect(result.adaptedRecipe.prepTimeMinutes, 0);
      expect(result.adaptedRecipe.cookTimeMinutes, 25);
      expect(result.adaptedRecipe.nutrition.calories, 0);
      expect(result.adaptedRecipe.nutritionEstimatedByAi, isTrue);
      expect(
        result.adaptedRecipe.instructions.first,
        'Cocina el cerdo completamente durante 8 minutos.',
      );
      expect(result.summaryNote, contains('cerdo'));
    });
  });

  testWidgets(
    'RecipeDetailScreen Swap Ingredients tab adapts recipe and supports Save as new version (keeping original intact) and Replace current',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(prefs);
      await storage.saveCustomRecipes([_beefMushroomPasta]);
      await storage.saveSavedRecipeIds({_beefMushroomPasta.id});

      final fakeSwap = _FakeSwapService(
        const IngredientSwapResult(
          adaptedRecipe: _porkMushroomPasta,
          summaryNote:
              'Se sustituyó carne de res por lomo de cerdo y se ajustó la cocción a 25 min.',
          swaps: [
            IngredientSwapPair(
              originalIngredient: 'Carne de res en tiras',
              replacementIngredient: 'Carne de cerdo',
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(
              InMemorySecureKeyStorage(initialKey: 'AIzaSyWidgetSwapKey'),
            ),
            recipeSearchRepositoryProvider.overrideWithValue(
              const _FixedSearchRepo([]),
            ),
            ingredientSwapServiceProvider.overrideWithValue(fakeSwap),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Navigate to Mis recetas and open our recipe.
      await tester.tap(find.text('Mis recetas'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final cardTitle = find.text('Pasta con Carne de Res y Champiñones');
      await Scrollable.ensureVisible(
        tester.element(cardTitle),
        alignment: 0.3,
      );
      await tester.pump();
      await tester.tap(cardTitle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RecipeDetailScreen), findsOneWidget);

      // 1. Open Adaptar receta -> switch to Sustituir ingredientes tab -> swap beef for pork -> Save as new version.
      await tester.ensureVisible(find.text('Adaptar receta'));
      await tester.pump();
      await tester.tap(find.text('Adaptar receta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const Key('adapt_tab_swap')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byKey(const Key('swap_ingredient_check_0')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('swap_replacement_field_0')),
        'Carne de cerdo',
      );
      await tester.pump();

      await tester.ensureVisible(find.byKey(const Key('swap_confirm_btn')));
      await tester.tap(find.byKey(const Key('swap_confirm_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(fakeSwap.lastSwaps, hasLength(1));
      expect(fakeSwap.lastSwaps.first.replacementIngredient, 'Carne de cerdo');

      // Editable preview modal opens with AI nutrition badge & two save actions.
      expect(find.byKey(const Key('adapted_recipe_preview_modal')), findsOneWidget);
      final previewScrollable = find
          .descendant(
            of: find.byKey(const Key('adapted_recipe_preview_modal')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('adapted_preview_ai_nutrition_badge')),
        180,
        scrollable: previewScrollable,
      );
      expect(
        find.byKey(const Key('adapted_preview_ai_nutrition_badge')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('adapted_save_as_new_btn')), findsOneWidget);
      expect(
        find.byKey(const Key('adapted_replace_current_btn')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('adapted_save_as_new_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(RecipeDetailScreen)),
      );
      // Original stays completely intact AND new version is saved separately!
      expect(
        container.read(recipeByIdProvider(_beefMushroomPasta.id))?.title,
        'Pasta con Carne de Res y Champiñones',
      );
      expect(
        container.read(recipeByIdProvider(_porkMushroomPasta.id))?.title,
        'Pasta con Champiñones y Cerdo',
      );
      expect(
        container.read(savedRecipeIdsProvider),
        containsAll([_beefMushroomPasta.id, _porkMushroomPasta.id]),
      );

      // 2. Now reopen Adaptar receta -> swap again -> Replace current recipe.
      await tester.ensureVisible(find.text('Adaptar receta'));
      await tester.pump();
      await tester.tap(find.text('Adaptar receta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key('adapt_tab_swap')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('swap_ingredient_check_0')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('swap_replacement_field_0')),
        'Carne de cerdo',
      );
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('swap_confirm_btn')));
      await tester.tap(find.byKey(const Key('swap_confirm_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byKey(const Key('adapted_replace_current_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Original ID now holds the adapted title and AI-estimated nutrition flag!
      final replaced = container.read(recipeByIdProvider(_beefMushroomPasta.id));
      expect(replaced?.title, 'Pasta con Champiñones y Cerdo');
      expect(replaced?.nutritionEstimatedByAi, isTrue);
    },
  );

  testWidgets(
    'ShoppingListScreen groups items by aisle by default and toggles cleanly to Simple list while keeping pantry cross-check',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'chefia_locale_code_v1': 'es',
        'chefia_pantry_items_v1': ['aceite de oliva'],
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(prefs);
      await storage.saveShoppingListRaw([
        const ShoppingListItem(
          id: 'i1',
          name: 'Pechuga de pollo',
          quantity: '500 g',
        ).toJson(),
        const ShoppingListItem(
          id: 'i2',
          name: 'Tomate chonto',
          quantity: '3 unidades',
        ).toJson(),
        const ShoppingListItem(
          id: 'i3',
          name: 'Leche entera',
          quantity: '1 L',
        ).toJson(),
        const ShoppingListItem(
          id: 'i4',
          name: 'Aceite de oliva',
          quantity: '2 cdas',
        ).toJson(),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            locale: const Locale('es'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const ShoppingListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default view is grouped by aisle with localized headers.
      expect(find.byKey(const Key('shopping_aisle_header_produce')), findsOneWidget);
      expect(
        find.byKey(const Key('shopping_aisle_header_meatAndProtein')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('shopping_aisle_header_dairyAndEggs')),
        findsOneWidget,
      );
      final shoppingScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('shopping_aisle_header_condimentsAndOils')),
        180,
        scrollable: shoppingScrollable,
      );
      expect(
        find.byKey(const Key('shopping_aisle_header_condimentsAndOils')),
        findsOneWidget,
      );
      expect(find.text('En tu despensa'), findsOneWidget);

      // Scroll back up to toggle between By aisle and Simple list.
      await tester.drag(shoppingScrollable, const Offset(0, 500));
      await tester.pumpAndSettle();

      expect(find.text('Frutas y verduras'), findsOneWidget);
      expect(find.text('Carnes y proteínas'), findsOneWidget);

      // Toggle to Simple list -> aisle headers disappear, items remain visible.
      await tester.tap(find.byKey(const Key('shopping_view_simple_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shopping_aisle_header_produce')), findsNothing);
      expect(find.text('Pechuga de pollo'), findsOneWidget);
      expect(find.text('Tomate chonto'), findsOneWidget);

      // Toggle back to By aisle -> headers return.
      await tester.tap(find.byKey(const Key('shopping_view_grouped_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shopping_aisle_header_produce')), findsOneWidget);

      // Check off item -> moves to Comprados.
      await tester.tap(find.text('Pechuga de pollo'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Comprados'),
        180,
        scrollable: shoppingScrollable,
      );
      expect(find.text('Comprados'), findsOneWidget);
    },
  );

  testWidgets('Settings About ChefLab displays v2.1.0', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          recipeSearchRepositoryProvider.overrideWithValue(
            const _FixedSearchRepo([]),
          ),
        ],
        child: const ChefIaApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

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
      find.text('v2.1.0'),
      250,
      scrollable: settingsScrollable,
    );
    expect(find.text('v2.1.0'), findsOneWidget);
  });
}
