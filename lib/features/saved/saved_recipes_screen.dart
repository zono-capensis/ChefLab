import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n_extension.dart';
import '../../core/providers/recipes_provider.dart';
import '../../core/widgets/recipe_card.dart';
import '../../core/widgets/recipe_editor_modal.dart';
import '../meal_planner/meal_planner_provider.dart';
import '../shopping_list/shopping_list_provider.dart';

class SavedRecipesScreen extends ConsumerWidget {
  const SavedRecipesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final savedRecipes = ref.watch(savedRecipesProvider);
    final pendingShoppingCount = ref.watch(pendingShoppingCountProvider);
    final mealPlanCount = ref.watch(mealPlanCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.savedTitle),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ActionChip(
              key: const Key('saved_open_meal_planner_chip'),
              avatar: Icon(
                Icons.calendar_month_outlined,
                size: 17,
                color: mealPlanCount > 0
                    ? colorScheme.onSecondaryContainer
                    : colorScheme.primary,
              ),
              label: Text(
                mealPlanCount > 0
                    ? l10n.mealPlannerChipCount(mealPlanCount)
                    : l10n.mealPlannerChip,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: mealPlanCount > 0
                      ? colorScheme.onSecondaryContainer
                      : colorScheme.onSurface,
                ),
              ),
              backgroundColor: mealPlanCount > 0
                  ? colorScheme.secondaryContainer
                  : colorScheme.surfaceContainerLow,
              onPressed: () => context.push('/meal-planner'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              avatar: Icon(
                Icons.shopping_cart_outlined,
                size: 17,
                color: pendingShoppingCount > 0
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.primary,
              ),
              label: Text(
                pendingShoppingCount > 0
                    ? l10n.savedShoppingChipCount(pendingShoppingCount)
                    : l10n.savedShoppingChip,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: pendingShoppingCount > 0
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurface,
                ),
              ),
              backgroundColor: pendingShoppingCount > 0
                  ? colorScheme.primaryContainer
                  : colorScheme.surfaceContainerLow,
              onPressed: () => context.push('/shopping-list'),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        key: const Key('saved_refresh_indicator'),
        onRefresh: () async {
          ref.invalidate(recipesProvider);
          ref.invalidate(savedRecipeIdsProvider);
        },
        child: savedRecipes.isEmpty
            ? LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer
                                      .withValues(alpha: 0.7),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.bookmark_border_rounded,
                                  size: 38,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                l10n.savedEmptyTitle,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.savedEmptyBody,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 20),
                              FilledButton.icon(
                                onPressed: () => context.go('/explore'),
                                icon: const Icon(Icons.explore_outlined),
                                label: Text(l10n.savedExploreButton),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: savedRecipes.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final recipe = savedRecipes[index];
                  final heroTag = 'saved-${recipe.id}';
                  return RecipeCard(
                    recipe: recipe,
                    isSaved: true,
                    heroTag: heroTag,
                    onTap: () => context.push(
                      '/recipe/${recipe.id}',
                      extra: heroTag,
                    ),
                    onEdit: () async {
                      final edited = await showRecipeEditorModal(
                        context,
                        recipe,
                      );
                      if (edited == null || !context.mounted) return;
                      ref.read(recipesProvider.notifier).updateRecipe(edited);
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.fixed,
                            duration: const Duration(seconds: 2),
                            content: Text(l10n.recipeUpdatedSnack),
                          ),
                        );
                    },
                    onDelete: () async {
                      final confirmed = await showDeleteRecipeConfirmDialog(
                        context,
                        recipe,
                      );
                      if (!confirmed || !context.mounted) return;
                      ref
                          .read(recipesProvider.notifier)
                          .deleteRecipe(recipe.id);
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.fixed,
                            duration: const Duration(seconds: 2),
                            content: Text(
                              l10n.recipeDeletedSnack(recipe.title),
                            ),
                          ),
                        );
                    },
                    onToggleSave: () {
                      ref
                          .read(savedRecipeIdsProvider.notifier)
                          .toggle(recipe.id);
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.fixed,
                            duration: const Duration(seconds: 2),
                            content: Text(
                              l10n.snackRemovedFromSaved(recipe.title),
                            ),
                          ),
                        );
                    },
                  );
                },
              ),
      ),
    );
  }
}
