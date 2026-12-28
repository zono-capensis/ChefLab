import 'package:cheflab/core/models/models.dart';
import 'package:cheflab/core/providers/recipes_provider.dart';
import 'package:cheflab/core/services/local_storage_service.dart';
import 'package:cheflab/core/services/secure_storage_service.dart';
import 'package:cheflab/features/explore/data/recipe_search_repository.dart';
import 'package:cheflab/features/explore/explore_providers.dart';
import 'package:cheflab/features/recipe_detail/recipe_detail_screen.dart';
import 'package:cheflab/main.dart';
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

const _importedRecipe = Recipe(
  id: 'imported_ceviche_01',
  title: 'Ceviche de Chicharrón Casero',
  description: 'Receta importada lista para editar o eliminar.',
  imageUrl: '',
  sourceUrl: 'https://www.youtube.com/watch?v=demo123',
  sourcePlatform: SourcePlatform.youtube,
  servings: 2,
  prepTimeMinutes: 15,
  cookTimeMinutes: 20,
  category: 'Almuerzos',
  ingredients: [
    Ingredient(
      name: 'Chicharrón crocante',
      amount: 2,
      unit: 'tazas',
      metricAmount: 300,
      metricUnit: 'g',
    ),
    Ingredient(
      name: 'Jugo de limón',
      amount: 0.5,
      unit: 'taza',
      metricAmount: 120,
      metricUnit: 'ml',
    ),
  ],
  instructions: [
    'Corta el chicharrón en cubos medianos.',
    'Mezcla con cebolla morada, cilantro y jugo de limón.',
  ],
  nutrition: NutritionInfo(
    calories: 520,
    proteinG: 30,
    carbsG: 14,
    fatG: 36,
    fiberG: 3,
    sugarG: 2,
    sodiumMg: 620,
  ),
);

