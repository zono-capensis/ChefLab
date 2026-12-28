import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/utils/recipe_validator.dart';
import '../../importer/data/recipe_import_service.dart';

/// User preferences chosen in the compact "AI Weekly Plan" dialog.
class SmartMealPlanPreferences {
  const SmartMealPlanPreferences({
    this.selectedDays = const {
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
    },
    this.selectedSlots = const {
      MealSlot.breakfast,
      MealSlot.lunch,
      MealSlot.dinner,
    },
    this.dietTags = const {},
    this.prioritizePantry = true,
    this.mixSavedRecipes = true,
  });

  final Set<int> selectedDays;
  final Set<MealSlot> selectedSlots;
  final Set<String> dietTags;
  final bool prioritizePantry;
  final bool mixSavedRecipes;

  int get totalRequestedSlots => selectedDays.length * selectedSlots.length;
}

/// Single planned day+slot entry returned in an AI weekly plan preview.
class GeneratedMealSlotDraft {
  const GeneratedMealSlotDraft({
    required this.dayOfWeek,
    required this.slot,
    required this.recipe,
    required this.isFromSavedLibrary,
  });

  final int dayOfWeek;
  final MealSlot slot;
  final Recipe recipe;
  final bool isFromSavedLibrary;
}

/// Previewable weekly plan generated in a single BYOK Gemini call.
class SmartWeeklyPlanDraft {
  const SmartWeeklyPlanDraft({
    required this.items,
  });

  final List<GeneratedMealSlotDraft> items;

  List<Recipe> get newRecipes {
    final seen = <String>{};
    final result = <Recipe>[];
    for (final item in items) {
      if (!item.isFromSavedLibrary && seen.add(item.recipe.id)) {
        result.add(item.recipe);
      }
    }
    return List<Recipe>.unmodifiable(result);
  }
}

