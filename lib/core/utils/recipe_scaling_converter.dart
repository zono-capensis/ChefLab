import '../models/measurement_unit.dart';
import '../services/unit_converter_service.dart';
import 'text_normalizer.dart';

/// Standard culinary conversion factors.
const double kGramsPerOunce = 28.349523125;
const double kGramsPerPound = 453.59237;
const double kMlPerFluidOunce = 29.5735295625;
const double kMlPerCup = 240.0;
const double kMlPerTablespoon = 15.0;
const double kMlPerTeaspoon = 5.0;

const Map<String, double> _unicodeFractions = {
  '¼': 0.25,
  '½': 0.5,
  '¾': 0.75,
  '⅓': 1 / 3,
  '⅔': 2 / 3,
  '⅛': 0.125,
  '⅜': 0.375,
  '⅝': 0.625,
  '⅞': 0.875,
};

/// Parses a culinary quantity string supporting integers (`2`), decimals (`1.5`, `0,75`),
/// simple fractions (`1/2`, `3/4`), unicode fractions (`½`), and mixed numbers (`1 1/2`).
///
/// Returns `null` when [raw] cannot be parsed as a valid positive/zero number.
double? parseKitchenQuantity(String raw) {
  var cleaned = raw.trim();
  if (cleaned.isEmpty) return null;

  // Replace unicode fractions with ASCII equivalents (e.g. "1½" -> "1 1/2").
  for (final entry in _unicodeFractions.entries) {
    if (cleaned.contains(entry.key)) {
      cleaned = cleaned.replaceAllMapped(
        RegExp('(\\d)${entry.key}'),
        (m) => '${m.group(1)} ${entry.key}',
      );
      if (cleaned == entry.key) {
        return entry.value;
      }
      final parts = cleaned.split(RegExp(r'\s+'));
      if (parts.length == 2 && parts[1] == entry.key) {
        final whole = double.tryParse(parts[0].replaceAll(',', '.'));
        if (whole != null) return whole + entry.value;
      }
    }
  }

  // Mixed number: "1 1/2", "2 3/4"
  final mixedMatch = RegExp(
    r'^(\d+)\s+(\d+)\s*/\s*(\d+)$',
  ).firstMatch(cleaned);
  if (mixedMatch != null) {
    final whole = int.parse(mixedMatch.group(1)!);
    final num = int.parse(mixedMatch.group(2)!);
    final den = int.parse(mixedMatch.group(3)!);
    if (den == 0) return null;
    return whole + (num / den);
  }

  // Simple fraction: "1/2", "3/4"
  final fracMatch = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(cleaned);
  if (fracMatch != null) {
    final num = int.parse(fracMatch.group(1)!);
    final den = int.parse(fracMatch.group(2)!);
    if (den == 0) return null;
    return num / den;
  }

  // Standard integer or decimal ("2", "1.5", "0,5")
  return double.tryParse(cleaned.replaceAll(',', '.'));
}

/// Formats a numeric quantity into a readable kitchen string.
///
/// When [preferFractions] is `true`, snaps close to standard cooking fractions
/// (`1/4`, `1/3`, `1/2`, `2/3`, `3/4`) and mixed numbers (`1 1/2`).
String formatKitchenQuantity(
  double value, {
  bool preferFractions = true,
  int maxDecimals = 1,
}) {
  if (value <= 0) return '0';

  if (preferFractions) {
    var whole = value.floor();
    final fraction = value - whole;

    const candidates = <(double, String)>[
      (0.0, ''),
      (0.25, '1/4'),
      (1 / 3, '1/3'),
      (0.5, '1/2'),
      (2 / 3, '2/3'),
      (0.75, '3/4'),
      (1.0, 'WHOLE_UP'),
    ];

    (double, String)? closest;
    var minDiff = double.infinity;
    for (final candidate in candidates) {
      final diff = (fraction - candidate.$1).abs();
      if (diff < minDiff) {
        minDiff = diff;
        closest = candidate;
      }
    }

    if (closest != null && minDiff <= 0.06) {
      if (closest.$2 == 'WHOLE_UP') {
        whole += 1;
        return '$whole';
      }
      if (closest.$2.isEmpty) {
        if (whole == 0) {
          return value < 0.1 ? '0.1' : _trimDecimals(value, maxDecimals);
        }
        return '$whole';
      }
      return whole > 0 ? '$whole ${closest.$2}' : closest.$2;
    }
  }

  return _trimDecimals(value, maxDecimals);
}

