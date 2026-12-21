import 'dart:convert';
import 'dart:typed_data';

import 'package:chef_ia/core/models/models.dart';
import 'package:chef_ia/core/services/local_storage_service.dart';
import 'package:chef_ia/features/explore/data/recipe_search_repository.dart';
import 'package:chef_ia/features/explore/explore_providers.dart';
import 'package:chef_ia/features/importer/data/recipe_import_service.dart';
import 'package:chef_ia/features/settings/settings_screen.dart';
import 'package:chef_ia/main.dart';
import 'package:dio/dio.dart';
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

const _sampleRecipe = Recipe(
  id: 'ai_soup_01',
  title: 'Chicken Potato Soup',
  description: 'Comforting soup.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.api,
  servings: 2,
  prepTimeMinutes: 10,
  cookTimeMinutes: 25,
  category: 'Almuerzos',
  ingredients: [
    Ingredient(
      name: 'Chicken breast',
      amount: 1,
      unit: 'cup',
      metricAmount: 200,
      metricUnit: 'g',
    ),
  ],
  instructions: ['Simmer chicken and potatoes until tender.'],
  nutrition: NutritionInfo(
    calories: 320,
    proteinG: 28,
    carbsG: 26,
    fatG: 9,
    fiberG: 3,
    sugarG: 2,
    sodiumMg: 480,
  ),
);

void main() {
  testWidgets(
    'Uses English when device locale is en_US and switches language live in Settings',
    (WidgetTester tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
      tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
      addTearDown(() {
        tester.platformDispatcher.clearLocaleTestValue();
        tester.platformDispatcher.clearLocalesTestValue();
      });

      SharedPreferences.setMockInitialValues({});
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
      await tester.pump(const Duration(milliseconds: 250));

      // English bottom navigation and Explore header render automatically.
      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Import'), findsOneWidget);
      expect(find.text('My Recipes'), findsOneWidget);
      expect(find.text('My Pantry'), findsWidgets);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('What are we cooking today?'), findsOneWidget);

      // Navigate to Settings and verify English Gemini API Key section.
      await tester.tap(find.text('Settings'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final settingsScrollable = find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      await tester.scrollUntilVisible(
        find.text('Gemini API Key'),
        150,
        scrollable: settingsScrollable,
      );
      await tester.pump();
      expect(find.text('Gemini API Key'), findsOneWidget);

      // Scroll back up to Language selector and switch to Español in real time.
      await tester.drag(settingsScrollable, const Offset(0, 900));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('language_selector')));
      await tester.pump();

      await tester.tap(find.text('Español'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // UI switches immediately to Spanish and persists locale code.
      expect(find.text('Explorar'), findsOneWidget);
      expect(find.text('Ajustes'), findsWidgets);
      expect(find.text('Idioma de la aplicación'), findsOneWidget);
      expect(prefs.getString('chefia_locale_code_v1'), 'es');

      // Switch back to English and verify persistence.
      await tester.tap(find.text('Inglés'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('App language'), findsOneWidget);
      expect(prefs.getString('chefia_locale_code_v1'), 'en');
    },
  );

  testWidgets(
    'Falls back to Spanish when device locale is unsupported (e.g. fr_FR)',
    (WidgetTester tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('fr', 'FR');
      tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
      addTearDown(() {
        tester.platformDispatcher.clearLocaleTestValue();
        tester.platformDispatcher.clearLocalesTestValue();
      });

      SharedPreferences.setMockInitialValues({});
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
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Explorar'), findsOneWidget);
      expect(find.text('Ajustes'), findsOneWidget);
      expect(find.text('¿Qué vamos a cocinar hoy?'), findsOneWidget);
    },
  );

  test(
    'RecipeImportService forwards optional lang field on /generate and /adapt',
    () async {
      final capturedBodies = <String, Map<String, dynamic>>{};
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        capturedBodies[options.path] = Map<String, dynamic>.from(
          options.data as Map,
        );
        if (options.path.endsWith('/generate')) {
          return ResponseBody.fromString(
            jsonEncode(_sampleRecipe.toJson()),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({
            'feasible': true,
            'message': 'Adapted cleanly.',
            'adaptationNote': 'Added chicken for extra protein.',
            'adaptedRecipe': _sampleRecipe.toJson(),
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final service = RecipeImportService(dio: dio);
      await service.generateRecipe(
        baseUrl: 'http://localhost:8000',
        query: 'chicken soup',
        lang: 'en',
      );
      await service.adaptRecipe(
        baseUrl: 'http://localhost:8000',
        recipe: _sampleRecipe,
        targetDiet: DietTag.altaProteina,
        lang: 'en',
      );

      expect(capturedBodies['http://localhost:8000/generate']?['lang'], 'en');
      expect(capturedBodies['http://localhost:8000/adapt']?['lang'], 'en');
    },
  );
}
