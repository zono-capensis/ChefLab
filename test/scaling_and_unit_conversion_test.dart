import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/services/unit_converter_service.dart';
import 'package:cheflab/core/utils/macrolab_link_builder.dart';
import 'package:cheflab/core/utils/recipe_scaling_converter.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/recipe_detail/cooking_mode_screen.dart';
import 'package:cheflab/features/recipe_detail/recipe_detail_screen.dart';
import 'package:cheflab/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SingleRecipeRepo implements RecipeSearchRepository {
  const _SingleRecipeRepo(this.recipe);

  final Recipe recipe;

  @override
  Future<Recipe?> getRecipeById(String id) async =>
      id == recipe.id ? recipe : null;

  @override
  Future<List<Recipe>> getRandomRecipes({int limit = 10}) async => [recipe];

  @override
  Future<List<Recipe>> searchRecipes({
    String? query,
    String? category,
    Set<String>? dietTags,
    List<String>? pantryIngredients,
    int page = 1,
  }) async => [recipe];
}

const _scalingDemoRecipe = Recipe(
  id: 'scaling_oven_chicken',
  title: 'Pollo al Horno con Limón',
  description: 'Receta para verificar escalado 0.5x/2x/3x y Metric <-> Imperial.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 4,
  prepTimeMinutes: 10,
  cookTimeMinutes: 25,
  category: 'Almuerzo',
  totalWeightGrams: 800,
  ingredients: [
    Ingredient(
      name: 'Pechuga de pollo',
      amount: 2,
      unit: 'unidades',
      metricAmount: 200,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Caldo de pollo',
      amount: 0.5,
      unit: 'taza',
      metricAmount: 120,
      metricUnit: 'ml',
    ),
    Ingredient(
      name: 'Aceite de oliva',
      amount: 2,
      unit: 'cdas',
      metricAmount: 30,
      metricUnit: 'ml',
    ),
  ],
  instructions: [
    'Precalienta el horno a 180 °C durante 10 minutos.',
    'Hornea el pollo 25 minutos hasta dorar.',
  ],
  nutrition: NutritionInfo(
    calories: 300,
    proteinG: 32.0,
    carbsG: 4.0,
    fatG: 16.0,
    fiberG: 1.0,
    sugarG: 1.0,
    sodiumMg: 420,
  ),
);

