import '../models/models.dart';
import 'text_normalizer.dart';

/// Thrown when an AI-generated or scraped recipe cannot be recovered into a valid [Recipe].
class RecipeValidationException implements Exception {
  const RecipeValidationException(this.message);

  final String message;

  @override
  String toString() => 'RecipeValidationException: $message';
}

/// Pure, strict sanitizer for recipes produced by Gemini AI or web/video scraping.
///
/// Enforces:
/// - Non-empty trimmed title and fallback description
/// - `servings` strictly in `[1, 24]` (defaults to `2` when `<= 0`)
/// - Non-negative, bounded prep (`0..600` min) and cook (`0..1440` min) times
/// - Non-empty ingredients with positive/finite quantities, valid metric units (`g`/`ml`),
///   and removal of obvious duplicate entries
/// - Non-empty preparation steps with redundant numbering stripped and consecutive dupes removed
/// - Non-negative finite nutritional values, preserving or tagging `nutritionEstimatedByAi`
class RecipeValidator {
  const RecipeValidator._();

  static const int defaultServings = 2;
  static const int minServings = 1;
  static const int maxServings = 24;
  static const int maxPrepMinutes = 600;
  static const int maxCookMinutes = 1440;

  static final RegExp _leadingStepNumberRe = RegExp(
    r'^(?:paso\s*|step\s*)?\d+[.):\-]\s*',
    caseSensitive: false,
  );

  static final Set<String> _validDietTags = DietTag.values
      .map((tag) => tag.key)
      .toSet();

  /// Validates and sanitizes [recipe], returning a guaranteed-safe [Recipe].
  ///
  /// Throws [RecipeValidationException] when essential fields (title, at least
  /// 1 valid ingredient, or at least 1 valid step) are missing even after cleanup.
  static Recipe sanitize(
    Recipe recipe, {
    bool? markNutritionEstimatedByAi,
    String fallbackLang = 'es',
  }) {
    final isEn = fallbackLang.toLowerCase().startsWith('en');

    final title = _cleanSpaces(recipe.title);
    if (title.isEmpty) {
      throw const RecipeValidationException(
        'Recipe is missing a valid title.',
      );
    }

    final rawDesc = _cleanSpaces(recipe.description);
    final description = rawDesc.isNotEmpty
        ? rawDesc
        : (isEn ? 'Recipe imported into ChefLab.' : 'Receta importada en ChefLab.');

    final servings = recipe.servings <= 0
        ? defaultServings
        : recipe.servings.clamp(minServings, maxServings);

    final prepMinutes = recipe.prepTimeMinutes < 0
        ? 0
        : recipe.prepTimeMinutes.clamp(0, maxPrepMinutes);

    final cookMinutes = recipe.cookTimeMinutes < 0
        ? 0
        : recipe.cookTimeMinutes.clamp(0, maxCookMinutes);

    final cleanedIngredients = _sanitizeIngredients(
      recipe.ingredients,
      isEn: isEn,
    );
    if (cleanedIngredients.isEmpty) {
      throw const RecipeValidationException(
        'Recipe must contain at least one valid ingredient.',
      );
    }

    final cleanedInstructions = _sanitizeInstructions(recipe.instructions);
    if (cleanedInstructions.isEmpty) {
      throw const RecipeValidationException(
        'Recipe must contain at least one valid preparation step.',
      );
    }

    final cleanedNutrition = _sanitizeNutrition(recipe.nutrition);
    final cleanedDietTags = recipe.dietTags
        .map((tag) => tag.trim().toLowerCase())
        .where(_validDietTags.contains)
        .toSet()
        .toList();

    final rawWeight = recipe.totalWeightGrams;
    final safeWeight =
        (rawWeight != null && rawWeight.isFinite && rawWeight > 0)
        ? rawWeight.clamp(1.0, 50000.0)
        : null;

    final safeId = recipe.id.trim().isNotEmpty
        ? recipe.id.trim()
        : 'recipe_${TextNormalizer.normalize(title).replaceAll(' ', '_')}';

    return recipe.copyWith(
      id: safeId,
      title: title,
      description: description,
      servings: servings,
      prepTimeMinutes: prepMinutes,
      cookTimeMinutes: cookMinutes,
      totalWeightGrams: safeWeight,
      dietTags: List<String>.unmodifiable(cleanedDietTags),
      ingredients: List<Ingredient>.unmodifiable(cleanedIngredients),
      instructions: List<String>.unmodifiable(cleanedInstructions),
      nutrition: cleanedNutrition,
      nutritionEstimatedByAi:
          markNutritionEstimatedByAi ?? recipe.nutritionEstimatedByAi,
    );
  }

