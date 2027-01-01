import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/importer/data/recipe_import_service.dart';

/// Unified client-side BYOK REST client for Google's Gemini API.
///
/// Consolidates model selection, HTTP configuration, transient retry backoff,
/// response text extraction, and error categorization across all Flutter
/// features that call Gemini directly (Photo OCR, Cook Mode Assistant, and
/// AI Weekly Meal Planner).
class GeminiClient {
  GeminiClient({
    Dio? dio,
    String? model,
    int maxRetries = defaultMaxRetries,
    this.retryDelays = defaultRetryDelays,
    Future<void> Function(Duration delay)? delayFn,
  }) : _model = (model != null && model.trim().isNotEmpty)
           ? model.trim()
           : defaultModel,
       _maxRetries = maxRetries < 0 ? 0 : maxRetries,
       _delayFn = delayFn ?? Future<void>.delayed,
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
