import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n_extension.dart';
import '../../core/models/models.dart';
import '../../core/providers/gemini_key_provider.dart';
import '../../core/providers/recipes_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/gemini_client.dart';
import '../../core/widgets/gemini_key_onboarding_dialog.dart';
import '../importer/data/recipe_import_service.dart';
import 'pantry_provider.dart';
import 'pantry_rescue_service.dart';

/// Opens the "Aprovechar mi despensa" / "Cook with my pantry" modal sheet:
/// 1) Local ranking by highest % of ingredients already at home (showing missing count).
/// 2) 1-tap BYOK AI button to request 5 pantry-focused recipes via `/suggest`.
Future<void> showPantryRescueSheet(
  BuildContext context,
  WidgetRef ref,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _PantryRescueSheet(),
  );
}

class _PantryRescueSheet extends ConsumerStatefulWidget {
  const _PantryRescueSheet();

  @override
  ConsumerState<_PantryRescueSheet> createState() => _PantryRescueSheetState();
}

class _PantryRescueSheetState extends ConsumerState<_PantryRescueSheet> {
  final List<String> _excludedTitles = [];
  List<Recipe> _aiRecipes = const [];
  bool _isLoadingAi = false;
  String? _aiError;
  bool _isAuthError = false;

  Future<void> _fetchFivePantryRecipes() async {
    if (_isLoadingAi) return;
    final pantryItems = ref.read(pantryProvider);
    if (pantryItems.isEmpty) return;

    final keyReady = await ensureGeminiApiKeyConfigured(
      context,
      ref,
      onOpenSettings: () {
        Navigator.of(context).pop();
        context.go('/settings');
      },
    );
    if (!mounted || !keyReady) return;

    final apiKey = await ref.read(geminiApiKeyProvider.notifier).ensureLoaded();
    if (!mounted) return;

    setState(() {
      _isLoadingAi = true;
      _aiError = null;
      _isAuthError = false;
    });

    final settings = ref.read(settingsProvider);
    final lang = settings.effectiveLanguageCode;
    final geminiClient = ref.read(geminiClientProvider);

    try {
      final fetched = await geminiClient.suggestRecipes(
        apiKey: apiKey,
        query: buildPantryRescueQuery(pantryItems, lang: lang),
        pantryIngredients: pantryItems,
        excludeTitles: List<String>.unmodifiable(_excludedTitles),
        count: 5,
        lang: lang,
      );
      if (!mounted) return;
      ref.read(remoteRecipesCacheProvider.notifier).putAll(fetched);
      setState(() {
        _aiRecipes = fetched;
        for (final r in fetched) {
          if (!_excludedTitles.contains(r.title)) {
            _excludedTitles.add(r.title);
          }
        }
        if (_excludedTitles.length > 20) {
          _excludedTitles.removeRange(0, _excludedTitles.length - 20);
        }
        _isLoadingAi = false;
      });
    } on RecipeImportException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingAi = false;
        _isAuthError = error.isAuthError;
        _aiError = error.kind.localizedMessage(context.l10n) ?? error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingAi = false;
        _isAuthError = false;
        _aiError = context.l10n.backendWakingOrUnavailable;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final pantryItems = ref.watch(pantryProvider);
    final localRecipes = ref.watch(recipesProvider);
    final hasKey = ref.watch(geminiApiKeyProvider).hasKey;
    final matches = rankRecipesForPantryRescue(
      recipes: localRecipes,
      pantryItems: pantryItems,
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return ListView(
          key: const Key('pantry_rescue_sheet'),
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.soup_kitchen_rounded,
                    color: colorScheme.onSecondaryContainer,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.pantryRescueTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        l10n.pantryRescueSubtitle,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (pantryItems.isEmpty)
              Card(
                color: colorScheme.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.pantryRescueEmptyPantry,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else ...[
              // 1) Local matches sorted by highest pantry match %
              Text(
                l10n.pantryRescueLocalSection(matches.length),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (matches.isEmpty)
                Card(
                  color: colorScheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      l10n.pantryRescueLocalEmpty,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                for (final match in matches.take(8))
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      key: Key('pantry_rescue_local_${match.recipe.id}'),
                      onTap: () {
                        final router = GoRouter.of(context);
                        Navigator.of(context).pop();
                        router.push('/recipe/${match.recipe.id}');
                      },
                      leading: CircleAvatar(
                        backgroundColor: match.hasEverything
                            ? colorScheme.secondaryContainer
                            : colorScheme.primaryContainer,
                        child: Text(
                          '${match.matchPercentage}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: match.hasEverything
                                ? colorScheme.onSecondaryContainer
                                : colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      title: Text(
                        match.recipe.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        match.hasEverything
                            ? l10n.pantryRescueHaveAllBadge
                            : '${l10n.pantryRescueMissingCount(match.missingCount)} · ${match.missingIngredients.take(3).join(', ')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
              const SizedBox(height: 16),
              // 2) BYOK AI 5 Pantry Rescue recipes
              Card(
                color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.pantryRescueAiSectionTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const Key('pantry_rescue_ai_btn'),
                          onPressed: _isLoadingAi
                              ? null
                              : _fetchFivePantryRecipes,
                          icon: _isLoadingAi
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colorScheme.onPrimary,
                                  ),
                                )
                              : Icon(
                                  _aiRecipes.isNotEmpty
                                      ? Icons.refresh_rounded
                                      : Icons.auto_awesome_rounded,
                                  size: 18,
                                ),
                          label: Text(
                            _isLoadingAi
                                ? l10n.pantryRescueAiLoading
                                : _aiRecipes.isNotEmpty
                                ? l10n.exploreAiRefreshFiveBtn
                                : l10n.pantryRescueAiBtn,
                          ),
                        ),
                      ),
                      if (!hasKey) ...[
                        const SizedBox(height: 6),
                        Text(
                          l10n.byokMissingKeyMessage,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (_aiError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _aiError!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_isAuthError) ...[
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              context.go('/settings');
                            },
                            icon: const Icon(Icons.settings_outlined, size: 16),
                            label: Text(l10n.importerGoToSettings),
                          ),
                        ],
                      ],
                      if (_aiRecipes.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        for (final aiRecipe in _aiRecipes)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              key: Key('pantry_rescue_ai_${aiRecipe.id}'),
                              onTap: () {
                                final router = GoRouter.of(context);
                                Navigator.of(context).pop();
                                router.push('/recipe/${aiRecipe.id}');
                              },
                              leading: Icon(
                                Icons.auto_awesome_rounded,
                                color: colorScheme.primary,
                              ),
                              title: Text(
                                aiRecipe.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${aiRecipe.totalTimeMinutes} min · ${aiRecipe.nutrition.calories} kcal',
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
