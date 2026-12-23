import '../models/models.dart';
import '../services/unit_converter_service.dart';
import 'recipe_scaling_converter.dart';
import 'text_normalizer.dart';

/// A recipe paired with its meal-plan scale factor for shopping-list consolidation.
class PlannedRecipeInput {
  const PlannedRecipeInput({
    required this.recipe,
    this.scaleFactor = 1.0,
  });

  final Recipe recipe;
  final double scaleFactor;
}

/// Consolidated shopping list entry summed across one or more planned recipes
/// and cross-checked against the user's local pantry.
class ConsolidatedShoppingItem {
  const ConsolidatedShoppingItem({
    required this.key,
    required this.name,
    required this.quantity,
    required this.recipeTitles,
    required this.inPantry,
  });

  final String key;
  final String name;
  final String quantity;
  final List<String> recipeTitles;
  final bool inPantry;
}

/// Consolidates and sums ingredients across [plannedRecipes], normalizing compatible
/// units (mass in `g`/`kg`/`oz`/`lb`, volume in `ml`/`L`/`cups`/`fl oz`/`tbsp`/`tsp`,
/// or discrete counts) and cross-checking each ingredient against [pantryItems].
List<ConsolidatedShoppingItem> consolidateShoppingList({
  required List<PlannedRecipeInput> plannedRecipes,
  required List<String> pantryItems,
  MeasurementUnit preferredUnit = MeasurementUnit.metric,
  UnitConverterService converter = const UnitConverterService(),
}) {
  if (plannedRecipes.isEmpty) return const [];

  final buckets = <String, _IngredientBucket>{};

  for (final input in plannedRecipes) {
    final factor = input.scaleFactor > 0 ? input.scaleFactor : 1.0;
    for (final ingredient in input.recipe.ingredients) {
      final rawName = ingredient.name.trim();
      if (rawName.isEmpty) continue;

      final key = _canonicalIngredientKey(rawName);
      final bucket = buckets.putIfAbsent(
        key,
        () => _IngredientBucket(key: key, displayName: rawName),
      );
      bucket.recipeTitles.add(input.recipe.title);

      _accumulateIngredient(
        bucket: bucket,
        ingredient: ingredient,
        factor: factor,
        preferredUnit: preferredUnit,
        converter: converter,
      );
    }
  }

  final items = buckets.values.map((bucket) {
    final inPantry = pantryItems.any(
      (pantryItem) => TextNormalizer.ingredientMatchesPantryItem(
        ingredientName: bucket.displayName,
        pantryItem: pantryItem,
      ),
    );
    return ConsolidatedShoppingItem(
      key: bucket.key,
      name: bucket.displayName,
      quantity: bucket.formatQuantity(
        preferredUnit: preferredUnit,
        converter: converter,
      ),
      recipeTitles: List<String>.unmodifiable(bucket.recipeTitles),
      inPantry: inPantry,
    );
  }).toList();

  items.sort((a, b) {
    if (a.inPantry != b.inPantry) {
      return a.inPantry ? 1 : -1;
    }
    return TextNormalizer.normalize(
      a.name,
    ).compareTo(TextNormalizer.normalize(b.name));
  });

  return List<ConsolidatedShoppingItem>.unmodifiable(items);
}

void _accumulateIngredient({
  required _IngredientBucket bucket,
  required Ingredient ingredient,
  required double factor,
  required MeasurementUnit preferredUnit,
  required UnitConverterService converter,
}) {
  // 1. Try explicit metric mass/volume when present (cleanest for cross-recipe summation).
  if (ingredient.metricAmount > 0) {
    final scaledMetric = ingredient.metricAmount * factor;
    final metricKind = _classifyUnit(ingredient.metricUnit);

    if (metricKind == _UnitDimension.mass) {
      final grams = _toGrams(scaledMetric, ingredient.metricUnit);
      if (grams != null) {
        bucket.totalGrams += grams;
        return;
      }
    }
    if (metricKind == _UnitDimension.volume) {
      final ml = _toMilliliters(scaledMetric, ingredient.metricUnit);
      if (ml != null) {
        bucket.totalMl += ml;
        return;
      }
    }
  }

  // 2. Otherwise inspect household amount + unit.
  if (ingredient.amount > 0) {
    final scaledAmount = ingredient.amount * factor;
    final unitKind = _classifyUnit(ingredient.unit);

    if (unitKind == _UnitDimension.mass) {
      final grams = _toGrams(scaledAmount, ingredient.unit);
      if (grams != null) {
        bucket.totalGrams += grams;
        return;
      }
    }

    if (unitKind == _UnitDimension.volume) {
      final converted = preferredUnit == MeasurementUnit.metric
          ? converter.convertVolumetricToMetric(
              ingredientName: ingredient.name,
              amount: scaledAmount,
              unit: ingredient.unit,
            )
          : null;
      if (converted != null && converted.unit == 'g') {
        bucket.totalGrams += converted.amount;
        return;
      }
      final ml = _toMilliliters(scaledAmount, ingredient.unit);
      if (ml != null) {
        bucket.totalMl += ml;
        return;
      }
    }

    // Discrete / custom unit (e.g. "unidad", "diente", "rebanada")
    final unitKey = _singularUnitKey(ingredient.unit);
    bucket.discreteCounts[unitKey] =
        (bucket.discreteCounts[unitKey] ?? 0) + scaledAmount;
  }
}

