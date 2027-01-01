import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/services/gemini_client.dart';
import '../../../core/utils/recipe_scaling_converter.dart';
import '../../../core/utils/recipe_validator.dart';
import '../../../core/utils/text_normalizer.dart';
import '../../importer/data/recipe_import_service.dart';

/// A single requested ingredient swap (original ingredient -> desired replacement).
class IngredientSwapPair {
  const IngredientSwapPair({
    required this.originalIngredient,
    required this.replacementIngredient,
  });

  final String originalIngredient;
  final String replacementIngredient;

  Map<String, String> toJson() => {
    'original': originalIngredient.trim(),
    'replacement': replacementIngredient.trim(),
  };
}

/// Validated result returned after Gemini adapts a recipe for requested ingredient swaps.
class IngredientSwapResult {
  const IngredientSwapResult({
    required this.adaptedRecipe,
    required this.summaryNote,
    required this.swaps,
  });

  final Recipe adaptedRecipe;
  final String summaryNote;
  final List<IngredientSwapPair> swaps;
}

/// Client-side BYOK Gemini service that adapts a [Recipe] for one or more user-chosen
/// ingredient substitutions using the unified [GeminiClient].
///
/// Adjusts ingredient quantities, cooking steps/times/food-safety temperatures,
/// title differentiation, and AI-estimated nutrition, then validates via
/// [RecipeValidator.sanitize].
class IngredientSwapService {
  IngredientSwapService({
    GeminiClient? client,
    Dio? dio,
    String? model,
    DateTime Function()? clock,
  }) : _client = client ?? GeminiClient(dio: dio, model: model),
       _clock = clock ?? DateTime.now;

  final GeminiClient _client;
  final DateTime Function() _clock;

  String get endpointUrl => _client.endpointUrl;

  /// Cleans, trims, and deduplicates user swap pairs, discarding blank or no-op entries.
  static List<IngredientSwapPair> normalizeSwaps(
    List<IngredientSwapPair> rawSwaps,
  ) {
    final seen = <String>{};
    final result = <IngredientSwapPair>[];
    for (final pair in rawSwaps) {
      final original = pair.originalIngredient.trim();
      final replacement = pair.replacementIngredient.trim();
      if (original.isEmpty || replacement.isEmpty) continue;
      final normOriginal = TextNormalizer.normalize(original);
      final normReplacement = TextNormalizer.normalize(replacement);
      if (normOriginal.isEmpty ||
          normReplacement.isEmpty ||
          normOriginal == normReplacement) {
        continue;
      }
      if (seen.add(normOriginal)) {
        result.add(
          IngredientSwapPair(
            originalIngredient: original,
            replacementIngredient: replacement,
          ),
        );
      }
    }
    return List<IngredientSwapPair>.unmodifiable(result);
  }

  /// Builds the exact structured recipe + swap payload map included in the Gemini prompt.
  static Map<String, dynamic> buildSwapPayload({
    required Recipe recipe,
    required List<IngredientSwapPair> swaps,
    String lang = 'es',
  }) {
    final normalizedLang = lang.toLowerCase().startsWith('en') ? 'en' : 'es';
    final cleanedSwaps = normalizeSwaps(swaps);
    return {
      'lang': normalizedLang,
      'swaps': cleanedSwaps.map((s) => s.toJson()).toList(),
      'recipe': {
        'id': recipe.id,
        'title': recipe.title,
        'description': recipe.description,
        'servings': recipe.servings,
        'prepTimeMinutes': recipe.prepTimeMinutes,
        'cookTimeMinutes': recipe.cookTimeMinutes,
        'category': recipe.category,
        'dietTags': recipe.dietTags,
        'ingredients': recipe.ingredients.map((i) => i.toJson()).toList(),
        'instructions': recipe.instructions,
        'nutrition': recipe.nutrition.toJson(),
      },
    };
  }

