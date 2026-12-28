/// User-defined local cookbook / collection grouping saved recipes.
class RecipeCollection {
  const RecipeCollection({
    required this.id,
    required this.name,
    this.emoji = '📚',
    this.recipeIds = const [],
    required this.createdAt,
  });

  final String id;
  final String name;
  final String emoji;
  final List<String> recipeIds;
  final DateTime createdAt;

  bool containsRecipe(String recipeId) => recipeIds.contains(recipeId);

  RecipeCollection copyWith({
    String? name,
    String? emoji,
    List<String>? recipeIds,
  }) {
    return RecipeCollection(
      id: id,
      name: name ?? this.name,
      emoji: emoji ?? this.emoji,
      recipeIds: recipeIds ?? this.recipeIds,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'emoji': emoji,
    'recipeIds': recipeIds,
    'createdAt': createdAt.toUtc().toIso8601String(),
  };

  factory RecipeCollection.fromJson(Map<String, dynamic> json) {
    final rawIds = json['recipeIds'] as List<dynamic>? ?? const [];
    final seen = <String>{};
    final cleanedIds = <String>[];
    for (final raw in rawIds) {
      final id = raw.toString().trim();
      if (id.isNotEmpty && seen.add(id)) {
        cleanedIds.add(id);
      }
    }
    final rawEmoji = (json['emoji'] as String? ?? '').trim();
    return RecipeCollection(
      id: (json['id'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      emoji: rawEmoji.isEmpty ? '📚' : rawEmoji,
      recipeIds: List<String>.unmodifiable(cleanedIds),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}
