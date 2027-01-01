import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_extension.dart';
import '../models/models.dart';
import '../utils/recipe_validator.dart';

/// How the user chooses to persist an adapted recipe from the editable preview.
enum AdaptedRecipeSaveAction {
  saveAsNewVersion,
  replaceCurrent,
}

/// Result returned when the user confirms saving an adapted recipe from preview.
class AdaptedRecipeSaveResult {
  const AdaptedRecipeSaveResult({
    required this.recipe,
    required this.action,
  });

  final Recipe recipe;
  final AdaptedRecipeSaveAction action;
}

/// Opens a full-screen editable preview modal for an AI-adapted recipe, offering
/// two explicit persistence actions: **Save as new version** (keeps original intact)
/// or **Replace current recipe**.
///
/// Always validates and sanitizes the edited recipe via [RecipeValidator.sanitize]
/// before returning.
Future<AdaptedRecipeSaveResult?> showAdaptedRecipePreviewModal(
  BuildContext context, {
  required Recipe adaptedRecipe,
  String? adaptationNote,
  required String fallbackLang,
}) {
  return Navigator.of(context).push<AdaptedRecipeSaveResult>(
    MaterialPageRoute<AdaptedRecipeSaveResult>(
      fullscreenDialog: true,
      builder: (_) => _AdaptedRecipePreviewScreen(
        initialRecipe: adaptedRecipe,
        adaptationNote: adaptationNote,
        fallbackLang: fallbackLang,
      ),
    ),
  );
}

class _AdaptedRecipePreviewScreen extends StatefulWidget {
  const _AdaptedRecipePreviewScreen({
    required this.initialRecipe,
    required this.adaptationNote,
    required this.fallbackLang,
  });

  final Recipe initialRecipe;
  final String? adaptationNote;
  final String fallbackLang;

  @override
  State<_AdaptedRecipePreviewScreen> createState() =>
      _AdaptedRecipePreviewScreenState();
}