class _IngredientBucket {
  _IngredientBucket({
    required this.key,
    required this.displayName,
  });

  final String key;
  final String displayName;
  final Set<String> recipeTitles = <String>{};

  double totalGrams = 0;
  double totalMl = 0;
  final Map<String, double> discreteCounts = <String, double>{};

  String formatQuantity({
    required MeasurementUnit preferredUnit,
    required UnitConverterService converter,
  }) {
    final parts = <String>[];

    if (totalGrams > 0) {
      parts.add(_formatMass(totalGrams, preferredUnit, converter));
    }
    if (totalMl > 0) {
      parts.add(_formatVolume(totalMl, preferredUnit, converter));
    }
    for (final entry in discreteCounts.entries) {
      final amount = entry.value;
      if (amount <= 0) continue;
      final formattedNum = formatKitchenQuantity(amount, preferFractions: true);
      final unitLabel = _pluralizeDiscreteUnit(entry.key, amount);
      parts.add(unitLabel.isEmpty ? formattedNum : '$formattedNum $unitLabel');
    }

    return parts.join(' + ');
  }

  String _formatMass(
    double grams,
    MeasurementUnit preferredUnit,
    UnitConverterService converter,
  ) {
    if (preferredUnit == MeasurementUnit.imperial) {
      final converted = convertWeightUnit(
        amount: grams,
        unit: 'g',
        toImperial: true,
      );
      if (converted != null) {
        final formatted = formatKitchenQuantity(
          converted.amount,
          preferFractions: false,
          maxDecimals: 1,
        );
        return '$formatted ${converted.unit}';
      }
    }

    if (preferredUnit == MeasurementUnit.cups) {
      final volumetric = converter.convertMetricToVolumetric(
        ingredientName: displayName,
        metricAmount: grams,
        metricUnit: 'g',
      );
      if (volumetric != null) {
        final numText = converter.formatVolumetricAmount(volumetric.amount);
        return '$numText ${_pluralizeDiscreteUnit(volumetric.unit, volumetric.amount)}';
      }
    }

    if (grams >= 1000) {
      final kgText = formatKitchenQuantity(
        grams / 1000.0,
        preferFractions: false,
        maxDecimals: 2,
      );
      return '$kgText kg';
    }
    return '${converter.formatMetricAmount(grams)} g';
  }

  String _formatVolume(
    double ml,
    MeasurementUnit preferredUnit,
    UnitConverterService converter,
  ) {
    if (preferredUnit == MeasurementUnit.imperial) {
      final converted = convertVolumeUnit(
        amount: ml,
        unit: 'ml',
        toImperial: true,
      );
      if (converted != null) {
        final useFractions =
            converted.unit == 'cup' || converted.unit == 'cups';
        final formatted = formatKitchenQuantity(
          converted.amount,
          preferFractions: useFractions,
          maxDecimals: 1,
        );
        return '$formatted ${converted.unit}';
      }
    }

    if (preferredUnit == MeasurementUnit.cups) {
      final volumetric = converter.convertMetricToVolumetric(
        ingredientName: displayName,
        metricAmount: ml,
        metricUnit: 'ml',
      );
      if (volumetric != null) {
        final numText = converter.formatVolumetricAmount(volumetric.amount);
        return '$numText ${_pluralizeDiscreteUnit(volumetric.unit, volumetric.amount)}';
      }
    }

    if (ml >= 1000) {
      final litersText = formatKitchenQuantity(
        ml / 1000.0,
        preferFractions: false,
        maxDecimals: 2,
      );
      return '$litersText L';
    }
    return '${converter.formatMetricAmount(ml)} ml';
  }
}

enum _UnitDimension { mass, volume, discrete }

