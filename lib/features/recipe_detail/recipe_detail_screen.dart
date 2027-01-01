import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/api_config.dart';
import '../../core/l10n/l10n_extension.dart';
import '../../core/models/models.dart';
import '../../core/providers/collections_provider.dart';
import '../../core/providers/cooking_journal_provider.dart';
import '../../core/providers/gemini_key_provider.dart';
import '../../core/providers/recipes_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/macrolab_link_builder.dart';
import '../../core/utils/recipe_scaling_converter.dart';
import '../../core/utils/recipe_share_formatter.dart';
import '../../core/utils/recipe_validator.dart';
import '../../core/widgets/adapted_recipe_preview_modal.dart';
import '../../core/widgets/collection_dialogs.dart';
import '../../core/widgets/gemini_key_onboarding_dialog.dart';
import '../../core/widgets/platform_badge.dart';
import '../../core/widgets/recipe_editor_modal.dart';
import '../../core/widgets/recipe_image.dart';
import '../../core/widgets/region_badge.dart';
import '../explore/explore_providers.dart';
import '../importer/data/recipe_import_service.dart';
import '../importer/importer_providers.dart';
import '../meal_planner/meal_planner_provider.dart';
import '../pantry/pantry_provider.dart';
import '../shopping_list/shopping_list_provider.dart';
import 'cooking_mode_screen.dart';
import 'data/cooking_assistant_service.dart';
import 'data/ingredient_swap_service.dart';

enum _NutritionBasis { perServing, per100g }

sealed class _AdaptSheetSelection {
  const _AdaptSheetSelection();
}

final class _DietAdaptSelection extends _AdaptSheetSelection {
  const _DietAdaptSelection(this.diet);

  final DietTag diet;
}

final class _IngredientSwapSelection extends _AdaptSheetSelection {
  const _IngredientSwapSelection(this.swaps);

  final List<IngredientSwapPair> swaps;
}

class RecipeDetailScreen extends ConsumerStatefulWidget {
  const RecipeDetailScreen({
    super.key,
    required this.recipeId,
    this.heroTag,
  });

  final String recipeId;
  final String? heroTag;

