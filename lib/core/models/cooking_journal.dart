/// Records a single date/time when the user prepared a recipe ("I cooked this").
class CookingLogEntry {
  const CookingLogEntry({
    required this.id,
    required this.recipeId,
    required this.cookedAt,
  });

  final String id;
  final String recipeId;
  final DateTime cookedAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'recipeId': recipeId,
    'cookedAt': cookedAt.toUtc().toIso8601String(),
  };

  factory CookingLogEntry.fromJson(Map<String, dynamic> json) {
    return CookingLogEntry(
      id: (json['id'] as String? ?? '').trim(),
      recipeId: (json['recipeId'] as String? ?? '').trim(),
      cookedAt:
          DateTime.tryParse(json['cookedAt'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}

/// Stores personal user notes and 1–5 star rating for a recipe without altering the original [Recipe].
class RecipePersonalNote {
  const RecipePersonalNote({
    required this.recipeId,
    this.notes = '',
    this.rating,
    required this.updatedAt,
  });

  final String recipeId;
  final String notes;
  final int? rating;
  final DateTime updatedAt;

  int? get normalizedRating =>
      (rating != null && rating! >= 1 && rating! <= 5) ? rating : null;

  bool get isEmpty => notes.trim().isEmpty && normalizedRating == null;

  RecipePersonalNote copyWith({
    String? notes,
    int? rating,
    bool clearRating = false,
    DateTime? updatedAt,
  }) {
    return RecipePersonalNote(
      recipeId: recipeId,
      notes: notes ?? this.notes,
      rating: clearRating ? null : (rating ?? this.rating),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'recipeId': recipeId,
    'notes': notes,
    if (normalizedRating != null) 'rating': normalizedRating,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory RecipePersonalNote.fromJson(Map<String, dynamic> json) {
    final rawRating = json['rating'];
    final parsedRating = rawRating is num ? rawRating.toInt() : null;
    final clampedRating =
        (parsedRating != null && parsedRating >= 1 && parsedRating <= 5)
        ? parsedRating
        : null;
    return RecipePersonalNote(
      recipeId: (json['recipeId'] as String? ?? '').trim(),
      notes: (json['notes'] as String? ?? '').trim(),
      rating: clampedRating,
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}
