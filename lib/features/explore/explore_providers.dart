import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_config.dart';
import '../../core/models/models.dart';
import '../../core/providers/gemini_key_provider.dart';
import '../../core/providers/recipes_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/deep_link_handler.dart';
import '../../core/utils/text_normalizer.dart';
import '../importer/data/recipe_import_service.dart';
import '../importer/importer_providers.dart';
import '../pantry/pantry_provider.dart';
import 'data/latam_recipe_catalog.dart';
import 'data/recipe_api_mapper.dart';
import 'data/recipe_search_repository.dart';
import 'data/remote_recipe_repository.dart';

/// Singleton lazy-loaded catalog for `assets/recipes/latam_recipes.json`.
final latamRecipeCatalogProvider = Provider<LatamRecipeCatalog>(
  (ref) => LatamRecipeCatalog(),
);

/// Repository provider for hybrid recipe search (Latam 200-recipe JSON + Spoonacular + TheMealDB).
final recipeSearchRepositoryProvider = Provider<RecipeSearchRepository>((ref) {
  final converter = ref.watch(unitConverterProvider);
  final latamCatalog = ref.watch(latamRecipeCatalogProvider);
  return RemoteRecipeRepository(
    mapper: RecipeApiMapper(converter: converter),
    latamCatalog: latamCatalog,
  );
});

/// Contextual metadata displayed when ChefLab is opened via a FormLab post-workout deep link.
class PostWorkoutContext {
  const PostWorkoutContext({this.kcalBurned});

  final int? kcalBurned;

  String get bannerLabel {
    if (kcalBurned != null && kcalBurned! > 0) {
      return 'Post-entreno: ~$kcalBurned kcal quemadas';
    }
    return 'Post-entreno: recetas recomendadas para recuperarte';
  }
}

class ExploreFilterState {
  const ExploreFilterState({
    this.query = '',
    this.selectedCategory = 'Todas',
    this.selectedDiets = const {},
    this.postWorkoutContext,
  });

  final String query;
  final String selectedCategory;
  final Set<String> selectedDiets;
  final PostWorkoutContext? postWorkoutContext;

  ExploreFilterState copyWith({
    String? query,
    String? selectedCategory,
    Set<String>? selectedDiets,
    PostWorkoutContext? postWorkoutContext,
    bool clearPostWorkoutContext = false,
  }) {
    return ExploreFilterState(
      query: query ?? this.query,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      selectedDiets: selectedDiets ?? this.selectedDiets,
      postWorkoutContext: clearPostWorkoutContext
          ? null
          : (postWorkoutContext ?? this.postWorkoutContext),
    );
  }
}

class ExploreFilterNotifier extends Notifier<ExploreFilterState> {
  @override
  ExploreFilterState build() => const ExploreFilterState();

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void setCategory(String category) {
    state = state.copyWith(selectedCategory: category);
  }

  void toggleDiet(String dietKey) {
    final next = Set<String>.from(state.selectedDiets);
    if (!next.add(dietKey)) {
      next.remove(dietKey);
    }
    state = state.copyWith(selectedDiets: Set<String>.unmodifiable(next));
  }

  /// Clears text & meal-type filters and selects a single diet (used from Adapt fallback).
  void filterBySingleDiet(String dietKey) {
    state = ExploreFilterState(
      query: '',
      selectedCategory: 'Todas',
      selectedDiets: {dietKey},
    );
  }

  /// Applies diet filter and optional post-workout context received from a FormLab deep link.
  void applyFormLabDeepLink(FormLabRecipesDeepLink link) {
    final dietKey = link.resolvedDietTagKey;
    state = ExploreFilterState(
      query: '',
      selectedCategory: 'Todas',
      selectedDiets: dietKey != null ? {dietKey} : const {},
      postWorkoutContext: link.postWorkout
          ? PostWorkoutContext(kcalBurned: link.kcalBurned)
          : null,
    );
  }

  void clearPostWorkoutContext() {
    state = state.copyWith(clearPostWorkoutContext: true);
  }

  void reset() {
    state = const ExploreFilterState();
  }
}

final exploreFilterProvider =
    NotifierProvider<ExploreFilterNotifier, ExploreFilterState>(
      ExploreFilterNotifier.new,
    );

/// Holds the random seed used when Mi Despensa is empty so order stays stable
/// across rebuilds until the user taps "Mezclar".
class ExploreShuffleSeedNotifier extends Notifier<int> {
  final Random _random = Random();

