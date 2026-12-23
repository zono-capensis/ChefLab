import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/utils/shopping_list_consolidator.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/meal_planner/meal_planner_provider.dart';
import 'package:cheflab/features/meal_planner/meal_planner_screen.dart';
import 'package:cheflab/features/recipe_detail/recipe_detail_screen.dart';
import 'package:cheflab/features/shopping_list/shopping_list_screen.dart';
import 'package:cheflab/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FixedRepo implements RecipeSearchRepository {
  const _FixedRepo(this.recipes);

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

const _recipeA = Recipe(
  id: 'plan_pollo_arroz',
  title: 'Pollo Salteado con Arroz',
  description: 'Almuerzo rico en proteína.',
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
      name: 'Tomate',
      amount: 2,
      unit: 'unidades',
      metricAmount: 0,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Leche entera',
      amount: 0.5,
      unit: 'taza',
      metricAmount: 120,
      metricUnit: 'ml',
    ),
  ],
  instructions: ['Saltea el pollo con tomate y sirve.'],
  nutrition: NutritionInfo(
    calories: 420,
    proteinG: 36,
    carbsG: 38,
    fatG: 12,
    fiberG: 3,
    sugarG: 3,
    sodiumMg: 450,
  ),
);

const _recipeB = Recipe(
  id: 'plan_pollo_sopa',
  title: 'Sopa Cremosa de Pollo',
  description: 'Cena ligera y reconfortante.',
  imageUrl: '',
  sourceUrl: '',
  sourcePlatform: SourcePlatform.manual,
  servings: 2,
  prepTimeMinutes: 10,
  cookTimeMinutes: 25,
  category: 'Cena',
  ingredients: [
    Ingredient(
      name: 'pechuga de pollo',
      amount: 1.5,
      unit: 'tazas',
      metricAmount: 300,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Tomates',
      amount: 3,
      unit: 'unidades',
      metricAmount: 0,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Leche entera',
      amount: 1,
      unit: 'taza',
      metricAmount: 240,
      metricUnit: 'ml',
    ),
  ],
  instructions: ['Hierve el pollo y licúa con leche.'],
  nutrition: NutritionInfo(
    calories: 360,
    proteinG: 32,
    carbsG: 20,
    fatG: 14,
    fiberG: 2,
    sugarG: 5,
    sodiumMg: 480,
  ),
);

