import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/models/models.dart';
import '../../../core/utils/recipe_scaling_converter.dart';
import '../../../core/utils/recipe_validator.dart';
import 'recipe_import_service.dart';

/// Client-side Gemini Vision OCR client (100% BYOK).
///
/// Sends Base64 `inline_data` directly from the Flutter device to Google's
/// Gemini REST API—never uploading images to ChefLab's Render backend.
class GeminiVisionService {
  GeminiVisionService({
    Dio? dio,
    String? model,
    DateTime Function()? clock,
  }) : _model = (model != null && model.trim().isNotEmpty)
           ? model.trim()
           : defaultVisionModel,
       _clock = clock ?? DateTime.now,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 30),
               sendTimeout: const Duration(seconds: 45),
               receiveTimeout: const Duration(seconds: 60),
               headers: const {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           );

  /// Default Gemini Vision model (overridable via `--dart-define=GEMINI_VISION_MODEL=...`).
  static const String defaultVisionModel = String.fromEnvironment(
    'GEMINI_VISION_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );

  static const String _geminiApiBase =
      'https://generativelanguage.googleapis.com/v1beta/models';

  final Dio _dio;
  final String _model;
  final DateTime Function() _clock;

  String get endpointUrl => '$_geminiApiBase/$_model:generateContent';

  /// Extracts a structured [Recipe] from [imageBytes] directly via Gemini Vision REST API.
  ///
  /// Throws [RecipeImportException] with categorized [RecipeImportErrorKind] on
  /// missing/invalid key, network issues, non-recipe photos, or malformed responses.
  Future<Recipe> extractRecipeFromImage({
    required String? apiKey,
    required Uint8List imageBytes,
    String mimeType = 'image/jpeg',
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

    if (imageBytes.isEmpty) {
      throw const RecipeImportException(
        'La imagen seleccionada está vacía.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final normalizedLang = lang.toLowerCase() == 'en' ? 'en' : 'es';
    final safeMime = mimeType.trim().isNotEmpty ? mimeType.trim() : 'image/jpeg';
    final base64Image = base64Encode(imageBytes);

    final requestBody = <String, dynamic>{
      'contents': [
        {
          'parts': [
            {'text': buildPrompt(lang: normalizedLang)},
            {
              'inline_data': {
                'mime_type': safeMime,
                'data': base64Image,
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.2,
        'responseMimeType': 'application/json',
      },
    };

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        endpointUrl,
        data: requestBody,
        options: Options(
          headers: {'x-goog-api-key': cleanedKey},
        ),
      );

      final data = response.data;
      if (data == null || data.isEmpty) {
        throw const RecipeImportException(
          'La respuesta de Gemini llegó vacía.',
          kind: RecipeImportErrorKind.malformedResponse,
        );
      }

      return parseGeminiResponse(data, lang: normalizedLang);
    } on RecipeImportException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioError(error);
    } catch (_) {
      throw const RecipeImportException(
        'La respuesta de Gemini llegó incompleta o con formato inválido. Inténtalo de nuevo.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }
  }

  /// Builds a strict JSON extraction prompt in Spanish (`es`) or English (`en`).
  static String buildPrompt({required String lang}) {
    if (lang == 'en') {
      return '''
You are ChefLab, a culinary OCR assistant. Analyze this photo or screenshot and extract the recipe into strict JSON matching ChefLab's Recipe schema.

Rules:
1. Language: Write title, description, ingredient names, household units, and instructions in clear, natural English.
2. Non-recipe detection: If the image does NOT contain a recognizable recipe (ingredients or cooking steps), return strictly: {"isRecipe": false, "reason": "Brief explanation in English"}.
3. Category: Choose exactly one canonical category key from: "Desayuno", "Almuerzo", "Cena", "Dulce".
4. Diet tags: Optional array using only applicable keys from: ["keto", "sin_azucar", "vegetariana", "vegana", "alta_proteina"].
5. Ingredients: Provide BOTH household ("amount" as number, "unit" such as cup, tbsp, tsp, unit, pinch) AND estimated metric ("metricAmount" as number, "metricUnit" strictly "g" or "ml").
6. Instructions: Array of clear, ordered step strings without leading step numbers.
7. Nutrition: Estimate realistic per-serving values for calories (int), proteinG, carbsG, fatG, fiberG, sugarG, and sodiumMg (int).

Return ONLY valid JSON (no markdown fences, no commentary) with this exact structure:
{
  "isRecipe": true,
  "reason": "",
  "title": "Recipe title",
  "description": "Short 1-2 sentence description",
  "servings": 4,
  "prepTimeMinutes": 15,
  "cookTimeMinutes": 25,
  "category": "Almuerzo",
  "region": "",
  "dietTags": [],
  "ingredients": [
    {
      "name": "Ingredient name",
      "amount": 1.5,
      "unit": "cups",
      "metricAmount": 200,
      "metricUnit": "g",
      "optional": false
    }
  ],
  "instructions": ["Step one...", "Step two..."],
  "nutrition": {
    "calories": 380,
    "proteinG": 24,
    "carbsG": 42,
    "fatG": 12,
    "fiberG": 5,
    "sugarG": 4,
    "sodiumMg": 420
  }
}
'''.trim();
    }

    return '''
Eres ChefLab, un asistente culinario de OCR. Analiza esta foto o captura de pantalla y extrae la receta en JSON estricto compatible con el modelo Recipe de ChefLab.

Reglas:
1. Idioma: Redacta el título, descripción, nombres de ingredientes, unidades caseras y pasos en español natural y claro.
2. Detección de receta: Si la imagen NO contiene una receta reconocible (ingredientes o pasos de preparación), responde estrictamente: {"isRecipe": false, "reason": "Breve explicación en español"}.
3. Categoría: Elige exactamente una clave canónica entre: "Desayuno", "Almuerzo", "Cena", "Dulce".
4. Etiquetas de dieta ("dietTags"): Lista opcional usando solo las claves aplicables de: ["keto", "sin_azucar", "vegetariana", "vegana", "alta_proteina"].
5. Ingredientes: Incluye medidas caseras ("amount" numérico, "unit" como taza, tazas, cda, cdas, cdta, unidad, pizca) Y su equivalente métrico estimado ("metricAmount" numérico, "metricUnit" estrictamente "g" o "ml").
6. Pasos ("instructions"): Lista de pasos claros y ordenados sin numeración al inicio.
7. Nutrición ("nutrition"): Estima valores realistas por porción para calories (int), proteinG, carbsG, fatG, fiberG, sugarG y sodiumMg (int).

Devuelve ÚNICAMENTE JSON válido (sin bloques markdown ni texto extra) con esta estructura exacta:
{
  "isRecipe": true,
  "reason": "",
  "title": "Título de la receta",
  "description": "Descripción breve de 1-2 frases",
  "servings": 4,
  "prepTimeMinutes": 15,
  "cookTimeMinutes": 25,
  "category": "Almuerzo",
  "region": "",
  "dietTags": [],
  "ingredients": [
    {
      "name": "Nombre del ingrediente",
      "amount": 1.5,
      "unit": "tazas",
      "metricAmount": 200,
      "metricUnit": "g",
      "optional": false
    }
  ],
  "instructions": ["Paso uno...", "Paso dos..."],
  "nutrition": {
    "calories": 380,
    "proteinG": 24,
    "carbsG": 42,
    "fatG": 12,
    "fiberG": 5,
    "sugarG": 4,
    "sodiumMg": 420
  }
}
'''.trim();
  }

  /// Parses the raw Gemini REST API response payload into a validated [Recipe].
  Recipe parseGeminiResponse(
    Map<String, dynamic> responseJson, {
    String lang = 'es',
  }) {
    final candidates = responseJson['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw const RecipeImportException(
        'La respuesta de Gemini llegó incompleta o sin contenido.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final firstCandidate = candidates.first;
    final content = firstCandidate is Map<String, dynamic>
        ? firstCandidate['content']
        : null;
    final parts = content is Map<String, dynamic> ? content['parts'] : null;
    if (parts is! List || parts.isEmpty) {
      throw const RecipeImportException(
        'La respuesta de Gemini llegó sin texto estructurado.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final textBuffer = StringBuffer();
    for (final part in parts) {
      if (part is Map<String, dynamic> && part['text'] is String) {
        textBuffer.write(part['text'] as String);
      }
    }

    final rawText = _stripMarkdownFences(textBuffer.toString().trim());
    if (rawText.isEmpty) {
      throw const RecipeImportException(
        'La respuesta de Gemini llegó vacía.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(rawText);
    } catch (_) {
      throw const RecipeImportException(
        'La respuesta de Gemini no tiene un formato JSON válido.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const RecipeImportException(
        'La respuesta de Gemini no tiene la estructura esperada.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final isRecipe = decoded['isRecipe'];
    if (isRecipe == false) {
      final reason = (decoded['reason'] as String?)?.trim();
      throw RecipeImportException(
        (reason != null && reason.isNotEmpty)
            ? reason
            : (lang == 'en'
                  ? 'We could not detect a clear recipe in this image.'
                  : 'No detectamos una receta clara en esta imagen.'),
        statusCode: 422,
        kind: RecipeImportErrorKind.noRecipeFound,
      );
    }

    final title = (decoded['title'] as String? ?? '').trim();
    final rawIngredients = decoded['ingredients'];
    final rawInstructions = decoded['instructions'];

    if (title.isEmpty ||
        rawIngredients is! List ||
        rawIngredients.isEmpty ||
        rawInstructions is! List ||
        rawInstructions.isEmpty) {
      throw const RecipeImportException(
        'La receta extraída está incompleta (faltan título, ingredientes o pasos).',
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
      final metricUnit = rawMetricUnit == 'ml' ? 'ml' : 'g';

      ingredients.add(
        Ingredient(
          name: name,
          amount: amount > 0 ? amount : 1.0,
          unit: unit.isNotEmpty ? unit : (lang == 'en' ? 'to taste' : 'al gusto'),
          metricAmount: metricAmount >= 0 ? metricAmount : 0.0,
          metricUnit: metricUnit,
          optional: item['optional'] as bool? ?? false,
        ),
      );
    }

    final instructions = rawInstructions
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    if (ingredients.isEmpty || instructions.isEmpty) {
      throw const RecipeImportException(
        'No se pudieron leer los ingredientes o pasos de la imagen.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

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
        : const NutritionInfo(
            calories: 0,
            proteinG: 0,
            carbsG: 0,
            fatG: 0,
            fiberG: 0,
            sugarG: 0,
            sodiumMg: 0,
          );

    final validDietKeys = DietTag.values.map((d) => d.key).toSet();
    final rawDietTags = decoded['dietTags'];
    final dietTags = rawDietTags is List
        ? rawDietTags
              .map((e) => e.toString().trim().toLowerCase())
              .where(validDietKeys.contains)
              .toSet()
              .toList()
        : const <String>[];

    final rawServings = (_toDouble(decoded['servings']) ?? 2).round();
    final servings = rawServings.clamp(1, 24);
    final prepMinutes = (_toDouble(decoded['prepTimeMinutes']) ?? 10)
        .round()
        .clamp(0, 600);
    final cookMinutes = (_toDouble(decoded['cookTimeMinutes']) ?? 15)
        .round()
        .clamp(0, 1440);

    final description = (decoded['description'] as String? ?? '').trim();
    final region = (decoded['region'] as String? ?? '').trim();
    final category = _normalizeCategory(decoded['category'] as String?);

    final parsed = Recipe(
      id: 'ocr_${_clock().millisecondsSinceEpoch}',
      title: title,
      description: description.isNotEmpty
          ? description
          : (lang == 'en'
                ? 'Recipe scanned from image with Gemini Vision.'
                : 'Receta escaneada desde imagen con Gemini Vision.'),
      imageUrl: '',
      sourceUrl: '',
      sourcePlatform: SourcePlatform.manual,
      servings: servings,
      prepTimeMinutes: prepMinutes,
      cookTimeMinutes: cookMinutes,
      category: category,
      region: region.isNotEmpty ? region : null,
      dietTags: dietTags,
      ingredients: ingredients,
      instructions: instructions,
      nutrition: nutrition,
      nutritionEstimatedByAi: true,
    );

    try {
      return RecipeValidator.sanitize(
        parsed,
        markNutritionEstimatedByAi: true,
        fallbackLang: lang,
      );
    } on RecipeValidationException {
      throw const RecipeImportException(
        'La receta extraída está incompleta (faltan título, ingredientes o pasos).',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }
  }

  static RecipeImportException _mapDioError(DioException error) {
    final isNetworkFailure =
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout;

    if (isNetworkFailure) {
      return const RecipeImportException(
        'No pudimos conectar con Gemini Vision. Verifica tu conexión a internet e inténtalo de nuevo.',
        isConnectionError: true,
        kind: RecipeImportErrorKind.ocrNetworkError,
      );
    }

    final statusCode = error.response?.statusCode;
    final apiErrorMessage = _extractGeminiErrorMessage(error.response?.data);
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
        'Gemini Vision no está disponible en este momento. Intenta en unos segundos.',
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

  static String? _extractGeminiErrorMessage(dynamic data) {
    if (data is Map<String, dynamic>) {
      final err = data['error'];
      if (err is Map<String, dynamic> && err['message'] is String) {
        final msg = (err['message'] as String).trim();
        if (msg.isNotEmpty) return msg;
      }
    }
    return null;
  }

  static String _stripMarkdownFences(String text) {
    var cleaned = text.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned.replaceFirst(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '');
      cleaned = cleaned.replaceFirst(RegExp(r'\s*```$'), '');
    }
    return cleaned.trim();
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) {
      return parseKitchenQuantity(value);
    }
    return null;
  }

  static String _normalizeCategory(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return switch (normalized) {
      'desayuno' || 'desayunos' || 'breakfast' => 'Desayuno',
      'almuerzo' || 'almuerzos' || 'lunch' => 'Almuerzo',
      'cena' || 'cenas' || 'dinner' => 'Cena',
      'dulce' || 'postre' || 'postres' || 'sweet' || 'dessert' => 'Dulce',
      _ => 'Almuerzo',
    };
  }
}