  static List<Ingredient> _sanitizeIngredients(
    List<Ingredient> raw, {
    required bool isEn,
  }) {
    final result = <Ingredient>[];
    final indexByKey = <String, int>{};

    for (final item in raw) {
      final name = _cleanSpaces(item.name);
      if (name.isEmpty) continue;

      final safeAmount = (!item.amount.isFinite || item.amount <= 0)
          ? 1.0
          : item.amount.clamp(0.01, 10000.0);
      final rawUnit = _cleanSpaces(item.unit);
      final safeUnit = rawUnit.isNotEmpty
          ? rawUnit
          : (isEn ? 'to taste' : 'al gusto');

      final safeMetricAmount =
          (!item.metricAmount.isFinite || item.metricAmount < 0)
          ? 0.0
          : item.metricAmount.clamp(0.0, 50000.0);
      final safeMetricUnit =
          item.metricUnit.trim().toLowerCase() == 'ml' ? 'ml' : 'g';

      final sanitized = Ingredient(
        name: name,
        amount: safeAmount,
        unit: safeUnit,
        metricAmount: safeMetricAmount,
        metricUnit: safeMetricUnit,
        optional: item.optional,
      );

      final normalizedName = TextNormalizer.normalize(name);
      final normalizedUnit = TextNormalizer.normalize(safeUnit);
      final roundedAmount = (safeAmount * 100).round();
      final dedupKey = '$normalizedName|$normalizedUnit|$roundedAmount';

      final existingIdx = indexByKey[dedupKey];
      if (existingIdx != null) {
        // Keep the richer duplicate (the one that has metric weight info).
        if (result[existingIdx].metricAmount <= 0 &&
            sanitized.metricAmount > 0) {
          result[existingIdx] = sanitized;
        }
        continue;
      }

      indexByKey[dedupKey] = result.length;
      result.add(sanitized);
    }

    return result;
  }

  static List<String> _sanitizeInstructions(List<String> raw) {
    final steps = <String>[];
    for (final step in raw) {
      var cleaned = _cleanSpaces(step);
      cleaned = cleaned.replaceFirst(_leadingStepNumberRe, '').trim();
      if (cleaned.isEmpty) continue;
      if (steps.isNotEmpty &&
          TextNormalizer.normalize(steps.last) ==
              TextNormalizer.normalize(cleaned)) {
        continue;
      }
      steps.add(cleaned);
    }
    return steps;
  }

  static NutritionInfo _sanitizeNutrition(NutritionInfo raw) {
    double safeMacro(double value, double maxVal) {
      if (!value.isFinite || value < 0) return 0.0;
      return value.clamp(0.0, maxVal);
    }

    return NutritionInfo(
      calories: raw.calories < 0 ? 0 : raw.calories.clamp(0, 10000),
      proteinG: safeMacro(raw.proteinG, 500.0),
      carbsG: safeMacro(raw.carbsG, 1000.0),
      fatG: safeMacro(raw.fatG, 500.0),
      fiberG: safeMacro(raw.fiberG, 250.0),
      sugarG: safeMacro(raw.sugarG, 500.0),
      sodiumMg: raw.sodiumMg < 0 ? 0 : raw.sodiumMg.clamp(0, 25000),
    );
  }

  static String _cleanSpaces(String input) {
    return input.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