  @override
  int build() => _random.nextInt(1 << 30);

  void reshuffle() {
    var next = _random.nextInt(1 << 30);
    if (next == state) {
      next = (next + 1) & 0x3fffffff;
    }
    state = next;
  }
}

final exploreShuffleSeedProvider =
    NotifierProvider<ExploreShuffleSeedNotifier, int>(
      ExploreShuffleSeedNotifier.new,
    );

/// Async UI state for remote recipe discovery, debounced search, and ChefLab AI generation fallback.
class ExploreRemoteState {
  const ExploreRemoteState({
    this.recipes = const [],
    this.isLoading = false,
    this.errorMessage,
    this.isNetworkError = false,
    this.hasFetchedOnce = false,
    this.isGeneratingAi = false,
    this.isGeneratingSlow = false,
    this.generateError,
    this.generateErrorKind,
    this.isGenerateAuthError = false,
  });

  final List<Recipe> recipes;
  final bool isLoading;
  final String? errorMessage;
  final bool isNetworkError;
  final bool hasFetchedOnce;
  final bool isGeneratingAi;
  final bool isGeneratingSlow;
  final String? generateError;
  final RecipeImportErrorKind? generateErrorKind;
  final bool isGenerateAuthError;

  ExploreRemoteState copyWith({
    List<Recipe>? recipes,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    bool? isNetworkError,
    bool? hasFetchedOnce,
    bool? isGeneratingAi,
    bool? isGeneratingSlow,
    String? generateError,
    RecipeImportErrorKind? generateErrorKind,
    bool clearGenerateError = false,
    bool? isGenerateAuthError,
  }) {
    return ExploreRemoteState(
      recipes: recipes ?? this.recipes,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isNetworkError: isNetworkError ?? this.isNetworkError,
      hasFetchedOnce: hasFetchedOnce ?? this.hasFetchedOnce,
      isGeneratingAi: isGeneratingAi ?? this.isGeneratingAi,
      isGeneratingSlow: isGeneratingSlow ?? this.isGeneratingSlow,
      generateError: clearGenerateError
          ? null
          : (generateError ?? this.generateError),
      generateErrorKind: clearGenerateError
          ? null
          : (generateErrorKind ?? this.generateErrorKind),
      isGenerateAuthError: clearGenerateError
          ? false
          : (isGenerateAuthError ?? this.isGenerateAuthError),
    );
  }
}

class ExploreRemoteNotifier extends Notifier<ExploreRemoteState> {
  static const Duration searchDebounceDuration = Duration(milliseconds: 500);

  Timer? _debounceTimer;
  Timer? _generateColdStartTimer;
  int _activeRequestId = 0;
  bool _disposed = false;