/// Parses [rawQuantity], scales it by [multiplier], and formats it cleanly.
/// Returns [rawQuantity] unchanged if it cannot be parsed.
String scaleQuantityText(
  String rawQuantity,
  double multiplier, {
  bool preferFractions = true,
}) {
  final parsed = parseKitchenQuantity(rawQuantity);
  if (parsed == null) return rawQuantity;
  return formatKitchenQuantity(
    parsed * multiplier,
    preferFractions: preferFractions,
  );
}

/// Scales the leading numeric/fraction quantity in a free-form ingredient string
/// (e.g. `"1 1/2 cups flour"` × `2` → `"3 cups flour"`).
String scaleIngredientLine(
  String line,
  double multiplier, {
  bool preferFractions = true,
}) {
  final leadingRegex = RegExp(
    r'^\s*(\d+\s+\d+\s*/\s*\d+|\d+\s*/\s*\d+|\d+(?:[.,]\d+)?|[¼½¾⅓⅔⅛⅜⅝⅞]|\d+\s*[¼½¾⅓⅔⅛⅜⅝⅞])(\s+|$)',
  );
  final match = leadingRegex.firstMatch(line);
  if (match == null) return line;
  final rawNum = match.group(1)!;
  final parsed = parseKitchenQuantity(rawNum);
  if (parsed == null) return line;
  final formatted = formatKitchenQuantity(
    parsed * multiplier,
    preferFractions: preferFractions,
  );
  return '$formatted${match.group(2)}${line.substring(match.end)}';
}

/// Formats a scale multiplier cleanly for badges/chips (`0.5x`, `1x`, `1.5x`, `2x`, `3x`).
String formatScaleMultiplier(double multiplier) {
  final rounded = (multiplier * 100).round() / 100;
  if (rounded == rounded.roundToDouble()) {
    return '${rounded.toInt()}x';
  }
  final fixed = rounded
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r'\.$'), '');
  return '${fixed}x';
}

/// Formats scaled servings cleanly (e.g., `2`, `4`, `0.5`, `1.5`).
String formatServingsValue(double servings) {
  if (servings <= 0) return '0';
  final rounded = (servings * 10).round() / 10;
  if (rounded == rounded.roundToDouble()) {
    return rounded.toInt().toString();
  }
  return rounded.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
}

// --- Weight conversions (Metric <-> Imperial) ---

double gramsToOunces(double grams) => grams / kGramsPerOunce;

double ouncesToGrams(double ounces) => ounces * kGramsPerOunce;

double kilogramsToPounds(double kilograms) =>
    (kilograms * 1000.0) / kGramsPerPound;

double poundsToKilograms(double pounds) =>
    (pounds * kGramsPerPound) / 1000.0;

