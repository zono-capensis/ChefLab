/// Meal slot within a day of the weekly meal planner.
enum MealSlot {
  breakfast,
  lunch,
  dinner,
  snack;

  String get emoji => switch (this) {
    MealSlot.breakfast => '🌅',
    MealSlot.lunch => '🍽️',
    MealSlot.dinner => '🌙',
    MealSlot.snack => '🍎',
  };

  static MealSlot fromName(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return switch (normalized) {
      'breakfast' || 'desayuno' => MealSlot.breakfast,
      'lunch' || 'almuerzo' => MealSlot.lunch,
      'dinner' || 'cena' => MealSlot.dinner,
      'snack' => MealSlot.snack,
      _ => MealSlot.lunch,
    };
  }
}

/// A single scheduled recipe entry inside a weekly meal plan.
///
/// [dayOfWeek] follows ISO-8601 (`1` = Monday .. `7` = Sunday).
class MealPlanEntry {
  const MealPlanEntry({
    required this.id,
    required this.dayOfWeek,
    required this.slot,
    required this.recipeId,
    this.scaleFactor = 1.0,
    this.recipeTitleFallback = '',
  });

  final String id;
  final int dayOfWeek;
  final MealSlot slot;
  final String recipeId;
  final double scaleFactor;
  final String recipeTitleFallback;

  MealPlanEntry copyWith({
    String? id,
    int? dayOfWeek,
    MealSlot? slot,
    String? recipeId,
    double? scaleFactor,
    String? recipeTitleFallback,
  }) {
    return MealPlanEntry(
      id: id ?? this.id,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      slot: slot ?? this.slot,
      recipeId: recipeId ?? this.recipeId,
      scaleFactor: scaleFactor ?? this.scaleFactor,
      recipeTitleFallback: recipeTitleFallback ?? this.recipeTitleFallback,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'dayOfWeek': dayOfWeek,
    'slot': slot.name,
    'recipeId': recipeId,
    'scaleFactor': scaleFactor,
    if (recipeTitleFallback.isNotEmpty)
      'recipeTitleFallback': recipeTitleFallback,
  };

  factory MealPlanEntry.fromJson(Map<String, dynamic> json) {
    final rawDay = (json['dayOfWeek'] as num?)?.toInt() ?? 1;
    final rawScale = (json['scaleFactor'] as num?)?.toDouble() ?? 1.0;
    return MealPlanEntry(
      id: (json['id'] as String? ?? '').trim(),
      dayOfWeek: rawDay.clamp(1, 7),
      slot: MealSlot.fromName(json['slot'] as String?),
      recipeId: (json['recipeId'] as String? ?? '').trim(),
      scaleFactor: rawScale > 0 ? rawScale : 1.0,
      recipeTitleFallback:
          (json['recipeTitleFallback'] as String? ?? '').trim(),
    );
  }
}

/// Reusable weekly meal plan snapshot stored locally for 100% offline reuse.
class SavedWeeklyPlan {
  const SavedWeeklyPlan({
    required this.id,
    required this.name,
    required this.entries,
    required this.savedAt,
  });

  final String id;
  final String name;
  final List<MealPlanEntry> entries;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'entries': entries.map((e) => e.toJson()).toList(),
    'savedAt': savedAt.toIso8601String(),
  };

  factory SavedWeeklyPlan.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'] as List<dynamic>? ?? const [];
    final entries = rawEntries
        .whereType<Map<String, dynamic>>()
        .map(MealPlanEntry.fromJson)
        .where((e) => e.id.isNotEmpty && e.recipeId.isNotEmpty)
        .toList();
    final parsedDate = DateTime.tryParse(json['savedAt'] as String? ?? '');
    return SavedWeeklyPlan(
      id: (json['id'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      entries: List<MealPlanEntry>.unmodifiable(entries),
      savedAt: parsedDate ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
