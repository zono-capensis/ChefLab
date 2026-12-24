import 'dart:convert';
import 'dart:typed_data';

import 'package:cheflab/core/data/mock_recipes.dart';
import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/services/secure_storage_service.dart';
import 'package:cheflab/core/utils/recipe_share_formatter.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/data/remote_recipe_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/importer/data/recipe_import_service.dart';
import 'package:cheflab/features/importer/importer_providers.dart';
import 'package:cheflab/features/recipe_detail/recipe_detail_screen.dart';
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

class _FakeGenerateService extends RecipeImportService {
  _FakeGenerateService(this.generatedRecipe);

  final Recipe generatedRecipe;
  String? lastGeneratedQuery;

  @override
  Future<Recipe> generateRecipe({
    required String baseUrl,
    required String query,
    List<String> pantryIngredients = const [],
    String lang = 'es',
  }) async {
    lastGeneratedQuery = query;
    return generatedRecipe;
  }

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
    lastGeneratedQuery = query;
    return [
      generatedRecipe,
      for (var i = 2; i <= count; i++)
        Recipe(
          id: '${generatedRecipe.id}_v$i',
          title: '${generatedRecipe.title} #$i',
          description: generatedRecipe.description,
          imageUrl: generatedRecipe.imageUrl,
          sourceUrl: generatedRecipe.sourceUrl,
          sourcePlatform: generatedRecipe.sourcePlatform,
          servings: generatedRecipe.servings,
          prepTimeMinutes: generatedRecipe.prepTimeMinutes,
          cookTimeMinutes: generatedRecipe.cookTimeMinutes,
          category: generatedRecipe.category,
          ingredients: generatedRecipe.ingredients,
          instructions: generatedRecipe.instructions,
          nutrition: generatedRecipe.nutrition,
        ),
    ];
  }
}

const _aiAjiacoRecipe = Recipe(
  id: 'ai_ajiaco_123456',
  title: 'Ajiaco Santafereño Tradicional',
  description: 'Sopa colombiana clásica con tres tipos de papa, pollo y guascas.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.api,
  servings: 4,
  prepTimeMinutes: 20,
  cookTimeMinutes: 45,
  category: 'Almuerzos',
  ingredients: [
    Ingredient(
      name: 'Pechuga de pollo',
      amount: 2,
      unit: 'tazas',
      metricAmount: 450,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Papa criolla',
      amount: 2,
      unit: 'tazas',
      metricAmount: 400,
      metricUnit: 'g',
    ),
  ],
  instructions: [
    'Cocina el pollo con cebolla larga, ajo y sal en agua abundante.',
    'Añade las papas y las guascas hasta espesar.',
  ],
  nutrition: NutritionInfo(
    calories: 470,
    proteinG: 34,
    carbsG: 52,
    fatG: 12,
    fiberG: 6,
    sugarG: 4,
    sodiumMg: 620,
  ),
);

