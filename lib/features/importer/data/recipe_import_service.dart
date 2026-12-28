import 'package:dio/dio.dart';

import '../../../core/constants/api_config.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/recipe_validator.dart';

/// Categorized failure reasons for ChefLab backend AI requests so the UI
/// can display localized, actionable guidance instead of raw HTTP status codes.
enum RecipeImportErrorKind {
  missingApiKey,
  invalidApiKey,
  serviceUnavailable,
  ocrNetworkError,
  malformedResponse,
  unsupportedUrl,
  noRecipeFound,
  rateLimited,
  unknown,
}

/// User-facing exception raised during recipe extraction/AI calls to the backend.
class RecipeImportException implements Exception {
  const RecipeImportException(
    this.message, {
    this.statusCode,
    this.isConnectionError = false,
    this.isAuthError = false,
    this.kind = RecipeImportErrorKind.unknown,
  });

  final String message;
  final int? statusCode;
  final bool isConnectionError;
  final bool isAuthError;
  final RecipeImportErrorKind kind;

  bool get isServiceUnavailable =>
      kind == RecipeImportErrorKind.serviceUnavailable || isConnectionError;

  bool get isMissingApiKey => kind == RecipeImportErrorKind.missingApiKey;

  @override
  String toString() => 'RecipeImportException($statusCode, $kind): $message';
}

/// Result returned by `POST /adapt` indicating whether a recipe can be culinarily adapted.
class RecipeAdaptationResult {
  const RecipeAdaptationResult({
    required this.feasible,
    required this.message,
    this.adaptationNote,
    this.adaptedRecipe,
  });

  final bool feasible;
  final String message;
  final String? adaptationNote;
  final Recipe? adaptedRecipe;

  factory RecipeAdaptationResult.fromJson(Map<String, dynamic> json) {
    final rawAdapted = json['adaptedRecipe'];
    return RecipeAdaptationResult(
      feasible: json['feasible'] as bool? ?? false,
      message: (json['message'] as String? ?? '').trim(),
      adaptationNote: (json['adaptationNote'] as String?)?.trim(),
      adaptedRecipe: rawAdapted is Map<String, dynamic>
          ? Recipe.fromJson(rawAdapted)
          : null,
    );
  }
}

/// Client for ChefLab's FastAPI RecipeMe backend (`POST /extract`, `/translate`, `/generate`, `/adapt`).
class RecipeImportService {
  RecipeImportService({
    Dio? dio,
    String? Function()? geminiApiKeyProvider,
  }) : _readGeminiApiKey = geminiApiKeyProvider,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: ApiConfig.connectTimeout,
               sendTimeout: ApiConfig.sendTimeout,
               receiveTimeout: ApiConfig.extractReceiveTimeout,
               headers: const {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           );

  static const String geminiApiKeyHeader = 'X-Gemini-Api-Key';
  static const String missingApiKeyMessage =
      'Configura tu propia API key de Gemini en Ajustes para usar esta función.';
  static const String serviceUnavailableMessage =
      'El servicio de IA no está disponible o está despertando, intenta en unos segundos.';

  final Dio _dio;
  final String? Function()? _readGeminiApiKey;

  /// Builds auth headers for Gemini endpoints. When a key provider was injected
  /// (normal app runtime) and no key is configured, fails fast before issuing an
  /// HTTP request so users never hit a raw `401 Unauthorized` error.
  Map<String, dynamic>? _buildAuthHeaders({
    String? overrideApiKey,
    bool requireConfiguredKey = true,
  }) {
    final hasExplicitOverride = overrideApiKey != null;
    final resolved = (overrideApiKey ?? _readGeminiApiKey?.call() ?? '').trim();
    if (resolved.isEmpty) {
      if (requireConfiguredKey &&
          !hasExplicitOverride &&
          _readGeminiApiKey != null) {
        throw const RecipeImportException(
          missingApiKeyMessage,
          isAuthError: true,
          kind: RecipeImportErrorKind.missingApiKey,
        );
      }
      return null;
    }
    return {geminiApiKeyHeader: resolved};
  }

  /// Sends a video or web/blog URL to `POST {baseUrl}/extract` and maps the JSON payload into a sanitized [Recipe].
  Future<Recipe> extractRecipe({
    required String baseUrl,
    required String url,
  }) async {
    final normalizedBaseUrl = ApiConfig.normalizeBaseUrl(baseUrl);
    final endpoint = '$normalizedBaseUrl/extract';
    final isWebUrl = SourcePlatform.detectFromUrl(url) == SourcePlatform.web;

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        endpoint,
        data: {'url': url.trim()},
        options: Options(
          headers: _buildAuthHeaders(requireConfiguredKey: !isWebUrl),
        ),
      );

