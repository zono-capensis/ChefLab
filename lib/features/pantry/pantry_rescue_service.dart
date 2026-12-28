import '../../core/models/models.dart';
import 'pantry_provider.dart';

/// Local ranking result showing how well [recipe] rescues the user's current pantry.
class PantryRescueMatch {
  const PantryRescueMatch({
    required this.recipe,
    required this.matchedCount,
    required this.totalIngredients,
    required this.missingIngredients,
  });

  final Recipe recipe;
  final int matchedCount;
  final int totalIngredients;
  final List<String> missingIngredients;

  int get missingCount => missingIngredients.length;

  /// Percentage of [recipe]'s ingredients already available in My Pantry (`0..100`).
  int get matchPercentage {
    if (totalIngredients <= 0) return 0;
    return ((matchedCount / totalIngredients) * 100).round().clamp(0, 100);
  }

  bool get hasEverything => missingCount == 0 && totalIngredients > 0;
}

/// Ranks local/saved recipes by highest percentage of ingredients already in [pantryItems],
/// breaking ties by fewest missing ingredients, highest matched count, and shortest cook time.
List<PantryRescueMatch> rankRecipesForPantryRescue({
  required Iterable<Recipe> recipes,
  required List<String> pantryItems,
}) {
  if (pantryItems.isEmpty) return const [];

  final seenIds = <String>{};
  final matches = <PantryRescueMatch>[];

  for (final recipe in recipes) {
    if (recipe.id.isEmpty || !seenIds.add(recipe.id)) continue;
    if (recipe.ingredients.isEmpty) continue;

    var matchedCount = 0;
    final missing = <String>[];
    for (final ingredient in recipe.ingredients) {
      if (isIngredientInPantry(ingredient.name, pantryItems)) {
        matchedCount++;
      } else {
        missing.add(ingredient.name);
      }
    }

    if (matchedCount > 0) {
      matches.add(
        PantryRescueMatch(
          recipe: recipe,
          matchedCount: matchedCount,
          totalIngredients: recipe.ingredients.length,
          missingIngredients: List<String>.unmodifiable(missing),
        ),
      );
    }
  }

  matches.sort((a, b) {
    final byPercent = b.matchPercentage.compareTo(a.matchPercentage);
    if (byPercent != 0) return byPercent;
    final byMissing = a.missingCount.compareTo(b.missingCount);
    if (byMissing != 0) return byMissing;
    final byMatched = b.matchedCount.compareTo(a.matchedCount);
    if (byMatched != 0) return byMatched;
    return a.recipe.totalTimeMinutes.compareTo(b.recipe.totalTimeMinutes);
  });

  return List<PantryRescueMatch>.unmodifiable(matches);
}

/// Builds a focused pantry-rescue prompt query for `POST /suggest` so Gemini
/// prioritizes the user's pantry items to minimize extra grocery shopping.
String buildPantryRescueQuery(
  List<String> pantryItems, {
  String lang = 'es',
}) {
  final sample = pantryItems.take(6).map(formatPantryItemLabel).toList();
  final joined = sample.join(', ');
  if (lang.toLowerCase().startsWith('en')) {
    return joined.isEmpty
        ? 'quick pantry rescue meals'
        : 'recipes using $joined';
  }
  return joined.isEmpty
      ? 'recetas rápidas con ingredientes de despensa'
      : 'recetas aprovechando $joined';
}
