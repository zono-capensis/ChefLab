import '../models/models.dart';
import '../services/unit_converter_service.dart';
import 'recipe_scaling_converter.dart';

/// Formats a [Recipe] into clean plain text suitable for sharing via WhatsApp,
/// email, or social apps, respecting the active servings count, scale multiplier,
/// and measurement unit (including temperature conversion in steps).
String formatRecipeForSharing({
  required Recipe recipe,
  required int servings,
  required MeasurementUnit unit,
  double? scaleMultiplier,
  UnitConverterService converter = const UnitConverterService(),
}) {
  final buffer = StringBuffer();
  final effectiveMultiplier =
      scaleMultiplier ??
      (recipe.servings > 0 ? servings / recipe.servings : 1.0);
  final effectiveServings = recipe.servings > 0
      ? recipe.servings * effectiveMultiplier
      : servings.toDouble();
  final formattedServings = formatServingsValue(effectiveServings);
  final servingsLabel = effectiveServings == 1
      ? '1 porción'
      : '$formattedServings porciones';

  buffer.writeln('🍽️ ${recipe.title}');
  buffer.writeln(
    '👥 $servingsLabel · ⏱️ ${recipe.totalTimeMinutes} min',
  );
  buffer.writeln();
  buffer.writeln('📝 Ingredientes (${unit.label}):');

  for (final ingredient in recipe.ingredients) {
    final qty = converter.formatIngredient(
      ingredient,
      preferredUnit: unit,
      baseServings: recipe.servings,
      targetServings: servings,
      scaleMultiplier: effectiveMultiplier,
    );
    final optionalSuffix = ingredient.optional ? ' (opcional)' : '';
    buffer.writeln('• $qty — ${ingredient.name}$optionalSuffix');
  }

  buffer.writeln();
  buffer.writeln('👨‍🍳 Preparación:');
  for (var i = 0; i < recipe.instructions.length; i++) {
    final stepText = convertTemperaturesInText(
      recipe.instructions[i],
      targetUnit: unit,
    );
    buffer.writeln('${i + 1}. $stepText');
  }

  buffer.writeln();
  buffer.write('Compartido desde ChefLab');

  return buffer.toString();
}

/// Formats a [Recipe] into clean, portable **Markdown** respecting the active
/// portion multiplier (`0.5x`, `1x`, `2x`, `3x`), measurement unit system
/// (`cups`, `metric`, `imperial`), converted step temperatures (`°C` ↔ `°F`),
/// and active language (`es` or `en`).
String formatRecipeAsMarkdown({
  required Recipe recipe,
  required int servings,
  required MeasurementUnit unit,
  double? scaleMultiplier,
  String lang = 'es',
  UnitConverterService converter = const UnitConverterService(),
}) {
  final isEnglish = lang.toLowerCase() == 'en';
  final effectiveMultiplier =
      scaleMultiplier ??
      (recipe.servings > 0 ? servings / recipe.servings : 1.0);
  final isScaled = (effectiveMultiplier - 1.0).abs() > 0.01;
  final effectiveServings = recipe.servings > 0
      ? recipe.servings * effectiveMultiplier
      : servings.toDouble();
  final formattedServings = formatServingsValue(effectiveServings);
  final servingsDisplay = isScaled
      ? '$formattedServings (${formatScaleMultiplier(effectiveMultiplier)})'
      : formattedServings;

  final unitLabel = switch (unit) {
    MeasurementUnit.cups => isEnglish ? 'Cups & tbsp' : 'Tazas y cdas',
    MeasurementUnit.metric => isEnglish ? 'Metric (g / ml / °C)' : 'Métrico (g / ml / °C)',
    MeasurementUnit.imperial => 'Imperial (oz / fl oz / °F)',
  };

  final buffer = StringBuffer();
  buffer.writeln('# ${recipe.title}');
  buffer.writeln();

  if (recipe.description.trim().isNotEmpty) {
    buffer.writeln('> ${recipe.description.trim()}');
    buffer.writeln();
  }

  buffer.writeln(
    isEnglish
        ? '**Servings:** $servingsDisplay | **Time:** ${recipe.totalTimeMinutes} min | **Units:** $unitLabel'
        : '**Porciones:** $servingsDisplay | **Tiempo:** ${recipe.totalTimeMinutes} min | **Unidades:** $unitLabel',
  );

  if (recipe.dietTags.isNotEmpty) {
    final tagLabels = recipe.dietTags
        .map((key) => DietTag.fromKey(key)?.label ?? key)
        .map((label) => '`$label`')
        .join(', ');
    buffer.writeln(
      isEnglish ? '**Diets:** $tagLabels' : '**Dietas:** $tagLabels',
    );
  }

  buffer.writeln();
  buffer.writeln(isEnglish ? '## Ingredients' : '## Ingredientes');
  buffer.writeln();
  for (final ingredient in recipe.ingredients) {
    final qty = converter.formatIngredient(
      ingredient,
      preferredUnit: unit,
      baseServings: recipe.servings,
      targetServings: servings,
      scaleMultiplier: effectiveMultiplier,
    );
    final optionalSuffix = ingredient.optional
        ? (isEnglish ? ' *(optional)*' : ' *(opcional)*')
        : '';
    buffer.writeln('- **$qty** ${ingredient.name}$optionalSuffix');
  }

  buffer.writeln();
  buffer.writeln(isEnglish ? '## Instructions' : '## Preparación');
  buffer.writeln();
  for (var i = 0; i < recipe.instructions.length; i++) {
    final stepText = convertTemperaturesInText(
      recipe.instructions[i],
      targetUnit: unit,
    );
    buffer.writeln('${i + 1}. $stepText');
  }

  final nutrition = recipe.nutrition.scaledBy(effectiveMultiplier);
  if (nutrition.calories > 0 || nutrition.proteinG > 0) {
    buffer.writeln();
    final nutritionHeading = isScaled
        ? (isEnglish
              ? '## Nutrition (${formatScaleMultiplier(effectiveMultiplier)})'
              : '## Nutrición (${formatScaleMultiplier(effectiveMultiplier)})')
        : (isEnglish
              ? '## Nutrition (per serving)'
              : '## Nutrición (por porción)');
    buffer.writeln(nutritionHeading);
    buffer.writeln();
    buffer.writeln(
      isEnglish
          ? '- **Calories:** ${nutrition.calories} kcal · **Protein:** ${_fmtMacro(nutrition.proteinG)} g · **Carbs:** ${_fmtMacro(nutrition.carbsG)} g · **Fat:** ${_fmtMacro(nutrition.fatG)} g'
          : '- **Calorías:** ${nutrition.calories} kcal · **Proteína:** ${_fmtMacro(nutrition.proteinG)} g · **Carbohidratos:** ${_fmtMacro(nutrition.carbsG)} g · **Grasas:** ${_fmtMacro(nutrition.fatG)} g',
    );
  }

  buffer.writeln();
  buffer.writeln('---');
  buffer.write(
    isEnglish ? '*Shared from ChefLab*' : '*Compartido desde ChefLab*',
  );

  return buffer.toString();
}

String _fmtMacro(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(1);
}