  /// Builds the full Gemini `generateContent` request body (pure & unit-testable).
  static Map<String, dynamic> buildGeminiRequestBody({
    required Recipe recipe,
    required List<IngredientSwapPair> swaps,
    String lang = 'es',
  }) {
    final normalizedLang = lang.toLowerCase().startsWith('en') ? 'en' : 'es';
    final prompt = buildPrompt(
      recipe: recipe,
      swaps: swaps,
      lang: normalizedLang,
    );
    return {
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': const {
        'temperature': 0.35,
        'responseMimeType': 'application/json',
      },
    };
  }

  /// Builds the culinary prompt asking Gemini to coherently adjust ingredients,
  /// steps, cooking times/safety cues, differentiated title, and nutrition estimates.
  static String buildPrompt({
    required Recipe recipe,
    required List<IngredientSwapPair> swaps,
    required String lang,
  }) {
    final isEn = lang.toLowerCase().startsWith('en');
    final payload = buildSwapPayload(recipe: recipe, swaps: swaps, lang: lang);
    final payloadJson = const JsonEncoder.withIndent('  ').convert(payload);

    if (isEn) {
      return '''
You are ChefLab, a professional chef and nutritionist. Adapt the recipe below applying EVERY requested ingredient substitution coherently.

Strict rules:
1. Apply ALL substitutions listed in "swaps" ("original" -> "replacement"). Remove/replace the original ingredient and update quantities realistically (both household "amount"+"unit" and metric "metricAmount"+"metricUnit" strictly "g" or "ml").
2. Update preparation steps ("instructions"), "prepTimeMinutes", and "cookTimeMinutes" wherever the new ingredient changes technique, marination, moisture, cooking duration, or safe internal temperature (e.g., when swapping beef for pork or chicken, adjust cook time and ensure thorough safe doneness).
3. Update "title" so it naturally reflects the new version (e.g., "Pasta with Mushrooms and Pork") instead of keeping the replaced ingredient in the title.
4. Recalculate realistic per-serving "nutrition" values (calories, proteinG, carbsG, fatG, fiberG, sugarG, sodiumMg) reflecting the substitutions.
5. Write "adaptationNote" as 1-2 concise sentences summarizing the ingredient, timing, and cooking adjustments made.
6. Write all text in natural English. Keep "category" as one of: "Desayuno", "Almuerzo", "Cena", "Dulce".

Input JSON:
$payloadJson

Return STRICT JSON ONLY (no markdown fences, no commentary):
{
  "title": "Differentiated adapted recipe title",
  "description": "Updated 1-2 sentence description",
  "adaptationNote": "Summary of swaps, cooking time, and technique adjustments",
  "servings": 4,
  "prepTimeMinutes": 15,
  "cookTimeMinutes": 25,
  "category": "Almuerzo",
  "dietTags": [],
  "ingredients": [
    {
      "name": "Ingredient name",
      "amount": 1.5,
      "unit": "cups",
      "metricAmount": 300,
      "metricUnit": "g",
      "optional": false
    }
  ],
  "instructions": ["Step 1...", "Step 2..."],
  "nutrition": {
    "calories": 420,
    "proteinG": 32,
    "carbsG": 38,
    "fatG": 14,
    "fiberG": 4,
    "sugarG": 3,
    "sodiumMg": 460
  }
}
'''.trim();
    }

    return '''
Eres ChefLab, un chef profesional y nutricionista. Adapta la receta aplicando de forma coherente TODAS las sustituciones de ingredientes solicitadas.

Reglas estrictas:
1. Aplica TODAS las sustituciones en "swaps" ("original" -> "replacement"). Reemplaza cada ingrediente original y ajusta las cantidades de forma realista tanto en medida casera ("amount"+"unit") como en equivalente métrico ("metricAmount"+"metricUnit" estrictamente "g" o "ml").
2. Actualiza los pasos ("instructions"), "prepTimeMinutes" y "cookTimeMinutes" en todo lo que cambie por el nuevo ingrediente: tiempos de cocción, sellado, humedad y temperatura/punto de cocción seguro (por ejemplo, si se cambia carne de res por carne de cerdo o pollo, ajusta tiempos y cocción completa segura).
3. Actualiza el "title" para diferenciar claramente la nueva versión (ej. "Pasta con champiñones y cerdo") sin dejar el ingrediente eliminado en el título.
4. Recalcula valores nutricionales ("nutrition") realistas por porción (calories, proteinG, carbsG, fatG, fiberG, sugarG, sodiumMg) acordes a los nuevos ingredientes.
5. Incluye "adaptationNote" (1-2 frases breves en español) resumiendo los cambios de ingredientes, tiempos y cocción.
6. Redacta todo en español natural. Mantén "category" entre: "Desayuno", "Almuerzo", "Cena", "Dulce".

Entrada JSON:
$payloadJson

Devuelve ÚNICAMENTE JSON válido (sin bloques markdown ni texto extra):
{
  "title": "Título diferenciado de la versión adaptada",
  "description": "Descripción breve actualizada de 1-2 frases",
  "adaptationNote": "Resumen breve de los cambios de ingredientes, tiempos y cocción",
  "servings": 4,
  "prepTimeMinutes": 15,
  "cookTimeMinutes": 25,
  "category": "Almuerzo",
  "dietTags": [],
  "ingredients": [
    {
      "name": "Nombre del ingrediente",
      "amount": 1.5,
      "unit": "tazas",
      "metricAmount": 300,
      "metricUnit": "g",
      "optional": false
    }
  ],
  "instructions": ["Paso 1...", "Paso 2..."],
  "nutrition": {
    "calories": 420,
    "proteinG": 32,
    "carbsG": 38,
    "fatG": 14,
    "fiberG": 4,
    "sugarG": 3,
    "sodiumMg": 460
  }
}
'''.trim();
  }

  /// Sends the recipe and swap list directly to Gemini via [GeminiClient] (100% BYOK)
  /// and returns a strictly validated [IngredientSwapResult].
  Future<IngredientSwapResult> adaptByIngredientSwap({
    required String? apiKey,
    required Recipe recipe,
    required List<IngredientSwapPair> swaps,
    String lang = 'es',
  }) async {
    final cleanedKey = (apiKey ?? '').trim();
    if (cleanedKey.isEmpty) {
      throw const RecipeImportException(
        RecipeImportService.missingApiKeyMessage,
        isAuthError: true,
        kind: RecipeImportErrorKind.missingApiKey,
      );
    }

    final normalizedSwaps = normalizeSwaps(swaps);
    if (normalizedSwaps.isEmpty) {
      throw const RecipeImportException(
        'Selecciona al menos un ingrediente y escribe su reemplazo.',
        kind: RecipeImportErrorKind.unknown,
      );
    }

    final normalizedLang = lang.toLowerCase().startsWith('en') ? 'en' : 'es';
    final prompt = buildPrompt(
      recipe: recipe,
      swaps: normalizedSwaps,
      lang: normalizedLang,
    );

    final data = await _client.generateContent(
      apiKey: cleanedKey,
      parts: [
        {'text': prompt},
      ],
      generationConfig: const {
        'temperature': 0.35,
        'responseMimeType': 'application/json',
      },
      sendTimeout: const Duration(seconds: 35),
      receiveTimeout: const Duration(seconds: 65),
    );

    return parseGeminiSwapResponse(
      data,
      originalRecipe: recipe,
      swaps: normalizedSwaps,
      lang: normalizedLang,
    );
  }

  /// Parses Gemini's JSON response into a sanitized [IngredientSwapResult].
  IngredientSwapResult parseGeminiSwapResponse(
    Map<String, dynamic> responseJson, {
    required Recipe originalRecipe,
    required List<IngredientSwapPair> swaps,
    String lang = 'es',
  }) {
    final rawText = GeminiClient.extractText(responseJson);
    final decoded = GeminiClient.decodeJsonText(rawText);

    if (decoded is! Map<String, dynamic>) {
      throw const RecipeImportException(
        'La respuesta de Gemini no tiene la estructura esperada.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final rawTitle = (decoded['title'] as String? ?? '').trim();
    final fallbackTitle = _buildFallbackDifferentiatedTitle(
      originalRecipe.title,
      swaps,
      lang: lang,
    );
    final title = rawTitle.isNotEmpty ? rawTitle : fallbackTitle;

    final rawIngredients = decoded['ingredients'];
    final rawInstructions = decoded['instructions'];
    if (rawIngredients is! List ||
        rawIngredients.isEmpty ||
        rawInstructions is! List ||
        rawInstructions.isEmpty) {
      throw const RecipeImportException(
        'La receta adaptada llegó incompleta (faltan ingredientes o pasos).',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final ingredients = <Ingredient>[];
    for (final item in rawIngredients) {
      if (item is! Map<String, dynamic>) continue;
      final name = (item['name'] as String? ?? '').trim();
      if (name.isEmpty) continue;
      final amount = _toDouble(item['amount']) ?? 1.0;
      final unit = (item['unit'] as String? ?? '').trim();
      final metricAmount = _toDouble(item['metricAmount']) ?? 0.0;
      final rawMetricUnit = (item['metricUnit'] as String? ?? 'g')
          .trim()
          .toLowerCase();
      ingredients.add(
        Ingredient(
          name: name,
          amount: amount > 0 ? amount : 1.0,
          unit: unit.isNotEmpty
              ? unit
              : (lang == 'en' ? 'to taste' : 'al gusto'),
          metricAmount: metricAmount >= 0 ? metricAmount : 0.0,
          metricUnit: rawMetricUnit == 'ml' ? 'ml' : 'g',
          optional: item['optional'] as bool? ?? false,
        ),
      );
    }

    final instructions = rawInstructions
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final rawNutrition = decoded['nutrition'];
    final nutrition = rawNutrition is Map<String, dynamic>
        ? NutritionInfo(
            calories: (_toDouble(rawNutrition['calories']) ?? 0).round(),
            proteinG: _toDouble(rawNutrition['proteinG']) ?? 0,
            carbsG: _toDouble(rawNutrition['carbsG']) ?? 0,
            fatG: _toDouble(rawNutrition['fatG']) ?? 0,
            fiberG: _toDouble(rawNutrition['fiberG']) ?? 0,
            sugarG: _toDouble(rawNutrition['sugarG']) ?? 0,
            sodiumMg: (_toDouble(rawNutrition['sodiumMg']) ?? 0).round(),
          )
        : originalRecipe.nutrition;

    final rawDietTags = decoded['dietTags'];
    final dietTags = rawDietTags is List
        ? rawDietTags.map((e) => e.toString()).toList()
        : originalRecipe.dietTags;

    final candidate = Recipe(
      id: 'swap_${originalRecipe.id}_${_clock().millisecondsSinceEpoch}',
      title: title,
      description: (decoded['description'] as String? ?? '').trim().isNotEmpty
          ? (decoded['description'] as String).trim()
          : originalRecipe.description,
      imageUrl: originalRecipe.imageUrl,
      imageAuthor: originalRecipe.imageAuthor,
      imageAuthorUrl: originalRecipe.imageAuthorUrl,
      sourceUrl: originalRecipe.sourceUrl,
      sourcePlatform: originalRecipe.sourcePlatform,
      servings:
          (_toDouble(decoded['servings']) ?? originalRecipe.servings).round(),
      prepTimeMinutes:
          (_toDouble(decoded['prepTimeMinutes']) ??
                  originalRecipe.prepTimeMinutes)
              .round(),
      cookTimeMinutes:
          (_toDouble(decoded['cookTimeMinutes']) ??
                  originalRecipe.cookTimeMinutes)
              .round(),
      category: _normalizeCategory(
        decoded['category'] as String?,
        fallback: originalRecipe.category,
      ),
      region: originalRecipe.region,
      dietTags: dietTags,
      ingredients: ingredients,
      instructions: instructions,
      nutrition: nutrition,
      nutritionEstimatedByAi: true,
    );

    final Recipe sanitized;
    try {
      sanitized = RecipeValidator.sanitize(
        candidate,
        markNutritionEstimatedByAi: true,
        fallbackLang: lang,
      );
    } on RecipeValidationException {
      throw const RecipeImportException(
        'La receta adaptada no pasó la validación. Inténtalo de nuevo.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final rawNote = (decoded['adaptationNote'] as String? ?? '').trim();
    final summaryNote = rawNote.isNotEmpty
        ? rawNote
        : swaps
              .map(
                (s) => '${s.originalIngredient} → ${s.replacementIngredient}',
              )
              .join(', ');

    return IngredientSwapResult(
      adaptedRecipe: sanitized,
      summaryNote: summaryNote,
      swaps: swaps,
    );
  }

  static String _buildFallbackDifferentiatedTitle(
    String originalTitle,
    List<IngredientSwapPair> swaps, {
    required String lang,
  }) {
    final replacements = swaps
        .map((s) => s.replacementIngredient.trim())
        .where((s) => s.isNotEmpty)
        .take(2)
        .join(', ');
    if (replacements.isEmpty) return originalTitle;
    final prefix = lang == 'en' ? 'with' : 'con';
    return '$originalTitle ($prefix $replacements)';
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return parseKitchenQuantity(value);
    return null;
  }

  static String _normalizeCategory(String? raw, {required String fallback}) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return switch (normalized) {
      'desayuno' || 'desayunos' || 'breakfast' => 'Desayuno',
      'almuerzo' || 'almuerzos' || 'lunch' => 'Almuerzo',
      'cena' || 'cenas' || 'dinner' => 'Cena',
      'dulce' || 'postre' || 'postres' || 'sweet' || 'dessert' => 'Dulce',
      'saludable' || 'healthy' => 'Saludable',
      _ => fallback,
    };
  }
}

final ingredientSwapServiceProvider = Provider<IngredientSwapService>(
  (ref) => IngredientSwapService(client: ref.watch(geminiClientProvider)),
);