void main() {
  group('formatRecipeForSharing', () {
    test('scales servings and formats active unit cleanly with ChefLab footer', () {
      // Tarta Vasca base servings = 8; scale down to 2 servings (0.25x).
      final tartaVasca = mockRecipes.firstWhere(
        (r) => r.id == 'tarta-vasca-queso-san-sebastian',
      );

      final cupsText = formatRecipeForSharing(
        recipe: tartaVasca,
        servings: 2,
        unit: MeasurementUnit.cups,
      );

      expect(cupsText, contains('Tarta Vasca de Queso (Estilo San Sebastián)'));
      expect(cupsText, contains('2 porciones'));
      expect(cupsText, contains('1/4 taza — Azúcar blanco granulado'));
      expect(cupsText, contains('1. '));
      expect(cupsText, endsWith('Compartido desde ChefLab'));

      final metricText = formatRecipeForSharing(
        recipe: tartaVasca,
        servings: 2,
        unit: MeasurementUnit.metric,
      );

      // 600g cream cheese * 0.25 = 150 g; 200g sugar * 0.25 = 50 g.
      expect(metricText, contains('150 g — Queso crema'));
      expect(metricText, contains('50 g — Azúcar blanco granulado'));
      expect(metricText, endsWith('Compartido desde ChefLab'));
    });
  });

  group('Spanish search translation & ingredient fallback', () {
    test(
      'searching "salchicha" translates to "sausage" and falls back to ingredient filter',
      () async {
        final requestedUris = <Uri>[];
        final dio = Dio();
        dio.httpClientAdapter = _StubAdapter((options) async {
          requestedUris.add(options.uri);

          if (options.uri.path.endsWith('search.php')) {
            return ResponseBody.fromString(
              jsonEncode({'meals': null}),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }

          if (options.uri.path.endsWith('filter.php') &&
              options.uri.queryParameters['i'] == 'sausage') {
            return ResponseBody.fromString(
              jsonEncode({
                'meals': [
                  {'idMeal': '52832'},
                ],
              }),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }

          if (options.uri.path.endsWith('lookup.php') &&
              options.uri.queryParameters['i'] == '52832') {
            return ResponseBody.fromString(
              jsonEncode({
                'meals': [
                  {
                    'idMeal': '52832',
                    'strMeal': 'Toad In The Hole',
                    'strCategory': 'Pork',
                    'strArea': 'British',
                    'strInstructions':
                        '1. Brown the sausages in a hot roasting dish.\n2. Pour batter over sausages and bake for 30 minutes.',
                    'strMealThumb': 'https://example.com/sausage.jpg',
                    'strIngredient1': 'Sausage',
                    'strMeasure1': '400g',
                  },
                ],
              }),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }

          return ResponseBody.fromString(
            jsonEncode({'meals': null}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        final repo = RemoteRecipeRepository(dio: dio, spoonacularApiKey: '');
        final results = await repo.searchRecipes(query: 'salchicha');

        expect(
          requestedUris.any(
            (uri) =>
                uri.path.endsWith('filter.php') &&
                uri.queryParameters['i'] == 'sausage',
          ),
          isTrue,
        );
        expect(results.length, 1);
        expect(results.first.title, 'Toad In The Hole');
      },
    );
  });

  group('RecipeImportService.generateRecipe', () {
    test('posts query to /generate and returns structured Recipe', () async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        expect(options.path, 'http://localhost:8000/generate');
        expect(options.data, {
          'query': 'ajiaco',
          'pantryIngredients': ['pollo'],
          'lang': 'es',
        });
        return ResponseBody.fromString(
          jsonEncode(_aiAjiacoRecipe.toJson()),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final service = RecipeImportService(dio: dio);
      final recipe = await service.generateRecipe(
        baseUrl: 'http://localhost:8000',
        query: 'ajiaco',
        pantryIngredients: const ['pollo'],
      );

      expect(recipe.id, 'ai_ajiaco_123456');
      expect(recipe.title, 'Ajiaco Santafereño Tradicional');
    });
  });

  testWidgets(
    'Explore offers ChefLab AI generation for unmatched Spanish dish and Detail exposes Share button',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
      final prefs = await SharedPreferences.getInstance();
      final fakeGenerate = _FakeGenerateService(_aiAjiacoRecipe);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(
              InMemorySecureKeyStorage(initialKey: 'test_gemini_key'),
            ),
            recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
            recipeImportServiceProvider.overrideWithValue(fakeGenerate),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Search for a Colombian dish not present in mock catalog or TheMealDB.
      await tester.enterText(find.byType(TextField).first, 'ajiaco');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 200));

      final generateBtn = find.text(
        'Generar 5 recetas con IA para "ajiaco"',
      );
      expect(generateBtn, findsOneWidget);

      await tester.ensureVisible(generateBtn);
      await tester.pump();
      await tester.tap(generateBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(fakeGenerate.lastGeneratedQuery, 'ajiaco');
      expect(
        find.byKey(const Key('explore_ai_suggestions_list')),
        findsOneWidget,
      );
      expect(find.text('Ajiaco Santafereño Tradicional'), findsOneWidget);

      // Open the first generated variation to verify Detail + Share button.
      await tester.tap(find.text('Ajiaco Santafereño Tradicional').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RecipeDetailScreen), findsOneWidget);
      expect(find.text('Ajiaco Santafereño Tradicional'), findsOneWidget);
      expect(find.byTooltip('Compartir receta'), findsOneWidget);
    },
  );

  testWidgets(
    'Explore also shows ChefLab generation card at end of results when matches exist',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
      final prefs = await SharedPreferences.getInstance();
      final fakeGenerate = _FakeGenerateService(_aiAjiacoRecipe);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            secureKeyStorageProvider.overrideWithValue(
              InMemorySecureKeyStorage(initialKey: 'test_gemini_key'),
            ),
            recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
            recipeImportServiceProvider.overrideWithValue(fakeGenerate),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Search for a term that matches existing mock recipes ("pollo").
      await tester.enterText(find.byType(TextField).first, 'pollo');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 200));

      final footerTitle = find.text(
        '¿No es lo que buscas? Genera 5 recetas con IA para "pollo"',
      );
      await tester.scrollUntilVisible(
        footerTitle,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(footerTitle, findsOneWidget);

      final generateBtn = find.text(
        'Generar 5 recetas con IA para "pollo"',
      );
      await tester.ensureVisible(generateBtn);
      await tester.tap(generateBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(fakeGenerate.lastGeneratedQuery, 'pollo');
      expect(
        find.byKey(const Key('explore_ai_suggestions_list')),
        findsOneWidget,
      );
      expect(find.text('Ajiaco Santafereño Tradicional'), findsOneWidget);
    },
  );

  testWidgets(
    'Removing a favorite in Mis recetas shows a short 2s SnackBar that auto-dismisses',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Mis recetas'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byTooltip('Quitar de Mis Recetas').first);
      await tester.pump();
      // Complete 250ms entrance animation so the 2-second dismiss timer starts.
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SnackBar), findsOneWidget);

      // Advance past the 2-second duration to trigger exit animation, then finish exit animation.
      await tester.pump(const Duration(milliseconds: 2100));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SnackBar), findsNothing);
    },
  );
}