class _AdaptedRecipePreviewScreenState
    extends State<_AdaptedRecipePreviewScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _prepTimeController;
  late final TextEditingController _cookTimeController;
  final TextEditingController _newIngredientController =
      TextEditingController();
  final TextEditingController _newStepController = TextEditingController();

  late int _servings;
  late List<Ingredient> _ingredients;
  late List<String> _instructions;
  String? _titleError;

  @override
  void initState() {
    super.initState();
    final r = widget.initialRecipe;
    _titleController = TextEditingController(text: r.title);
    _descriptionController = TextEditingController(text: r.description);
    _prepTimeController = TextEditingController(text: '${r.prepTimeMinutes}');
    _cookTimeController = TextEditingController(text: '${r.cookTimeMinutes}');
    _servings = r.servings.clamp(1, 24);
    _ingredients = List<Ingredient>.from(r.ingredients);
    _instructions = List<String>.from(r.instructions);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _prepTimeController.dispose();
    _cookTimeController.dispose();
    _newIngredientController.dispose();
    _newStepController.dispose();
    super.dispose();
  }

  void _addIngredient() {
    final name = _newIngredientController.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _ingredients.add(
        Ingredient(
          name: name,
          amount: 1,
          unit: widget.fallbackLang == 'en' ? 'unit' : 'unidad',
          metricAmount: 0,
          metricUnit: 'g',
        ),
      );
      _newIngredientController.clear();
    });
  }

  void _addStep() {
    final step = _newStepController.text.trim();
    if (step.isEmpty) return;
    setState(() {
      _instructions.add(step);
      _newStepController.clear();
    });
  }

  Future<void> _editStep(int index) async {
    final controller = TextEditingController(text: _instructions[index]);
    final updated = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final l10n = dialogContext.l10n;
        return AlertDialog(
          title: Text(l10n.recipeEditorEditStepTitle),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: l10n.recipeEditorStepFieldLabel,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: Text(l10n.importerApplyBtn),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (updated != null && updated.isNotEmpty && mounted) {
      setState(() => _instructions[index] = updated);
    }
  }

  void _submit(AdaptedRecipeSaveAction action) {
    final l10n = context.l10n;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = l10n.recipeEditorTitleRequired);
      return;
    }

    final prep =
        int.tryParse(_prepTimeController.text.trim()) ??
        widget.initialRecipe.prepTimeMinutes;
    final cook =
        int.tryParse(_cookTimeController.text.trim()) ??
        widget.initialRecipe.cookTimeMinutes;

    final draft = widget.initialRecipe.copyWith(
      title: title,
      description: _descriptionController.text.trim(),
      servings: _servings,
      prepTimeMinutes: prep,
      cookTimeMinutes: cook,
      ingredients: _ingredients,
      instructions: _instructions,
      nutritionEstimatedByAi: true,
    );

    try {
      final sanitized = RecipeValidator.sanitize(
        draft,
        markNutritionEstimatedByAi: true,
        fallbackLang: widget.fallbackLang,
      );
      Navigator.of(context).pop(
        AdaptedRecipeSaveResult(
          recipe: sanitized,
          action: action,
        ),
      );
    } on RecipeValidationException catch (error) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final nutrition = widget.initialRecipe.nutrition;

    return Scaffold(
      key: const Key('adapted_recipe_preview_modal'),
      appBar: AppBar(
        title: Text(l10n.swapPreviewModalTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (widget.adaptationNote != null &&
              widget.adaptationNote!.trim().isNotEmpty) ...[
            Card(
              color: colorScheme.secondaryContainer.withValues(alpha: 0.7),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.swap_horiz_rounded,
                          size: 20,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.swapAdaptedBannerTitle,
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
                      widget.adaptationNote!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            l10n.swapPreviewEditHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('adapted_preview_title_field'),
            controller: _titleController,
            onChanged: (_) {
              if (_titleError != null) setState(() => _titleError = null);
            },
            decoration: InputDecoration(
              labelText: l10n.importerPreviewTitleLabel,
              errorText: _titleError,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: l10n.recipeEditorDescriptionLabel,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _prepTimeController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.recipeEditorPrepMinLabel,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _cookTimeController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.recipeEditorCookMinLabel,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                l10n.importerPreviewServings,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              IconButton.outlined(
                onPressed: _servings > 1
                    ? () => setState(() => _servings--)
                    : null,
                icon: const Icon(Icons.remove_rounded, size: 18),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  '$_servings',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton.outlined(
                onPressed: _servings < 24
                    ? () => setState(() => _servings++)
                    : null,
                icon: const Icon(Icons.add_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // AI-estimated nutrition summary pill
          Card(
            color: colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.detailNutritionTitle,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        key: const Key('adapted_preview_ai_nutrition_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.tertiaryContainer,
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
                  const SizedBox(height: 8),
                  Text(
                    '${nutrition.calories} kcal · '
                    '${l10n.detailProtein} ${nutrition.proteinG.toStringAsFixed(0)} g · '
                    '${l10n.detailCarbsShort} ${nutrition.carbsG.toStringAsFixed(0)} g · '
                    '${l10n.detailFat} ${nutrition.fatG.toStringAsFixed(0)} g',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.importerPreviewIngredients(_ingredients.length),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _ingredients.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text(
                  _ingredients[i].name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  _ingredients[i].metricAmount > 0
                      ? '${_ingredients[i].amount} ${_ingredients[i].unit} '
                            '(${_ingredients[i].metricAmount.round()} ${_ingredients[i].metricUnit})'
                      : '${_ingredients[i].amount} ${_ingredients[i].unit}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: _ingredients.length > 1
                      ? () => setState(() => _ingredients.removeAt(i))
                      : null,
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _newIngredientController,
                  onSubmitted: (_) => _addIngredient(),
                  decoration: InputDecoration(
                    hintText: l10n.importerAddIngredientHint,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: _addIngredient,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            l10n.recipeEditorStepsSection(_instructions.length),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _instructions.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 13,
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                title: Text(_instructions[i]),
                onTap: () => _editStep(i),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: _instructions.length > 1
                      ? () => setState(() => _instructions.removeAt(i))
                      : null,
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _newStepController,
                  onSubmitted: (_) => _addStep(),
                  decoration: InputDecoration(
                    hintText: l10n.recipeEditorAddStepHint,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: _addStep,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                key: const Key('adapted_save_as_new_btn'),
                onPressed: () =>
                    _submit(AdaptedRecipeSaveAction.saveAsNewVersion),
                icon: const Icon(Icons.library_add_rounded, size: 18),
                label: Text(l10n.swapSaveAsNewBtn),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('adapted_replace_current_btn'),
                onPressed: () =>
                    _submit(AdaptedRecipeSaveAction.replaceCurrent),
                icon: const Icon(
                  Icons.published_with_changes_rounded,
                  size: 18,
                ),
                label: Text(l10n.swapReplaceCurrentBtn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