/// Converts a weight measurement (`g`, `kg`, `oz`, `lb`) between Metric and Imperial.
ConvertedQuantity? convertWeightUnit({
  required double amount,
  required String unit,
  required bool toImperial,
}) {
  if (amount <= 0) return null;
  final normalized = TextNormalizer.normalize(unit);

  double? totalGrams;
  if (normalized == 'g' ||
      normalized == 'gr' ||
      normalized == 'gramo' ||
      normalized == 'gramos' ||
      normalized == 'gram' ||
      normalized == 'grams') {
    totalGrams = amount;
  } else if (normalized == 'kg' ||
      normalized == 'kilo' ||
      normalized == 'kilos' ||
      normalized == 'kilogramo' ||
      normalized == 'kilogramos' ||
      normalized == 'kilogram' ||
      normalized == 'kilograms') {
    totalGrams = amount * 1000.0;
  } else if (normalized == 'oz' ||
      normalized == 'onza' ||
      normalized == 'onzas' ||
      normalized == 'ounce' ||
      normalized == 'ounces') {
    totalGrams = ouncesToGrams(amount);
  } else if (normalized == 'lb' ||
      normalized == 'lbs' ||
      normalized == 'libra' ||
      normalized == 'libras' ||
      normalized == 'pound' ||
      normalized == 'pounds') {
    totalGrams = amount * kGramsPerPound;
  }

  if (totalGrams == null) return null;

  if (toImperial) {
    if (totalGrams >= kGramsPerPound) {
      return ConvertedQuantity(
        amount: totalGrams / kGramsPerPound,
        unit: 'lb',
      );
    }
    return ConvertedQuantity(
      amount: gramsToOunces(totalGrams),
      unit: 'oz',
    );
  }

  // Metric output
  if (totalGrams >= 1000.0) {
    return ConvertedQuantity(
      amount: totalGrams / 1000.0,
      unit: 'kg',
    );
  }
  return ConvertedQuantity(
    amount: totalGrams,
    unit: 'g',
  );
}

// --- Volume conversions (Metric <-> Imperial) ---

double mlToFluidOunces(double ml) => ml / kMlPerFluidOunce;

double fluidOuncesToMl(double flOz) => flOz * kMlPerFluidOunce;

double mlToCups(double ml) => ml / kMlPerCup;

double cupsToMl(double cups) => cups * kMlPerCup;

/// Converts a volume measurement (`ml`, `l`, `cup`, `cups`, `taza`, `fl oz`, `tbsp`, `tsp`)
/// between Metric (`ml`/`L`) and Imperial (`cups`/`fl oz`) with sensible kitchen rounding.
ConvertedQuantity? convertVolumeUnit({
  required double amount,
  required String unit,
  required bool toImperial,
}) {
  if (amount <= 0) return null;
  final normalized = TextNormalizer.normalize(unit);

  double? totalMl;
  if (normalized == 'ml' ||
      normalized == 'mililitro' ||
      normalized == 'mililitros') {
    totalMl = amount;
  } else if (normalized == 'l' ||
      normalized == 'litro' ||
      normalized == 'litros' ||
      normalized == 'liter' ||
      normalized == 'liters') {
    totalMl = amount * 1000.0;
  } else if (normalized == 'fl oz' ||
      normalized == 'fl. oz' ||
      normalized == 'fl. oz.' ||
      normalized == 'floz') {
    totalMl = fluidOuncesToMl(amount);
  } else if (normalized == 'cup' ||
      normalized == 'cups' ||
      normalized == 'taza' ||
      normalized == 'tazas') {
    totalMl = cupsToMl(amount);
  } else if (normalized == 'tbsp' ||
      normalized == 'cda' ||
      normalized == 'cdas' ||
      normalized == 'cucharada' ||
      normalized == 'cucharadas') {
    totalMl = amount * kMlPerTablespoon;
  } else if (normalized == 'tsp' ||
      normalized == 'cdta' ||
      normalized == 'cdtas' ||
      normalized == 'cucharadita' ||
      normalized == 'cucharaditas') {
    totalMl = amount * kMlPerTeaspoon;
  }

  if (totalMl == null) return null;

  if (toImperial) {
    // Use cups for >= 1/4 cup (60 ml), otherwise fl oz for small liquid amounts.
    if (totalMl >= kMlPerCup * 0.25) {
      final cups = mlToCups(totalMl);
      return ConvertedQuantity(
        amount: cups,
        unit: cups <= 1.04 ? 'cup' : 'cups',
      );
    }
    return ConvertedQuantity(
      amount: mlToFluidOunces(totalMl),
      unit: 'fl oz',
    );
  }

  // Metric output
  if (totalMl >= 1000.0) {
    return ConvertedQuantity(
      amount: totalMl / 1000.0,
      unit: 'L',
    );
  }
  return ConvertedQuantity(
    amount: totalMl,
    unit: 'ml',
  );
}