  @override
  ExploreRemoteState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _debounceTimer?.cancel();
      _generateColdStartTimer?.cancel();
    });
    return const ExploreRemoteState();
  }

  /// Triggers an initial remote load once if nothing has been fetched yet.
  void loadInitialIfNeeded() {
    if (state.hasFetchedOnce || state.isLoading) return;
    fetchNow();
  }

  /// Debounces remote search by 500ms while the user types in the search bar.
  void scheduleDebouncedSearch() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(searchDebounceDuration, fetchNow);
  }

  /// Immediately fetches remote recipes matching the current filters & pantry.
  Future<void> fetchNow() async {
    _debounceTimer?.cancel();
    if (_disposed) return;

    final requestId = ++_activeRequestId;
    final filter = ref.read(exploreFilterProvider);
    final pantryItems = ref.read(pantryProvider);
    final repository = ref.read(recipeSearchRepositoryProvider);

    final trimmedQuery = filter.query.trim();
    final selectedCategory = filter.selectedCategory;

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearGenerateError: true,
      isNetworkError: false,
    );

    try {
      final List<Recipe> fetched;
      if (trimmedQuery.isEmpty &&
          selectedCategory == 'Todas' &&
          filter.selectedDiets.isEmpty &&
          pantryItems.isEmpty) {
        fetched = await repository.getRandomRecipes(limit: 14);
      } else {
        fetched = await repository.searchRecipes(
          query: trimmedQuery.isEmpty ? null : trimmedQuery,
          category: selectedCategory == 'Todas' ? null : selectedCategory,
          dietTags: filter.selectedDiets.isEmpty ? null : filter.selectedDiets,
          pantryIngredients: pantryItems.isEmpty ? null : pantryItems,
        );
      }

      if (_disposed || requestId != _activeRequestId) return;

      ref.read(remoteRecipesCacheProvider.notifier).putAll(fetched);
      state = state.copyWith(
        recipes: List<Recipe>.unmodifiable(fetched),
        isLoading: false,
        clearError: true,
        isNetworkError: false,
        hasFetchedOnce: true,
      );
    } on RecipeSearchException catch (error) {
      if (_disposed || requestId != _activeRequestId) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message,
        isNetworkError: error.isNetworkError,
        hasFetchedOnce: true,
      );
    } catch (_) {
      if (_disposed || requestId != _activeRequestId) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage:
            'No pudimos conectar con el buscador en línea. Mostrando tus recetas locales.',
        isNetworkError: true,
        hasFetchedOnce: true,
      );
    }
  }

  /// Generates a complete Spanish recipe via ChefLab backend (`POST /generate`)
  /// when external recipe APIs return no matches for a dish or ingredient.
  Future<Recipe?> generateRecipeForQuery(String rawQuery) async {
    final trimmed = rawQuery.trim();
    if (trimmed.length < 2 || state.isGeneratingAi || _disposed) return null;

    final userApiKey = await ref
        .read(geminiApiKeyProvider.notifier)
        .ensureLoaded();
    if (_disposed) return null;
    if (userApiKey == null || userApiKey.isEmpty) {
      state = state.copyWith(
        isGeneratingAi: false,
        isGeneratingSlow: false,
        generateError: RecipeImportService.missingApiKeyMessage,
        generateErrorKind: RecipeImportErrorKind.missingApiKey,
        isGenerateAuthError: true,
      );
      return null;
    }

    _generateColdStartTimer?.cancel();
    state = state.copyWith(
      isGeneratingAi: true,
      isGeneratingSlow: false,
      clearGenerateError: true,
    );

    _generateColdStartTimer = Timer(ApiConfig.coldStartNoticeDelay, () {
      if (_disposed || !state.isGeneratingAi) return;
      state = state.copyWith(isGeneratingSlow: true);
    });

    final settings = ref.read(settingsProvider);
    final baseUrl = settings.importApiBaseUrl;
    final lang = settings.effectiveLanguageCode;
    final pantryItems = ref.read(pantryProvider);
    final importService = ref.read(recipeImportServiceProvider);

    try {
      final generated = await importService.generateRecipe(
        baseUrl: baseUrl,
        query: trimmed,
        pantryIngredients: pantryItems,
        lang: lang,
      );
      _generateColdStartTimer?.cancel();
      if (_disposed) return null;

      ref.read(remoteRecipesCacheProvider.notifier).putAll([generated]);
      final withoutDup = state.recipes
          .where((item) => item.id != generated.id)
          .toList();
      state = state.copyWith(
        recipes: List<Recipe>.unmodifiable([generated, ...withoutDup]),
        isGeneratingAi: false,
        isGeneratingSlow: false,
        clearGenerateError: true,
      );
      return generated;
    } on RecipeImportException catch (error) {
      _generateColdStartTimer?.cancel();
      if (_disposed) return null;
      state = state.copyWith(
        isGeneratingAi: false,
        isGeneratingSlow: false,
        generateError: error.message,
        generateErrorKind: error.kind,
        isGenerateAuthError: error.isAuthError,
      );
      return null;
    } catch (_) {
      _generateColdStartTimer?.cancel();
      if (_disposed) return null;
      state = state.copyWith(
        isGeneratingAi: false,
        isGeneratingSlow: false,
        generateError: RecipeImportService.serviceUnavailableMessage,
        generateErrorKind: RecipeImportErrorKind.serviceUnavailable,
        isGenerateAuthError: false,
      );
      return null;
    }
  }
}

final exploreRemoteProvider =
    NotifierProvider<ExploreRemoteNotifier, ExploreRemoteState>(
      ExploreRemoteNotifier.new,
    );

/// State for the search-scoped 5 rotating AI recipe variations in Explore.
class AiSuggestionsState {
  const AiSuggestionsState({
    this.activeQuery,
    this.recipes = const [],
    this.excludeTitles = const [],
    this.isLoading = false,
    this.isSlowWait = false,
    this.errorMessage,
    this.errorKind,
    this.isAuthError = false,
    this.hasLoadedOnce = false,
  });