void main() {
  group('consolidateShoppingList', () {
    test('sums duplicate ingredients across recipes with scaleFactor and pantry cross-check', () {
      // 200 g * 1x + 300 g * 1x = 500 g chicken
      // 2 unidades + 3 unidades = 5 unidades tomatoes (grouped ignoring plural)
      // 120 ml + 240 ml = 360 ml milk (flagged as inPantry)
      final consolidated = consolidateShoppingList(
        plannedRecipes: const [
          PlannedRecipeInput(recipe: _recipeA, scaleFactor: 1.0),
          PlannedRecipeInput(recipe: _recipeB, scaleFactor: 1.0),
        ],
        pantryItems: const ['leche'],
        preferredUnit: MeasurementUnit.metric,
      );

      expect(consolidated.length, 3);

      final chicken = consolidated.firstWhere(
        (i) => i.name.toLowerCase().contains('pollo'),
      );
      expect(chicken.quantity, '500 g');
      expect(chicken.inPantry, isFalse);
      expect(chicken.recipeTitles.length, 2);

      final tomato = consolidated.firstWhere(
        (i) => i.name.toLowerCase().contains('tomate'),
      );
      expect(tomato.quantity, '5 unidades');
      expect(tomato.inPantry, isFalse);

      final milk = consolidated.firstWhere(
        (i) => i.name.toLowerCase().contains('leche'),
      );
      expect(milk.quantity, '360 ml');
      expect(milk.inPantry, isTrue);
      // Items in pantry sort after items still needed.
      expect(consolidated.last.name, milk.name);
    });

    test('scales quantities by scaleFactor and converts totals to kg / Imperial cups & lb', () {
      // 200 g * 2x (400 g) + 300 g * 2x (600 g) = 1000 g -> 1 kg in metric
      final metricScaled = consolidateShoppingList(
        plannedRecipes: const [
          PlannedRecipeInput(recipe: _recipeA, scaleFactor: 2.0),
          PlannedRecipeInput(recipe: _recipeB, scaleFactor: 2.0),
        ],
        pantryItems: const [],
        preferredUnit: MeasurementUnit.metric,
      );
      final chickenMetric = metricScaled.firstWhere(
        (i) => i.name.toLowerCase().contains('pollo'),
      );
      expect(chickenMetric.quantity, '1 kg');

      // Imperial: 500 g -> 1.1 lb; 360 ml -> 1 1/2 cups
      final imperial = consolidateShoppingList(
        plannedRecipes: const [
          PlannedRecipeInput(recipe: _recipeA, scaleFactor: 1.0),
          PlannedRecipeInput(recipe: _recipeB, scaleFactor: 1.0),
        ],
        pantryItems: const [],
        preferredUnit: MeasurementUnit.imperial,
      );
      final chickenImperial = imperial.firstWhere(
        (i) => i.name.toLowerCase().contains('pollo'),
      );
      final milkImperial = imperial.firstWhere(
        (i) => i.name.toLowerCase().contains('leche'),
      );
      expect(chickenImperial.quantity, '1.1 lb');
      expect(milkImperial.quantity, '1 1/2 cups');
    });

    test('normalizes and sums compatible mixed mass units (g + oz)', () {
      const ozRecipe = Recipe(
        id: 'oz_chicken',
        title: 'Grilled Chicken',
        description: 'Quick grill.',
        imageUrl: '',
        sourceUrl: '',
        sourcePlatform: SourcePlatform.manual,
        servings: 2,
        prepTimeMinutes: 5,
        cookTimeMinutes: 10,
        category: 'Cena',
        ingredients: [
          Ingredient(
            name: 'Pechuga de pollo',
            amount: 10,
            unit: 'oz',
            metricAmount: 0,
            metricUnit: 'g',
          ),
        ],
        instructions: ['Grill chicken.'],
        nutrition: NutritionInfo(
          calories: 300,
          proteinG: 40,
          carbsG: 0,
          fatG: 8,
          fiberG: 0,
          sugarG: 0,
          sodiumMg: 200,
        ),
      );

      // 200 g + 10 oz (283.5 g) = 483.5 g -> 483 g / 484 g
      final merged = consolidateShoppingList(
        plannedRecipes: const [
          PlannedRecipeInput(recipe: _recipeA, scaleFactor: 1.0),
          PlannedRecipeInput(recipe: ozRecipe, scaleFactor: 1.0),
        ],
        pantryItems: const [],
        preferredUnit: MeasurementUnit.metric,
      );
      final chicken = merged.firstWhere(
        (i) => i.name.toLowerCase().contains('pollo'),
      );
      expect(chicken.quantity, '483 g');
    });
  });

  group('MealPlannerNotifier local persistence', () {
    test('persists weekly plan entries, move/scale updates, and reusable templates offline', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(mealPlannerProvider.notifier);
      final entry = notifier.addEntry(
        dayOfWeek: DateTime.monday,
        slot: MealSlot.lunch,
        recipe: _recipeA,
        scaleFactor: 2.0,
      );
      expect(container.read(mealPlannerProvider).entries.length, 1);

      notifier.moveEntry(
        entry.id,
        dayOfWeek: DateTime.wednesday,
        slot: MealSlot.dinner,
      );
      notifier.updateEntryScale(entry.id, 1.5);

      final updated = container.read(mealPlannerProvider).entries.first;
      expect(updated.dayOfWeek, DateTime.wednesday);
      expect(updated.slot, MealSlot.dinner);
      expect(updated.scaleFactor, 1.5);

      // Save reusable weekly plan, clear current week, then reload template.
      final template = notifier.saveCurrentWeekAsTemplate('Semana Fitness');
      expect(template, isNotNull);
      notifier.clearWeek();
      expect(container.read(mealPlannerProvider).entries, isEmpty);

      final loaded = notifier.loadSavedPlan(template!.id);
      expect(loaded, isTrue);
      expect(container.read(mealPlannerProvider).entries.length, 1);
      expect(
        container.read(mealPlannerProvider).entries.first.recipeId,
        _recipeA.id,
      );

      // Verify persistence survives a fresh ProviderContainer reload.
      final freshContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(freshContainer.dispose);
      expect(freshContainer.read(mealPlannerProvider).entries.length, 1);
      expect(freshContainer.read(mealPlannerProvider).savedPlans.length, 1);
      expect(
        freshContainer.read(mealPlannerProvider).savedPlans.first.name,
        'Semana Fitness',
      );
    });
  });

  testWidgets(
    'RecipeDetail adds scaled recipe to MealPlannerScreen, generates consolidated shopping list, and cross-checks Mi despensa',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'chefia_locale_code_v1': 'es',
        'chefia_default_unit_v1': 'metric',
        'chefia_pantry_items_v1': ['leche'],
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            recipeSearchRepositoryProvider.overrideWithValue(
              const _FixedRepo([_recipeA, _recipeB]),
            ),
          ],
          child: const ChefIaApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Search & open Pollo Salteado con Arroz.
      await tester.enterText(find.byType(TextField).first, 'pollo salteado');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 200));

      final recipeFinder = find.text('Pollo Salteado con Arroz');
      await tester.scrollUntilVisible(
        recipeFinder,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(
        tester.element(recipeFinder.first),
        alignment: 0.3,
      );
      await tester.pump();
      await tester.tap(recipeFinder.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RecipeDetailScreen), findsOneWidget);

      // Scale to 2x first, then add to weekly meal plan.
      final detailScrollable = find
          .descendant(
            of: find.byType(RecipeDetailScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('scale_chip_2x')),
        200,
        scrollable: detailScrollable,
      );
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const Key('scale_chip_2x'))),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('scale_chip_2x')));
      await tester.pump();

      await tester.drag(detailScrollable, const Offset(0, 600));
      await tester.pump();
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const Key('detail_add_to_meal_plan_btn'))),
        alignment: 0.5,
      );
      await tester.tap(find.byKey(const Key('detail_add_to_meal_plan_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const Key('detail_confirm_add_to_plan_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Jump to MealPlannerScreen via SnackBar action.
      await tester.tap(find.text('Ver plan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(MealPlannerScreen), findsOneWidget);
      expect(find.text('Pollo Salteado con Arroz'), findsOneWidget);
      expect(find.textContaining('2x'), findsOneWidget);

      // Generate consolidated shopping list (keep pantry items visible by toggling skip off
      // to verify cross-check badge & hide filter in ShoppingListScreen).
      await tester.tap(find.byKey(const Key('meal_planner_generate_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Turn off "Omitir ingredientes ya en Mi despensa" so Leche enters the list and gets flagged.
      await tester.tap(find.text('Omitir ingredientes ya en Mi despensa'));
      await tester.pump();

      await tester.tap(
        find.byKey(const Key('meal_planner_confirm_generate_btn')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(ShoppingListScreen), findsOneWidget);
      // 200 g * 2x = 400 g chicken; 120 ml * 2x = 240 ml milk flagged in pantry.
      expect(find.text('Pechuga de pollo'), findsOneWidget);
      expect(find.textContaining('400 g'), findsOneWidget);
      expect(
        find.byKey(const Key('shopping_pantry_crosscheck_banner')),
        findsOneWidget,
      );
      expect(find.text('En tu despensa'), findsOneWidget);

      // Hide items already in pantry -> Leche disappears cleanly while chicken remains!
      await tester.tap(find.byKey(const Key('shopping_hide_pantry_chip')));
      await tester.pump();
      expect(find.text('Leche entera'), findsNothing);
      expect(find.text('Pechuga de pollo'), findsOneWidget);

      // Check off chicken as purchased & add a manual item.
      await tester.tap(find.text('Pechuga de pollo'));
      await tester.pump();
      expect(find.text('Comprados'), findsOneWidget);
    },
  );
}