void main() {
  group('Quantity parsing & fraction scaling', () {
    test('parses integers, decimals, simple fractions, unicode fractions, and mixed numbers', () {
      expect(parseKitchenQuantity('2'), 2.0);
      expect(parseKitchenQuantity('1.5'), 1.5);
      expect(parseKitchenQuantity('0,75'), 0.75);
      expect(parseKitchenQuantity('1/2'), 0.5);
      expect(parseKitchenQuantity('3/4'), 0.75);
      expect(parseKitchenQuantity('1 1/2'), 1.5);
      expect(parseKitchenQuantity('2 3/4'), 2.75);
      expect(parseKitchenQuantity('½'), 0.5);
      expect(parseKitchenQuantity('1½'), 1.5);
      expect(parseKitchenQuantity('1/0'), isNull);
      expect(parseKitchenQuantity('al gusto'), isNull);
    });

    test('scales fractions and free-form ingredient lines cleanly across 0.5x, 2x, 3x', () {
      expect(scaleQuantityText('1/2', 0.5), '1/4');
      expect(scaleQuantityText('3/4', 2.0), '1 1/2');
      expect(scaleQuantityText('1 1/2', 2.0), '3');
      expect(scaleQuantityText('1 1/2', 0.5), '3/4');
      expect(scaleQuantityText('1/3', 3.0), '1');
      expect(scaleIngredientLine('1/2 cup milk', 2.0), '1 cup milk');
      expect(scaleIngredientLine('1 1/2 tazas de harina', 0.5), '3/4 tazas de harina');
      expect(scaleIngredientLine('Sal al gusto', 2.0), 'Sal al gusto');
    });
  });

  group('Metric <-> Imperial unit conversions', () {
    test('converts weights g <-> oz and kg <-> lb', () {
      final oz = convertWeightUnit(amount: 100, unit: 'g', toImperial: true);
      expect(oz, isNotNull);
      expect(oz!.unit, 'oz');
      expect(oz.amount, closeTo(3.53, 0.05));

      final lb = convertWeightUnit(amount: 1, unit: 'kg', toImperial: true);
      expect(lb, isNotNull);
      expect(lb!.unit, 'lb');
      expect(lb.amount, closeTo(2.20, 0.05));

      final grams = convertWeightUnit(amount: 8, unit: 'oz', toImperial: false);
      expect(grams, isNotNull);
      expect(grams!.unit, 'g');
      expect(grams.amount, closeTo(226.8, 0.5));

      final kg = convertWeightUnit(amount: 3, unit: 'lb', toImperial: false);
      expect(kg, isNotNull);
      expect(kg!.unit, 'kg');
      expect(kg.amount, closeTo(1.36, 0.02));
    });

    test('converts volumes ml <-> cups / fl oz sensibly for cooking', () {
      final halfCup = convertVolumeUnit(amount: 120, unit: 'ml', toImperial: true);
      expect(halfCup, isNotNull);
      expect(halfCup!.unit, 'cup');
      expect(halfCup.amount, closeTo(0.5, 0.01));

      final twoCups = convertVolumeUnit(amount: 480, unit: 'ml', toImperial: true);
      expect(twoCups, isNotNull);
      expect(twoCups!.unit, 'cups');
      expect(twoCups.amount, closeTo(2.0, 0.01));

      final smallFlOz = convertVolumeUnit(amount: 30, unit: 'ml', toImperial: true);
      expect(smallFlOz, isNotNull);
      expect(smallFlOz!.unit, 'fl oz');
      expect(smallFlOz.amount, closeTo(1.01, 0.05));

      final toMl = convertVolumeUnit(amount: 1.5, unit: 'cups', toImperial: false);
      expect(toMl, isNotNull);
      expect(toMl!.unit, 'ml');
      expect(toMl.amount, closeTo(360, 0.5));

      final flOzToMl = convertVolumeUnit(amount: 2, unit: 'fl oz', toImperial: false);
      expect(flOzToMl, isNotNull);
      expect(flOzToMl!.unit, 'ml');
      expect(flOzToMl.amount, closeTo(59.1, 0.5));
    });

    test('converts temperatures °C <-> °F in recipe instructions', () {
      expect(celsiusToFahrenheit(180), 350);
      expect(fahrenheitToCelsius(350), 180);
      expect(celsiusToFahrenheit(200), 400);
      expect(fahrenheitToCelsius(400), 200);
      expect(celsiusToFahrenheit(100), 212);

      expect(
        convertTemperaturesInText(
          'Precalienta el horno a 180 °C durante 10 minutos.',
          targetUnit: MeasurementUnit.imperial,
        ),
        'Precalienta el horno a 350°F durante 10 minutos.',
      );
      expect(
        convertTemperaturesInText(
          'Bake at 350°F for 25 minutes.',
          targetUnit: MeasurementUnit.metric,
        ),
        'Bake at 180°C for 25 minutes.',
      );
      // Cups mode keeps original text untouched.
      expect(
        convertTemperaturesInText(
          'Hornea a 180 °C.',
          targetUnit: MeasurementUnit.cups,
        ),
        'Hornea a 180 °C.',
      );
    });

    test('UnitConverterService formats Imperial ingredients and scales by explicit multiplier', () {
      const converter = UnitConverterService();
      final chicken = _scalingDemoRecipe.ingredients[0]; // 200 g
      final broth = _scalingDemoRecipe.ingredients[1]; // 120 ml / 0.5 taza
      final oil = _scalingDemoRecipe.ingredients[2]; // 30 ml

      // 200 g * 1x -> ~7.1 oz
      expect(
        converter.formatIngredient(
          chicken,
          preferredUnit: MeasurementUnit.imperial,
          baseServings: 4,
          targetServings: 4,
          scaleMultiplier: 1.0,
        ),
        '7.1 oz',
      );
      // 200 g * 3x = 600 g -> 1.3 lb
      expect(
        converter.formatIngredient(
          chicken,
          preferredUnit: MeasurementUnit.imperial,
          baseServings: 4,
          targetServings: 12,
          scaleMultiplier: 3.0,
        ),
        '1.3 lb',
      );
      // 120 ml * 1x -> 1/2 cup
      expect(
        converter.formatIngredient(
          broth,
          preferredUnit: MeasurementUnit.imperial,
          baseServings: 4,
          targetServings: 4,
          scaleMultiplier: 1.0,
        ),
        '1/2 cup',
      );
      // 30 ml * 1x -> 1 fl oz
      expect(
        converter.formatIngredient(
          oil,
          preferredUnit: MeasurementUnit.imperial,
          baseServings: 4,
          targetServings: 4,
          scaleMultiplier: 1.0,
        ),
        '1 fl oz',
      );
    });

    test('buildMacroLabDeepLinkUri scales macros and weight with scaleMultiplier', () {
      final scaledNutrition = _scalingDemoRecipe.nutrition.scaledBy(2.0);
      final uri = buildMacroLabDeepLinkUri(
        recipe: _scalingDemoRecipe,
        displayedNutrition: scaledNutrition,
        isPer100g: false,
        activeServings: 8,
        scaleMultiplier: 2.0,
      );

      expect(uri.queryParameters['calories'], '600');
      expect(uri.queryParameters['protein'], '64');
      expect(uri.queryParameters['carbs'], '8');
      expect(uri.queryParameters['fat'], '32');
      expect(uri.queryParameters['weight'], '400');
      expect(uri.queryParameters['serving'], '2x (8 porciones)');
    });
  });

  testWidgets(
    'RecipeDetailScreen scales via 0.5x/2x chips, toggles Imperial (oz/°F), and propagates to CookModeScreen & MacroLab',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
      final prefs = await SharedPreferences.getInstance();

      const urlChannel = MethodChannel('plugins.flutter.io/url_launcher');
      String? launchedMacroLabUrl;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(urlChannel, (call) async {
            if (call.arguments is Map && call.arguments['url'] is String) {
              launchedMacroLabUrl = call.arguments['url'] as String;
            }
            return true;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(urlChannel, null);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            recipeSearchRepositoryProvider.overrideWithValue(
              const _SingleRecipeRepo(_scalingDemoRecipe),
            ),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Search directly for our recipe so it's at the top of Explore.
      await tester.enterText(find.byType(TextField).first, 'pollo al horno');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 200));

      final recipeFinder = find.text('Pollo al Horno con Limón');
      await tester.scrollUntilVisible(
        recipeFinder,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(recipeFinder.first);
      await tester.pump();
      await tester.tap(recipeFinder.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RecipeDetailScreen), findsOneWidget);
      final detailScrollable = find
          .descendant(
            of: find.byType(RecipeDetailScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      // 1. Scale to 2x via preset chip -> 0.5 taza becomes 1 taza; servings becomes 8.
      await tester.scrollUntilVisible(
        find.byKey(const Key('scale_chip_2x')),
        200,
        scrollable: detailScrollable,
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('scale_chip_2x')));
      await tester.pump();

      expect(find.text('1 taza'), findsOneWidget);
      expect(find.text('8'), findsWidgets);

      // 2. Switch to Imperial (oz / °F) -> 400 g becomes 14.1 oz, 240 ml becomes 1 cup, and 180 °C becomes 350°F.
      await tester.ensureVisible(find.text('oz / °F'));
      await tester.pump();
      await tester.tap(find.text('oz / °F'));
      await tester.pump();

      expect(find.text('14.1 oz'), findsOneWidget);
      expect(find.text('1 cup'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('350°F'),
        250,
        scrollable: detailScrollable,
      );
      expect(find.textContaining('350°F'), findsOneWidget);

      // 3. Log in MacroLab sends 2x scaled calories (600) and weight (400).
      await tester.scrollUntilVisible(
        find.text('Registrar en MacroLab'),
        300,
        scrollable: detailScrollable,
      );
      await tester.pump();
      await tester.tap(find.text('Registrar en MacroLab'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(launchedMacroLabUrl, isNotNull);
      final parsedUri = Uri.parse(launchedMacroLabUrl!);
      expect(parsedUri.queryParameters['calories'], '600');
      expect(parsedUri.queryParameters['weight'], '400');
      expect(parsedUri.queryParameters['serving'], '2x (8 porciones)');

      // 4. Open Cook Mode and verify scaled Imperial ingredients & converted step temperature.
      await tester.drag(detailScrollable, const Offset(0, 1400));
      await tester.pump();
      await tester.drag(detailScrollable, const Offset(0, 1400));
      await tester.pump();
      await tester.ensureVisible(find.text('Modo Cocina'));
      await tester.tap(find.text('Modo Cocina'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(CookModeScreen), findsOneWidget);
      expect(find.textContaining('350°F'), findsOneWidget);

      await tester.tap(find.byKey(const Key('cook_mode_ingredients_chip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('14.1 oz'), findsOneWidget);
      expect(find.textContaining('2x'), findsOneWidget);
    },
  );
}