  /// Exact search query for which [recipes] and [excludeTitles] were generated.
  final String? activeQuery;
  final List<Recipe> recipes;
  final List<String> excludeTitles;
  final bool isLoading;
  final bool isSlowWait;
  final String? errorMessage;
  final RecipeImportErrorKind? errorKind;
  final bool isAuthError;
  final bool hasLoadedOnce;

  /// Returns `true` when this state belongs to [rawQuery] (normalized).
  bool matchesQuery(String rawQuery) {
    final normalizedRaw = TextNormalizer.normalize(rawQuery);
    final normalizedStored = TextNormalizer.normalize(activeQuery ?? '');
    return normalizedRaw.isNotEmpty && normalizedRaw == normalizedStored;
  }

  AiSuggestionsState copyWith({
    String? activeQuery,
    bool clearActiveQuery = false,
    List<Recipe>? recipes,
    List<String>? excludeTitles,
    bool? isLoading,
    bool? isSlowWait,
    String? errorMessage,
    RecipeImportErrorKind? errorKind,
    bool clearError = false,
    bool? isAuthError,
    bool? hasLoadedOnce,
  }) {
    return AiSuggestionsState(
      activeQuery: clearActiveQuery ? null : (activeQuery ?? this.activeQuery),
      recipes: recipes ?? this.recipes,
      excludeTitles: excludeTitles ?? this.excludeTitles,
      isLoading: isLoading ?? this.isLoading,
      isSlowWait: isSlowWait ?? this.isSlowWait,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorKind: clearError ? null : (errorKind ?? this.errorKind),
      isAuthError: clearError ? false : (isAuthError ?? this.isAuthError),
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
    );
  }
}

/// Manages the 5-recipe AI suggestions block on Explore strictly scoped to the
/// user's active search query, with per-query session title deduplication (`excludeTitles`, capped at 20).
class AiSuggestionsNotifier extends Notifier<AiSuggestionsState> {
  static const int batchSize = 5;
  static const int maxExcludedTitles = 20;

  Timer? _coldStartTimer;
  int _activeRequestId = 0;
  bool _disposed = false;