_UnitDimension _classifyUnit(String rawUnit) {
  final u = TextNormalizer.normalize(rawUnit);
  if (u == 'g' ||
      u == 'gr' ||
      u == 'gramo' ||
      u == 'gramos' ||
      u == 'gram' ||
      u == 'grams' ||
      u == 'kg' ||
      u == 'kilo' ||
      u == 'kilos' ||
      u == 'kilogramo' ||
      u == 'kilogramos' ||
      u == 'oz' ||
      u == 'onza' ||
      u == 'onzas' ||
      u == 'ounce' ||
      u == 'ounces' ||
      u == 'lb' ||
      u == 'lbs' ||
      u == 'libra' ||
      u == 'libras' ||
      u == 'pound' ||
      u == 'pounds') {
    return _UnitDimension.mass;
  }

  if (u == 'ml' ||
      u == 'mililitro' ||
      u == 'mililitros' ||
      u == 'l' ||
      u == 'litro' ||
      u == 'litros' ||
      u == 'liter' ||
      u == 'liters' ||
      u == 'fl oz' ||
      u == 'fl. oz' ||
      u == 'floz' ||
      u == 'cup' ||
      u == 'cups' ||
      u == 'taza' ||
      u == 'tazas' ||
      u == 'tbsp' ||
      u == 'cda' ||
      u == 'cdas' ||
      u == 'cucharada' ||
      u == 'cucharadas' ||
      u == 'tsp' ||
      u == 'cdta' ||
      u == 'cdtas' ||
      u == 'cucharadita' ||
      u == 'cucharaditas') {
    return _UnitDimension.volume;
  }

  return _UnitDimension.discrete;
}

double? _toGrams(double amount, String rawUnit) {
  final u = TextNormalizer.normalize(rawUnit);
  return switch (u) {
    'g' || 'gr' || 'gramo' || 'gramos' || 'gram' || 'grams' => amount,
    'kg' || 'kilo' || 'kilos' || 'kilogramo' || 'kilogramos' => amount * 1000.0,
    'oz' || 'onza' || 'onzas' || 'ounce' || 'ounces' => ouncesToGrams(amount),
    'lb' || 'lbs' || 'libra' || 'libras' || 'pound' || 'pounds' =>
      amount * kGramsPerPound,
    _ => null,
  };
}

double? _toMilliliters(double amount, String rawUnit) {
  final u = TextNormalizer.normalize(rawUnit);
  return switch (u) {
    'ml' || 'mililitro' || 'mililitros' => amount,
    'l' || 'litro' || 'litros' || 'liter' || 'liters' => amount * 1000.0,
    'fl oz' || 'fl. oz' || 'floz' => fluidOuncesToMl(amount),
    'cup' || 'cups' || 'taza' || 'tazas' => cupsToMl(amount),
    'tbsp' || 'cda' || 'cdas' || 'cucharada' || 'cucharadas' =>
      amount * kMlPerTablespoon,
    'tsp' || 'cdta' || 'cdtas' || 'cucharadita' || 'cucharaditas' =>
      amount * kMlPerTeaspoon,
    _ => null,
  };
}

String _canonicalIngredientKey(String rawName) {
  final normalized = TextNormalizer.normalize(rawName);
  if (normalized.isEmpty) return '';
  final tokens = normalized.split(' ').map(_singularizeToken).toList();
  return tokens.join(' ');
}

String _singularizeToken(String token) {
  if (token.length <= 3) return token;
  if (token.endsWith('es') && token.length > 4) {
    // Handles common Spanish plurals: tomates -> tomate, limones -> limon
    if (token.endsWith('ones') ||
        token.endsWith('anes') ||
        token.endsWith('ines') ||
        token.endsWith('eles') ||
        token.endsWith('ores')) {
      return token.substring(0, token.length - 2);
    }
    return token.substring(0, token.length - 1);
  }
  if (token.endsWith('s') && !token.endsWith('ss')) {
    return token.substring(0, token.length - 1);
  }
  return token;
}

String _singularUnitKey(String rawUnit) {
  final u = TextNormalizer.normalize(rawUnit);
  return switch (u) {
    'unidad' || 'unidades' || 'unit' || 'units' => 'unidad',
    'diente' || 'dientes' || 'clove' || 'cloves' => 'diente',
    'rebanada' || 'rebanadas' || 'slice' || 'slices' => 'rebanada',
    'pizca' || 'pizcas' || 'pinch' || 'pinches' => 'pizca',
    'taza' || 'tazas' => 'taza',
    'cda' || 'cdas' || 'cucharada' || 'cucharadas' => 'cda',
    'cdta' || 'cdtas' || 'cucharadita' || 'cucharaditas' => 'cdta',
    _ => u,
  };
}

String _pluralizeDiscreteUnit(String singularUnit, double value) {
  final isSingular = value <= 1.04;
  return switch (singularUnit) {
    'unidad' => isSingular ? 'unidad' : 'unidades',
    'diente' => isSingular ? 'diente' : 'dientes',
    'rebanada' => isSingular ? 'rebanada' : 'rebanadas',
    'pizca' => isSingular ? 'pizca' : 'pizcas',
    'taza' => isSingular ? 'taza' : 'tazas',
    'cda' => isSingular ? 'cda' : 'cdas',
    'cdta' => isSingular ? 'cdta' : 'cdtas',
    _ => singularUnit,
  };
}
