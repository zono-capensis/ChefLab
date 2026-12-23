/// Per-serving nutritional breakdown for a recipe.
class NutritionInfo {
  const NutritionInfo({
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.sugarG,
    required this.sodiumMg,
  });

  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final double sugarG;
  final int sodiumMg;

  /// Returns a new [NutritionInfo] with all macronutrients and calories scaled by [factor].
  NutritionInfo scaledBy(double factor) {
    if (factor <= 0 || (factor - 1.0).abs() < 0.001) return this;
    double round1(double v) => (v * 10).round() / 10;
    return NutritionInfo(
      calories: (calories * factor).round(),
      proteinG: round1(proteinG * factor),
      carbsG: round1(carbsG * factor),
      fatG: round1(fatG * factor),
      fiberG: round1(fiberG * factor),
      sugarG: round1(sugarG * factor),
      sodiumMg: (sodiumMg * factor).round(),
    );
  }

  Map<String, dynamic> toJson() => {
    'calories': calories,
    'proteinG': proteinG,
    'carbsG': carbsG,
    'fatG': fatG,
    'fiberG': fiberG,
    'sugarG': sugarG,
    'sodiumMg': sodiumMg,
  };

  factory NutritionInfo.fromJson(Map<String, dynamic> json) {
    return NutritionInfo(
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      proteinG: (json['proteinG'] as num?)?.toDouble() ?? 0,
      carbsG: (json['carbsG'] as num?)?.toDouble() ?? 0,
      fatG: (json['fatG'] as num?)?.toDouble() ?? 0,
      fiberG: (json['fiberG'] as num?)?.toDouble() ?? 0,
      sugarG: (json['sugarG'] as num?)?.toDouble() ?? 0,
      sodiumMg: (json['sodiumMg'] as num?)?.toInt() ?? 0,
    );
  }
}
