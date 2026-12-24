import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/mock_recipes.dart';
import '../../core/l10n/l10n_extension.dart';
import '../../core/models/models.dart';
import '../../core/providers/gemini_key_provider.dart';
import '../../core/providers/recipes_provider.dart';
import '../../core/widgets/gemini_key_onboarding_dialog.dart';
import '../../core/widgets/recipe_card.dart';
import '../../core/widgets/recipe_image.dart';
import '../importer/data/recipe_import_service.dart';
import '../pantry/pantry_provider.dart';
import 'explore_providers.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(exploreFilterProvider).query,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(exploreRemoteProvider.notifier).loadInitialIfNeeded();
      ref.read(aiSuggestionsProvider.notifier).loadInitialIfNeeded();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handlePullToRefresh() async {
    ref.read(exploreShuffleSeedProvider.notifier).reshuffle();
    final tasks = <Future<void>>[
      ref.read(exploreRemoteProvider.notifier).fetchNow(),
    ];
    final key = await ref.read(geminiApiKeyProvider.notifier).ensureLoaded();
    if (!mounted) return;
    if (key != null && key.trim().isNotEmpty) {
      tasks.add(ref.read(aiSuggestionsProvider.notifier).refreshSuggestions());
    }
    await Future.wait(tasks);
  }

  Future<void> _configureKeyAndLoadSuggestions() async {
    final isInvalid =
        ref.read(aiSuggestionsProvider).errorKind ==
        RecipeImportErrorKind.invalidApiKey;
    final saved = await showGeminiKeyOnboardingDialog(
      context,
      isInvalidKey: isInvalid,
    );
    if (!mounted || !saved) return;
    if (!ref.read(aiSuggestionsProvider).isLoading) {
      await ref.read(aiSuggestionsProvider.notifier).refreshSuggestions();
    }
  }

  Future<void> _refreshFiveAiSuggestions() async {
    final hasKey = ref.read(geminiApiKeyProvider).hasKey;
    if (!hasKey) {
      await _configureKeyAndLoadSuggestions();
      return;
    }
    await ref.read(aiSuggestionsProvider.notifier).refreshSuggestions();
  }

  void _clearFilters() {
    _searchController.clear();
    ref.read(exploreFilterProvider.notifier).reset();
    ref.read(exploreRemoteProvider.notifier).fetchNow();
  }

  Future<void> _generateWithAi(String query) async {
    final l10n = context.l10n;
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(l10n.exploreMinCharsToGenerate),
          ),
        );
      return;
    }

    final keyReady = await ensureGeminiApiKeyConfigured(context, ref);
    if (!mounted || !keyReady) return;

    final generated = await ref
        .read(exploreRemoteProvider.notifier)
        .generateRecipeForQuery(trimmed);
    if (!mounted) return;
    if (generated != null) {
      context.push('/recipe/${generated.id}');
      return;
    }

    final latestRemote = ref.read(exploreRemoteProvider);
    if (latestRemote.generateErrorKind == RecipeImportErrorKind.invalidApiKey) {
      final updatedKey = await showGeminiKeyOnboardingDialog(
        context,
        isInvalidKey: true,
      );
      if (!mounted || !updatedKey) return;
      final retried = await ref
          .read(exploreRemoteProvider.notifier)
          .generateRecipeForQuery(trimmed);
      if (!mounted || retried == null) return;
      context.push('/recipe/${retried.id}');
    }
  }

  Future<void> _configureKeyAndGenerate(String query) async {
    final isInvalid =
        ref.read(exploreRemoteProvider).generateErrorKind ==
        RecipeImportErrorKind.invalidApiKey;
    final saved = await showGeminiKeyOnboardingDialog(
      context,
      isInvalidKey: isInvalid,
    );
    if (!mounted || !saved) return;
    await _generateWithAi(query);
  }

  void _toggleSaveWithFeedback(Recipe recipe, bool wasSaved) {
    final l10n = context.l10n;
    ref.read(savedRecipeIdsProvider.notifier).toggleRecipe(recipe);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.fixed,
          duration: const Duration(seconds: 2),
          content: Text(
            wasSaved
                ? l10n.snackRemovedFromSaved(recipe.title)
                : l10n.snackSavedToSaved(recipe.title),
          ),
        ),
      );
  }

  Widget _buildRecipeSliver({
    required List<ExploreRecipeSuggestion> items,
    required Set<String> savedIds,
    required String sectionKey,
  }) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.crossAxisExtent;
          final crossAxisCount = width >= 900
              ? 3
              : width >= 600
              ? 2
              : 1;

          if (crossAxisCount == 1) {
            return SliverList.separated(
              itemCount: items.length,
              separatorBuilder: (context, index) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final item = items[index];
                final recipe = item.recipe;
                final isSaved = savedIds.contains(recipe.id);
                final heroTag = 'explore-$sectionKey-${recipe.id}';
                return RecipeCard(
                  recipe: recipe,
                  isSaved: isSaved,
                  heroTag: heroTag,
                  pantryMatchCount: item.pantryMatchCount,
                  onTap: () => context.push(
                    '/recipe/${recipe.id}',
                    extra: heroTag,
                  ),
                  onToggleSave: () => _toggleSaveWithFeedback(recipe, isSaved),
                );
              },
            );
          }

          return SliverGrid.builder(
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 0.76,
            ),
            itemBuilder: (context, index) {
              final item = items[index];
              final recipe = item.recipe;
              final isSaved = savedIds.contains(recipe.id);
              final heroTag = 'explore-$sectionKey-${recipe.id}';
              return RecipeCard(
                recipe: recipe,
                isSaved: isSaved,
                heroTag: heroTag,
                pantryMatchCount: item.pantryMatchCount,
                onTap: () => context.push(
                  '/recipe/${recipe.id}',
                  extra: heroTag,
                ),
                onToggleSave: () => _toggleSaveWithFeedback(recipe, isSaved),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final filter = ref.watch(exploreFilterProvider);
    final remoteState = ref.watch(exploreRemoteProvider);
    final aiSuggestionsState = ref.watch(aiSuggestionsProvider);
    final geminiKeyState = ref.watch(geminiApiKeyProvider);
    final sections = ref.watch(exploreSectionsProvider);
    final savedIds = ref.watch(savedRecipeIdsProvider);
    final pantryItems = ref.watch(pantryProvider);
    final hasPantryItems = sections.hasPantryItems;

    // Refresh remote suggestions automatically when Mi despensa changes from its tab.
    ref.listen<List<String>>(pantryProvider, (previous, next) {
      if (previous != null && previous != next) {
        ref.read(exploreRemoteProvider.notifier).scheduleDebouncedSearch();
      }
    });

    // Automatically fetch 5 AI suggestions as soon as the user configures a BYOK key
    // (ignoring initial async hydration from secure storage, handled by loadInitialIfNeeded).
    ref.listen<GeminiApiKeyState>(geminiApiKeyProvider, (previous, next) {
      if (previous != null &&
          previous.isLoaded &&
          !previous.hasKey &&
          next.hasKey) {
        ref.read(aiSuggestionsProvider.notifier).refreshSuggestions();
      }
    });

    // Keep search field synced when filters are reset programmatically (e.g. from Adapt fallback).
    ref.listen<String>(exploreFilterProvider.select((f) => f.query), (
      previous,
      next,
    ) {
      if (_searchController.text != next) {
        _searchController.text = next;
      }
    });

    return Scaffold(
      body: RefreshIndicator(
        key: const Key('explore_refresh_indicator'),
        onRefresh: _handlePullToRefresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
          SliverAppBar(
            floating: true,
            snap: true,
            titleSpacing: 16,
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.soup_kitchen_rounded,
                    color: colorScheme.onPrimaryContainer,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.appTitle,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      Text(
                        l10n.exploreSubtitle,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: ActionChip(
                  avatar: Icon(
                    Icons.kitchen_rounded,
                    size: 17,
                    color: hasPantryItems
                        ? colorScheme.onSecondaryContainer
                        : colorScheme.primary,
                  ),
                  label: Text(
                    hasPantryItems
                        ? l10n.explorePantryChipCount(pantryItems.length)
                        : l10n.explorePantryChip,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: hasPantryItems
                          ? colorScheme.onSecondaryContainer
                          : colorScheme.onSurface,
                    ),
                  ),
                  backgroundColor: hasPantryItems
                      ? colorScheme.secondaryContainer
                      : colorScheme.surfaceContainerLow,
                  side: BorderSide(
                    color: hasPantryItems
                        ? colorScheme.secondary.withValues(alpha: 0.4)
                        : colorScheme.outlineVariant,
                  ),
                  onPressed: () => context.go('/pantry'),
                ),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  ref.read(exploreFilterProvider.notifier).setQuery(value);
                  ref
                      .read(exploreRemoteProvider.notifier)
                      .scheduleDebouncedSearch();
                },
                onSubmitted: (_) {
                  ref.read(exploreRemoteProvider.notifier).fetchNow();
                },
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.exploreSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: filter.query.isNotEmpty
                      ? IconButton(
                          tooltip: l10n.exploreClearSearchTooltip,
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(exploreFilterProvider.notifier)
                                .setQuery('');
                            ref.read(exploreRemoteProvider.notifier).fetchNow();
                          },
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 50,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: exploreCategories.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final category = exploreCategories[index];
                  final isSelected = filter.selectedCategory == category;
                  return FilterChip(
                    label: Text(localizedExploreCategory(category, l10n)),
                    selected: isSelected,
                    showCheckmark: false,
                    onSelected: (_) {
                      ref
                          .read(exploreFilterProvider.notifier)
                          .setCategory(category);
                      ref.read(exploreRemoteProvider.notifier).fetchNow();
                    },
                  );
                },
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 48,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                scrollDirection: Axis.horizontal,
                itemCount: DietTag.values.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final diet = DietTag.values[index];
                  final isSelected = filter.selectedDiets.contains(diet.key);
                  return FilterChip(
                    label: Text('${diet.emoji} ${diet.localizedLabel(l10n)}'),
                    selected: isSelected,
                    showCheckmark: true,
                    selectedColor: colorScheme.secondaryContainer,
                    onSelected: (_) {
                      ref
                          .read(exploreFilterProvider.notifier)
                          .toggleDiet(diet.key);
                      ref.read(exploreRemoteProvider.notifier).fetchNow();
                    },
                  );
                },
              ),
            ),
          ),
          if (filter.postWorkoutContext != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: _PostWorkoutContextBanner(
                  contextInfo: filter.postWorkoutContext!,
                  onDismiss: () {
                    ref
                        .read(exploreFilterProvider.notifier)
                        .clearPostWorkoutContext();
                  },
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: _AiSuggestionsSection(
                state: aiSuggestionsState,
                hasApiKey: geminiKeyState.hasKey,
                savedIds: savedIds,
                onRefreshFive: _refreshFiveAiSuggestions,
                onConfigureKey: _configureKeyAndLoadSuggestions,
                onOpenSettings: () => context.go('/settings'),
                onOpenRecipe: (recipe, heroTag) => context.push(
                  '/recipe/${recipe.id}',
                  extra: heroTag,
                ),
                onToggleSave: _toggleSaveWithFeedback,
              ),
            ),
          ),
          if (remoteState.isLoading)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        backgroundColor: colorScheme.surfaceContainerHigh,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.exploreSearchingOnline,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (remoteState.errorMessage != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: _OfflineErrorBanner(
                  message: remoteState.errorMessage!,
                  isNetworkError: remoteState.isNetworkError,
                  onRetry: () {
                    ref.read(exploreRemoteProvider.notifier).fetchNow();
                  },
                ),
              ),
            ),
          if (sections.isEmpty && remoteState.isLoading)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              sliver: SliverList.separated(
                itemCount: 2,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 16),
                itemBuilder: (context, index) => const _RecipeCardSkeleton(),
              ),
            )
          else if (sections.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 56,
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.6,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.exploreEmptyTitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        filter.query.trim().length >= 2
                            ? l10n.exploreEmptyWithQuery(filter.query.trim())
                            : l10n.exploreEmptyDefault,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (remoteState.isGeneratingAi &&
                          remoteState.isGeneratingSlow) ...[
                        const SizedBox(height: 12),
                        _BackendWakingHintPill(text: l10n.backendWakingHint),
                      ],
                      if (remoteState.generateError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          remoteState.generateErrorKind?.localizedMessage(
                                l10n,
                              ) ??
                              remoteState.generateError!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (remoteState.generateErrorKind ==
                            RecipeImportErrorKind.serviceUnavailable) ...[
                          const SizedBox(height: 4),
                          Text(
                            l10n.backendOfflineLocalFallbackNote,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (remoteState.isGenerateAuthError) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () => _configureKeyAndGenerate(
                                  filter.query.trim(),
                                ),
                                icon: const Icon(Icons.key_rounded, size: 18),
                                label: Text(l10n.byokConfigureKeyBtn),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => context.go('/settings'),
                                icon: const Icon(
                                  Icons.settings_outlined,
                                  size: 18,
                                ),
                                label: Text(l10n.importerGoToSettings),
                              ),
                            ],
                          ),
                        ],
                      ],
                      const SizedBox(height: 16),
                      if (filter.query.trim().length >= 2) ...[
                        FilledButton.icon(
                          onPressed: remoteState.isGeneratingAi
                              ? null
                              : () => _generateWithAi(filter.query.trim()),
                          icon: remoteState.isGeneratingAi
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: colorScheme.onPrimary,
                                  ),
                                )
                              : const Icon(Icons.auto_awesome_rounded),
                          label: Text(
                            remoteState.isGeneratingAi
                                ? l10n.exploreGeneratingWithAi
                                : l10n.exploreGenerateForQuery(
                                    filter.query.trim(),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      FilledButton.tonalIcon(
                        onPressed: _clearFilters,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(l10n.exploreClearFilters),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (hasPantryItems) ...[
            // Section A: "Con tus ingredientes"
            SliverToBoxAdapter(
              child: _SectionBannerHeader(
                icon: Icons.kitchen_rounded,
                title: l10n.exploreWithYourIngredients,
                subtitle: sections.pantryMatching.isNotEmpty
                    ? l10n.exploreWithYourIngredientsSub
                    : l10n.exploreWithYourIngredientsEmpty,
                count: sections.pantryMatching.length,
                accentColor: colorScheme.secondary,
              ),
            ),
            if (sections.pantryMatching.isNotEmpty)
              _buildRecipeSliver(
                items: sections.pantryMatching,
                savedIds: savedIds,
                sectionKey: 'pantry',
              ),

            // Clear visual separator + Section B: "Otras recetas para descubrir"
            if (sections.otherRecipes.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          l10n.exploreMoreInspiration,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _SectionBannerHeader(
                  icon: Icons.explore_outlined,
                  title: l10n.exploreOtherRecipes,
                  subtitle: l10n.exploreOtherRecipesSub,
                  count: sections.otherRecipes.length,
                  accentColor: colorScheme.primary,
                ),
              ),
              _buildRecipeSliver(
                items: sections.otherRecipes,
                savedIds: savedIds,
                sectionKey: 'other',
              ),
            ],
          ] else ...[
            // Empty pantry: random shuffled order without separator
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        filter.selectedCategory == 'Todas'
                            ? l10n.exploreDiscoverRecipes
                            : localizedExploreCategory(
                                filter.selectedCategory,
                                l10n,
                              ),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (sections.otherRecipes.length > 1)
                      TextButton.icon(
                        onPressed: () {
                          ref
                              .read(exploreShuffleSeedProvider.notifier)
                              .reshuffle();
                        },
                        icon: const Icon(Icons.shuffle_rounded, size: 18),
                        label: Text(l10n.exploreShuffle),
                      )
                    else
                      Text(
                        sections.otherRecipes.length == 1
                            ? l10n.exploreRecipeCountOne
                            : l10n.exploreRecipeCountMany(
                                sections.otherRecipes.length,
                              ),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            _buildRecipeSliver(
              items: sections.otherRecipes,
              savedIds: savedIds,
              sectionKey: 'discover',
            ),
          ],
          if (!sections.isEmpty && filter.query.trim().isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                child: _GenerateRecipeFooterCard(
                  query: filter.query.trim(),
                  isGenerating: remoteState.isGeneratingAi,
                  isGeneratingSlow: remoteState.isGeneratingSlow,
                  errorMessage: remoteState.generateError,
                  errorKind: remoteState.generateErrorKind,
                  isAuthError: remoteState.isGenerateAuthError,
                  onGenerate: () => _generateWithAi(filter.query.trim()),
                  onConfigureKey: () =>
                      _configureKeyAndGenerate(filter.query.trim()),
                  onOpenSettings: () => context.go('/settings'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AiSuggestionsSection extends StatelessWidget {
  const _AiSuggestionsSection({
    required this.state,
    required this.hasApiKey,
    required this.savedIds,
    required this.onRefreshFive,
    required this.onConfigureKey,
    required this.onOpenSettings,
    required this.onOpenRecipe,
    required this.onToggleSave,
  });

  final AiSuggestionsState state;
  final bool hasApiKey;
  final Set<String> savedIds;
  final VoidCallback onRefreshFive;
  final VoidCallback onConfigureKey;
  final VoidCallback onOpenSettings;
  final void Function(Recipe recipe, String heroTag) onOpenRecipe;
  final void Function(Recipe recipe, bool wasSaved) onToggleSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final displayError =
        state.errorKind?.localizedMessage(l10n) ?? state.errorMessage;

    return Column(
      key: const Key('explore_ai_suggestions_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.exploreAiSuggestionsTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    l10n.exploreAiSuggestionsSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (hasApiKey)
              FilledButton.tonalIcon(
                key: const Key('explore_ai_refresh_5_btn'),
                onPressed: state.isLoading ? null : onRefreshFive,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  visualDensity: VisualDensity.compact,
                ),
                icon: state.isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 17),
                label: Text(l10n.exploreAiRefreshFiveBtn),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (!hasApiKey)
          Card(
            key: const Key('explore_ai_suggestions_no_key_card'),
            color: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.vpn_key_outlined,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.exploreAiNoKeyTitle,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.exploreAiNoKeyBody,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilledButton.tonalIcon(
                        key: const Key('explore_ai_configure_key_btn'),
                        onPressed: onConfigureKey,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.key_rounded, size: 16),
                        label: Text(l10n.byokConfigureKeyBtn),
                      ),
                      OutlinedButton.icon(
                        key: const Key('explore_ai_go_settings_btn'),
                        onPressed: onOpenSettings,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.settings_outlined, size: 16),
                        label: Text(l10n.importerGoToSettings),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          )
        else if (state.isLoading && state.recipes.isEmpty)
          Card(
            color: colorScheme.primaryContainer.withValues(alpha: 0.35),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.exploreAiLoadingFive,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (state.isSlowWait) ...[
                    const SizedBox(height: 10),
                    _BackendWakingHintPill(text: l10n.backendWakingHint),
                  ],
                ],
              ),
            ),
          )
        else if (displayError != null && state.recipes.isEmpty)
          Card(
            color: colorScheme.errorContainer.withValues(alpha: 0.45),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayError,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (state.errorKind ==
                      RecipeImportErrorKind.serviceUnavailable) ...[
                    const SizedBox(height: 4),
                    Text(
                      l10n.backendOfflineLocalFallbackNote,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onErrorContainer.withValues(
                          alpha: 0.85,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (state.isAuthError)
                        FilledButton.tonalIcon(
                          onPressed: onConfigureKey,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          icon: const Icon(Icons.key_rounded, size: 16),
                          label: Text(l10n.byokConfigureKeyBtn),
                        )
                      else
                        FilledButton.tonalIcon(
                          onPressed: onRefreshFive,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: Text(l10n.exploreRetry),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          )
        else if (state.recipes.isNotEmpty) ...[
          if (state.isLoading) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 3,
                backgroundColor: colorScheme.surfaceContainerHigh,
              ),
            ),
            if (state.isSlowWait) ...[
              const SizedBox(height: 8),
              _BackendWakingHintPill(text: l10n.backendWakingHint),
            ],
            const SizedBox(height: 8),
          ] else if (displayError != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                displayError,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          SizedBox(
            height: 214,
            child: ListView.separated(
              key: const Key('explore_ai_suggestions_list'),
              scrollDirection: Axis.horizontal,
              itemCount: state.recipes.length,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final recipe = state.recipes[index];
                final isSaved = savedIds.contains(recipe.id);
                final heroTag = 'explore-ai-${recipe.id}';
                return _AiSuggestionCard(
                  recipe: recipe,
                  isSaved: isSaved,
                  heroTag: heroTag,
                  onTap: () => onOpenRecipe(recipe, heroTag),
                  onToggleSave: () => onToggleSave(recipe, isSaved),
                );
              },
            ),
          ),
        ] else
          Card(
            color: colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.exploreAiEmptyPrompt,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.tonal(
                    onPressed: onRefreshFive,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Text(l10n.exploreAiRefreshFiveBtn),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _AiSuggestionCard extends StatelessWidget {
  const _AiSuggestionCard({
    required this.recipe,
    required this.isSaved,
    required this.heroTag,
    required this.onTap,
    required this.onToggleSave,
  });

  final Recipe recipe;
  final bool isSaved;
  final String heroTag;
  final VoidCallback onTap;
  final VoidCallback onToggleSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SizedBox(
      width: 210,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 112,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: heroTag,
                      child: RecipeImage(
                        imageUrl: recipe.imageUrl,
                        category: recipe.category,
                      ),
                    ),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(
                            alpha: 0.92,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 12,
                              color: colorScheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              l10n.localeName == 'en' ? 'AI' : 'IA',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onPrimaryContainer,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: colorScheme.surface.withValues(alpha: 0.9),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: isSaved
                              ? l10n.recipeCardRemoveTooltip
                              : l10n.recipeCardSaveTooltip,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 32,
                          ),
                          onPressed: onToggleSave,
                          icon: Icon(
                            isSaved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            size: 18,
                            color: isSaved
                                ? colorScheme.primary
                                : colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${recipe.totalTimeMinutes} min',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            Icons.local_fire_department_outlined,
                            size: 13,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              '${recipe.nutrition.calories} kcal',
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PostWorkoutContextBanner extends StatelessWidget {
  const _PostWorkoutContextBanner({
    required this.contextInfo,
    required this.onDismiss,
  });

  final PostWorkoutContext contextInfo;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bannerText =
        (contextInfo.kcalBurned != null && contextInfo.kcalBurned! > 0)
        ? l10n.explorePostWorkoutKcal(contextInfo.kcalBurned!)
        : l10n.explorePostWorkoutDefault;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.tertiary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: colorScheme.tertiary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.fitness_center_rounded,
              size: 18,
              color: colorScheme.onTertiaryContainer,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bannerText,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onTertiaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  l10n.explorePostWorkoutSubtitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onTertiaryContainer.withValues(
                      alpha: 0.85,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.explorePostWorkoutDismissTooltip,
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: colorScheme.onTertiaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _GenerateRecipeFooterCard extends StatelessWidget {
  const _GenerateRecipeFooterCard({
    required this.query,
    required this.isGenerating,
    this.isGeneratingSlow = false,
    required this.errorMessage,
    this.errorKind,
    required this.isAuthError,
    required this.onGenerate,
    required this.onConfigureKey,
    required this.onOpenSettings,
  });

  final String query;
  final bool isGenerating;
  final bool isGeneratingSlow;
  final String? errorMessage;
  final RecipeImportErrorKind? errorKind;
  final bool isAuthError;
  final VoidCallback onGenerate;
  final VoidCallback onConfigureKey;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final displayError = errorKind?.localizedMessage(l10n) ?? errorMessage;

    return Card(
      color: colorScheme.primaryContainer.withValues(alpha: 0.42),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 20,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.exploreNotWhatLookingFor(query),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            if (isGenerating && isGeneratingSlow) ...[
              const SizedBox(height: 10),
              _BackendWakingHintPill(text: l10n.backendWakingHint),
            ],
            if (displayError != null) ...[
              const SizedBox(height: 10),
              Text(
                displayError,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (errorKind == RecipeImportErrorKind.serviceUnavailable) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.backendOfflineLocalFallbackNote,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (isAuthError) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: onConfigureKey,
                      icon: const Icon(Icons.key_rounded, size: 18),
                      label: Text(l10n.byokConfigureKeyBtn),
                    ),
                    OutlinedButton.icon(
                      onPressed: onOpenSettings,
                      icon: const Icon(Icons.settings_outlined, size: 18),
                      label: Text(l10n.importerGoToSettings),
                    ),
                  ],
                ),
              ],
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: isGenerating ? null : onGenerate,
              icon: isGenerating
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(
                isGenerating
                    ? l10n.exploreGeneratingWithAi
                    : l10n.exploreGenerateForQuery(query),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackendWakingHintPill extends StatelessWidget {
  const _BackendWakingHintPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.hourglass_top_rounded,
            size: 18,
            color: colorScheme.onTertiaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onTertiaryContainer,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionBannerHeader extends StatelessWidget {
  const _SectionBannerHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.accentColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final int count;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineErrorBanner extends StatelessWidget {
  const _OfflineErrorBanner({
    required this.message,
    required this.isNetworkError,
    required this.onRetry,
  });

  final String message;
  final bool isNetworkError;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      color: colorScheme.errorContainer.withValues(alpha: 0.55),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(
              isNetworkError
                  ? Icons.wifi_off_rounded
                  : Icons.cloud_off_rounded,
              color: colorScheme.onErrorContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(context.l10n.exploreRetry),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecipeCardSkeleton extends StatelessWidget {
  const _RecipeCardSkeleton();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final boxColor = colorScheme.surfaceContainerHigh;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: Container(color: boxColor),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 18,
                  width: 220,
                  decoration: BoxDecoration(
                    color: boxColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 13,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: boxColor.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      height: 14,
                      width: 64,
                      decoration: BoxDecoration(
                        color: boxColor.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      height: 14,
                      width: 78,
                      decoration: BoxDecoration(
                        color: boxColor.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