// --- Temperature conversions (°C <-> °F) ---

/// Standard culinary oven temperature equivalents so recipes display familiar
/// oven settings (e.g. `180°C` ↔ `350°F`, `200°C` ↔ `400°F`).
const Map<int, int> _culinaryCtoF = {
  150: 300,
  160: 325,
  170: 340,
  180: 350,
  190: 375,
  200: 400,
  210: 410,
  220: 425,
  230: 450,
  240: 475,
  250: 480,
};

const Map<int, int> _culinaryFtoC = {
  300: 150,
  325: 160,
  350: 180,
  375: 190,
  400: 200,
  425: 220,
  450: 230,
  475: 240,
};

/// Converts Celsius to Fahrenheit using kitchen-friendly oven equivalents when applicable.
int celsiusToFahrenheit(double celsius) {
  final roundedC = celsius.round();
  if ((celsius - roundedC).abs() < 0.01 && _culinaryCtoF.containsKey(roundedC)) {
    return _culinaryCtoF[roundedC]!;
  }
  final exact = (celsius * 9.0 / 5.0) + 32.0;
  if (celsius >= 120) {
    return (exact / 5.0).round() * 5;
  }
  return exact.round();
}

/// Converts Fahrenheit to Celsius using kitchen-friendly oven equivalents when applicable.
int fahrenheitToCelsius(double fahrenheit) {
  final roundedF = fahrenheit.round();
  if ((fahrenheit - roundedF).abs() < 0.01 &&
      _culinaryFtoC.containsKey(roundedF)) {
    return _culinaryFtoC[roundedF]!;
  }
  final exact = (fahrenheit - 32.0) * 5.0 / 9.0;
  if (fahrenheit >= 250) {
    return (exact / 5.0).round() * 5;
  }
  return exact.round();
}

/// Converts inline temperatures inside recipe instruction text to match [targetUnit]:
/// - [MeasurementUnit.imperial]: converts `°C` → `°F` (e.g. `180 °C` → `350 °F`, `180 C` → `350 °F`).
/// - [MeasurementUnit.metric]: converts `°F` → `°C` (e.g. `350 °F` → `180 °C`, `350 F` → `180 °C`).
/// - [MeasurementUnit.cups]: preserves original step text unchanged.
String convertTemperaturesInText(
  String text, {
  required MeasurementUnit targetUnit,
}) {
  if (text.isEmpty || targetUnit == MeasurementUnit.cups) return text;

  final tempRegex = RegExp(
    r'(\d+(?:[.,]\d+)?)\s*(?:°\s*([CFcf])|º\s*([CFcf])|\s+([CFcf])(?![a-zA-ZáéíóúñÁÉÍÓÚÑ]))',
  );

  return text.replaceAllMapped(tempRegex, (match) {
    final rawVal = match.group(1)!;
    final unitLetter = (match.group(2) ?? match.group(3) ?? match.group(4))
        ?.toUpperCase();
    final numeric = double.tryParse(rawVal.replaceAll(',', '.'));
    if (numeric == null || unitLetter == null) return match.group(0)!;

    // Guard against matching unrelated tiny numbers like "1 C" unless degree symbol was present.
    final hasDegreeSymbol = match.group(2) != null || match.group(3) != null;
    if (!hasDegreeSymbol && numeric < 30) {
      return match.group(0)!;
    }

    if (targetUnit == MeasurementUnit.imperial && unitLetter == 'C') {
      final f = celsiusToFahrenheit(numeric);
      return '$f°F';
    }
    if (targetUnit == MeasurementUnit.metric && unitLetter == 'F') {
      final c = fahrenheitToCelsius(numeric);
      return '$c°C';
    }
    return match.group(0)!;
  });
}

String _trimDecimals(double value, int maxDecimals) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return value
      .toStringAsFixed(maxDecimals)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r'\.$'), '');
}
