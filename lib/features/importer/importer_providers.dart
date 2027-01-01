import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_config.dart';
import '../../core/models/models.dart';
import '../../core/providers/gemini_key_provider.dart';
import '../../core/providers/recipes_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/gemini_client.dart';
import 'data/gemini_vision_service.dart';
import 'data/recipe_image_picker.dart';
import 'data/recipe_import_service.dart';

/// Provider for the FastAPI recipe extractor client (easily overridable in tests).
final recipeImportServiceProvider = Provider<RecipeImportService>(
  (ref) => RecipeImportService(
    geminiApiKeyProvider: () => ref.read(geminiApiKeyProvider).apiKey,
  ),
);

/// Provider for direct client-side Gemini Vision OCR (100% BYOK, bypasses Render).
final geminiVisionServiceProvider = Provider<GeminiVisionService>(
  (ref) => GeminiVisionService(client: ref.watch(geminiClientProvider)),
);

/// Provider for Camera / Gallery image picking (overridable in widget tests).
final recipeImagePickerProvider = Provider<RecipeImagePicker>(
  (ref) => DeviceRecipeImagePicker(),
);

enum ImportStatus { idle, loading, review, error }

enum ImportSourceMode { videoLink, imageOcr }

enum ImportProgressStep {
  analyzingLink,
  extractingVideo,
  parsingWithAi;

  String get label => switch (this) {
    ImportProgressStep.analyzingLink => 'Analizando enlace...',
    ImportProgressStep.extractingVideo => 'Extrayendo información del video...',
    ImportProgressStep.parsingWithAi =>
      'Interpretando ingredientes y nutrición con IA...',
  };
}

class ImporterState {
  const ImporterState({
    this.url = '',
    this.status = ImportStatus.idle,
    this.sourceMode = ImportSourceMode.videoLink,
    this.progressStep = ImportProgressStep.analyzingLink,
    this.detectedPlatform,
    this.draftRecipe,
    this.lastPickedImage,
    this.errorMessage,
    this.errorKind,
    this.isConnectionError = false,
    this.isAuthError = false,
    this.isSlowBackendWait = false,
    this.receivedFromShare = false,
    this.savedNotice = false,
  });

  final String url;
  final ImportStatus status;
  final ImportSourceMode sourceMode;
  final ImportProgressStep progressStep;
  final SourcePlatform? detectedPlatform;
  final Recipe? draftRecipe;
  final PickedRecipeImage? lastPickedImage;
  final String? errorMessage;
  final RecipeImportErrorKind? errorKind;
  final bool isConnectionError;
  final bool isAuthError;
  final bool isSlowBackendWait;
  final bool receivedFromShare;
  final bool savedNotice;

  ImporterState copyWith({
    String? url,
    ImportStatus? status,
    ImportSourceMode? sourceMode,
    ImportProgressStep? progressStep,
    SourcePlatform? detectedPlatform,
    bool clearPlatform = false,
    Recipe? draftRecipe,
    bool clearDraft = false,
    PickedRecipeImage? lastPickedImage,
    bool clearPickedImage = false,
    String? errorMessage,
    RecipeImportErrorKind? errorKind,
    bool clearError = false,
    bool? isConnectionError,
    bool? isAuthError,
    bool? isSlowBackendWait,
    bool? receivedFromShare,
    bool? savedNotice,
  }) {
    return ImporterState(
      url: url ?? this.url,
      status: status ?? this.status,
      sourceMode: sourceMode ?? this.sourceMode,
      progressStep: progressStep ?? this.progressStep,
      detectedPlatform: clearPlatform
          ? null
          : (detectedPlatform ?? this.detectedPlatform),
      draftRecipe: clearDraft ? null : (draftRecipe ?? this.draftRecipe),
      lastPickedImage: clearPickedImage
          ? null
          : (lastPickedImage ?? this.lastPickedImage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorKind: clearError ? null : (errorKind ?? this.errorKind),
      isConnectionError: isConnectionError ?? this.isConnectionError,
      isAuthError: isAuthError ?? this.isAuthError,
      isSlowBackendWait: isSlowBackendWait ?? this.isSlowBackendWait,
      receivedFromShare: receivedFromShare ?? this.receivedFromShare,
      savedNotice: savedNotice ?? this.savedNotice,
    );
  }
}

class ImporterNotifier extends Notifier<ImporterState> {
  Timer? _step2Timer;
  Timer? _step3Timer;
  Timer? _coldStartTimer;
  int _activeRequestId = 0;
  bool _disposed = false;

