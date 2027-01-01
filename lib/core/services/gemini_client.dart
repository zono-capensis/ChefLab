import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/importer/data/recipe_import_service.dart';
import '../models/models.dart';
import '../utils/recipe_scaling_converter.dart';
import '../utils/recipe_validator.dart';
import '../utils/text_normalizer.dart';

/// Unified client-side BYOK REST client for Google's Gemini API.
///
/// Consolidates model selection, HTTP configuration, transient retry backoff,
/// response text extraction, error categorization, and all direct client-side
/// AI recipe workflows (suggestions/generation, diet adaptation, translation,
/// ingredient swap, Photo OCR, Cook Mode Assistant, and AI Weekly Meal Planner)
/// so none of these AI calls depend on Render.
class GeminiClient {
  GeminiClient({
    Dio? dio,
    String? model,
    int maxRetries = defaultMaxRetries,
    this.retryDelays = defaultRetryDelays,
    Future<void> Function(Duration delay)? delayFn,
    DateTime Function()? clock,
  }) : _model = (model != null && model.trim().isNotEmpty)
           ? model.trim()
           : defaultModel,
       _maxRetries = maxRetries < 0 ? 0 : maxRetries,
       _delayFn = delayFn ?? Future<void>.delayed,
       _clock = clock ?? DateTime.now,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 30),
               sendTimeout: const Duration(seconds: 45),
               receiveTimeout: const Duration(seconds: 75),
               headers: const {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           );

  /// Single configurable Gemini model constant used across all client-side BYOK features.
  ///
  /// Override at build/run time with `--dart-define=GEMINI_MODEL=<model-id>`.
  static const String defaultModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  static const String apiBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static const int defaultMaxRetries = 2;

  static const List<Duration> defaultRetryDelays = [
    Duration(milliseconds: 800),
    Duration(milliseconds: 1600),
  ];

  static const Set<int> _retryableStatusCodes = {429, 500, 502, 503, 504};

  final Dio _dio;
  final String _model;
  final int _maxRetries;
  final List<Duration> retryDelays;
  final Future<void> Function(Duration delay) _delayFn;
  final DateTime Function() _clock;

  String get model => _model;

  String get endpointUrl => '$apiBaseUrl/$_model:generateContent';

  /// Sends a `generateContent` request directly to Gemini with the user's BYOK key,
  /// applying automatic exponential-backoff retries on transient 429/5xx/timeout errors.
  Future<Map<String, dynamic>> generateContent({
    required String? apiKey,
    required List<Map<String, dynamic>> parts,
    Map<String, dynamic>? generationConfig,
    Duration? sendTimeout,
    Duration? receiveTimeout,
  }) async {
    final cleanedKey = (apiKey ?? '').trim();
    if (cleanedKey.isEmpty) {
      throw const RecipeImportException(
        RecipeImportService.missingApiKeyMessage,
        isAuthError: true,
        kind: RecipeImportErrorKind.missingApiKey,
      );
    }

    final requestBody = <String, dynamic>{
      'contents': [
        {'parts': parts},
      ],
      'generationConfig': ?generationConfig,
    };

    final requestOptions = Options(
      headers: {'x-goog-api-key': cleanedKey},
      sendTimeout: sendTimeout,
      receiveTimeout: receiveTimeout,
    );

    DioException? lastError;
    for (var attempt = 0; attempt <= _maxRetries; attempt++) {
      try {
        final response = await _dio.post<Map<String, dynamic>>(
          endpointUrl,
          data: requestBody,
          options: requestOptions,
        );

        final data = response.data;
        if (data == null || data.isEmpty) {
          throw const RecipeImportException(
            'La respuesta de Gemini llegó vacía.',
            kind: RecipeImportErrorKind.malformedResponse,
          );
        }
        return data;
      } on RecipeImportException {
        rethrow;
      } on DioException catch (error) {
        lastError = error;
        if (attempt < _maxRetries && _isRetryableDioError(error)) {
          final delay = _retryDelayForAttempt(attempt);
          if (delay > Duration.zero) {
            await _delayFn(delay);
          }
          continue;
        }
        throw mapDioError(error);
      } catch (_) {
        throw const RecipeImportException(
          'La respuesta de Gemini llegó incompleta o con formato inválido. Inténtalo de nuevo.',
          kind: RecipeImportErrorKind.malformedResponse,
        );
      }
    }

    throw mapDioError(lastError!);
  }

  /// Calls [generateContent] and returns the concatenated candidate text.
  Future<String> generateText({
    required String? apiKey,
    required List<Map<String, dynamic>> parts,
    Map<String, dynamic>? generationConfig,
    Duration? sendTimeout,
    Duration? receiveTimeout,
  }) async {
    final data = await generateContent(
      apiKey: apiKey,
      parts: parts,
      generationConfig: generationConfig,
      sendTimeout: sendTimeout,
      receiveTimeout: receiveTimeout,
    );
    final text = extractText(data);
    if (text.isEmpty) {
      throw const RecipeImportException(
        'La respuesta de Gemini llegó vacía.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }
    return text;
  }

  // ---------------------------------------------------------------------------
  // Client-side BYOK AI recipe workflows (no Render dependency)
  // ---------------------------------------------------------------------------

  /// Generates up to [count] (default 5) distinct AI recipe variations directly
  /// from Gemini, respecting [query], active meal/diet filters, [pantryIngredients],
  /// [excludeTitles], and language (`es` / `en`). Every recipe passes through
  /// [RecipeValidator.sanitize].
  Future<List<Recipe>> suggestRecipes({
    required String? apiKey,
    String? query,
    String? category,
    Set<String> dietTags = const {},
    List<String> pantryIngredients = const [],
    List<String> excludeTitles = const [],
    int count = 5,
    String lang = 'es',
  }) async {
    final clampedCount = count.clamp(1, 5);
    final normalizedLang = _normalizeLang(lang);
    final prompt = buildSuggestRecipesPrompt(
      query: query,
      category: category,
      dietTags: dietTags,
      pantryIngredients: pantryIngredients,
      excludeTitles: excludeTitles,
      count: clampedCount,
      lang: normalizedLang,
    );

    final data = await generateContent(
      apiKey: apiKey,
      parts: [
        {'text': prompt},
      ],
      generationConfig: const {
        'temperature': 0.7,
        'responseMimeType': 'application/json',
      },
      sendTimeout: const Duration(seconds: 35),
      receiveTimeout: const Duration(seconds: 75),
    );

    return parseSuggestRecipesResponse(
      data,
      excludeTitles: excludeTitles,
      count: clampedCount,
      lang: normalizedLang,
    );
  }

  /// Alias for [suggestRecipes] returning a validated batch of AI-generated recipes.
  Future<List<Recipe>> generateRecipes({
    required String? apiKey,
    String? query,
    String? category,
    Set<String> dietTags = const {},
    List<String> pantryIngredients = const [],
    List<String> excludeTitles = const [],
    int count = 5,
    String lang = 'es',
  }) => suggestRecipes(
    apiKey: apiKey,
    query: query,
    category: category,
    dietTags: dietTags,
    pantryIngredients: pantryIngredients,
    excludeTitles: excludeTitles,
    count: count,
    lang: lang,
  );

  /// Generates a single complete structured recipe directly from Gemini for [query]
  /// (optionally prioritizing [pantryIngredients]) and validates it via [RecipeValidator.sanitize].
  Future<Recipe> generateRecipe({
    required String? apiKey,
    required String query,
    List<String> pantryIngredients = const [],
    String lang = 'es',
  }) async {
    final cleanedQuery = query.trim();
    if (cleanedQuery.length < 2) {
      throw const RecipeImportException(
        'Escribe al menos 2 caracteres para generar una receta.',
        kind: RecipeImportErrorKind.unknown,
      );
    }

    final normalizedLang = _normalizeLang(lang);
    final prompt = buildGenerateRecipePrompt(
      query: cleanedQuery,
      pantryIngredients: pantryIngredients,
      lang: normalizedLang,
    );

    final data = await generateContent(
      apiKey: apiKey,
      parts: [
        {'text': prompt},
      ],
      generationConfig: const {
        'temperature': 0.55,
        'responseMimeType': 'application/json',
      },
      sendTimeout: const Duration(seconds: 35),
      receiveTimeout: const Duration(seconds: 65),
    );

    return parseGenerateRecipeResponse(data, lang: normalizedLang);
  }

  /// Evaluates culinary feasibility and adapts [recipe] to [targetDiet] directly
  /// via Gemini (100% BYOK), validating any adapted recipe via [RecipeValidator.sanitize].
  Future<RecipeAdaptationResult> adaptRecipe({
    required String? apiKey,
    required Recipe recipe,
    required DietTag targetDiet,
    String lang = 'es',
  }) async {
    final normalizedLang = _normalizeLang(lang);
    final prompt = buildAdaptRecipePrompt(
      recipe: recipe,
      targetDiet: targetDiet,
      lang: normalizedLang,
    );

    final data = await generateContent(
      apiKey: apiKey,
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

    return parseAdaptRecipeResponse(
      data,
      originalRecipe: recipe,
      targetDiet: targetDiet,
      lang: normalizedLang,
    );
  }

  /// Translates [recipe] title, description, ingredient names, and steps into
  /// [targetLang] (`'es'` or `'en'`) directly via Gemini while keeping all
  /// quantities, units, and nutrition macros intact.
  Future<Recipe> translateRecipe({
    required String? apiKey,
    required Recipe recipe,
    String targetLang = 'es',
  }) async {
    final normalizedLang = _normalizeLang(targetLang);
    final prompt = buildTranslateRecipePrompt(
      recipe: recipe,
      targetLang: normalizedLang,
    );

    final data = await generateContent(
      apiKey: apiKey,
      parts: [
        {'text': prompt},
      ],
      generationConfig: const {
        'temperature': 0.2,
        'responseMimeType': 'application/json',
      },
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 55),
    );

    return parseTranslateRecipeResponse(
      data,
      originalRecipe: recipe,
      targetLang: normalizedLang,
    );
  }

  // ---------------------------------------------------------------------------
  // Pure prompt builders (unit-testable)
  // ---------------------------------------------------------------------------

  static String buildSuggestRecipesPrompt({
    String? query,
    String? category,
    Set<String> dietTags = const {},
    List<String> pantryIngredients = const [],
    List<String> excludeTitles = const [],
    int count = 5,
    required String lang,
  }) {
    final isEn = _normalizeLang(lang) == 'en';
    final cleanedQuery = (query ?? '').trim();
    final cleanedCategory = (category ?? '').trim();
    final cleanedDiets = dietTags
        .map((d) => d.trim().toLowerCase())
        .where((d) => d.isNotEmpty)
        .toList();
    final cleanedPantry = pantryIngredients
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .take(20)
        .toList();
    final cleanedExcludes = excludeTitles
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .take(25)
        .toList();

    if (isEn) {
      return '''
You are ChefLab, a professional chef and nutritionist. Generate EXACTLY $count distinct, practical home-cooking recipes in natural English in ONE JSON response.

Constraints:
${cleanedQuery.isNotEmpty ? '- MANDATORY FOCUS QUERY: Every single recipe MUST be a distinct variation of "$cleanedQuery". Do not return unrelated dishes.' : '- Provide varied everyday Latin American and international dishes.'}
${cleanedCategory.isNotEmpty ? '- Target meal category: $cleanedCategory' : ''}
${cleanedDiets.isNotEmpty ? '- Required diet tags: ${cleanedDiets.join(', ')}' : ''}
${cleanedPantry.isNotEmpty ? '- Prioritize these pantry ingredients the user already has at home: ${cleanedPantry.join(', ')}' : ''}
${cleanedExcludes.isNotEmpty ? '- DO NOT repeat or closely reword any of these already-shown titles: ${cleanedExcludes.join(' | ')}' : ''}

Schema rules:
- Use canonical category key from: "Desayuno", "Almuerzo", "Cena", "Dulce".
- Every ingredient must have household ("amount" number, "unit") AND metric ("metricAmount" number, "metricUnit" strictly "g" or "ml").
- Provide clear ordered "instructions" without leading numbers, realistic "prepTimeMinutes" and "cookTimeMinutes", and per-serving "nutrition".

Return STRICT JSON ONLY:
{
  "recipes": [
    {
      "title": "Recipe title",
      "description": "Appetizing 1-2 sentence description",
      "servings": 2,
      "prepTimeMinutes": 10,
      "cookTimeMinutes": 20,
      "category": "Almuerzo",
      "region": "Colombia",
      "dietTags": [],
      "ingredients": [
        {"name": "Ingredient", "amount": 1, "unit": "cup", "metricAmount": 200, "metricUnit": "g", "optional": false}
      ],
      "instructions": ["Step one...", "Step two..."],
      "nutrition": {"calories": 420, "proteinG": 28, "carbsG": 40, "fatG": 14, "fiberG": 5, "sugarG": 4, "sodiumMg": 480}
    }
  ]
}
'''.trim();
    }

    return '''
Eres ChefLab, un chef profesional y nutricionista especializado en cocina colombiana, latinoamericana y casera. Genera EXACTAMENTE $count recetas distintas y prácticas en español natural en UNA SOLA respuesta JSON.

Restricciones:
${cleanedQuery.isNotEmpty ? '- BÚSQUEDA OBLIGATORIA: Cada una de las $count recetas DEBE ser una variación distinta de "$cleanedQuery". No sugieras platos ajenos a esa búsqueda.' : '- Propón platos variados de cocina latinoamericana y cotidiana.'}
${cleanedCategory.isNotEmpty ? '- Categoría de comida objetivo: $cleanedCategory' : ''}
${cleanedDiets.isNotEmpty ? '- Etiquetas de dieta requeridas: ${cleanedDiets.join(', ')}' : ''}
${cleanedPantry.isNotEmpty ? '- Prioriza estos ingredientes que el usuario ya tiene en Mi despensa: ${cleanedPantry.join(', ')}' : ''}
${cleanedExcludes.isNotEmpty ? '- NO repitas ni parafrasees ninguno de estos títulos ya mostrados: ${cleanedExcludes.join(' | ')}' : ''}

Reglas del esquema:
- Usa una categoría canónica entre: "Desayuno", "Almuerzo", "Cena", "Dulce".
- Cada ingrediente debe incluir medida casera ("amount" numérico, "unit") Y equivalente métrico ("metricAmount" numérico, "metricUnit" estrictamente "g" o "ml").
- Escribe pasos claros en "instructions" sin numeración al inicio, tiempos realistas y "nutrition" estimada por porción.

Devuelve ÚNICAMENTE JSON válido:
{
  "recipes": [
    {
      "title": "Título de la receta",
      "description": "Descripción breve y apetitosa de 1-2 frases",
      "servings": 2,
      "prepTimeMinutes": 10,
      "cookTimeMinutes": 20,
      "category": "Almuerzo",
      "region": "Colombia",
      "dietTags": [],
      "ingredients": [
        {"name": "Ingrediente", "amount": 1, "unit": "taza", "metricAmount": 200, "metricUnit": "g", "optional": false}
      ],
      "instructions": ["Paso uno...", "Paso dos..."],
      "nutrition": {"calories": 420, "proteinG": 28, "carbsG": 40, "fatG": 14, "fiberG": 5, "sugarG": 4, "sodiumMg": 480}
    }
  ]
}
'''.trim();
  }

  static String buildGenerateRecipePrompt({
    required String query,
    List<String> pantryIngredients = const [],
    required String lang,
  }) {
    final isEn = _normalizeLang(lang) == 'en';
    final cleanedPantry = pantryIngredients
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .take(20)
        .toList();

    if (isEn) {
      return '''
You are ChefLab, a professional chef and nutritionist. Create one authentic, practical home-cooking recipe in natural English for: "$query".
${cleanedPantry.isNotEmpty ? 'Prioritize using these pantry ingredients the user already has: ${cleanedPantry.join(', ')}.' : ''}

If the query makes no sense as food or a recipe, return strictly: {"isRecipe": false, "reason": "Brief explanation in English"}.
Otherwise return STRICT JSON ONLY:
{
  "isRecipe": true,
  "title": "Recipe title",
  "description": "Short 1-2 sentence description",
  "servings": 2,
  "prepTimeMinutes": 15,
  "cookTimeMinutes": 25,
  "category": "Almuerzo",
  "region": "Colombia",
  "dietTags": [],
  "ingredients": [
    {"name": "Ingredient", "amount": 1, "unit": "cup", "metricAmount": 200, "metricUnit": "g", "optional": false}
  ],
  "instructions": ["Step 1...", "Step 2..."],
  "nutrition": {"calories": 420, "proteinG": 28, "carbsG": 42, "fatG": 14, "fiberG": 5, "sugarG": 4, "sodiumMg": 460}
}
'''.trim();
    }

    return '''
Eres ChefLab, un chef profesional y nutricionista experto en cocina colombiana, latinoamericana e internacional. Crea una receta auténtica, clara y deliciosa en español natural para: "$query".
${cleanedPantry.isNotEmpty ? 'Prioriza estos ingredientes de Mi despensa que el usuario ya tiene: ${cleanedPantry.join(', ')}.' : ''}

Si la solicitud no tiene sentido como comida o receta, responde estrictamente: {"isRecipe": false, "reason": "Explicación breve en español"}.
De lo contrario devuelve ÚNICAMENTE JSON válido:
{
  "isRecipe": true,
  "title": "Título de la receta",
  "description": "Descripción breve de 1-2 frases",
  "servings": 2,
  "prepTimeMinutes": 15,
  "cookTimeMinutes": 25,
  "category": "Almuerzo",
  "region": "Colombia",
  "dietTags": [],
  "ingredients": [
    {"name": "Ingrediente", "amount": 1, "unit": "taza", "metricAmount": 200, "metricUnit": "g", "optional": false}
  ],
  "instructions": ["Paso 1...", "Paso 2..."],
  "nutrition": {"calories": 420, "proteinG": 28, "carbsG": 42, "fatG": 14, "fiberG": 5, "sugarG": 4, "sodiumMg": 460}
}
'''.trim();
  }

  static String buildAdaptRecipePrompt({
    required Recipe recipe,
    required DietTag targetDiet,
    required String lang,
  }) {
    final isEn = _normalizeLang(lang) == 'en';
    final recipeJson = const JsonEncoder.withIndent('  ').convert({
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
    });

    if (isEn) {
      return '''
You are ChefLab, a professional chef and registered dietitian. Evaluate whether the recipe below can be genuinely and deliciously adapted to the target diet "${targetDiet.key}" without ruining its culinary identity or texture.

Rules:
- If the adaptation is NOT culinarily sensible, return strictly:
  {"feasible": false, "message": "Clear, friendly explanation in English", "adaptationNote": null, "adaptedRecipe": null}
- If feasible, return the complete adapted recipe in English with adjusted ingredients (both household "amount"+"unit" and metric "metricAmount"+"metricUnit" strictly "g"|"ml"), updated steps/times, recalculated per-serving nutrition, "${targetDiet.key}" included in "dietTags", and a concise "adaptationNote".

Original recipe JSON:
$recipeJson

Return STRICT JSON ONLY:
{
  "feasible": true,
  "message": "Adaptation ready.",
  "adaptationNote": "Summary of key ingredient and step changes.",
  "adaptedRecipe": {
    "title": "Adapted recipe title",
    "description": "Updated 1-2 sentence description",
    "servings": 2,
    "prepTimeMinutes": 15,
    "cookTimeMinutes": 25,
    "category": "Almuerzo",
    "dietTags": ["${targetDiet.key}"],
    "ingredients": [
      {"name": "Ingredient", "amount": 1, "unit": "cup", "metricAmount": 200, "metricUnit": "g", "optional": false}
    ],
    "instructions": ["Step 1...", "Step 2..."],
    "nutrition": {"calories": 380, "proteinG": 26, "carbsG": 22, "fatG": 16, "fiberG": 6, "sugarG": 3, "sodiumMg": 420}
  }
}
'''.trim();
    }

    return '''
Eres ChefLab, un chef profesional y nutricionista. Evalúa primero si la receta de abajo puede adaptarse de forma auténtica y deliciosa a la dieta objetivo "${targetDiet.key}" sin arruinar su textura ni su identidad culinaria.

Reglas:
- Si la adaptación NO tiene sentido culinario real, responde estrictamente:
  {"feasible": false, "message": "Explicación clara y amigable en español", "adaptationNote": null, "adaptedRecipe": null}
- Si SÍ es viable, devuelve la receta adaptada completa en español natural con ingredientes ajustados (medida casera "amount"+"unit" y métrica "metricAmount"+"metricUnit" estrictamente "g"|"ml"), pasos y tiempos actualizados, macros recalculados por porción, "${targetDiet.key}" incluido en "dietTags" y una "adaptationNote" breve.

Receta original JSON:
$recipeJson

Devuelve ÚNICAMENTE JSON válido:
{
  "feasible": true,
  "message": "Adaptación lista.",
  "adaptationNote": "Resumen corto de los ingredientes y pasos ajustados.",
  "adaptedRecipe": {
    "title": "Título de la receta adaptada",
    "description": "Descripción breve actualizada",
    "servings": 2,
    "prepTimeMinutes": 15,
    "cookTimeMinutes": 25,
    "category": "Almuerzo",
    "dietTags": ["${targetDiet.key}"],
    "ingredients": [
      {"name": "Ingrediente", "amount": 1, "unit": "taza", "metricAmount": 200, "metricUnit": "g", "optional": false}
    ],
    "instructions": ["Paso 1...", "Paso 2..."],
    "nutrition": {"calories": 380, "proteinG": 26, "carbsG": 22, "fatG": 16, "fiberG": 6, "sugarG": 3, "sodiumMg": 420}
  }
}
'''.trim();
  }

  static String buildTranslateRecipePrompt({
    required Recipe recipe,
    required String targetLang,
  }) {
    final isEn = _normalizeLang(targetLang) == 'en';
    final payloadJson = const JsonEncoder.withIndent('  ').convert({
      'title': recipe.title,
      'description': recipe.description,
      'category': recipe.category,
      'ingredientNames': recipe.ingredients.map((i) => i.name).toList(),
      'instructions': recipe.instructions,
    });

    if (isEn) {
      return '''
You are ChefLab, a culinary translator. Translate the recipe text below naturally into English.

Strict rules:
1. Keep the EXACT same array length and item order for "ingredientNames" (${recipe.ingredients.length} items) and "instructions" (${recipe.instructions.length} items).
2. Do NOT alter, invent, or drop numeric quantities, cooking times, or temperatures inside instructions.
3. Keep "category" as one canonical key from: "Desayuno", "Almuerzo", "Cena", "Saludable", "Dulce".

Source JSON:
$payloadJson

Return STRICT JSON ONLY:
{
  "title": "Translated title",
  "description": "Translated description",
  "category": "${recipe.category}",
  "ingredientNames": ["..."],
  "instructions": ["..."]
}
'''.trim();
    }

    return '''
Eres ChefLab, un traductor culinario experto en español neutro y natural. Traduce la siguiente receta al español.

Reglas estrictas:
1. Mantén EXACTAMENTE la misma cantidad de elementos y el mismo orden en "ingredientNames" (${recipe.ingredients.length} elementos) y en "instructions" (${recipe.instructions.length} elementos).
2. NO modifiques, elimines ni inventes números, cantidades, unidades, tiempos ni temperaturas dentro de los pasos.
3. Mantén "category" entre las claves canónicas: "Desayuno", "Almuerzo", "Cena", "Saludable", "Dulce".

JSON de origen:
$payloadJson

Devuelve ÚNICAMENTE JSON válido:
{
  "title": "Título traducido",
  "description": "Descripción traducida",
  "category": "${recipe.category}",
  "ingredientNames": ["..."],
  "instructions": ["..."]
}
'''.trim();
  }

  // ---------------------------------------------------------------------------
  // Pure response parsers (unit-testable, strictly validated)
  // ---------------------------------------------------------------------------

  List<Recipe> parseSuggestRecipesResponse(
    Map<String, dynamic> responseJson, {
    List<String> excludeTitles = const [],
    int count = 5,
    String lang = 'es',
  }) {
    final rawText = extractText(responseJson);
    final decoded = decodeJsonText(rawText);

    final List<dynamic> rawList;
    if (decoded is Map<String, dynamic> && decoded['recipes'] is List) {
      rawList = decoded['recipes'] as List<dynamic>;
    } else if (decoded is List) {
      rawList = decoded;
    } else {
      throw const RecipeImportException(
        'La respuesta de sugerencias no tiene el formato esperado.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final excludedKeys = excludeTitles
        .map(TextNormalizer.normalize)
        .where((k) => k.isNotEmpty)
        .toSet();
    final seenBatchTitles = <String>{};
    final results = <Recipe>[];
    final ts = _clock().millisecondsSinceEpoch;
    var index = 0;

    for (final rawItem in rawList) {
      if (results.length >= count) break;
      if (rawItem is! Map<String, dynamic>) continue;
      index++;
      final candidate = _mapDynamicToRecipe(
        rawItem,
        id: 'ai_sug_${ts}_$index',
        sourcePlatform: SourcePlatform.api,
        lang: lang,
      );
      if (candidate == null) continue;
      try {
        final sanitized = RecipeValidator.sanitize(
          candidate,
          markNutritionEstimatedByAi: true,
          fallbackLang: lang,
        );
        final normTitle = TextNormalizer.normalize(sanitized.title);
        if (normTitle.isEmpty ||
            excludedKeys.contains(normTitle) ||
            !seenBatchTitles.add(normTitle)) {
          continue;
        }
        results.add(sanitized);
      } on RecipeValidationException {
        continue;
      }
    }

    if (results.isEmpty) {
      throw const RecipeImportException(
        'No se pudieron validar recetas en la respuesta de Gemini. Inténtalo de nuevo.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    return List<Recipe>.unmodifiable(results);
  }

  Recipe parseGenerateRecipeResponse(
    Map<String, dynamic> responseJson, {
    String lang = 'es',
  }) {
    final rawText = extractText(responseJson);
    final decoded = decodeJsonText(rawText);

    if (decoded is! Map<String, dynamic>) {
      throw const RecipeImportException(
        'La respuesta de Gemini no tiene la estructura esperada.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    if (decoded['isRecipe'] == false) {
      final reason = (decoded['reason'] as String?)?.trim();
      throw RecipeImportException(
        (reason != null && reason.isNotEmpty)
            ? reason
            : (lang == 'en'
                  ? 'We could not generate a culinary recipe for that query.'
                  : 'No pudimos generar una receta válida para esa búsqueda.'),
        statusCode: 422,
        kind: RecipeImportErrorKind.noRecipeFound,
      );
    }

    final candidate = _mapDynamicToRecipe(
      decoded,
      id: 'ai_gen_${_clock().millisecondsSinceEpoch}',
      sourcePlatform: SourcePlatform.api,
      lang: lang,
    );
    if (candidate == null) {
      throw const RecipeImportException(
        'La receta generada está incompleta (faltan título, ingredientes o pasos).',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    try {
      return RecipeValidator.sanitize(
        candidate,
        markNutritionEstimatedByAi: true,
        fallbackLang: lang,
      );
    } on RecipeValidationException {
      throw const RecipeImportException(
        'La receta generada no pasó la validación. Inténtalo de nuevo.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }
  }

  RecipeAdaptationResult parseAdaptRecipeResponse(
    Map<String, dynamic> responseJson, {
    required Recipe originalRecipe,
    required DietTag targetDiet,
    String lang = 'es',
  }) {
    final rawText = extractText(responseJson);
    final decoded = decodeJsonText(rawText);

    if (decoded is! Map<String, dynamic>) {
      throw const RecipeImportException(
        'La respuesta de adaptación no tiene la estructura esperada.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final feasible = decoded['feasible'] == true;
    final message = (decoded['message'] as String? ?? '').trim();
    final adaptationNote = (decoded['adaptationNote'] as String?)?.trim();

    if (!feasible) {
      return RecipeAdaptationResult(
        feasible: false,
        message: message,
        adaptationNote: adaptationNote,
      );
    }

    final rawAdapted = decoded['adaptedRecipe'];
    if (rawAdapted is! Map<String, dynamic>) {
      throw const RecipeImportException(
        'La receta adaptada llegó incompleta. Inténtalo de nuevo.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final mapped = _mapDynamicToRecipe(
      rawAdapted,
      id: '${originalRecipe.id}_adapt_${targetDiet.key}',
      sourcePlatform: originalRecipe.sourcePlatform,
      lang: lang,
      baseRecipe: originalRecipe,
      extraDietTags: [targetDiet.key],
    );
    if (mapped == null) {
      throw const RecipeImportException(
        'La receta adaptada llegó incompleta. Inténtalo de nuevo.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    try {
      final sanitized = RecipeValidator.sanitize(
        mapped,
        markNutritionEstimatedByAi: true,
        fallbackLang: lang,
      );
      return RecipeAdaptationResult(
        feasible: true,
        message: message.isNotEmpty
            ? message
            : (lang == 'en' ? 'Recipe adapted.' : 'Receta adaptada.'),
        adaptationNote:
            (adaptationNote != null && adaptationNote.isNotEmpty)
            ? adaptationNote
            : null,
        adaptedRecipe: sanitized,
      );
    } on RecipeValidationException {
      throw const RecipeImportException(
        'La receta adaptada no pasó la validación. Inténtalo de nuevo.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }
  }

  Recipe parseTranslateRecipeResponse(
    Map<String, dynamic> responseJson, {
    required Recipe originalRecipe,
    String targetLang = 'es',
  }) {
    final rawText = extractText(responseJson);
    final decoded = decodeJsonText(rawText);

    if (decoded is! Map<String, dynamic>) {
      throw const RecipeImportException(
        'La traducción devolvió un formato inválido.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final translatedTitle = (decoded['title'] as String? ?? '').trim();
    final translatedDescription =
        (decoded['description'] as String? ?? '').trim();
    final translatedCategory = _normalizeCategory(
      decoded['category'] as String?,
      fallback: originalRecipe.category,
    );

    final rawIngNames = decoded['ingredientNames'];
    final translatedIngredients = <Ingredient>[];
    for (var i = 0; i < originalRecipe.ingredients.length; i++) {
      final orig = originalRecipe.ingredients[i];
      final newName =
          (rawIngNames is List && i < rawIngNames.length)
          ? rawIngNames[i].toString().trim()
          : '';
      translatedIngredients.add(
        Ingredient(
          name: newName.isNotEmpty ? newName : orig.name,
          amount: orig.amount,
          unit: orig.unit,
          metricAmount: orig.metricAmount,
          metricUnit: orig.metricUnit,
          optional: orig.optional,
        ),
      );
    }

    final rawInstructions = decoded['instructions'];
    final translatedSteps = (rawInstructions is List && rawInstructions.isNotEmpty)
        ? rawInstructions
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
        : originalRecipe.instructions;

    final translated = originalRecipe.copyWith(
      title: translatedTitle.isNotEmpty
          ? translatedTitle
          : originalRecipe.title,
      description: translatedDescription.isNotEmpty
          ? translatedDescription
          : originalRecipe.description,
      category: translatedCategory,
      ingredients: translatedIngredients,
      instructions: translatedSteps.isNotEmpty
          ? translatedSteps
          : originalRecipe.instructions,
    );

    try {
      return RecipeValidator.sanitize(
        translated,
        fallbackLang: targetLang,
      );
    } on RecipeValidationException {
      throw const RecipeImportException(
        'La traducción devolvió una receta incompleta.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Low-level text/JSON/error helpers
  // ---------------------------------------------------------------------------

  /// Extracts concatenated plain text from the first Gemini candidate.
  static String extractText(Map<String, dynamic>? data) {
    if (data == null) return '';
    final candidates = data['candidates'];
    if (candidates is! List || candidates.isEmpty) return '';
    final first = candidates.first;
    final content = first is Map<String, dynamic> ? first['content'] : null;
    final parts = content is Map<String, dynamic> ? content['parts'] : null;
    if (parts is! List) return '';
    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is Map<String, dynamic> && part['text'] is String) {
        buffer.write(part['text'] as String);
      }
    }
    return buffer.toString().trim();
  }

  /// Removes surrounding markdown code fences (e.g. ` ```json ... ``` `) if present.
  static String stripMarkdownFences(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned.replaceFirst(
        RegExp(r'^```(?:json)?\s*', caseSensitive: false),
        '',
      );
      cleaned = cleaned.replaceFirst(RegExp(r'\s*```$'), '');
    }
    return cleaned.trim();
  }

  /// Strips optional markdown fences and parses JSON, throwing a typed
  /// [RecipeImportException] on syntax errors.
  static dynamic decodeJsonText(String rawText) {
    final cleaned = stripMarkdownFences(rawText);
    if (cleaned.isEmpty) {
      throw const RecipeImportException(
        'La respuesta de Gemini llegó vacía.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }
    try {
      return jsonDecode(cleaned);
    } catch (_) {
      throw const RecipeImportException(
        'La respuesta de Gemini no tiene un formato JSON válido.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }
  }

  /// Maps any [DioException] from Google's Gemini REST API to a consistent
  /// categorized [RecipeImportException].
  static RecipeImportException mapDioError(DioException error) {
    final isNetworkFailure =
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout;

    if (isNetworkFailure) {
      return const RecipeImportException(
        'No pudimos conectar con Gemini. Verifica tu conexión a internet e inténtalo de nuevo.',
        isConnectionError: true,
        kind: RecipeImportErrorKind.ocrNetworkError,
      );
    }

    final statusCode = error.response?.statusCode;
    final apiErrorMessage = extractErrorMessage(error.response?.data);
    final lowerMsg = (apiErrorMessage ?? '').toLowerCase();

    if (statusCode == 401 ||
        statusCode == 403 ||
        (statusCode == 400 && lowerMsg.contains('api key'))) {
      return RecipeImportException(
        'Tu API key de Gemini no es válida o venció. Revísala en Ajustes.',
        statusCode: statusCode,
        isAuthError: true,
        kind: RecipeImportErrorKind.invalidApiKey,
      );
    }

    if (statusCode == 429) {
      return const RecipeImportException(
        'Se alcanzó temporalmente el límite de solicitudes de Gemini. Intenta en unos segundos.',
        statusCode: 429,
        kind: RecipeImportErrorKind.rateLimited,
      );
    }

    if (statusCode != null && statusCode >= 500) {
      return RecipeImportException(
        'Gemini no está disponible en este momento. Intenta en unos segundos.',
        statusCode: statusCode,
        isConnectionError: true,
        kind: RecipeImportErrorKind.ocrNetworkError,
      );
    }

    return RecipeImportException(
      apiErrorMessage ??
          'La respuesta de Gemini llegó con un error. Inténtalo nuevamente.',
      statusCode: statusCode,
      kind: RecipeImportErrorKind.malformedResponse,
    );
  }

  /// Extracts `error.message` from standard Google API JSON error payloads.
  static String? extractErrorMessage(dynamic data) {
    if (data is Map<String, dynamic>) {
      final err = data['error'];
      if (err is Map<String, dynamic> && err['message'] is String) {
        final msg = (err['message'] as String).trim();
        if (msg.isNotEmpty) return msg;
      }
    }
    return null;
  }

  static Recipe? _mapDynamicToRecipe(
    Map<String, dynamic> json, {
    required String id,
    required SourcePlatform sourcePlatform,
    required String lang,
    Recipe? baseRecipe,
    List<String> extraDietTags = const [],
  }) {
    final title = (json['title'] as String? ?? '').trim();
    final rawIngredients = json['ingredients'];
    final rawInstructions = json['instructions'];
    if (title.isEmpty ||
        rawIngredients is! List ||
        rawIngredients.isEmpty ||
        rawInstructions is! List ||
        rawInstructions.isEmpty) {
      return null;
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

    if (ingredients.isEmpty || instructions.isEmpty) return null;

    final rawNutrition = json['nutrition'];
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
        : (baseRecipe?.nutrition ??
              const NutritionInfo(
                calories: 0,
                proteinG: 0,
                carbsG: 0,
                fatG: 0,
                fiberG: 0,
                sugarG: 0,
                sodiumMg: 0,
              ));

    final rawDietTags = json['dietTags'];
    final dietTags = <String>[
      if (rawDietTags is List) ...rawDietTags.map((e) => e.toString()),
      ...extraDietTags,
    ];

    final description = (json['description'] as String? ?? '').trim();
    final region = (json['region'] as String? ?? '').trim();
    final totalWeightGrams = _toDouble(json['totalWeightGrams']);

    return Recipe(
      id: id,
      title: title,
      description: description.isNotEmpty
          ? description
          : (baseRecipe?.description ?? ''),
      imageUrl: baseRecipe?.imageUrl ?? '',
      imageAuthor: baseRecipe?.imageAuthor,
      imageAuthorUrl: baseRecipe?.imageAuthorUrl,
      sourceUrl: baseRecipe?.sourceUrl ?? '',
      sourcePlatform: sourcePlatform,
      servings:
          (_toDouble(json['servings']) ?? baseRecipe?.servings ?? 2).round(),
      prepTimeMinutes:
          (_toDouble(json['prepTimeMinutes']) ??
                  baseRecipe?.prepTimeMinutes ??
                  10)
              .round(),
      cookTimeMinutes:
          (_toDouble(json['cookTimeMinutes']) ??
                  baseRecipe?.cookTimeMinutes ??
                  15)
              .round(),
      category: _normalizeCategory(
        json['category'] as String?,
        fallback: baseRecipe?.category ?? 'Almuerzo',
      ),
      region: region.isNotEmpty ? region : baseRecipe?.region,
      totalWeightGrams: totalWeightGrams ?? baseRecipe?.totalWeightGrams,
      dietTags: dietTags,
      ingredients: ingredients,
      instructions: instructions,
      nutrition: nutrition,
      nutritionEstimatedByAi: true,
    );
  }

  static String _normalizeLang(String raw) =>
      raw.trim().toLowerCase().startsWith('en') ? 'en' : 'es';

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

  bool _isRetryableDioError(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return true;
    }
    final statusCode = error.response?.statusCode;
    return statusCode != null && _retryableStatusCodes.contains(statusCode);
  }

  Duration _retryDelayForAttempt(int attempt) {
    if (retryDelays.isEmpty) return Duration.zero;
    if (attempt < retryDelays.length) return retryDelays[attempt];
    return retryDelays.last;
  }
}

final defaultGeminiClient = GeminiClient();

final geminiClientProvider = Provider<GeminiClient>(
  (ref) => defaultGeminiClient,
);