  @override
  ConsumerState<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends ConsumerState<RecipeDetailScreen> {
  static const double _minScaleMultiplier = 0.25;
  static const int _maxServings = 24;
  static const List<double> _presetMultipliers = [0.5, 1.0, 2.0, 3.0];

  MeasurementUnit? _selectedUnitOverride;
  double _scaleMultiplier = 1.0;
  _NutritionBasis _nutritionBasis = _NutritionBasis.perServing;
  final Set<int> _checkedIngredients = {};
  final Set<int> _completedSteps = {};

  bool _isTranslating = false;
  bool _wasTranslatedInSession = false;

  bool _isAdapting = false;
  bool _isAiBackendWaking = false;
  Timer? _aiColdStartTimer;
  Recipe? _adaptedRecipe;
  DietTag? _adaptedDiet;
  String? _adaptationNote;
  DietTag? _infeasibleDiet;
  String? _infeasibleMessage;

  @override
  void dispose() {
    _aiColdStartTimer?.cancel();
    super.dispose();
  }

  void _startAiColdStartTimer() {
    _aiColdStartTimer?.cancel();
    _isAiBackendWaking = false;
    _aiColdStartTimer = Timer(ApiConfig.coldStartNoticeDelay, () {
      if (!mounted || (!_isTranslating && !_isAdapting)) return;
      setState(() => _isAiBackendWaking = true);
    });
  }

  void _stopAiColdStartTimer() {
    _aiColdStartTimer?.cancel();
    _aiColdStartTimer = null;
  }

  bool _canShowTranslateButton(Recipe recipe) {
    if (_wasTranslatedInSession || _adaptedRecipe != null) return false;
    return recipe.id.startsWith('mealdb_') || recipe.id.startsWith('sp_');
  }

  Future<void> _translateRecipe(Recipe recipe) async {
    if (_isTranslating) return;

    final keyReady = await ensureGeminiApiKeyConfigured(context, ref);
    if (!mounted || !keyReady) return;

    setState(() {
      _isTranslating = true;
      _isAiBackendWaking = false;
    });
    _startAiColdStartTimer();

    final baseUrl = ref.read(settingsProvider).importApiBaseUrl;
    final service = ref.read(recipeImportServiceProvider);

    try {
      final translated = await service.translateRecipe(
        baseUrl: baseUrl,
        recipe: recipe,
      );
      _stopAiColdStartTimer();
      if (!mounted) return;

      ref.read(remoteRecipesCacheProvider.notifier).putAll([translated]);
      final isStoredLocally = ref
          .read(recipesProvider)
          .any((item) => item.id == translated.id);
      if (isStoredLocally) {
        ref.read(recipesProvider.notifier).addRecipe(translated);
      }

      setState(() {
        _isTranslating = false;
        _isAiBackendWaking = false;
        _wasTranslatedInSession = true;
      });

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 2),
            content: Text(context.l10n.detailTranslatedSnack),
          ),
        );
    } on RecipeImportException catch (error) {
      _stopAiColdStartTimer();
      if (!mounted) return;
      setState(() {
        _isTranslating = false;
        _isAiBackendWaking = false;
      });
      if (error.isAuthError) {
        final saved = await showGeminiKeyOnboardingDialog(
          context,
          isInvalidKey: error.kind == RecipeImportErrorKind.invalidApiKey,
        );
        if (saved && mounted) {
          await _translateRecipe(recipe);
        }
        return;
      }
      final displayMessage =
          error.kind.localizedMessage(context.l10n) ?? error.message;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 4),
            content: Text(displayMessage),
          ),
        );
    } catch (_) {
      _stopAiColdStartTimer();
      if (!mounted) return;
      setState(() {
        _isTranslating = false;
        _isAiBackendWaking = false;
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 4),
            content: Text(context.l10n.backendWakingOrUnavailable),
          ),
        );
    }
  }

  Future<void> _openAdaptSheet(Recipe baseRecipe) async {
    if (_isAdapting) return;

    final selection = await showModalBottomSheet<_AdaptSheetSelection>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _AdaptRecipeBottomSheet(
        baseRecipe: baseRecipe,
      ),
    );

    if (selection == null || !mounted) return;
    switch (selection) {
      case _DietAdaptSelection(:final diet):
        await _runRecipeAdaptation(baseRecipe: baseRecipe, targetDiet: diet);
      case _IngredientSwapSelection(:final swaps):
        await _runIngredientSwapAdaptation(
          baseRecipe: baseRecipe,
          swaps: swaps,
        );
    }
  }

  Future<void> _runIngredientSwapAdaptation({
    required Recipe baseRecipe,
    required List<IngredientSwapPair> swaps,
  }) async {
    final keyReady = await ensureGeminiApiKeyConfigured(context, ref);
    if (!mounted || !keyReady) return;

    final apiKey = await ref.read(geminiApiKeyProvider.notifier).ensureLoaded();
    if (!mounted) return;

    setState(() {
      _isAdapting = true;
      _isAiBackendWaking = false;
      _infeasibleDiet = null;
      _infeasibleMessage = null;
    });

    final lang = ref.read(settingsProvider).effectiveLanguageCode;
    final swapService = ref.read(ingredientSwapServiceProvider);

    try {
      final result = await swapService.adaptByIngredientSwap(
        apiKey: apiKey,
        recipe: baseRecipe,
        swaps: swaps,
        lang: lang,
      );
      if (!mounted) return;

      final adapted = result.adaptedRecipe;
      ref.read(remoteRecipesCacheProvider.notifier).putAll([adapted]);

      setState(() {
        _isAdapting = false;
        _isAiBackendWaking = false;
        _adaptedRecipe = adapted;
        _adaptedDiet = null;
        _adaptationNote = result.summaryNote;
        _scaleMultiplier = 1.0;
        _checkedIngredients.clear();
        _completedSteps.clear();
      });

      await _openAdaptedPreviewAndSave(
        originalRecipe: baseRecipe,
        adaptedRecipe: adapted,
        adaptationNote: result.summaryNote,
      );
    } on RecipeImportException catch (error) {
      if (!mounted) return;
      setState(() {
        _isAdapting = false;
        _isAiBackendWaking = false;
      });
      if (error.isAuthError) {
        final saved = await showGeminiKeyOnboardingDialog(
          context,
          isInvalidKey: error.kind == RecipeImportErrorKind.invalidApiKey,
        );
        if (saved && mounted) {
          await _runIngredientSwapAdaptation(
            baseRecipe: baseRecipe,
            swaps: swaps,
          );
        }
        return;
      }
      final displayMessage =
          error.kind.localizedMessage(context.l10n) ?? error.message;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 4),
            content: Text(displayMessage),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isAdapting = false;
        _isAiBackendWaking = false;
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 4),
            content: Text(context.l10n.detailAdaptError),
          ),
        );
    }
  }

  Future<void> _openAdaptedPreviewAndSave({
    required Recipe originalRecipe,
    required Recipe adaptedRecipe,
    String? adaptationNote,
  }) async {
    final lang = ref.read(settingsProvider).effectiveLanguageCode;
    final saveResult = await showAdaptedRecipePreviewModal(
      context,
      adaptedRecipe: adaptedRecipe,
      adaptationNote: adaptationNote,
      fallbackLang: lang,
    );
    if (saveResult == null || !mounted) return;

    final l10n = context.l10n;
    if (saveResult.action == AdaptedRecipeSaveAction.saveAsNewVersion) {
      final uniqueId = saveResult.recipe.id == originalRecipe.id
          ? 'swap_${originalRecipe.id}_${DateTime.now().millisecondsSinceEpoch}'
          : saveResult.recipe.id;
      final sanitizedNew = RecipeValidator.sanitize(
        saveResult.recipe.copyWith(id: uniqueId),
        markNutritionEstimatedByAi: true,
        fallbackLang: lang,
      );
      ref.read(recipesProvider.notifier).addRecipe(sanitizedNew);
      ref.read(savedRecipeIdsProvider.notifier).save(sanitizedNew.id);
      ref.read(remoteRecipesCacheProvider.notifier).putAll([sanitizedNew]);
      setState(() {
        _adaptedRecipe = sanitizedNew;
        _scaleMultiplier = 1.0;
        _checkedIngredients.clear();
        _completedSteps.clear();
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 3),
            content: Text(l10n.swapSavedAsNewSnack),
          ),
        );
      return;
    }

    // Replace current recipe in place while keeping originalRecipe.id.
    final sanitizedReplacement = RecipeValidator.sanitize(
      saveResult.recipe.copyWith(id: originalRecipe.id),
      markNutritionEstimatedByAi: true,
      fallbackLang: lang,
    );
    ref.read(recipesProvider.notifier).updateRecipe(sanitizedReplacement);
    ref.read(savedRecipeIdsProvider.notifier).save(sanitizedReplacement.id);
    ref.read(remoteRecipesCacheProvider.notifier).putAll([
      sanitizedReplacement,
    ]);
    setState(() {
      _adaptedRecipe = null;
      _adaptedDiet = null;
      _adaptationNote = null;
      _scaleMultiplier = 1.0;
      _checkedIngredients.clear();
      _completedSteps.clear();
    });
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.fixed,
          duration: const Duration(seconds: 3),
          content: Text(l10n.swapReplacedCurrentSnack),
        ),
      );
  }

  Future<void> _runRecipeAdaptation({
    required Recipe baseRecipe,
    required DietTag targetDiet,
  }) async {
    final keyReady = await ensureGeminiApiKeyConfigured(context, ref);
    if (!mounted || !keyReady) return;

    setState(() {
      _isAdapting = true;
      _isAiBackendWaking = false;
      _infeasibleDiet = null;
      _infeasibleMessage = null;
    });
    _startAiColdStartTimer();

    final settings = ref.read(settingsProvider);
    final baseUrl = settings.importApiBaseUrl;
    final lang = settings.effectiveLanguageCode;
    final service = ref.read(recipeImportServiceProvider);

    try {
      final result = await service.adaptRecipe(
        baseUrl: baseUrl,
        recipe: baseRecipe,
        targetDiet: targetDiet,
        lang: lang,
      );
      _stopAiColdStartTimer();
      if (!mounted) return;

      if (result.feasible && result.adaptedRecipe != null) {
        final adapted = result.adaptedRecipe!;
        ref.read(remoteRecipesCacheProvider.notifier).putAll([adapted]);
        setState(() {
          _isAdapting = false;
          _isAiBackendWaking = false;
          _adaptedRecipe = adapted;
          _adaptedDiet = targetDiet;
          _adaptationNote =
              (result.adaptationNote != null &&
                  result.adaptationNote!.isNotEmpty)
              ? result.adaptationNote
              : result.message;
          _scaleMultiplier = 1.0;
          _checkedIngredients.clear();
          _completedSteps.clear();
        });
      } else {
        final l10n = context.l10n;
        setState(() {
          _isAdapting = false;
          _isAiBackendWaking = false;
          _infeasibleDiet = targetDiet;
          _infeasibleMessage = result.message.isNotEmpty
              ? result.message
              : l10n.detailInfeasibleFallback(targetDiet.localizedLabel(l10n));
        });
      }
    } on RecipeImportException catch (error) {
      _stopAiColdStartTimer();
      if (!mounted) return;
      setState(() {
        _isAdapting = false;
        _isAiBackendWaking = false;
      });
      if (error.isAuthError) {
        final saved = await showGeminiKeyOnboardingDialog(
          context,
          isInvalidKey: error.kind == RecipeImportErrorKind.invalidApiKey,
        );
        if (saved && mounted) {
          await _runRecipeAdaptation(
            baseRecipe: baseRecipe,
            targetDiet: targetDiet,
          );
        }
        return;
      }
      final displayMessage =
          error.kind.localizedMessage(context.l10n) ?? error.message;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 4),
            content: Text(displayMessage),
          ),
        );
    } catch (_) {
      _stopAiColdStartTimer();
      if (!mounted) return;
      setState(() {
        _isAdapting = false;
        _isAiBackendWaking = false;
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 4),
            content: Text(context.l10n.backendWakingOrUnavailable),
          ),
        );
    }
  }

  void _exploreNativeDiet(DietTag diet) {
    ref.read(exploreFilterProvider.notifier).filterBySingleDiet(diet.key);
    ref.read(exploreRemoteProvider.notifier).fetchNow();
    context.go('/explore');
  }

  static const String _unsplashReferralHome =
      'https://unsplash.com/?utm_source=ChefLab&utm_medium=referral';

  Future<void> _openExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Ignore gracefully if no browser is available in test environments.
    }
  }

  Future<void> _registerInMacroLab({
    required Recipe recipe,
    required NutritionInfo displayedNutrition,
    required bool isPer100g,
    required int activeServings,
    required double scaleMultiplier,
  }) async {
    final converter = ref.read(unitConverterProvider);
    final uri = buildMacroLabDeepLinkUri(
      recipe: recipe,
      displayedNutrition: displayedNutrition,
      isPer100g: isPer100g,
      activeServings: activeServings,
      scaleMultiplier: scaleMultiplier,
      converter: converter,
    );

    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      launched = false;
    } on MissingPluginException {
      launched = false;
    } catch (_) {
      launched = false;
    }

    if (!launched && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 2),
            content: Text(context.l10n.detailMacroLabNotInstalled),
          ),
        );
    }
  }

  Future<void> _shareRecipe({
    required Recipe recipe,
    required int activeServings,
    required double scaleMultiplier,
    required MeasurementUnit activeUnit,
  }) async {
    final converter = ref.read(unitConverterProvider);
    final lang = ref.read(settingsProvider).effectiveLanguageCode;
    final shareText = formatRecipeAsMarkdown(
      recipe: recipe,
      servings: activeServings,
      scaleMultiplier: scaleMultiplier,
      unit: activeUnit,
      lang: lang,
      converter: converter,
    );

    try {
      await SharePlus.instance.share(
        ShareParams(
          text: shareText,
          subject: recipe.title,
        ),
      );
    } on MissingPluginException {
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(text: shareText));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 2),
            content: Text(context.l10n.detailCopiedToShareSnack),
          ),
        );
    }
  }

  Future<void> _openCookingMode({
    required Recipe recipe,
    required int activeServings,
    required double scaleMultiplier,
    required MeasurementUnit activeUnit,
  }) async {
    final converter = ref.read(unitConverterProvider);
    final assistantService = ref.read(cookingAssistantServiceProvider);
    final lang = ref.read(settingsProvider).effectiveLanguageCode;
    final router = GoRouter.of(context);
    final updatedSteps = await Navigator.of(context).push<Set<int>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (cookContext) => CookingModeScreen(
          recipe: recipe,
          targetServings: activeServings,
          scaleMultiplier: scaleMultiplier,
          activeUnit: activeUnit,
          initialCompletedSteps: _completedSteps,
          initialCheckedIngredients: _checkedIngredients,
          onCheckedIngredientsChanged: (updatedIngredients) {
            if (!mounted) return;
            setState(() {
              _checkedIngredients
                ..clear()
                ..addAll(updatedIngredients);
            });
          },
          converter: converter,
          assistantService: assistantService,
          apiKeyProvider: () => ref.read(geminiApiKeyProvider).apiKey,
          onRequestConfigureKey: (dialogCtx) =>
              showGeminiKeyOnboardingDialog(dialogCtx),
          onOpenSettings: () {
            Navigator.of(cookContext).pop(_completedSteps);
            router.go('/settings');
          },
          languageCode: lang,
        ),
      ),
    );

    if (updatedSteps != null && mounted) {
      setState(() {
        _completedSteps
          ..clear()
          ..addAll(updatedSteps);
      });
    }
  }

  Future<void> _openAddToMealPlanSheet({
    required Recipe recipe,
    required double currentScale,
  }) async {
    var selectedDay = DateTime.monday;
    var selectedSlot = MealSlot.lunch;
    var selectedScale = currentScale;

    final result = await showModalBottomSheet<
        ({int day, MealSlot slot, double scale})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final l10n = context.l10n;
            final theme = Theme.of(context);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.detailAddToMealPlanTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var day = 1; day <= 7; day++)
                          ChoiceChip(
                            key: Key('detail_plan_day_$day'),
                            label: Text(localizedWeekdayShort(day, l10n)),
                            selected: selectedDay == day,
                            onSelected: (_) =>
                                setSheetState(() => selectedDay = day),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final slot in MealSlot.values)
                          ChoiceChip(
                            key: Key('detail_plan_slot_${slot.name}'),
                            label: Text(
                              '${slot.emoji} ${slot.localizedLabel(l10n)}',
                            ),
                            selected: selectedSlot == slot,
                            onSelected: (_) =>
                                setSheetState(() => selectedSlot = slot),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(
                          l10n.mealPlannerScaleLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            children: [
                              for (final preset in _presetMultipliers)
                                ChoiceChip(
                                  label: Text(formatScaleMultiplier(preset)),
                                  selected:
                                      (selectedScale - preset).abs() < 0.01,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) => setSheetState(
                                    () => selectedScale = preset,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('detail_confirm_add_to_plan_btn'),
                        onPressed: () => Navigator.of(sheetContext).pop((
                          day: selectedDay,
                          slot: selectedSlot,
                          scale: selectedScale,
                        )),
                        icon: const Icon(Icons.calendar_month_rounded),
                        label: Text(l10n.detailAddToMealPlanBtn),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (result == null || !mounted) return;
    ref
        .read(mealPlannerProvider.notifier)
        .addEntry(
          dayOfWeek: result.day,
          slot: result.slot,
          recipe: recipe,
          scaleFactor: result.scale,
        );

    final l10n = context.l10n;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.fixed,
          duration: const Duration(seconds: 3),
          content: Text(
            l10n.detailAddedToMealPlanSnack(
              recipe.title,
              localizedWeekdayFull(result.day, l10n),
              result.slot.localizedLabel(l10n),
            ),
          ),
          action: SnackBarAction(
            label: l10n.detailViewMealPlanAction,
            onPressed: () => context.push('/meal-planner'),
          ),
        ),
      );
  }

  void _addMissingToShoppingList({
    required Recipe recipe,
    required List<String> pantryItems,
    required MeasurementUnit activeUnit,
    required int activeServings,
    required double scaleMultiplier,
  }) {
    final missing = recipe.ingredients
        .where(
          (ingredient) => !isIngredientInPantry(ingredient.name, pantryItems),
        )
        .toList();

    if (missing.isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 2),
            content: Text(context.l10n.detailShoppingAllInPantrySnack),
          ),
        );
      return;
    }

    final converter = ref.read(unitConverterProvider);
    final addedCount = ref
        .read(shoppingListProvider.notifier)
        .addMissingIngredients(
          recipe: recipe,
          missingIngredients: missing,
          preferredUnit: activeUnit,
          targetServings: activeServings,
          scaleMultiplier: scaleMultiplier,
          converter: converter,
        );

    final l10n = context.l10n;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.fixed,
          duration: const Duration(seconds: 3),
          content: Text(
            addedCount > 0
                ? l10n.detailShoppingAddedSnack(addedCount)
                : l10n.detailShoppingAlreadyInListSnack,
          ),
          action: SnackBarAction(
            label: l10n.detailViewListAction,
            onPressed: () => context.push('/shopping-list'),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final originalRecipe = ref.watch(recipeByIdProvider(widget.recipeId));
    if (originalRecipe == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.detailNotFoundTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.detailNotFoundBody,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final recipe = _adaptedRecipe ?? originalRecipe;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final defaultUnit = ref.watch(
      settingsProvider.select((settings) => settings.defaultUnit),
    );
    final activeUnit = _selectedUnitOverride ?? defaultUnit;
    final baseServings = recipe.servings > 0 ? recipe.servings : 1;
    final effectiveServings = baseServings * _scaleMultiplier;
    final activeServings = effectiveServings.round().clamp(1, _maxServings * 3);
    final isScaled = (_scaleMultiplier - 1.0).abs() > 0.01;
    final formattedServings = formatServingsValue(effectiveServings);
    final servingsChipLabel = effectiveServings == 1.0
        ? l10n.detailServingsCount(1)
        : l10n.detailServingsDecimalCount(formattedServings);
    final converter = ref.watch(unitConverterProvider);
    final pantryItems = ref.watch(pantryProvider);
    final pantryMatchCount = countRecipePantryMatches(recipe, pantryItems);
    final missingCount = recipe.ingredients.length - pantryMatchCount;
    final isSaved = ref.watch(
      savedRecipeIdsProvider.select((ids) => ids.contains(recipe.id)),
    );
    final journalState = ref.watch(cookingJournalProvider);
    final cookCount = journalState.cookCountFor(recipe.id);
    final lastCookedAt = journalState.lastCookedAt(recipe.id);
    final personalNote = journalState.noteFor(recipe.id);
    final allCollections = ref.watch(collectionsProvider);
    final recipeCollections = allCollections
        .where((c) => c.containsRecipe(recipe.id))
        .toList();
    final showTranslate = _canShowTranslateButton(originalRecipe);

    final weightEstimate = recipe.resolveTotalWeight(converter: converter);
    final displayedNutrition = _nutritionBasis == _NutritionBasis.per100g
        ? recipe.nutritionPer100g(converter: converter)
        : recipe.nutrition.scaledBy(_scaleMultiplier);

    void updateScaleMultiplier(double nextMultiplier) {
      final maxMultiplier = (_maxServings / baseServings).clamp(3.0, 24.0);
      final clamped = nextMultiplier.clamp(_minScaleMultiplier, maxMultiplier);
      if ((clamped - _scaleMultiplier).abs() < 0.001) return;
      setState(() => _scaleMultiplier = clamped);
    }

    void stepServingsBy(int delta) {
      final nextServings = (effectiveServings + delta).clamp(
        0.5,
        _maxServings.toDouble(),
      );
      final normalizedNext = nextServings >= 1.0
          ? nextServings.roundToDouble()
          : 0.5;
      updateScaleMultiplier(normalizedNext / baseServings);
    }

    Future<void> toggleSave() async {
      // Any AI-generated recipe passes through the editable preview before being saved definitively.
      if (!isSaved && recipe.id.startsWith('ai_')) {
        final reviewed = await showRecipeEditorModal(context, recipe);
        if (reviewed == null || !context.mounted) return;
        ref.read(recipesProvider.notifier).addRecipe(reviewed);
        ref.read(savedRecipeIdsProvider.notifier).save(reviewed.id);
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.fixed,
              duration: const Duration(seconds: 2),
              content: Text(l10n.detailSavedToMyRecipesSnack),
            ),
          );
        return;
      }

      ref.read(savedRecipeIdsProvider.notifier).toggleRecipe(recipe);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 2),
            content: Text(
              isSaved
                  ? l10n.detailRemovedFromSavedSnack
                  : l10n.detailSavedToMyRecipesSnack,
            ),
          ),
        );
    }

    final canEditOrDelete = isSaved || !RecipesNotifier.isBuiltIn(recipe.id);

    Future<void> editCurrentRecipe() async {
      final edited = await showRecipeEditorModal(context, recipe);
      if (edited == null || !context.mounted) return;
      ref.read(recipesProvider.notifier).updateRecipe(edited);
      if (_adaptedRecipe != null && _adaptedRecipe!.id == edited.id) {
        setState(() => _adaptedRecipe = edited);
      }
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 2),
            content: Text(context.l10n.recipeUpdatedSnack),
          ),
        );
    }

    Future<void> deleteCurrentRecipe() async {
      final confirmed = await showDeleteRecipeConfirmDialog(context, recipe);
      if (!confirmed || !context.mounted) return;
      final title = recipe.title;
      ref.read(recipesProvider.notifier).deleteRecipe(recipe.id);
      if (!context.mounted) return;
      if (context.canPop()) {
        context.pop();
      } else {
        await Navigator.of(context).maybePop();
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 2),
            content: Text(l10n.recipeDeletedSnack(title)),
          ),
        );
    }

    Future<void> editPersonalNote() async {
      final updatedText = await showDialog<String>(
        context: context,
        builder: (_) =>
            _PersonalNoteDialog(initialText: personalNote?.notes ?? ''),
      );
      if (updatedText == null || !context.mounted) return;
      ref
          .read(cookingJournalProvider.notifier)
          .saveNote(
            recipeId: recipe.id,
            notes: updatedText,
            preserveExistingRating: true,
          );
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 2),
            content: Text(context.l10n.detailNoteSavedSnack),
          ),
        );
    }

    void logCookedToday() {
      ref.read(cookingJournalProvider.notifier).logCooked(recipe.id);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.fixed,
            duration: const Duration(seconds: 2),
            content: Text(l10n.detailCookedLoggedSnack),
          ),
        );
    }

    final totalSteps = recipe.instructions.length;
    final completedStepsCount = _completedSteps.length;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            stretch: true,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: _CircleHeaderButton(
                tooltip: l10n.detailBack,
                icon: Icons.arrow_back_rounded,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            actions: [
              if (canEditOrDelete) ...[
                Padding(
                  padding: const EdgeInsets.only(right: 4, top: 8, bottom: 8),
                  child: _CircleHeaderButton(
                    key: const Key('detail_edit_recipe_btn'),
                    tooltip: l10n.recipeEditTooltip,
                    icon: Icons.edit_outlined,
                    onPressed: editCurrentRecipe,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 4, top: 8, bottom: 8),
                  child: _CircleHeaderButton(
                    key: const Key('detail_delete_recipe_btn'),
                    tooltip: l10n.recipeDeleteTooltip,
                    icon: Icons.delete_outline_rounded,
                    iconColor: colorScheme.error,
                    onPressed: deleteCurrentRecipe,
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.only(right: 4, top: 8, bottom: 8),
                child: _CircleHeaderButton(
                  tooltip: l10n.detailShareTooltip,
                  icon: Icons.share_rounded,
                  onPressed: () => _shareRecipe(
                    recipe: recipe,
                    activeServings: activeServings,
                    scaleMultiplier: _scaleMultiplier,
                    activeUnit: activeUnit,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
                child: _CircleHeaderButton(
                  tooltip: isSaved
                      ? l10n.detailRemoveTooltip
                      : l10n.detailSaveTooltip,
                  icon: isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  iconColor: isSaved ? colorScheme.primary : null,
                  onPressed: toggleSave,
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.heroTag != null)
                    Hero(
                      tag: widget.heroTag!,
                      child: RecipeImage(
                        imageUrl: recipe.imageUrl,
                        category: recipe.category,
                      ),
                    )
                  else
                    RecipeImage(
                      imageUrl: recipe.imageUrl,
                      category: recipe.category,
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.35),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.55),
                        ],
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    bottom: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        localizedExploreCategory(recipe.category, l10n),
                        style: TextStyle(
                          color: colorScheme.onPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (recipe.imageAuthor != null &&
                      recipe.imageAuthor!.isNotEmpty) ...[
                    _UnsplashAttributionLine(
                      authorName: recipe.imageAuthor!,
                      onTapAuthor: () => _openExternalUrl(
                        recipe.imageAuthorUrl ?? _unsplashReferralHome,
                      ),
                      onTapUnsplash: () =>
                          _openExternalUrl(_unsplashReferralHome),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    recipe.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    recipe.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _DetailChip(
                        icon: Icons.schedule_rounded,
                        label: l10n.detailTotalMinutes(recipe.totalTimeMinutes),
                      ),
                      if (recipe.prepTimeMinutes > 0)
                        _DetailChip(
                          icon: Icons.kitchen_outlined,
                          label: l10n.detailPrepMinutes(recipe.prepTimeMinutes),
                        ),
                      if (recipe.cookTimeMinutes > 0)
                        _DetailChip(
                          icon: Icons.local_fire_department_outlined,
                          label: l10n.detailCookMinutes(recipe.cookTimeMinutes),
                        ),
                      _DetailChip(
                        icon: Icons.people_outline_rounded,
                        label: isScaled
                            ? '$servingsChipLabel (${formatScaleMultiplier(_scaleMultiplier)})'
                            : servingsChipLabel,
                      ),
                      if (recipe.region != null)
                        RegionBadge(region: recipe.region!),
                      PlatformBadge(platform: recipe.sourcePlatform),
                      for (final tag in recipe.dietTags
                          .map(DietTag.fromKey)
                          .whereType<DietTag>())
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${tag.emoji} ${tag.localizedLabel(l10n)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _openCookingMode(
                            recipe: recipe,
                            activeServings: activeServings,
                            scaleMultiplier: _scaleMultiplier,
                            activeUnit: activeUnit,
                          ),
                          icon: const Icon(Icons.restaurant_rounded),
                          label: Text(l10n.detailCookingMode),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: isSaved
                            ? FilledButton.tonalIcon(
                                onPressed: toggleSave,
                                icon: const Icon(Icons.bookmark_rounded),
                                label: Text(l10n.detailSavedShort),
                              )
                            : OutlinedButton.icon(
                                onPressed: toggleSave,
                                icon: const Icon(Icons.bookmark_add_outlined),
                                label: Text(l10n.detailSaveShort),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _isAdapting
                            ? null
                            : () => _openAdaptSheet(originalRecipe),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: _isAdapting
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.primary,
                                ),
                              )
                            : const Icon(
                                Icons.auto_fix_high_rounded,
                                size: 18,
                              ),
                        label: Text(
                          _isAdapting
                              ? l10n.detailAdapting
                              : l10n.detailAdaptBtn,
                        ),
                      ),
                      if (showTranslate)
                        OutlinedButton.icon(
                          onPressed: _isTranslating
                              ? null
                              : () => _translateRecipe(originalRecipe),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 42),
                          ),
                          icon: _isTranslating
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colorScheme.primary,
                                  ),
                                )
                              : const Icon(Icons.translate_rounded, size: 18),
                          label: Text(
                            _isTranslating
                                ? l10n.detailTranslating
                                : l10n.detailTranslateBtn,
                          ),
                        ),
                      OutlinedButton.icon(
                        key: const Key('detail_add_to_meal_plan_btn'),
                        onPressed: () => _openAddToMealPlanSheet(
                          recipe: recipe,
                          currentScale: _scaleMultiplier,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: const Icon(
                          Icons.calendar_month_outlined,
                          size: 18,
                        ),
                        label: Text(l10n.detailAddToMealPlanBtn),
                      ),
                      OutlinedButton.icon(
                        key: const Key('detail_share_markdown_btn'),
                        onPressed: () => _shareRecipe(
                          recipe: recipe,
                          activeServings: activeServings,
                          scaleMultiplier: _scaleMultiplier,
                          activeUnit: activeUnit,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: Text(l10n.detailShareBtn),
                      ),
                      FilledButton.tonalIcon(
                        key: const Key('detail_i_cooked_this_btn'),
                        onPressed: logCookedToday,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                        label: Text(l10n.detailICookedThisBtn),
                      ),
                      OutlinedButton.icon(
                        key: const Key('detail_collections_btn'),
                        onPressed: () =>
                            showAssignCollectionsSheet(context, ref, recipe),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: const Icon(
                          Icons.collections_bookmark_outlined,
                          size: 18,
                        ),
                        label: Text(l10n.collectionsTitle),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _PersonalKitchenJournalCard(
                    cookCount: cookCount,
                    lastCookedAt: lastCookedAt,
                    note: personalNote,
                    collections: recipeCollections,
                    onSetRating: (stars) {
                      ref
                          .read(cookingJournalProvider.notifier)
                          .setRating(recipeId: recipe.id, rating: stars);
                    },
                    onEditNote: editPersonalNote,
                    onManageCollections: () =>
                        showAssignCollectionsSheet(context, ref, recipe),
                  ),
                  if ((_isAdapting || _isTranslating) &&
                      _isAiBackendWaking) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.tertiaryContainer.withValues(
                          alpha: 0.7,
                        ),
                        borderRadius: BorderRadius.circular(14),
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
                              l10n.backendWakingHint,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onTertiaryContainer,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_adaptedRecipe != null) ...[
                    const SizedBox(height: 14),
                    _AdaptedNoticeCard(
                      diet: _adaptedDiet,
                      note:
                          _adaptationNote ??
                          (_adaptedDiet != null
                              ? l10n.detailAdaptedBannerTitle(
                                  _adaptedDiet!.localizedLabel(l10n),
                                )
                              : l10n.swapAdaptedBannerTitle),
                      isSaved: isSaved,
                      onSaveAdapted: _adaptedDiet != null
                          ? toggleSave
                          : () => _openAdaptedPreviewAndSave(
                              originalRecipe: originalRecipe,
                              adaptedRecipe: _adaptedRecipe!,
                              adaptationNote: _adaptationNote,
                            ),
                      onReviewAndSave: () => _openAdaptedPreviewAndSave(
                        originalRecipe: originalRecipe,
                        adaptedRecipe: _adaptedRecipe!,
                        adaptationNote: _adaptationNote,
                      ),
                      onRestoreOriginal: () {
                        setState(() {
                          _adaptedRecipe = null;
                          _adaptedDiet = null;
                          _adaptationNote = null;
                          _scaleMultiplier = 1.0;
                          _checkedIngredients.clear();
                          _completedSteps.clear();
                        });
                      },
                    ),
                  ],
                  if (_infeasibleMessage != null &&
                      _infeasibleDiet != null) ...[
                    const SizedBox(height: 14),
                    _InfeasibleAdaptationCard(
                      diet: _infeasibleDiet!,
                      message: _infeasibleMessage!,
                      onExploreNative: () =>
                          _exploreNativeDiet(_infeasibleDiet!),
                      onDismiss: () {
                        setState(() {
                          _infeasibleDiet = null;
                          _infeasibleMessage = null;
                        });
                      },
                    ),
                  ],
                  const SizedBox(height: 26),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.detailIngredientsTitle,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              pantryMatchCount > 0
                                  ? l10n.detailIngredientsWithPantry(
                                      recipe.ingredients.length,
                                      pantryMatchCount,
                                    )
                                  : l10n.detailIngredientsTapToCheck(
                                      recipe.ingredients.length,
                                    ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _ServingsScalerCard(
                    effectiveServings: effectiveServings,
                    originalServings: baseServings,
                    scaleMultiplier: _scaleMultiplier,
                    presetMultipliers: _presetMultipliers,
                    canDecrement: effectiveServings > 0.5,
                    canIncrement: effectiveServings < _maxServings,
                    onSelectMultiplier: updateScaleMultiplier,
                    onDecrement: () => stepServingsBy(-1),
                    onIncrement: () => stepServingsBy(1),
                    onReset: () => updateScaleMultiplier(1.0),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<MeasurementUnit>(
                      key: const Key('detail_unit_selector'),
                      segments: [
                        ButtonSegment(
                          value: MeasurementUnit.cups,
                          icon: const Icon(Icons.local_cafe_outlined, size: 17),
                          label: Text(l10n.detailCupsUnitShort),
                        ),
                        ButtonSegment(
                          value: MeasurementUnit.metric,
                          icon: const Icon(Icons.scale_outlined, size: 17),
                          label: Text(l10n.settingsUnitMetric),
                        ),
                        ButtonSegment(
                          value: MeasurementUnit.imperial,
                          icon: const Icon(Icons.straighten_rounded, size: 17),
                          label: Text(l10n.detailImperialUnitShort),
                        ),
                      ],
                      selected: {activeUnit},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _selectedUnitOverride = selection.first;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: recipe.ingredients.length,
                      separatorBuilder: (context, index) => const Divider(),
                      itemBuilder: (context, index) {
                        final ingredient = recipe.ingredients[index];
                        final checked = _checkedIngredients.contains(index);
                        final inPantry = isIngredientInPantry(
                          ingredient.name,
                          pantryItems,
                        );
                        final formattedQty = converter.formatIngredient(
                          ingredient,
                          preferredUnit: activeUnit,
                          baseServings: recipe.servings,
                          targetServings: activeServings,
                          scaleMultiplier: _scaleMultiplier,
                        );

                        return InkWell(
                          onTap: () {
                            setState(() {
                              if (!checked) {
                                _checkedIngredients.add(index);
                              } else {
                                _checkedIngredients.remove(index);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  checked
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 22,
                                  color: checked
                                      ? colorScheme.secondary
                                      : colorScheme.outline,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ingredient.name,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              decoration: checked
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: checked
                                                  ? colorScheme.onSurfaceVariant
                                                  : colorScheme.onSurface,
                                            ),
                                      ),
                                      if (inPantry || ingredient.optional)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                          ),
                                          child: Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: [
                                              if (inPantry)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 7,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: colorScheme
                                                        .secondaryContainer,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.kitchen_rounded,
                                                        size: 12,
                                                        color: colorScheme
                                                            .onSecondaryContainer,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        l10n.detailInPantryBadge,
                                                        style: theme
                                                            .textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                              color: colorScheme
                                                                  .onSecondaryContainer,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              if (ingredient.optional)
                                                Text(
                                                  l10n.detailOptionalBadge,
                                                  style: theme
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: colorScheme
                                                            .tertiary,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainer,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    formattedQty,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () => _addMissingToShoppingList(
                        recipe: recipe,
                        pantryItems: pantryItems,
                        activeUnit: activeUnit,
                        activeServings: activeServings,
                        scaleMultiplier: _scaleMultiplier,
                      ),
                      icon: const Icon(Icons.add_shopping_cart_rounded),
                      label: Text(
                        missingCount > 0 && pantryMatchCount > 0
                            ? l10n.detailAddToShoppingListMissing(missingCount)
                            : l10n.detailAddToShoppingList,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.detailStepsTitle,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              l10n.detailStepsCompleted(
                                completedStepsCount,
                                totalSteps,
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (completedStepsCount > 0)
                        TextButton(
                          onPressed: () {
                            setState(() => _completedSteps.clear());
                          },
                          child: Text(l10n.detailResetSteps),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: totalSteps == 0
                          ? 0
                          : completedStepsCount / totalSteps,
                      minHeight: 6,
                      backgroundColor: colorScheme.surfaceContainerHigh,
                      color: colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: recipe.instructions.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final stepText = convertTemperaturesInText(
                        recipe.instructions[index],
                        targetUnit: activeUnit,
                      );
                      final isDone = _completedSteps.contains(index);
                      return Card(
                        color: isDone
                            ? colorScheme.secondaryContainer.withValues(
                                alpha: 0.45,
                              )
                            : null,
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              if (!isDone) {
                                _completedSteps.add(index);
                              } else {
                                _completedSteps.remove(index);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: isDone
                                        ? colorScheme.secondary
                                        : colorScheme.primaryContainer,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: isDone
                                      ? Icon(
                                          Icons.check_rounded,
                                          size: 18,
                                          color: colorScheme.onSecondary,
                                        )
                                      : Text(
                                          '${index + 1}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color:
                                                colorScheme.onPrimaryContainer,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.detailStepLabel(index + 1),
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: isDone
                                                  ? colorScheme.secondary
                                                  : colorScheme.primary,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        stepText,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              height: 1.45,
                                              decoration: isDone
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: isDone
                                                  ? colorScheme.onSurfaceVariant
                                                  : colorScheme.onSurface,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Checkbox(
                                  value: isDone,
                                  onChanged: (_) {
                                    setState(() {
                                      if (!isDone) {
                                        _completedSteps.add(index);
                                      } else {
                                        _completedSteps.remove(index);
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.detailNutritionTitle,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (recipe.nutritionEstimatedByAi)
                        Container(
                          key: const Key('detail_nutrition_ai_badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.tertiaryContainer.withValues(
                              alpha: 0.75,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 13,
                                color: colorScheme.onTertiaryContainer,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l10n.detailNutritionAiEstimatedBadge,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onTertiaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _nutritionBasis == _NutritionBasis.per100g
                        ? l10n.detailNutritionSub100g
                        : isScaled
                        ? l10n.detailNutritionSubScaled(
                            formatScaleMultiplier(_scaleMultiplier),
                          )
                        : l10n.detailNutritionSubServing,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<_NutritionBasis>(
                      segments: [
                        ButtonSegment(
                          value: _NutritionBasis.perServing,
                          label: Text(l10n.detailPerServing),
                        ),
                        ButtonSegment(
                          value: _NutritionBasis.per100g,
                          label: Text(l10n.detailPer100g),
                        ),
                      ],
                      selected: {_nutritionBasis},
                      onSelectionChanged: (selection) {
                        setState(() => _nutritionBasis = selection.first);
                      },
                    ),
                  ),
                  if (_nutritionBasis == _NutritionBasis.per100g &&
                      weightEstimate.isEstimated) ...[
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 15,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            weightEstimate.isLowConfidence
                                ? l10n.detailNutritionStdEstimate(
                                    weightEstimate.grams.round(),
                                  )
                                : l10n.detailNutritionIngEstimate(
                                    weightEstimate.grams.round(),
                                  ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  _NutritionTableCard(nutrition: displayedNutrition),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () => _registerInMacroLab(
                        recipe: recipe,
                        displayedNutrition: displayedNutrition,
                        isPer100g: _nutritionBasis == _NutritionBasis.per100g,
                        activeServings: activeServings,
                        scaleMultiplier: _scaleMultiplier,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: Text(l10n.detailLogInMacroLab),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnsplashAttributionLine extends StatelessWidget {
  const _UnsplashAttributionLine({
    required this.authorName,
    required this.onTapAuthor,
    required this.onTapUnsplash,
  });

  final String authorName;
  final VoidCallback onTapAuthor;
  final VoidCallback onTapUnsplash;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final mutedStyle = theme.textTheme.labelSmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final linkStyle = theme.textTheme.labelSmall?.copyWith(
      color: colorScheme.primary,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
    );

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(
          Icons.photo_camera_outlined,
          size: 13,
          color: colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 5),
        Text(context.l10n.detailPhotoByPrefix, style: mutedStyle),
        InkWell(
          onTap: onTapAuthor,
          child: Text(authorName, style: linkStyle),
        ),
        Text(context.l10n.detailPhotoByMiddle, style: mutedStyle),
        InkWell(
          onTap: onTapUnsplash,
          child: Text('Unsplash', style: linkStyle),
        ),
      ],
    );
  }
}

class _AdaptRecipeBottomSheet extends StatefulWidget {
  const _AdaptRecipeBottomSheet({required this.baseRecipe});

  final Recipe baseRecipe;

  @override
  State<_AdaptRecipeBottomSheet> createState() =>
      _AdaptRecipeBottomSheetState();
}

class _AdaptRecipeBottomSheetState extends State<_AdaptRecipeBottomSheet> {
  int _selectedTab = 0; // 0 = Diet, 1 = Swap ingredients
  final Set<int> _selectedIndices = <int>{};
  late final List<TextEditingController> _replacementControllers;

  @override
  void initState() {
    super.initState();
    _replacementControllers = List<TextEditingController>.generate(
      widget.baseRecipe.ingredients.length,
      (_) => TextEditingController(),
    );
  }

  @override
  void dispose() {
    for (final controller in _replacementControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  List<IngredientSwapPair> _collectValidSwaps() {
    final pairs = <IngredientSwapPair>[];
    for (final index in _selectedIndices) {
      if (index < 0 || index >= widget.baseRecipe.ingredients.length) continue;
      final replacement = _replacementControllers[index].text.trim();
      if (replacement.isEmpty) continue;
      pairs.add(
        IngredientSwapPair(
          originalIngredient: widget.baseRecipe.ingredients[index].name,
          replacementIngredient: replacement,
        ),
      );
    }
    return IngredientSwapService.normalizeSwaps(pairs);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final validSwaps = _collectValidSwaps();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.detailAdaptSheetTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    segments: [
                      ButtonSegment<int>(
                        value: 0,
                        icon: const Icon(Icons.spa_outlined, size: 18),
                        label: Text(
                          l10n.adaptTabDiet,
                          key: const Key('adapt_tab_diet'),
                        ),
                      ),
                      ButtonSegment<int>(
                        value: 1,
                        icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                        label: Text(
                          l10n.adaptTabSwap,
                          key: const Key('adapt_tab_swap'),
                        ),
                      ),
                    ],
                    selected: {_selectedTab},
                    onSelectionChanged: (selected) {
                      setState(() => _selectedTab = selected.first);
                    },
                  ),
                ),
                const SizedBox(height: 10),
                if (_selectedTab == 0) ...[
                  Text(
                    l10n.detailAdaptSheetSubtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final diet in DietTag.values)
                    ListTile(
                      dense: true,
                      leading: Text(
                        diet.emoji,
                        style: const TextStyle(fontSize: 22),
                      ),
                      title: Text(
                        diet.localizedLabel(l10n),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: widget.baseRecipe.dietTags.contains(diet.key)
                          ? Text(l10n.detailAlreadyMatchesDiet)
                          : null,
                      trailing: widget.baseRecipe.dietTags.contains(diet.key)
                          ? Icon(
                              Icons.check_circle_rounded,
                              color: colorScheme.secondary,
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(
                        context,
                      ).pop(_DietAdaptSelection(diet)),
                    ),
                ] else ...[
                  Text(
                    l10n.swapSheetSubtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < widget.baseRecipe.ingredients.length; i++)
                    Builder(
                      builder: (context) {
                        final ingredient = widget.baseRecipe.ingredients[i];
                        final isChecked = _selectedIndices.contains(i);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          color: isChecked
                              ? colorScheme.primaryContainer.withValues(
                                  alpha: 0.35,
                                )
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CheckboxListTile(
                                  key: Key('swap_ingredient_check_$i'),
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: isChecked,
                                  title: Text(
                                    ingredient.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    ingredient.metricAmount > 0
                                        ? '${ingredient.amount} ${ingredient.unit} '
                                              '(${ingredient.metricAmount.round()} ${ingredient.metricUnit})'
                                        : '${ingredient.amount} ${ingredient.unit}',
                                  ),
                                  onChanged: (checked) {
                                    setState(() {
                                      if (checked == true) {
                                        _selectedIndices.add(i);
                                      } else {
                                        _selectedIndices.remove(i);
                                      }
                                    });
                                  },
                                ),
                                if (isChecked)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      8,
                                      0,
                                      8,
                                      10,
                                    ),
                                    child: TextField(
                                      key: Key('swap_replacement_field_$i'),
                                      controller: _replacementControllers[i],
                                      textInputAction: TextInputAction.next,
                                      onChanged: (_) => setState(() {}),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        prefixIcon: const Icon(
                                          Icons.swap_horiz_rounded,
                                          size: 18,
                                        ),
                                        hintText: l10n.swapReplacementHint,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 8),
                  if (validSwaps.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        l10n.swapSelectedCount(validSwaps.length),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('swap_confirm_btn'),
                      onPressed: validSwaps.isEmpty
                          ? null
                          : () => Navigator.of(
                              context,
                            ).pop(_IngredientSwapSelection(validSwaps)),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: Text(l10n.swapConfirmBtn),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdaptedNoticeCard extends StatelessWidget {
  const _AdaptedNoticeCard({
    required this.diet,
    required this.note,
    required this.isSaved,
    required this.onSaveAdapted,
    required this.onReviewAndSave,
    required this.onRestoreOriginal,
  });

  final DietTag? diet;
  final String note;
  final bool isSaved;
  final VoidCallback onSaveAdapted;
  final VoidCallback onReviewAndSave;
  final VoidCallback onRestoreOriginal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;

    return Card(
      color: colorScheme.secondaryContainer.withValues(alpha: 0.7),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (diet != null)
                  Text(diet!.emoji, style: const TextStyle(fontSize: 18))
                else
                  Icon(
                    Icons.swap_horiz_rounded,
                    size: 20,
                    color: colorScheme.onSecondaryContainer,
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    diet != null
                        ? l10n.detailAdaptedBannerTitle(
                            diet!.localizedLabel(l10n),
                          )
                        : l10n.swapAdaptedBannerTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              note,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSecondaryContainer,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onSaveAdapted,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                  ),
                  icon: Icon(
                    isSaved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_add_outlined,
                    size: 18,
                  ),
                  label: Text(
                    isSaved
                        ? l10n.detailAdaptedSavedBadge
                        : (diet != null
                              ? l10n.detailSaveAdapted
                              : l10n.swapReviewAndSaveBtn),
                  ),
                ),
                if (diet != null && !isSaved)
                  OutlinedButton.icon(
                    onPressed: onReviewAndSave,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                    ),
                    icon: const Icon(Icons.edit_note_rounded, size: 18),
                    label: Text(l10n.swapReviewAndSaveBtn),
                  ),
                TextButton(
                  onPressed: onRestoreOriginal,
                  child: Text(l10n.detailViewOriginal),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfeasibleAdaptationCard extends StatelessWidget {
  const _InfeasibleAdaptationCard({
    required this.diet,
    required this.message,
    required this.onExploreNative,
    required this.onDismiss,
  });

  final DietTag diet;
  final String message;
  final VoidCallback onExploreNative;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      color: colorScheme.tertiaryContainer.withValues(alpha: 0.7),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: colorScheme.onTertiaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.detailInfeasibleTitle(
                      diet.localizedLabel(context.l10n),
                    ),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.detailDismissNoticeTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onTertiaryContainer,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: onExploreNative,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
              ),
              icon: const Icon(Icons.explore_outlined, size: 18),
              label: Text(
                context.l10n.detailExploreNativeDiet(
                  diet.localizedLabel(context.l10n),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServingsScalerCard extends StatelessWidget {
  const _ServingsScalerCard({
    required this.effectiveServings,
    required this.originalServings,
    required this.scaleMultiplier,
    required this.presetMultipliers,
    required this.canDecrement,
    required this.canIncrement,
    required this.onSelectMultiplier,
    required this.onDecrement,
    required this.onIncrement,
    required this.onReset,
  });

  final double effectiveServings;
  final int originalServings;
  final double scaleMultiplier;
  final List<double> presetMultipliers;
  final bool canDecrement;
  final bool canIncrement;
  final ValueChanged<double> onSelectMultiplier;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isScaled = (scaleMultiplier - 1.0).abs() > 0.01;
    final formattedServings = formatServingsValue(effectiveServings);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.people_outline_rounded, color: colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.detailServingsLabel,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (isScaled)
                        GestureDetector(
                          onTap: onReset,
                          child: Text(
                            context.l10n.detailServingsOriginalReset(
                              originalServings,
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        Text(
                          context.l10n.detailServingsAdjustHint,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: context.l10n.detailDecreaseServingsTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed: canDecrement ? onDecrement : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    formattedServings,
                    key: const Key('detail_servings_value'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: context.l10n.detailIncreaseServingsTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed: canIncrement ? onIncrement : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final preset in presetMultipliers)
                  ChoiceChip(
                    key: Key('scale_chip_${formatScaleMultiplier(preset)}'),
                    label: Text(
                      formatScaleMultiplier(preset),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    selected: (scaleMultiplier - preset).abs() < 0.01,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => onSelectMultiplier(preset),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleHeaderButton extends StatelessWidget {
  const _CircleHeaderButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.iconColor,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface.withValues(alpha: 0.9),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: iconColor ?? colorScheme.onSurface),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _NutritionTableCard extends StatelessWidget {
  const _NutritionTableCard({required this.nutrition});

  final NutritionInfo nutrition;

  String _formatGrams(double value) {
    final text = value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
    return '$text g';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;

    final rows = [
      (l10n.detailCalories, '${nutrition.calories} kcal', true),
      (l10n.detailProtein, _formatGrams(nutrition.proteinG), false),
      (l10n.detailCarbs, _formatGrams(nutrition.carbsG), false),
      (l10n.detailFat, _formatGrams(nutrition.fatG), false),
      (l10n.detailFiber, _formatGrams(nutrition.fiberG), false),
      (l10n.detailSugar, _formatGrams(nutrition.sugarG), false),
      (l10n.detailSodium, '${nutrition.sodiumMg} mg', false),
    ];

    return Card(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            color: colorScheme.surfaceContainerLow,
            child: Row(
              children: [
                _MacroTile(
                  label: l10n.detailCalories,
                  value: '${nutrition.calories}',
                  unit: 'kcal',
                  highlight: true,
                ),
                _MacroTile(
                  label: l10n.detailProtein,
                  value: nutrition.proteinG.toStringAsFixed(1),
                  unit: 'g',
                ),
                _MacroTile(
                  label: l10n.detailCarbsShort,
                  value: nutrition.carbsG.toStringAsFixed(1),
                  unit: 'g',
                ),
                _MacroTile(
                  label: l10n.detailFat,
                  value: nutrition.fatG.toStringAsFixed(1),
                  unit: 'g',
                ),
              ],
            ),
          ),
          const Divider(),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rows[i].$1,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: rows[i].$3
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    rows[i].$2,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: rows[i].$3
                          ? colorScheme.primary
                          : colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroTile extends StatelessWidget {
  const _MacroTile({
    required this.label,
    required this.value,
    required this.unit,
    this.highlight = false,
  });

  final String label;
  final String value;
  final String unit;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: highlight ? colorScheme.primary : colorScheme.onSurface,
            ),
          ),
          Text(
            unit,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}


class _PersonalKitchenJournalCard extends StatelessWidget {
  const _PersonalKitchenJournalCard({
    required this.cookCount,
    required this.lastCookedAt,
    required this.note,
    required this.collections,
    required this.onSetRating,
    required this.onEditNote,
    required this.onManageCollections,
  });

  final int cookCount;
  final DateTime? lastCookedAt;
  final RecipePersonalNote? note;
  final List<RecipeCollection> collections;
  final ValueChanged<int?> onSetRating;
  final VoidCallback onEditNote;
  final VoidCallback onManageCollections;

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final y = local.year.toString();
    return '$d/$m/$y';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final currentRating = note?.normalizedRating;
    final hasNoteText = note != null && note!.notes.trim().isNotEmpty;

    return Card(
      key: const Key('detail_personal_notes_card'),
      color: colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.menu_book_outlined,
                  size: 18,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.detailPersonalNotesTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('detail_edit_note_btn'),
                  onPressed: onEditNote,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: Text(
                    hasNoteText ? l10n.detailEditNoteBtn : l10n.detailAddNoteBtn,
                  ),
                ),
              ],
            ),
            if (cookCount > 0) ...[
              const SizedBox(height: 6),
              Container(
                key: const Key('detail_cooked_history_badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      size: 16,
                      color: colorScheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        lastCookedAt != null
                            ? '${l10n.detailCookedCountLabel(cookCount)} · ${l10n.detailLastCookedLabel(_formatDate(lastCookedAt!))}'
                            : l10n.detailCookedCountLabel(cookCount),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (collections.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final col in collections)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('${col.emoji} ${col.name}'),
                      onPressed: onManageCollections,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  l10n.detailRatingLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    key: Key('detail_rating_star_$star'),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: () {
                      final nextRating = currentRating == star ? null : star;
                      onSetRating(nextRating);
                    },
                    icon: Icon(
                      (currentRating != null && star <= currentRating)
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 22,
                      color: (currentRating != null && star <= currentRating)
                          ? Colors.amber.shade700
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (currentRating != null)
                  IconButton(
                    tooltip: l10n.detailRatingClearTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onSetRating(null),
                    icon: const Icon(Icons.close_rounded, size: 16),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              hasNoteText ? note!.notes : l10n.detailPersonalNotesEmpty,
              key: const Key('detail_personal_note_text'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: hasNoteText
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
                fontStyle: hasNoteText ? FontStyle.normal : FontStyle.italic,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _PersonalNoteDialog extends StatefulWidget {
  const _PersonalNoteDialog({required this.initialText});

  final String initialText;

  @override
  State<_PersonalNoteDialog> createState() => _PersonalNoteDialogState();
}

class _PersonalNoteDialogState extends State<_PersonalNoteDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      key: const Key('detail_note_dialog'),
      title: Text(l10n.detailNoteDialogTitle),
      content: TextField(
        key: const Key('detail_note_field'),
        controller: _controller,
        autofocus: true,
        maxLines: 5,
        minLines: 3,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: l10n.detailNoteDialogHint,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('detail_note_save_btn'),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(l10n.detailSaveShort),
        ),
      ],
    );
  }
}