void main() {
  group('Saved recipes CRUD (edit & delete with confirmation)', () {
    test(
      'RecipesNotifier updates and persists edits for both custom and saved built-in recipes, and deletes cleanly',
      () async {
        SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        final recipesNotifier = container.read(recipesProvider.notifier);
        final savedNotifier = container.read(savedRecipeIdsProvider.notifier);

        // Save custom imported recipe and edit it.
        recipesNotifier.addRecipe(_importedRecipe);
        savedNotifier.save(_importedRecipe.id);

        final editedCustom = _importedRecipe.copyWith(
          title: 'Ceviche de Chicharrón Especial',
          servings: 4,
        );
        recipesNotifier.updateRecipe(editedCustom);

        expect(
          container.read(recipeByIdProvider(_importedRecipe.id))?.title,
          'Ceviche de Chicharrón Especial',
        );
        expect(
          container.read(recipeByIdProvider(_importedRecipe.id))?.servings,
          4,
        );

        // Edit a saved built-in recipe and verify it persists in LocalStorageService.
        final builtIn = container.read(
          recipeByIdProvider('tacos-al-pastor-caseros'),
        )!;
        recipesNotifier.updateRecipe(
          builtIn.copyWith(title: 'Tacos al Pastor de la Casa'),
        );

        // Reload in a fresh ProviderContainer to confirm persistence across restarts!
        final reloaded = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(reloaded.dispose);
        expect(
          reloaded.read(recipeByIdProvider(_importedRecipe.id))?.title,
          'Ceviche de Chicharrón Especial',
        );
        expect(
          reloaded.read(recipeByIdProvider('tacos-al-pastor-caseros'))?.title,
          'Tacos al Pastor de la Casa',
        );

        // Delete the imported recipe -> removed from saved IDs, state, and persisted storage.
        reloaded.read(recipesProvider.notifier).deleteRecipe(_importedRecipe.id);
        expect(
          reloaded.read(savedRecipeIdsProvider).contains(_importedRecipe.id),
          isFalse,
        );
        expect(reloaded.read(recipeByIdProvider(_importedRecipe.id)), isNull);
      },
    );

    testWidgets(
      'My Recipes allows editing a saved recipe and deleting it after confirmation dialog',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
        final prefs = await SharedPreferences.getInstance();
        final storage = LocalStorageService(prefs);
        await storage.saveCustomRecipes([_importedRecipe]);
        await storage.saveSavedRecipeIds({
          _importedRecipe.id,
          'tacos-al-pastor-caseros',
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              secureKeyStorageProvider.overrideWithValue(
                InMemorySecureKeyStorage(),
              ),
              recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
            ],
            child: const ChefIaApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Open Mis recetas tab.
        await tester.tap(find.text('Mis recetas'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Ceviche de Chicharrón Casero'), findsOneWidget);

        // Tap Edit on the imported recipe card.
        final editBtn = find.byKey(
          const Key('recipe_card_edit_imported_ceviche_01'),
        );
        await Scrollable.ensureVisible(
          tester.element(editBtn),
          alignment: 0.3,
        );
        await tester.pump();
        await tester.tap(editBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Update title and save.
        await tester.enterText(
          find.byKey(const Key('recipe_editor_title_field')),
          'Ceviche de Chicharrón Editado',
        );
        await tester.tap(find.byKey(const Key('recipe_editor_save_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Ceviche de Chicharrón Editado'), findsOneWidget);
        expect(find.text('Ceviche de Chicharrón Casero'), findsNothing);

        // Tap Delete -> cancel first keeps the recipe.
        final deleteBtn = find.byKey(
          const Key('recipe_card_delete_imported_ceviche_01'),
        );
        await Scrollable.ensureVisible(
          tester.element(deleteBtn),
          alignment: 0.3,
        );
        await tester.pump();
        await tester.tap(deleteBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.byKey(const Key('delete_recipe_confirm_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancelar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Ceviche de Chicharrón Editado'), findsOneWidget);

        // Tap Delete again -> confirm removes the recipe completely.
        await tester.tap(deleteBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byKey(const Key('delete_recipe_confirm_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Ceviche de Chicharrón Editado'), findsNothing);
      },
    );

    testWidgets(
      'RecipeDetailScreen exposes Edit and Delete actions for saved recipes and pops after confirming deletion',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({'chefia_locale_code_v1': 'es'});
        final prefs = await SharedPreferences.getInstance();
        final storage = LocalStorageService(prefs);
        await storage.saveCustomRecipes([_importedRecipe]);
        await storage.saveSavedRecipeIds({_importedRecipe.id});

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              secureKeyStorageProvider.overrideWithValue(
                InMemorySecureKeyStorage(),
              ),
              recipeSearchRepositoryProvider.overrideWithValue(_EmptySearchRepo()),
            ],
            child: const ChefIaApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Go to Mis recetas and open detail screen.
        await tester.tap(find.text('Mis recetas'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        final cardTitle = find.text('Ceviche de Chicharrón Casero');
        await Scrollable.ensureVisible(
          tester.element(cardTitle),
          alignment: 0.3,
        );
        await tester.pump();
        await tester.tap(cardTitle);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(RecipeDetailScreen), findsOneWidget);
        expect(find.byKey(const Key('detail_edit_recipe_btn')), findsOneWidget);
        expect(
          find.byKey(const Key('detail_delete_recipe_btn')),
          findsOneWidget,
        );

        // Edit from Detail screen.
        await tester.tap(find.byKey(const Key('detail_edit_recipe_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(
          find.byKey(const Key('recipe_editor_title_field')),
          'Ceviche Editado en Detalle',
        );
        await tester.tap(find.byKey(const Key('recipe_editor_save_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Ceviche Editado en Detalle'), findsOneWidget);

        // Delete from Detail screen -> pops back to Mis recetas (empty state).
        await tester.tap(find.byKey(const Key('detail_delete_recipe_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.byKey(const Key('delete_recipe_confirm_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('delete_recipe_confirm_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(RecipeDetailScreen), findsNothing);
        expect(find.text('Ceviche Editado en Detalle'), findsNothing);
      },
    );
  });
}
