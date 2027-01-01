import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/services/gemini_client.dart';
import '../../importer/data/recipe_import_service.dart';

/// Direct client-side BYOK Gemini contextual assistant for Cook Mode.
///
/// Sends ONLY the active recipe's title, ingredients, current step, and user
/// question directly to Google's Gemini REST API via [GeminiClient] (never touching Render).
class CookingAssistantService {
  CookingAssistantService({
    GeminiClient? client,
    Dio? dio,
    String? model,
  }) : _client = client ?? GeminiClient(dio: dio, model: model);

  final GeminiClient _client;

  String get endpointUrl => _client.endpointUrl;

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

    return _client.generateText(
      apiKey: cleanedKey,
      parts: [
        {'text': prompt},
      ],
      generationConfig: const {
        'temperature': 0.35,
        'maxOutputTokens': 420,
      },
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 45),
    );
  }
}

final defaultCookingAssistantService = CookingAssistantService(
  client: defaultGeminiClient,
);

final cookingAssistantServiceProvider = Provider<CookingAssistantService>(
  (ref) => CookingAssistantService(client: ref.watch(geminiClientProvider)),
);
