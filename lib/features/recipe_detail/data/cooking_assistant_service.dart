import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../importer/data/recipe_import_service.dart';

/// Direct client-side BYOK Gemini contextual assistant for Cook Mode.
///
/// Sends ONLY the active recipe's title, ingredients, current step, and user
/// question directly to Google's Gemini REST API (never touching Render).
class CookingAssistantService {
  CookingAssistantService({
    Dio? dio,
    String? model,
  }) : _model = (model != null && model.trim().isNotEmpty)
           ? model.trim()
           : defaultAssistantModel,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 25),
               sendTimeout: const Duration(seconds: 30),
               receiveTimeout: const Duration(seconds: 45),
               headers: const {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           );

  static const String defaultAssistantModel = String.fromEnvironment(
    'GEMINI_ASSISTANT_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );

  static const String _geminiApiBase =
      'https://generativelanguage.googleapis.com/v1beta/models';

  final Dio _dio;
  final String _model;

  String get endpointUrl => '$_geminiApiBase/$_model:generateContent';

  /// Builds a concise prompt strictly scoped to [recipe], its ingredients,
  /// the active [currentStepIndex], and the user's [question].
  static String buildContextualPrompt({
    required Recipe recipe,
    required int currentStepIndex,
    required String question,
    required String lang,
  }) {
    final isEn = lang.toLowerCase().startsWith('en');
    final totalSteps = recipe.instructions.length;
    final safeIndex = totalSteps > 0
        ? currentStepIndex.clamp(0, totalSteps - 1)
        : 0;
    final currentStepText = totalSteps > 0 ? recipe.instructions[safeIndex] : '';

    final ingredientsList = recipe.ingredients
        .map((i) {
          final qty = i.metricAmount > 0
              ? '${i.amount} ${i.unit} (${i.metricAmount.round()} ${i.metricUnit})'
              : '${i.amount} ${i.unit}';
          return '- $qty ${i.name}';
        })
        .join('\n');

    if (isEn) {
      return '''
You are ChefLab's hands-busy Cook Mode assistant. Answer concisely and practically in English (3-5 short sentences or brief bullets) so the user can keep cooking right away.
Use ONLY the recipe context below.

Recipe: ${recipe.title} (${recipe.servings} servings)
Ingredients:
$ingredientsList

Current step (${safeIndex + 1} of $totalSteps):
$currentStepText

User question:
${question.trim()}
'''.trim();
    }

    return '''
Eres el asistente de Modo Cocina de ChefLab. Responde de forma breve, práctica y directa en español (máximo 3-5 frases cortas o viñetas) para que el usuario siga cocinando sin distracciones.
Usa ÚNICAMENTE el contexto de la receta actual.

Receta: ${recipe.title} (${recipe.servings} porciones)
Ingredientes:
$ingredientsList

Paso actual (${safeIndex + 1} de $totalSteps):
$currentStepText

Pregunta del usuario:
${question.trim()}
'''.trim();
  }

  /// Sends a contextual Cook Mode question directly to Gemini REST API using the user's BYOK key.
  Future<String> askQuestion({
    required String? apiKey,
    required Recipe recipe,
    required int currentStepIndex,
    required String question,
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

    final cleanedQuestion = question.trim();
    if (cleanedQuestion.isEmpty) {
      throw const RecipeImportException(
        'Escribe una pregunta primero.',
        kind: RecipeImportErrorKind.unknown,
      );
    }

    final normalizedLang = lang.toLowerCase().startsWith('en') ? 'en' : 'es';
    final prompt = buildContextualPrompt(
      recipe: recipe,
      currentStepIndex: currentStepIndex,
      question: cleanedQuestion,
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
        'temperature': 0.35,
        'maxOutputTokens': 420,
      },
    };

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        endpointUrl,
        data: requestBody,
        options: Options(headers: {'x-goog-api-key': cleanedKey}),
      );

      final text = _extractText(response.data);
      if (text.isEmpty) {
        throw const RecipeImportException(
          'El asistente devolvió una respuesta vacía. Intenta de nuevo.',
          kind: RecipeImportErrorKind.malformedResponse,
        );
      }
      return text;
    } on RecipeImportException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioError(error);
    } catch (_) {
      throw const RecipeImportException(
        'No pudimos obtener una respuesta del asistente. Intenta de nuevo.',
        kind: RecipeImportErrorKind.unknown,
      );
    }
  }

  static String _extractText(Map<String, dynamic>? data) {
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
    final errMsg = _extractErrorMsg(error.response?.data);
    final lower = (errMsg ?? '').toLowerCase();
    if (statusCode == 401 ||
        statusCode == 403 ||
        (statusCode == 400 && lower.contains('api key'))) {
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
      errMsg ?? 'No pudimos obtener una respuesta del asistente.',
      statusCode: statusCode,
      kind: RecipeImportErrorKind.unknown,
    );
  }

  static String? _extractErrorMsg(dynamic data) {
    if (data is Map<String, dynamic>) {
      final err = data['error'];
      if (err is Map<String, dynamic> && err['message'] is String) {
        return (err['message'] as String).trim();
      }
    }
    return null;
  }
}

final defaultCookingAssistantService = CookingAssistantService();

final cookingAssistantServiceProvider = Provider<CookingAssistantService>(
  (ref) => defaultCookingAssistantService,
);