  @override
  AiSuggestionsState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _coldStartTimer?.cancel();
    });
    return const AiSuggestionsState();
  }

  /// Appends [incoming] titles to [existing], deduplicating case-insensitively
  /// and keeping only the most recent [maxItems] titles.
  static List<String> mergeExcludedTitles(
    List<String> existing,
    Iterable<String> incoming, {
    int maxItems = maxExcludedTitles,
  }) {
    final ordered = <String>[];
    final seen = <String>{};

    void addTitle(String raw) {
      final cleaned = raw.trim();
      if (cleaned.isEmpty) return;
      final key = TextNormalizer.normalize(cleaned);
      if (key.isEmpty || !seen.add(key)) return;
      ordered.add(cleaned);
    }

    for (final title in existing) {
      addTitle(title);
    }
    for (final title in incoming) {
      addTitle(title);
    }

    if (ordered.length <= maxItems) {
      return List<String>.unmodifiable(ordered);
    }
    return List<String>.unmodifiable(
      ordered.sublist(ordered.length - maxItems),
    );
  }

  /// Clears any previously generated AI suggestions and resets session history.
  void clear() {
    _activeRequestId++;
    _coldStartTimer?.cancel();
    state = const AiSuggestionsState();
  }

  /// Fetches 5 distinct AI variations strictly matching [rawQuery] and active filters.
  /// When called repeatedly for the same query, sends accumulated [excludeTitles]
  /// so Gemini generates 5 brand-new variations without repeating prior titles.
  Future<List<Recipe>> generateFiveForQuery(String rawQuery) async {
    final trimmed = rawQuery.trim();
    if (trimmed.length < 2 || _disposed) return const [];

    final apiKey = await ref.read(geminiApiKeyProvider.notifier).ensureLoaded();
    if (_disposed) return const [];
    final isSameQuery = state.matchesQuery(trimmed);

    if (apiKey == null || apiKey.trim().isEmpty) {
      _coldStartTimer?.cancel();
      state = state.copyWith(
        activeQuery: trimmed,
        recipes: isSameQuery ? state.recipes : const [],
        excludeTitles: isSameQuery ? state.excludeTitles : const [],
        isLoading: false,
        isSlowWait: false,
        errorMessage: RecipeImportService.missingApiKeyMessage,
        errorKind: RecipeImportErrorKind.missingApiKey,
        isAuthError: true,
      );
      return const [];
    }

    final requestId = ++_activeRequestId;
    _coldStartTimer?.cancel();

    final currentRecipes = isSameQuery ? state.recipes : const <Recipe>[];
    final currentExcludes = isSameQuery
        ? state.excludeTitles
        : const <String>[];

    final filter = ref.read(exploreFilterProvider);
    final pantryItems = ref.read(pantryProvider);
    final settings = ref.read(settingsProvider);
    final importService = ref.read(recipeImportServiceProvider);
    final excludedForRequest = List<String>.unmodifiable(currentExcludes);

    state = state.copyWith(
      activeQuery: trimmed,
      recipes: currentRecipes,
      excludeTitles: currentExcludes,
      isLoading: true,
      isSlowWait: false,
      clearError: true,
    );

    _coldStartTimer = Timer(ApiConfig.coldStartNoticeDelay, () {
      if (_disposed || requestId != _activeRequestId || !state.isLoading) {
        return;
      }
      state = state.copyWith(isSlowWait: true);
    });

    try {
      final fetched = await importService.suggestRecipes(
        baseUrl: settings.importApiBaseUrl,
        query: trimmed,
        category: filter.selectedCategory == 'Todas'
            ? null
            : filter.selectedCategory,
        dietTags: filter.selectedDiets,
        pantryIngredients: pantryItems,
        excludeTitles: excludedForRequest,
        count: batchSize,
        lang: settings.effectiveLanguageCode,
      );

      if (_disposed || requestId != _activeRequestId) return const [];

      ref.read(remoteRecipesCacheProvider.notifier).putAll(fetched);
      final updatedExcluded = mergeExcludedTitles(
        currentExcludes,
        fetched.map((recipe) => recipe.title),
      );

      state = state.copyWith(
        activeQuery: trimmed,
        recipes: List<Recipe>.unmodifiable(fetched),
        excludeTitles: updatedExcluded,
        isLoading: false,
        isSlowWait: false,
        clearError: true,
        hasLoadedOnce: true,
      );
      return fetched;
    } on RecipeImportException catch (error) {
      if (_disposed || requestId != _activeRequestId) return const [];
      state = state.copyWith(
        activeQuery: trimmed,
        isLoading: false,
        isSlowWait: false,
        errorMessage: error.message,
        errorKind: error.kind,
        isAuthError: error.isAuthError,
        hasLoadedOnce: true,
      );
      return const [];
    } catch (_) {
      if (_disposed || requestId != _activeRequestId) return const [];
      state = state.copyWith(
        activeQuery: trimmed,
        isLoading: false,
        isSlowWait: false,
        errorMessage: RecipeImportService.serviceUnavailableMessage,
        errorKind: RecipeImportErrorKind.serviceUnavailable,
        isAuthError: false,
        hasLoadedOnce: true,
      );
      return const [];
    } finally {
      if (requestId == _activeRequestId) {
        _coldStartTimer?.cancel();
      }
    }
  }

  /// Refreshes 5 variations for the current Explore search query, or clears
  /// stale suggestions when the search bar is empty.
  Future<void> refreshSuggestions() async {
    final query = ref.read(exploreFilterProvider).query.trim();
    if (query.length < 2) {
      clear();
      return;
    }
    await generateFiveForQuery(query);
  }
}

final aiSuggestionsProvider =
    NotifierProvider<AiSuggestionsNotifier, AiSuggestionsState>(
      AiSuggestionsNotifier.new,
    );

/// Pairing of a recipe with how many of its ingredients match Mi Despensa.
class ExploreRecipeSuggestion {
  const ExploreRecipeSuggestion({
    required this.recipe,
    required this.pantryMatchCount,
  });

  final Recipe recipe;
  final int pantryMatchCount;
}

/// Structured sections rendered by [ExploreScreen].
class ExploreRecipeSections {
  const ExploreRecipeSections({
    required this.pantryMatching,
    required this.otherRecipes,
    required this.hasPantryItems,
  });

  /// Recipes with at least 1 ingredient matching Mi Despensa (descending by match count).
  final List<ExploreRecipeSuggestion> pantryMatching;

  /// Remaining recipes (0 pantry matches), or all shuffled recipes when pantry is empty.
  final List<ExploreRecipeSuggestion> otherRecipes;

  final bool hasPantryItems;