      final data = response.data;
      if (data == null || data.isEmpty) {
        throw const RecipeImportException(
          'El servidor respondió sin datos de receta. Inténtalo nuevamente.',
        );
      }

      final recipe = Recipe.fromJson(data);
      if (recipe.id.isEmpty || recipe.title.isEmpty) {
        throw const RecipeImportException(
          'La respuesta del servidor no contiene una receta válida.',
        );
      }
      return RecipeValidator.sanitize(recipe);
    } on RecipeValidationException {
      throw const RecipeImportException(
        'La respuesta del servidor no contiene una receta válida.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    } on RecipeImportException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioError(error, normalizedBaseUrl);
    } catch (_) {
      throw const RecipeImportException(
        'Ocurrió un error inesperado al importar la receta. Inténtalo nuevamente.',
      );
    }
  }

  /// Sends a [Recipe] JSON to `POST {baseUrl}/translate` and returns the Spanish translation
  /// while keeping numbers, units, and nutrition macros intact.
  Future<Recipe> translateRecipe({
    required String baseUrl,
    required Recipe recipe,
  }) async {
    final normalizedBaseUrl = ApiConfig.normalizeBaseUrl(baseUrl);
    final endpoint = '$normalizedBaseUrl/translate';

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        endpoint,
        data: recipe.toJson(),
        options: Options(headers: _buildAuthHeaders()),
      );

      final data = response.data;
      if (data == null || data.isEmpty) {
        throw const RecipeImportException(
          'El servidor respondió sin datos traducidos. Inténtalo nuevamente.',
        );
      }

      final translated = Recipe.fromJson(data);
      if (translated.title.isEmpty) {
        throw const RecipeImportException(
          'No pudimos leer la traducción recibida del servidor.',
        );
      }
      return translated;
    } on RecipeImportException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioError(error, normalizedBaseUrl);
    } catch (_) {
      throw const RecipeImportException(
        'Ocurrió un error inesperado al traducir la receta. Inténtalo nuevamente.',
      );
    }
  }

  /// Generates a complete [Recipe] via `POST {baseUrl}/generate` (Gemini fallback)
  /// in the requested language (`lang`: `'es'` or `'en'`).
  Future<Recipe> generateRecipe({
    required String baseUrl,
    required String query,
    List<String> pantryIngredients = const [],
    String lang = 'es',
  }) async {
    final normalizedBaseUrl = ApiConfig.normalizeBaseUrl(baseUrl);
    final endpoint = '$normalizedBaseUrl/generate';
    final normalizedLang = lang.toLowerCase() == 'en' ? 'en' : 'es';

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        endpoint,
        data: {
          'query': query.trim(),
          'pantryIngredients': pantryIngredients,
          'lang': normalizedLang,
        },
        options: Options(
          sendTimeout: ApiConfig.sendTimeout,
          receiveTimeout: ApiConfig.aiReceiveTimeout,
          headers: _buildAuthHeaders(),
        ),
      );

      final data = response.data;
      if (data == null || data.isEmpty) {
        throw const RecipeImportException(
          'El servidor respondió sin datos de receta. Inténtalo nuevamente.',
        );
      }

      final generated = Recipe.fromJson(data);
      if (generated.id.isEmpty || generated.title.isEmpty) {
        throw const RecipeImportException(
          'No pudimos leer la receta generada por ChefLab.',
        );
      }
      return RecipeValidator.sanitize(
        generated,
        markNutritionEstimatedByAi: true,
        fallbackLang: normalizedLang,
      );
    } on RecipeValidationException {
      throw const RecipeImportException(
        'No pudimos leer la receta generada por ChefLab.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    } on RecipeImportException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioError(error, normalizedBaseUrl);
    } catch (_) {
      throw const RecipeImportException(
        'Ocurrió un error inesperado al generar la receta. Inténtalo nuevamente.',
      );
    }
  }

  /// Generates a batch of distinct [Recipe] suggestions via `POST {baseUrl}/suggest`
  /// in a single Gemini call (100% BYOK), excluding titles already shown in the session.
  Future<List<Recipe>> suggestRecipes({
    required String baseUrl,
    String? query,
    String? category,
    Set<String> dietTags = const {},
    List<String> pantryIngredients = const [],
    List<String> excludeTitles = const [],
    int count = 5,
    String lang = 'es',
  }) async {
    final normalizedBaseUrl = ApiConfig.normalizeBaseUrl(baseUrl);
    final endpoint = '$normalizedBaseUrl/suggest';
    final normalizedLang = lang.toLowerCase() == 'en' ? 'en' : 'es';
    final safeCount = count.clamp(1, 5);
    final cleanedExclude = excludeTitles
        .map((title) => title.trim())
        .where((title) => title.isNotEmpty)
        .take(20)
        .toList();

    try {
      final response = await _dio.post<dynamic>(
        endpoint,
        data: {
          if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
          if (category != null && category.trim().isNotEmpty)
            'category': category.trim(),
          'dietTags': dietTags.toList(),
          'pantryIngredients': pantryIngredients,
          'excludeTitles': cleanedExclude,
          'count': safeCount,
          'lang': normalizedLang,
        },
        options: Options(
          sendTimeout: ApiConfig.sendTimeout,
          receiveTimeout: ApiConfig.aiReceiveTimeout,
          headers: _buildAuthHeaders(),
        ),
      );

      final data = response.data;
      final List<dynamic> rawList;
      if (data is Map<String, dynamic> && data['recipes'] is List) {
        rawList = data['recipes'] as List<dynamic>;
      } else if (data is List) {
        rawList = data;
      } else {
        throw const RecipeImportException(
          'El servidor respondió sin sugerencias de recetas. Inténtalo nuevamente.',
          kind: RecipeImportErrorKind.malformedResponse,
        );
      }

      final seenTitles = <String>{};
      final suggestions = <Recipe>[];
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) continue;
        final rawRecipe = Recipe.fromJson(item);
        if (rawRecipe.id.isEmpty || rawRecipe.title.trim().isEmpty) continue;
        try {
          final recipe = RecipeValidator.sanitize(
            rawRecipe,
            markNutritionEstimatedByAi: true,
            fallbackLang: normalizedLang,
          );
          final titleKey = recipe.title.trim().toLowerCase();
          if (!seenTitles.add(titleKey)) continue;
          suggestions.add(recipe);
          if (suggestions.length >= safeCount) break;
        } on RecipeValidationException {
          continue;
        }
      }

      if (suggestions.isEmpty) {
        throw const RecipeImportException(
          'No pudimos leer las sugerencias de recetas recibidas del servidor.',
          kind: RecipeImportErrorKind.malformedResponse,
        );
      }
      return suggestions;
    } on RecipeImportException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioError(error, normalizedBaseUrl);
    } catch (_) {
      throw const RecipeImportException(
        'Ocurrió un error inesperado al cargar sugerencias con IA. Inténtalo nuevamente.',
      );
    }
  }

  /// Evaluates culinary feasibility and adapts [recipe] to [targetDiet] via `POST {baseUrl}/adapt`.
  Future<RecipeAdaptationResult> adaptRecipe({
    required String baseUrl,
    required Recipe recipe,
    required DietTag targetDiet,
    String lang = 'es',
  }) async {
    final normalizedBaseUrl = ApiConfig.normalizeBaseUrl(baseUrl);
    final endpoint = '$normalizedBaseUrl/adapt';
    final normalizedLang = lang.toLowerCase() == 'en' ? 'en' : 'es';

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        endpoint,
        data: {
          'recipe': recipe.toJson(),
          'targetDiet': targetDiet.key,
          'lang': normalizedLang,
        },
        options: Options(
          sendTimeout: ApiConfig.sendTimeout,
          receiveTimeout: ApiConfig.aiReceiveTimeout,
          headers: _buildAuthHeaders(),
        ),
      );

      final data = response.data;
      if (data == null || data.isEmpty) {
        throw const RecipeImportException(
          'El servidor respondió sin datos de adaptación. Inténtalo nuevamente.',
        );
      }

      final parsed = RecipeAdaptationResult.fromJson(data);
      if (parsed.adaptedRecipe != null) {
        final sanitized = RecipeValidator.sanitize(
          parsed.adaptedRecipe!,
          markNutritionEstimatedByAi: true,
          fallbackLang: normalizedLang,
        );
        return RecipeAdaptationResult(
          feasible: parsed.feasible,
          message: parsed.message,
          adaptationNote: parsed.adaptationNote,
          adaptedRecipe: sanitized,
        );
      }
      return parsed;
    } on RecipeValidationException {
      throw const RecipeImportException(
        'El servidor respondió con una receta adaptada incompleta.',
        kind: RecipeImportErrorKind.malformedResponse,
      );
    } on RecipeImportException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioError(error, normalizedBaseUrl);
    } catch (_) {
      throw const RecipeImportException(
        'Ocurrió un error inesperado al adaptar la receta. Inténtalo nuevamente.',
      );
    }
  }

  /// Validates a user-provided Gemini API key via `POST {baseUrl}/validate-key`.
  Future<({bool valid, String message})> validateGeminiKey({
    required String baseUrl,
    required String apiKey,
  }) async {
    final cleanedKey = apiKey.trim();
    if (cleanedKey.isEmpty) {
      return (
        valid: false,
        message: 'Escribe una API key de Gemini antes de probarla.',
      );
    }

    final normalizedBaseUrl = ApiConfig.normalizeBaseUrl(baseUrl);
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '$normalizedBaseUrl/validate-key',
        options: Options(
          sendTimeout: ApiConfig.healthTimeout,
          receiveTimeout: ApiConfig.healthTimeout,
          headers: _buildAuthHeaders(overrideApiKey: cleanedKey),
        ),
      );
      final isValid = response.statusCode == 200 &&
          (response.data?['valid'] as bool? ?? true);
      final message = (response.data?['message'] as String?)?.trim();
      return (
        valid: isValid,
        message: (message != null && message.isNotEmpty)
            ? message
            : 'API key de Gemini verificada correctamente.',
      );
    } on DioException catch (error) {
      final mapped = _mapDioError(error, normalizedBaseUrl);
      return (valid: false, message: mapped.message);
    } catch (_) {
      return (
        valid: false,
        message: 'No se pudo validar la API key en este momento.',
      );
    }
  }

  /// Checks `GET {baseUrl}/health` to verify backend reachability from Settings.
  Future<bool> checkHealth(String baseUrl) async {
    final normalizedBaseUrl = ApiConfig.normalizeBaseUrl(baseUrl);
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '$normalizedBaseUrl/health',
        options: Options(
          sendTimeout: ApiConfig.healthTimeout,
          receiveTimeout: ApiConfig.healthTimeout,
        ),
      );
      return response.statusCode == 200 &&
          response.data?['status']?.toString().toLowerCase() == 'ok';
    } catch (_) {
      return false;
    }
  }

  static RecipeImportException _mapDioError(
    DioException error,
    String normalizedBaseUrl,
  ) {
    final isConnectionFailure =
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout;

    if (isConnectionFailure) {
      return RecipeImportException(
        '$serviceUnavailableMessage '
        'No se pudo conectar al servidor ($normalizedBaseUrl).',
        isConnectionError: true,
        kind: RecipeImportErrorKind.serviceUnavailable,
      );
    }

    final statusCode = error.response?.statusCode;
    final backendDetail = _extractBackendDetail(error.response?.data);

    if (statusCode == 401 || statusCode == 403) {
      final isRawAuthText =
          backendDetail == null || _looksLikeRawAuthError(backendDetail);
      return RecipeImportException(
        isRawAuthText
            ? 'Tu API key de Gemini no es válida o no está configurada. Revísala en Ajustes.'
            : backendDetail,
        statusCode: statusCode,
        isAuthError: true,
        kind: RecipeImportErrorKind.invalidApiKey,
      );
    }

    if (statusCode == 400) {
      return RecipeImportException(
        backendDetail ??
            'URL no soportada. Ingresa un enlace válido de YouTube, Instagram, TikTok o Facebook.',
        statusCode: 400,
        kind: RecipeImportErrorKind.unsupportedUrl,
      );
    }

    if (statusCode == 422) {
      return RecipeImportException(
        backendDetail ??
            'El video no contiene una receta de cocina clara o no es accesible públicamente.',
        statusCode: 422,
        kind: RecipeImportErrorKind.noRecipeFound,
      );
    }

    if (statusCode == 429) {
      return RecipeImportException(
        backendDetail ??
            'Se alcanzó temporalmente el límite de solicitudes de IA. Intenta en unos segundos.',
        statusCode: 429,
        kind: RecipeImportErrorKind.rateLimited,
      );
    }

    if (statusCode != null && statusCode >= 500) {
      return RecipeImportException(
        serviceUnavailableMessage,
        statusCode: statusCode,
        isConnectionError: true,
        kind: RecipeImportErrorKind.serviceUnavailable,
      );
    }

    return RecipeImportException(
      backendDetail ?? serviceUnavailableMessage,
      statusCode: statusCode,
      kind: RecipeImportErrorKind.unknown,
    );
  }

  static bool _looksLikeRawAuthError(String text) {
    final lower = text.trim().toLowerCase();
    return lower == 'unauthorized' ||
        lower == '401 unauthorized' ||
        lower == 'forbidden' ||
        lower.startsWith('missing x-gemini-api-key') ||
        lower.startsWith('invalid x-gemini-api-key');
  }

  static String? _extractBackendDetail(dynamic responseData) {
    if (responseData is Map<String, dynamic>) {
      final detail = responseData['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return detail.trim();
      }
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map<String, dynamic> && first['msg'] is String) {
          return (first['msg'] as String).trim();
        }
      }
    }
    return null;
  }
}
