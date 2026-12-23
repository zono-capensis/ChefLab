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