  int get totalCount => pantryMatching.length + otherRecipes.length;
  bool get isEmpty => totalCount == 0;
}

/// Combines local + remote recipes and groups them cleanly according to Mi Despensa:
/// - If Mi Despensa is NOT empty: separates into "Con tus ingredientes" (>= 1 match,
///   descending) and "Otras recetas para descubrir" (0 matches).
/// - If Mi Despensa IS empty: returns all matching recipes in random shuffled order.
final exploreSectionsProvider = Provider<ExploreRecipeSections>((ref) {
  final localRecipes = ref.watch(recipesProvider);
  final remoteState = ref.watch(exploreRemoteProvider);
  final filter = ref.watch(exploreFilterProvider);
  final pantryItems = ref.watch(pantryProvider);
  final shuffleSeed = ref.watch(exploreShuffleSeedProvider);
  final normalizedQuery = TextNormalizer.normalize(filter.query);

  bool matchesCategory(Recipe recipe) {
    return LatamRecipeCatalog.matchesMealCategory(
      recipe,
      filter.selectedCategory,
    );
  }

  bool matchesDiets(Recipe recipe) {
    if (filter.selectedDiets.isEmpty) return true;
    return filter.selectedDiets.every((tag) => recipe.dietTags.contains(tag));
  }

  bool matchesLocalQuery(Recipe recipe) {
    if (normalizedQuery.isEmpty) return true;
    final matchesTitle = TextNormalizer.normalize(
      recipe.title,
    ).contains(normalizedQuery);
    final matchesDescription = TextNormalizer.normalize(
      recipe.description,
    ).contains(normalizedQuery);
    final matchesCategoryText = TextNormalizer.normalize(
      recipe.category,
    ).contains(normalizedQuery);
    final matchesRegion = TextNormalizer.normalize(
      recipe.region ?? '',
    ).contains(normalizedQuery);
    final matchesIngredient = recipe.ingredients.any(
      (i) => TextNormalizer.normalize(i.name).contains(normalizedQuery),
    );
    final matchesPlatform = TextNormalizer.normalize(
      recipe.sourcePlatform.label,
    ).contains(normalizedQuery);

    return matchesTitle ||
        matchesDescription ||
        matchesCategoryText ||
        matchesRegion ||
        matchesIngredient ||
        matchesPlatform;
  }

  final combined = <Recipe>[];
  final seenIds = <String>{};

  for (final recipe in localRecipes) {
    if (matchesCategory(recipe) &&
        matchesDiets(recipe) &&
        matchesLocalQuery(recipe)) {
      if (seenIds.add(recipe.id)) {
        combined.add(recipe);
      }
    }
  }

  // Remote/Latam catalog results were fetched for the active filters; enforce diet & category
  // alignment and deduplicate against local/saved recipes.
  for (final recipe in remoteState.recipes) {
    final passesRemoteCategory =
        filter.selectedCategory == 'Todas' || matchesCategory(recipe);
    if (passesRemoteCategory &&
        matchesDiets(recipe) &&
        seenIds.add(recipe.id)) {
      combined.add(recipe);
    }
  }

  if (pantryItems.isEmpty) {
    final shuffled = List<Recipe>.from(combined)..shuffle(Random(shuffleSeed));
    return ExploreRecipeSections(
      pantryMatching: const [],
      otherRecipes: shuffled
          .map(
            (recipe) => ExploreRecipeSuggestion(
              recipe: recipe,
              pantryMatchCount: 0,
            ),
          )
          .toList(),
      hasPantryItems: false,
    );
  }

  final matching = <ExploreRecipeSuggestion>[];
  final others = <ExploreRecipeSuggestion>[];

  for (final recipe in combined) {
    final count = countRecipePantryMatches(recipe, pantryItems);
    final suggestion = ExploreRecipeSuggestion(
      recipe: recipe,
      pantryMatchCount: count,
    );
    if (count > 0) {
      matching.add(suggestion);
    } else {
      others.add(suggestion);
    }
  }

  matching.sort((a, b) {
    final byMatches = b.pantryMatchCount.compareTo(a.pantryMatchCount);
    if (byMatches != 0) return byMatches;
    return a.recipe.totalTimeMinutes.compareTo(b.recipe.totalTimeMinutes);
  });

  return ExploreRecipeSections(
    pantryMatching: matching,
    otherRecipes: others,
    hasPantryItems: true,
  );
});