/// Generates a structured weekly meal plan in ONE SINGLE client-side BYOK Gemini call,
/// optionally mixing the user's saved recipes with new validated AI recipes and
/// prioritizing pantry ingredients.
class SmartMealPlannerService {
  SmartMealPlannerService({
    Dio? dio,
    String? model,
    DateTime Function()? clock,
  }) : _model = (model != null && model.trim().isNotEmpty)
           ? model.trim()
           : defaultPlannerModel,
       _clock = clock ?? DateTime.now,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 30),
               sendTimeout: const Duration(seconds: 35),
               receiveTimeout: const Duration(seconds: 75),
               headers: const {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           );

  static const String defaultPlannerModel = String.fromEnvironment(
    'GEMINI_PLANNER_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );

  static const String _geminiApiBase =
      'https://generativelanguage.googleapis.com/v1beta/models';

  final Dio _dio;
  final String _model;
  final DateTime Function() _clock;

  String get endpointUrl => '$_geminiApiBase/$_model:generateContent';

  /// Calls Gemini directly from Flutter (100% BYOK) in a single structured JSON request.
  Future<SmartWeeklyPlanDraft> generateWeeklyPlan({
    required String? apiKey,
    required SmartMealPlanPreferences preferences,
    required List<Recipe> savedRecipes,
    required List<String> pantryItems,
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

    if (preferences.selectedDays.isEmpty || preferences.selectedSlots.isEmpty) {
      throw const RecipeImportException(
        'Selecciona al menos un día y un tiempo de comida.',
        kind: RecipeImportErrorKind.unknown,
      );
    }

    final normalizedLang = lang.toLowerCase().startsWith('en') ? 'en' : 'es';
    final prompt = buildPrompt(
      preferences: preferences,
      savedRecipes: savedRecipes,
      pantryItems: pantryItems,
      lang: normalizedLang,
    );

    final requestBody = <String, dynamic>{
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.55,
        'responseMimeType': 'application/json',
      },
    };

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        endpointUrl,
        data: requestBody,
        options: Options(headers: {'x-goog-api-key': cleanedKey}),
      );

      final data = response.data;
      if (data == null || data.isEmpty) {
        throw const RecipeImportException(
          'La respuesta de Gemini llegó vacía.',
          kind: RecipeImportErrorKind.malformedResponse,
        );
      }

      return parseGeminiWeeklyPlanResponse(
        data,
        savedRecipes: savedRecipes,
        allowedDays: preferences.selectedDays,
        allowedSlots: preferences.selectedSlots,
        lang: normalizedLang,
      );
    } on RecipeImportException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioError(error);
    } catch (_) {
      throw const RecipeImportException(
        'No pudimos interpretar el menú semanal generado. Intenta de nuevo.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }
  }

  /// Builds a single-call prompt requesting strict JSON for the chosen days & meal slots.
  static String buildPrompt({
    required SmartMealPlanPreferences preferences,
    required List<Recipe> savedRecipes,
    required List<String> pantryItems,
    required String lang,
  }) {
    final isEn = lang == 'en';
    final sortedDays = preferences.selectedDays.toList()..sort();
    final slotKeys = preferences.selectedSlots.map((s) => s.name).toList();
    final dietList = preferences.dietTags.toList();

    final savedCatalogLines = preferences.mixSavedRecipes && savedRecipes.isNotEmpty
        ? savedRecipes
              .take(15)
              .map((r) => '- id="${r.id}" | "${r.title}" (${r.category})')
              .join('\n')
        : '';

    final pantryLine = preferences.prioritizePantry && pantryItems.isNotEmpty
        ? pantryItems.take(18).join(', ')
        : '';

    if (isEn) {
      return '''
You are ChefLab's smart weekly meal planner. Build a varied, practical meal plan in English in ONE JSON response.

Target days (1=Mon..7=Sun): ${sortedDays.join(', ')}
Target meal slots for each day: ${slotKeys.join(', ')}
${dietList.isNotEmpty ? 'Required diet tags: ${dietList.join(', ')}' : 'Diet: balanced everyday home cooking'}
${pantryLine.isNotEmpty ? 'PRIORITIZE these pantry ingredients to minimize extra shopping: $pantryLine' : ''}
${savedCatalogLines.isNotEmpty ? 'You MAY reuse some of the user\'s saved recipes by returning their exact "savedRecipeId" (and omit "newRecipe") when they fit well, mixed with fresh new recipes:\n$savedCatalogLines' : 'Generate fresh, distinct new recipes.'}

Rules:
- Return exactly 1 entry per requested (dayOfWeek, slot) combination.
- Avoid repeating the same dish twice in the week.
- Every "newRecipe" must include title, description, servings (1-6), prepTimeMinutes, cookTimeMinutes, category ("Desayuno"|"Almuerzo"|"Cena"|"Dulce"), ingredients (name, amount, unit, metricAmount, metricUnit "g"|"ml"), concise instructions (2-4 steps), and per-serving nutrition.

Return STRICT JSON ONLY:
{
  "plan": [
    {
      "dayOfWeek": 1,
      "slot": "breakfast",
      "savedRecipeId": null,
      "newRecipe": {
        "title": "Oat & Banana Bowl",
        "description": "Quick high-fiber breakfast.",
        "servings": 2,
        "prepTimeMinutes": 5,
        "cookTimeMinutes": 5,
        "category": "Desayuno",
        "dietTags": [],
        "ingredients": [
          {"name": "Rolled oats", "amount": 1, "unit": "cup", "metricAmount": 90, "metricUnit": "g", "optional": false}
        ],
        "instructions": ["Cook oats with milk for 5 minutes.", "Top with sliced banana."],
        "nutrition": {"calories": 340, "proteinG": 12, "carbsG": 56, "fatG": 7, "fiberG": 7, "sugarG": 12, "sodiumMg": 110}
      }
    }
  ]
}
'''.trim();
    }

    return '''
Eres el planificador semanal inteligente de ChefLab. Diseña un menú variado y práctico en español natural en UNA SOLA respuesta JSON.

Días objetivo (1=Lun..7=Dom): ${sortedDays.join(', ')}
Comidas por día: ${slotKeys.join(', ')}
${dietList.isNotEmpty ? 'Dietas requeridas: ${dietList.join(', ')}' : 'Dieta: cocina casera equilibrada'}
${pantryLine.isNotEmpty ? 'PRIORIZA estos ingredientes de Mi despensa para minimizar compras extra: $pantryLine' : ''}
${savedCatalogLines.isNotEmpty ? 'PUEDES reutilizar algunas recetas guardadas del usuario devolviendo exactamente su "savedRecipeId" (omitiendo "newRecipe") cuando encajen bien, mezclándolas con recetas nuevas:\n$savedCatalogLines' : 'Genera recetas nuevas y variadas.'}

Reglas:
- Devuelve exactamente 1 entrada por cada combinación (dayOfWeek, slot) solicitada.
- No repitas el mismo plato en la semana.
- Cada "newRecipe" debe incluir title, description, servings (1-6), prepTimeMinutes, cookTimeMinutes, category ("Desayuno"|"Almuerzo"|"Cena"|"Dulce"), ingredients (name, amount, unit, metricAmount, metricUnit "g"|"ml"), instructions claras (2-4 pasos) y nutrition por porción.

Devuelve ÚNICAMENTE JSON válido:
{
  "plan": [
    {
      "dayOfWeek": 1,
      "slot": "breakfast",
      "savedRecipeId": null,
      "newRecipe": {
        "title": "Avena tibia con banano",
        "description": "Desayuno rápido y nutritivo.",
        "servings": 2,
        "prepTimeMinutes": 5,
        "cookTimeMinutes": 5,
        "category": "Desayuno",
        "dietTags": [],
        "ingredients": [
          {"name": "Avena en hojuelas", "amount": 1, "unit": "taza", "metricAmount": 90, "metricUnit": "g", "optional": false}
        ],
        "instructions": ["Cocina la avena con leche 5 minutos.", "Sirve con banano en rodajas."],
        "nutrition": {"calories": 340, "proteinG": 12, "carbsG": 56, "fatG": 7, "fiberG": 7, "sugarG": 12, "sodiumMg": 110}
      }
    }
  ]
}
'''.trim();
  }

  /// Parses Gemini's structured JSON response into a validated [SmartWeeklyPlanDraft],
  /// sanitizing every new AI recipe via [RecipeValidator.sanitize].
  SmartWeeklyPlanDraft parseGeminiWeeklyPlanResponse(
    Map<String, dynamic> responseJson, {
    required List<Recipe> savedRecipes,
    required Set<int> allowedDays,
    required Set<MealSlot> allowedSlots,
    String lang = 'es',
  }) {
    final rawText = _extractResponseText(responseJson);
    if (rawText.isEmpty) {
      throw const RecipeImportException(
        'La respuesta de Gemini llegó vacía.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(_stripFences(rawText));
    } catch (_) {
      throw const RecipeImportException(
        'La respuesta de Gemini no tiene formato JSON válido.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final List<dynamic> rawPlan;
    if (decoded is Map<String, dynamic> && decoded['plan'] is List) {
      rawPlan = decoded['plan'] as List<dynamic>;
    } else if (decoded is List) {
      rawPlan = decoded;
    } else {
      throw const RecipeImportException(
        'El menú generado no tiene el formato esperado.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    final savedById = {for (final r in savedRecipes) r.id: r};
    final items = <GeneratedMealSlotDraft>[];
    final seenSlots = <String>{};
    var seq = 0;

    for (final rawItem in rawPlan) {
      if (rawItem is! Map<String, dynamic>) continue;
      final day = (rawItem['dayOfWeek'] as num?)?.toInt() ?? 0;
      if (day < 1 || day > 7 || !allowedDays.contains(day)) continue;

      final slot = _parseSlot(rawItem['slot']?.toString());
      if (slot == null || !allowedSlots.contains(slot)) continue;

      final slotKey = '$day:${slot.name}';
      if (!seenSlots.add(slotKey)) continue;

      final savedId = (rawItem['savedRecipeId'] as String?)?.trim();
      if (savedId != null && savedById.containsKey(savedId)) {
        items.add(
          GeneratedMealSlotDraft(
            dayOfWeek: day,
            slot: slot,
            recipe: savedById[savedId]!,
            isFromSavedLibrary: true,
          ),
        );
        continue;
      }

      final rawNew = rawItem['newRecipe'];
      if (rawNew is! Map<String, dynamic>) continue;

      seq++;
      final candidateMap = Map<String, dynamic>.from(rawNew);
      candidateMap['id'] =
          (candidateMap['id'] as String?)?.trim().isNotEmpty == true
          ? candidateMap['id']
          : 'ai_plan_${_clock().millisecondsSinceEpoch}_$seq';
      candidateMap['sourcePlatform'] = 'api';

      try {
        final sanitized = RecipeValidator.sanitize(
          Recipe.fromJson(candidateMap),
          markNutritionEstimatedByAi: true,
          fallbackLang: lang,
        );
        items.add(
          GeneratedMealSlotDraft(
            dayOfWeek: day,
            slot: slot,
            recipe: sanitized,
            isFromSavedLibrary: false,
          ),
        );
      } on RecipeValidationException {
        // Skip invalid AI entry cleanly rather than aborting the rest of the plan.
        continue;
      }
    }

    if (items.isEmpty) {
      throw const RecipeImportException(
        'No se pudieron validar recetas en el menú generado. Intenta de nuevo.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    }

    items.sort((a, b) {
      final byDay = a.dayOfWeek.compareTo(b.dayOfWeek);
      if (byDay != 0) return byDay;
      return a.slot.index.compareTo(b.slot.index);
    });

    return SmartWeeklyPlanDraft(items: List<GeneratedMealSlotDraft>.unmodifiable(items));
  }

  static MealSlot? _parseSlot(String? raw) {
    final cleaned = (raw ?? '').trim().toLowerCase();
    return switch (cleaned) {
      'breakfast' || 'desayuno' => MealSlot.breakfast,
      'lunch' || 'almuerzo' => MealSlot.lunch,
      'dinner' || 'cena' => MealSlot.dinner,
      'snack' || 'merienda' => MealSlot.snack,
      _ => null,
    };
  }

  static String _extractResponseText(Map<String, dynamic> data) {
    final candidates = data['candidates'];
    if (candidates is! List || candidates.isEmpty) return '';
    final first = candidates.first;
    final content = first is Map<String, dynamic> ? first['content'] : null;
    final parts = content is Map<String, dynamic> ? content['parts'] : null;
    if (parts is! List) return '';
    final buf = StringBuffer();
    for (final part in parts) {
      if (part is Map<String, dynamic> && part['text'] is String) {
        buf.write(part['text'] as String);
      }
    }
    return buf.toString().trim();
  }

  static String _stripFences(String raw) {
    var text = raw.trim();
    if (text.startsWith('```')) {
      text = text.replaceFirst(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '');
      text = text.replaceFirst(RegExp(r'\s*```$'), '');
    }
    return text.trim();
  }

  static RecipeImportException _mapDioError(DioException error) {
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
    if (statusCode == 401 || statusCode == 403) {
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
    return RecipeImportException(
      'No pudimos generar el menú semanal en este momento. Intenta de nuevo.',
      statusCode: statusCode,
      kind: RecipeImportErrorKind.unknown,
    );
  }
}

final smartMealPlannerServiceProvider = Provider<SmartMealPlannerService>(
  (ref) => SmartMealPlannerService(),
);
