import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_extension.dart';
import '../models/models.dart';

const List<String> _editableRecipeCategories = [
  'Desayunos',
  'Almuerzos',
  'Cenas',
  'Saludable',
  'Dulce',
];

/// Displays a confirmation dialog before permanently deleting or removing a saved recipe.
Future<bool> showDeleteRecipeConfirmDialog(
  BuildContext context,
  Recipe recipe,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final l10n = dialogContext.l10n;
      final colorScheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        key: const Key('delete_recipe_confirm_dialog'),
        icon: Icon(
          Icons.delete_outline_rounded,
          color: colorScheme.error,
          size: 30,
        ),
        title: Text(l10n.recipeDeleteConfirmTitle),
        content: Text(l10n.recipeDeleteConfirmBody(recipe.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('delete_recipe_confirm_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.recipeDeleteAction),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}

/// Opens a full-screen editor modal for modifying any saved or imported [Recipe].
Future<Recipe?> showRecipeEditorModal(
  BuildContext context,
  Recipe recipe,
) {
  return Navigator.of(context).push<Recipe>(
    MaterialPageRoute<Recipe>(
      fullscreenDialog: true,
      builder: (_) => _RecipeEditorScreen(initialRecipe: recipe),
    ),
  );
}

class _RecipeEditorScreen extends StatefulWidget {
  const _RecipeEditorScreen({required this.initialRecipe});

  final Recipe initialRecipe;

  @override
  State<_RecipeEditorScreen> createState() => _RecipeEditorScreenState();
}

class _RecipeEditorScreenState extends State<_RecipeEditorScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _prepTimeController;
  late final TextEditingController _cookTimeController;
  final TextEditingController _newIngredientController =
      TextEditingController();
  final TextEditingController _newStepController = TextEditingController();

  late String _category;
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
    _category = r.category;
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

  void _save() {
    final trimmedTitle = _titleController.text.trim();
    if (trimmedTitle.isEmpty) {
      setState(() => _titleError = context.l10n.recipeEditorTitleRequired);
      return;
    }

    final prep =
        int.tryParse(_prepTimeController.text.trim()) ??
        widget.initialRecipe.prepTimeMinutes;
    final cook =
        int.tryParse(_cookTimeController.text.trim()) ??
        widget.initialRecipe.cookTimeMinutes;

    final updated = widget.initialRecipe.copyWith(
      title: trimmedTitle,
      description: _descriptionController.text.trim(),
      category: _category,
      servings: _servings,
      prepTimeMinutes: prep.clamp(0, 600),
      cookTimeMinutes: cook.clamp(0, 600),
      ingredients: List<Ingredient>.unmodifiable(_ingredients),
      instructions: List<String>.unmodifiable(_instructions),
    );
    Navigator.of(context).pop(updated);
  }

  void _addQuickIngredient() {
    final name = _newIngredientController.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _ingredients.add(
        Ingredient(
          name: name,
          amount: 1,
          unit: context.l10n.importerTasteUnit,
          metricAmount: 10,
          metricUnit: 'g',
        ),
      );
      _newIngredientController.clear();
    });
  }

  void _removeIngredientAt(int index) {
    if (_ingredients.length <= 1) return;
    setState(() => _ingredients.removeAt(index));
  }

  Future<void> _editIngredientDialog(int index) async {
    final current = _ingredients[index];
    final nameController = TextEditingController(text: current.name);
    final amountController = TextEditingController(
      text: current.amount == current.amount.roundToDouble()
          ? current.amount.toInt().toString()
          : current.amount.toString(),
    );
    final unitController = TextEditingController(text: current.unit);

    final updated = await showDialog<Ingredient>(
      context: context,
      builder: (dialogContext) {
        final l10n = dialogContext.l10n;
        return AlertDialog(
          title: Text(l10n.importerEditIngredientTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: l10n.importerIngredientNameLabel,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.importerAmountLabel,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: unitController,
                      decoration: InputDecoration(
                        labelText: l10n.importerUnitLabel,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                final newName = nameController.text.trim();
                final newAmount =
                    double.tryParse(
                      amountController.text.trim().replaceAll(',', '.'),
                    ) ??
                    current.amount;
                final newUnit = unitController.text.trim();
                final scale = current.amount > 0
                    ? newAmount / current.amount
                    : 1.0;

                Navigator.of(dialogContext).pop(
                  Ingredient(
                    name: newName.isEmpty ? current.name : newName,
                    amount: newAmount,
                    unit: newUnit.isEmpty ? current.unit : newUnit,
                    metricAmount: current.metricAmount * scale,
                    metricUnit: current.metricUnit,
                    optional: current.optional,
                  ),
                );
              },
              child: Text(l10n.importerApplyBtn),
            ),
          ],
        );
      },
    );

    nameController.dispose();
    amountController.dispose();
    unitController.dispose();

    if (updated != null && mounted) {
      setState(() => _ingredients[index] = updated);
    }
  }

  void _addStep() {
    final step = _newStepController.text.trim();
    if (step.isEmpty) return;
    setState(() {
      _instructions.add(step);
      _newStepController.clear();
    });
  }

  void _removeStepAt(int index) {
    if (_instructions.length <= 1) return;
    setState(() => _instructions.removeAt(index));
  }

  Future<void> _editStepDialog(int index) async {
    final stepController = TextEditingController(text: _instructions[index]);
    final updated = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final l10n = dialogContext.l10n;
        return AlertDialog(
          title: Text(l10n.recipeEditorEditStepTitle),
          content: TextField(
            controller: stepController,
            maxLines: 4,
            minLines: 2,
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
              onPressed: () {
                final text = stepController.text.trim();
                Navigator.of(
                  dialogContext,
                ).pop(text.isEmpty ? _instructions[index] : text);
              },
              child: Text(l10n.importerApplyBtn),
            ),
          ],
        );
      },
    );
    stepController.dispose();
    if (updated != null && mounted) {
      setState(() => _instructions[index] = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final categoryOptions = <String>[
      ..._editableRecipeCategories,
      if (!_editableRecipeCategories.contains(_category)) _category,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recipeEditorTitle),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              key: const Key('recipe_editor_save_btn'),
              onPressed: _save,
              child: Text(l10n.detailSaveShort),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          TextField(
            key: const Key('recipe_editor_title_field'),
            controller: _titleController,
            onChanged: (_) {
              if (_titleError != null) {
                setState(() => _titleError = null);
              }
            },
            decoration: InputDecoration(
              labelText: l10n.importerPreviewTitleLabel,
              errorText: _titleError,
              prefixIcon: const Icon(Icons.title_rounded),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('recipe_editor_description_field'),
            controller: _descriptionController,
            maxLines: 3,
            minLines: 2,
            decoration: InputDecoration(
              labelText: l10n.recipeEditorDescriptionLabel,
              prefixIcon: const Icon(Icons.notes_rounded),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.recipeEditorCategoryLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final cat in categoryOptions)
                ChoiceChip(
                  label: Text(localizedExploreCategory(cat, l10n)),
                  selected: _category == cat,
                  onSelected: (_) => setState(() => _category = cat),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.people_outline_rounded, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.importerPreviewServings,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton.filledTonal(
                tooltip: l10n.detailDecreaseServingsTooltip,
                visualDensity: VisualDensity.compact,
                onPressed: _servings > 1
                    ? () => setState(() => _servings--)
                    : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '$_servings',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton.filledTonal(
                tooltip: l10n.detailIncreaseServingsTooltip,
                visualDensity: VisualDensity.compact,
                onPressed: _servings < 24
                    ? () => setState(() => _servings++)
                    : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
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
                    prefixIcon: const Icon(Icons.kitchen_outlined),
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
                    prefixIcon: const Icon(Icons.local_fire_department_outlined),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            l10n.importerPreviewIngredients(_ingredients.length),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.importerPreviewIngredientsHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _ingredients.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              onTap: () => _editIngredientDialog(i),
              title: Text(
                _ingredients[i].name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${_ingredients[i].formatQuantity(MeasurementUnit.cups)} · ${_ingredients[i].formatQuantity(MeasurementUnit.metric)}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.importerEditIngredientTitle,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => _editIngredientDialog(i),
                  ),
                  if (_ingredients.length > 1)
                    IconButton(
                      tooltip: l10n.importerRemoveIngredientTooltip,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      onPressed: () => _removeIngredientAt(i),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('recipe_editor_new_ingredient_field'),
                  controller: _newIngredientController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addQuickIngredient(),
                  decoration: InputDecoration(
                    hintText: l10n.importerAddIngredientHint,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                key: const Key('recipe_editor_add_ingredient_btn'),
                onPressed: _addQuickIngredient,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                ),
                child: Text(l10n.pantryAddButton),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            l10n.recipeEditorStepsSection(_instructions.length),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _instructions.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              onTap: () => _editStepDialog(i),
              leading: CircleAvatar(
                radius: 13,
                backgroundColor: colorScheme.primaryContainer,
                child: Text(
                  '${i + 1}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              title: Text(
                _instructions[i],
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.recipeEditorEditStepTitle,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => _editStepDialog(i),
                  ),
                  if (_instructions.length > 1)
                    IconButton(
                      tooltip: l10n.recipeEditorRemoveStepTooltip,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      onPressed: () => _removeStepAt(i),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('recipe_editor_new_step_field'),
                  controller: _newStepController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addStep(),
                  decoration: InputDecoration(
                    hintText: l10n.recipeEditorAddStepHint,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                key: const Key('recipe_editor_add_step_btn'),
                onPressed: _addStep,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                ),
                child: Text(l10n.pantryAddButton),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('recipe_editor_save_bottom_btn'),
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(l10n.recipeEditorSaveBtn),
            ),
          ),
        ],
      ),
    );
  }
}