  @override
  ImporterState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _cancelProgressTimers();
    });
    return const ImporterState();
  }

  void updateUrl(String url) {
    final platform = SourcePlatform.detectFromUrl(url);
    state = state.copyWith(
      url: url,
      detectedPlatform: platform,
      clearPlatform: platform == null,
      status: state.status == ImportStatus.error
          ? ImportStatus.idle
          : state.status,
      clearError: true,
      isConnectionError: false,
      receivedFromShare: false,
    );
  }

  /// Called when Android delivers a shared URL via `ACTION_SEND`.
  void receiveSharedUrl(String sharedUrl, {bool autoImport = true}) {
    final trimmed = sharedUrl.trim();
    if (trimmed.isEmpty) return;

    final platform = SourcePlatform.detectFromUrl(trimmed);
    state = state.copyWith(
      url: trimmed,
      detectedPlatform: platform,
      clearPlatform: platform == null,
      status: ImportStatus.idle,
      clearDraft: true,
      clearError: true,
      isConnectionError: false,
      receivedFromShare: true,
      savedNotice: false,
    );

    if (autoImport && platform != null) {
      importRecipe();
    }
  }

  Future<void> importRecipe() async {
    final trimmed = state.url.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(
        status: ImportStatus.error,
        errorMessage:
            'Pega primero un enlace de YouTube, Instagram, TikTok, Facebook o de un blog de recetas.',
        isConnectionError: false,
      );
      return;
    }

    final platform = SourcePlatform.detectFromUrl(trimmed);
    if (platform == null) {
      state = state.copyWith(
        status: ImportStatus.error,
        errorMessage:
            'URL no soportada. Ingresa un enlace público http(s) de YouTube, Instagram, TikTok, Facebook o un sitio web de recetas.',
        isConnectionError: false,
        isAuthError: false,
      );
      return;
    }

    final userApiKey = await ref
        .read(geminiApiKeyProvider.notifier)
        .ensureLoaded();
    if (_disposed) return;
    // Web/blog URLs can import via structured JSON-LD without requiring a Gemini key;
    // social video URLs always require BYOK Gemini structuring.
    if (platform != SourcePlatform.web &&
        (userApiKey == null || userApiKey.isEmpty)) {
      state = state.copyWith(
        status: ImportStatus.error,
        errorMessage: RecipeImportService.missingApiKeyMessage,
        errorKind: RecipeImportErrorKind.missingApiKey,
        isConnectionError: false,
        isAuthError: true,
        isSlowBackendWait: false,
      );
      return;
    }

    _cancelProgressTimers();
    final requestId = ++_activeRequestId;

    state = state.copyWith(
      status: ImportStatus.loading,
      sourceMode: ImportSourceMode.videoLink,
      progressStep: ImportProgressStep.analyzingLink,
      detectedPlatform: platform,
      clearError: true,
      clearDraft: true,
      isConnectionError: false,
      isAuthError: false,
      isSlowBackendWait: false,
      savedNotice: false,
    );

    _step2Timer = Timer(const Duration(milliseconds: 1100), () {
      if (_disposed ||
          requestId != _activeRequestId ||
          state.status != ImportStatus.loading) {
        return;
      }
      state = state.copyWith(progressStep: ImportProgressStep.extractingVideo);
    });

    _step3Timer = Timer(const Duration(milliseconds: 2800), () {
      if (_disposed ||
          requestId != _activeRequestId ||
          state.status != ImportStatus.loading) {
        return;
      }
      state = state.copyWith(progressStep: ImportProgressStep.parsingWithAi);
    });

    _coldStartTimer = Timer(ApiConfig.coldStartNoticeDelay, () {
      if (_disposed ||
          requestId != _activeRequestId ||
          state.status != ImportStatus.loading) {
        return;
      }
      state = state.copyWith(isSlowBackendWait: true);
    });

    final baseUrl = ref.read(settingsProvider).importApiBaseUrl;
    final service = ref.read(recipeImportServiceProvider);

    try {
      final extracted = await service.extractRecipe(
        baseUrl: baseUrl,
        url: trimmed,
      );

      if (_disposed || requestId != _activeRequestId) return;
      _cancelProgressTimers();

      ref.read(remoteRecipesCacheProvider.notifier).putAll([extracted]);

      state = state.copyWith(
        status: ImportStatus.review,
        draftRecipe: extracted,
        clearError: true,
        isConnectionError: false,
        isSlowBackendWait: false,
      );
    } on RecipeImportException catch (error) {
      if (_disposed || requestId != _activeRequestId) return;
      _cancelProgressTimers();
      state = state.copyWith(
        status: ImportStatus.error,
        errorMessage: error.message,
        errorKind: error.kind,
        isConnectionError: error.isServiceUnavailable,
        isAuthError: error.isAuthError,
        isSlowBackendWait: false,
      );
    } catch (_) {
      if (_disposed || requestId != _activeRequestId) return;
      _cancelProgressTimers();
      state = state.copyWith(
        status: ImportStatus.error,
        errorMessage: RecipeImportService.serviceUnavailableMessage,
        errorKind: RecipeImportErrorKind.serviceUnavailable,
        isConnectionError: true,
        isAuthError: false,
        isSlowBackendWait: false,
      );
    }
  }

  /// Extracts a recipe directly from a picked photo or screenshot via client-side
  /// Gemini Vision REST API (100% BYOK, never sent through Render).
  Future<void> importFromImage(PickedRecipeImage image) async {
    final userApiKey = await ref
        .read(geminiApiKeyProvider.notifier)
        .ensureLoaded();
    if (_disposed) return;
    if (userApiKey == null || userApiKey.isEmpty) {
      state = state.copyWith(
        status: ImportStatus.error,
        sourceMode: ImportSourceMode.imageOcr,
        lastPickedImage: image,
        errorMessage: RecipeImportService.missingApiKeyMessage,
        errorKind: RecipeImportErrorKind.missingApiKey,
        isConnectionError: false,
        isAuthError: true,
        isSlowBackendWait: false,
      );
      return;
    }

    _cancelProgressTimers();
    final requestId = ++_activeRequestId;

    state = state.copyWith(
      status: ImportStatus.loading,
      sourceMode: ImportSourceMode.imageOcr,
      lastPickedImage: image,
      clearError: true,
      clearDraft: true,
      isConnectionError: false,
      isAuthError: false,
      isSlowBackendWait: false,
      savedNotice: false,
    );

    final lang = ref.read(settingsProvider).effectiveLanguageCode;
    final visionService = ref.read(geminiVisionServiceProvider);

    try {
      final extracted = await visionService.extractRecipeFromImage(
        apiKey: userApiKey,
        imageBytes: image.bytes,
        mimeType: image.mimeType,
        lang: lang,
      );

      if (_disposed || requestId != _activeRequestId) return;
      ref.read(remoteRecipesCacheProvider.notifier).putAll([extracted]);

      state = state.copyWith(
        status: ImportStatus.review,
        sourceMode: ImportSourceMode.imageOcr,
        draftRecipe: extracted,
        clearError: true,
        isConnectionError: false,
        isAuthError: false,
        isSlowBackendWait: false,
      );
    } on RecipeImportException catch (error) {
      if (_disposed || requestId != _activeRequestId) return;
      state = state.copyWith(
        status: ImportStatus.error,
        sourceMode: ImportSourceMode.imageOcr,
        errorMessage: error.message,
        errorKind: error.kind,
        isConnectionError: error.isConnectionError,
        isAuthError: error.isAuthError,
        isSlowBackendWait: false,
      );
    } catch (_) {
      if (_disposed || requestId != _activeRequestId) return;
      state = state.copyWith(
        status: ImportStatus.error,
        sourceMode: ImportSourceMode.imageOcr,
        errorMessage:
            'La respuesta de Gemini llegó incompleta o con formato inválido. Inténtalo de nuevo.',
        errorKind: RecipeImportErrorKind.malformedResponse,
        isConnectionError: false,
        isAuthError: false,
        isSlowBackendWait: false,
      );
    }
  }

  /// Retries whichever import flow failed last (video link or photo OCR).
  Future<void> retryLastImport() async {
    if (state.sourceMode == ImportSourceMode.imageOcr &&
        state.lastPickedImage != null) {
      await importFromImage(state.lastPickedImage!);
      return;
    }
    await importRecipe();
  }

  /// Updates the editable draft recipe (title, servings, ingredients).
  void updateDraftRecipe(Recipe updated) {
    if (state.status != ImportStatus.review) return;
    ref.read(remoteRecipesCacheProvider.notifier).putAll([updated]);
    state = state.copyWith(
      draftRecipe: updated,
      savedNotice: false,
    );
  }

  /// Persists the current draft recipe into Mis Recetas + local storage.
  Recipe? saveDraftToLibrary() {
    final draft = state.draftRecipe;
    if (draft == null) return null;

    ref.read(recipesProvider.notifier).addRecipe(draft);
    ref.read(savedRecipeIdsProvider.notifier).save(draft.id);
    state = state.copyWith(savedNotice: true);
    return draft;
  }

  void reset() {
    _cancelProgressTimers();
    _activeRequestId++;
    state = const ImporterState();
  }

  void _cancelProgressTimers() {
    _step2Timer?.cancel();
    _step2Timer = null;
    _step3Timer?.cancel();
    _step3Timer = null;
    _coldStartTimer?.cancel();
    _coldStartTimer = null;
  }
}

final importerProvider = NotifierProvider<ImporterNotifier, ImporterState>(
  ImporterNotifier.new,
);
