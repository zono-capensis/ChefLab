import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n_extension.dart';
import '../../core/models/models.dart';
import '../../core/providers/gemini_key_provider.dart';
import '../../core/providers/recipes_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/widgets/gemini_key_onboarding_dialog.dart';
import '../../core/widgets/platform_badge.dart';
import '../../core/widgets/recipe_image.dart';
import 'data/recipe_import_service.dart';
import 'importer_providers.dart';

class ImporterScreen extends ConsumerStatefulWidget {
  const ImporterScreen({super.key});

  @override
  ConsumerState<ImporterScreen> createState() => _ImporterScreenState();
}

class _ImporterScreenState extends ConsumerState<ImporterScreen> {
  late final TextEditingController _urlController;

  static const List<SourcePlatform> _supportedPlatforms = [
    SourcePlatform.youtube,
    SourcePlatform.instagram,
    SourcePlatform.tiktok,
    SourcePlatform.facebook,
    SourcePlatform.web,
  ];

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: ref.read(importerProvider).url,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.importerClipboardEmpty)),
      );
      return;
    }
    _urlController.text = text;
    ref.read(importerProvider.notifier).updateUrl(text);
  }

  Future<void> _startImportWithKeyGuard() async {
    final notifier = ref.read(importerProvider.notifier);
    final currentUrl = ref.read(importerProvider).url.trim();
    final detected = SourcePlatform.detectFromUrl(currentUrl);
    if (currentUrl.isEmpty || detected == null) {
      await notifier.importRecipe();
      return;
    }

    // Blogs/web pages can succeed via zero-quota JSON-LD without requiring a Gemini key;
    // if the backend falls back to Gemini and returns 401, open the BYOK onboarding dialog.
    if (detected == SourcePlatform.web) {
      await notifier.importRecipe();
      if (!mounted) return;
      final latest = ref.read(importerProvider);
      if (latest.status == ImportStatus.error && latest.isAuthError) {
        await _openKeyOnboarding(
          isInvalidKey:
              latest.errorKind == RecipeImportErrorKind.invalidApiKey,
          retryImportOnSave: true,
        );
      }
      return;
    }

    final keyReady = await ensureGeminiApiKeyConfigured(
      context,
      ref,
      onOpenSettings: () => context.go('/settings'),
    );
    if (!mounted || !keyReady) return;
    await notifier.importRecipe();
  }

  Future<void> _scanRecipeFromSource(ImageSource source) async {
    final keyReady = await ensureGeminiApiKeyConfigured(
      context,
      ref,
      onOpenSettings: () => context.go('/settings'),
    );
    if (!mounted || !keyReady) return;

    try {
      final picked = await ref.read(recipeImagePickerProvider).pickImage(source);
      if (!mounted || picked == null) return;
      await ref.read(importerProvider.notifier).importFromImage(picked);
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.l10n.importerOcrPickError)),
        );
    } on MissingPluginException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.l10n.importerOcrPickError)),
        );
    }
  }

  Future<void> _openKeyOnboarding({
    bool isInvalidKey = false,
    bool retryImportOnSave = false,
  }) async {
    final saved = await showGeminiKeyOnboardingDialog(
      context,
      isInvalidKey: isInvalidKey,
      onOpenSettings: () => context.go('/settings'),
    );
    if (!mounted || !saved) return;
    if (retryImportOnSave) {
      await ref.read(importerProvider.notifier).retryLastImport();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final state = ref.watch(importerProvider);
    final geminiKeyState = ref.watch(geminiApiKeyProvider);
    final serverUrl = ref.watch(
      settingsProvider.select((settings) => settings.importApiBaseUrl),
    );
    final isLoading = state.status == ImportStatus.loading;

    // Keep text field synced when a shared URL arrives via Android Share Intent.
    ref.listen<String>(
      importerProvider.select((value) => value.url),
      (previous, next) {
        if (_urlController.text != next) {
          _urlController.text = next;
          _urlController.selection = TextSelection.collapsed(
            offset: next.length,
          );
        }
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.importerTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colorScheme.primaryContainer,
                  colorScheme.tertiaryContainer.withValues(alpha: 0.75),
                ],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colorScheme.surface.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.importerHeroTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.importerHeroBody,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer.withValues(
                      alpha: 0.9,
                    ),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _supportedPlatforms
                      .map(
                        (platform) => PlatformBadge(
                          platform: platform,
                          compact: true,
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          if (geminiKeyState.isLoaded && !geminiKeyState.hasKey) ...[
            const SizedBox(height: 14),
            _MissingGeminiKeyBanner(
              onConfigureKey: () => _openKeyOnboarding(),
              onOpenSettings: () => context.go('/settings'),
            ),
          ],
          if (state.receivedFromShare) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.share_rounded,
                    size: 18,
                    color: colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.importerReceivedFromShare,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            l10n.importerLinkLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _urlController,
            enabled: !isLoading,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            onChanged: (value) {
              ref.read(importerProvider.notifier).updateUrl(value);
            },
            onSubmitted: (_) {
              _startImportWithKeyGuard();
            },
            decoration: InputDecoration(
              hintText: 'https://www.youtube.com/watch?v=...',
              prefixIcon: const Icon(Icons.link_rounded),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (state.url.isNotEmpty)
                    IconButton(
                      tooltip: l10n.importerClearLinkTooltip,
                      onPressed: isLoading
                          ? null
                          : () {
                              _urlController.clear();
                              ref.read(importerProvider.notifier).reset();
                            },
                      icon: const Icon(Icons.close_rounded),
                    ),
                  IconButton(
                    tooltip: l10n.importerPasteTooltip,
                    onPressed: isLoading ? null : _pasteFromClipboard,
                    icon: const Icon(Icons.content_paste_rounded),
                  ),
                ],
              ),
            ),
          ),
          if (state.detectedPlatform != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  l10n.importerDetectedPlatform,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                PlatformBadge(
                  platform: state.detectedPlatform!,
                  compact: true,
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: isLoading ? null : _startImportWithKeyGuard,
                  icon: isLoading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: colorScheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.download_for_offline_outlined),
                  label: Text(
                    isLoading
                        ? l10n.importerButtonImporting
                        : l10n.importerButtonImport,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: isLoading ? null : _pasteFromClipboard,
                icon: const Icon(Icons.content_paste_rounded, size: 18),
                label: Text(l10n.importerButtonPaste),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.dns_outlined,
                size: 15,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.importerServerLabel(serverUrl),
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.go('/settings'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(l10n.importerChangeServer),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _ScanPhotoOcrCard(
            isLoading: isLoading,
            onPickCamera: () => _scanRecipeFromSource(ImageSource.camera),
            onPickGallery: () => _scanRecipeFromSource(ImageSource.gallery),
          ),
          if (state.status == ImportStatus.error &&
              state.errorMessage != null) ...[
            const SizedBox(height: 12),
            _ImportErrorCard(
              message: state.errorMessage!,
              errorKind: state.errorKind,
              sourceMode: state.sourceMode,
              isConnectionError: state.isConnectionError,
              isAuthError: state.isAuthError,
              onRetry: () {
                if (state.sourceMode == ImportSourceMode.imageOcr) {
                  ref.read(importerProvider.notifier).retryLastImport();
                } else {
                  _startImportWithKeyGuard();
                }
              },
              onConfigureKey: () => _openKeyOnboarding(
                isInvalidKey:
                    state.errorKind == RecipeImportErrorKind.invalidApiKey,
                retryImportOnSave: true,
              ),
              onOpenSettings: () => context.go('/settings'),
            ),
          ],
          if (isLoading) ...[
            const SizedBox(height: 18),
            if (state.sourceMode == ImportSourceMode.imageOcr)
              const _OcrProgressCard()
            else
              _ExtractionProgressCard(
                activeStep: state.progressStep,
                platform: state.detectedPlatform,
                isSlowBackendWait: state.isSlowBackendWait,
              ),
          ],
          if (state.status == ImportStatus.review &&
              state.draftRecipe != null) ...[
            const SizedBox(height: 20),
            _EditableRecipePreviewCard(
              key: ValueKey(state.draftRecipe!.id),
              recipe: state.draftRecipe!,
              isSaved:
                  state.savedNotice ||
                  ref
                      .watch(savedRecipeIdsProvider)
                      .contains(state.draftRecipe!.id),
              onChanged: (updated) {
                ref.read(importerProvider.notifier).updateDraftRecipe(updated);
              },
              onSave: () {
                final saved = ref
                    .read(importerProvider.notifier)
                    .saveDraftToLibrary();
                if (saved == null) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(l10n.importerSavedSnack(saved.title)),
                      action: SnackBarAction(
                        label: l10n.importerViewAction,
                        onPressed: () => context.push('/recipe/${saved.id}'),
                      ),
                    ),
                  );
              },
              onOpenDetail: () {
                final draft = ref.read(importerProvider).draftRecipe;
                if (draft == null) return;
                ref.read(remoteRecipesCacheProvider.notifier).putAll([draft]);
                context.push('/recipe/${draft.id}');
              },
              onReset: () {
                _urlController.clear();
                ref.read(importerProvider.notifier).reset();
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _ScanPhotoOcrCard extends StatelessWidget {
  const _ScanPhotoOcrCard({
    required this.isLoading,
    required this.onPickCamera,
    required this.onPickGallery,
  });

  final bool isLoading;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      key: const Key('importer_scan_photo_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.document_scanner_outlined,
                    size: 20,
                    color: colorScheme.onTertiaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.importerScanTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.importerScanSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    key: const Key('importer_scan_camera_btn'),
                    onPressed: isLoading ? null : onPickCamera,
                    icon: const Icon(Icons.photo_camera_outlined, size: 19),
                    label: Text(l10n.importerScanCameraBtn),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    key: const Key('importer_scan_gallery_btn'),
                    onPressed: isLoading ? null : onPickGallery,
                    icon: const Icon(Icons.photo_library_outlined, size: 19),
                    label: Text(l10n.importerScanGalleryBtn),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OcrProgressCard extends StatelessWidget {
  const _OcrProgressCard();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      key: const Key('importer_ocr_progress_card'),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.importerOcrAnalyzingTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.importerOcrAnalyzingSubtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingGeminiKeyBanner extends StatelessWidget {
  const _MissingGeminiKeyBanner({
    required this.onConfigureKey,
    required this.onOpenSettings,
  });

  final VoidCallback onConfigureKey;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      key: const Key('importer_no_key_banner'),
      color: colorScheme.secondaryContainer.withValues(alpha: 0.65),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.vpn_key_outlined,
                  size: 20,
                  color: colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.importerNoKeyBannerTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l10n.importerNoKeyBannerBody,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSecondaryContainer.withValues(alpha: 0.9),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onConfigureKey,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                  ),
                  icon: const Icon(Icons.key_rounded, size: 18),
                  label: Text(l10n.byokConfigureKeyBtn),
                ),
                TextButton.icon(
                  onPressed: onOpenSettings,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 38),
                  ),
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: Text(l10n.importerGoToSettings),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExtractionProgressCard extends StatelessWidget {
  const _ExtractionProgressCard({
    required this.activeStep,
    this.platform,
    this.isSlowBackendWait = false,
  });

  final ImportProgressStep activeStep;
  final SourcePlatform? platform;
  final bool isSlowBackendWait;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    const steps = ImportProgressStep.values;
    final activeIndex = steps.indexOf(activeStep);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.importerProcessingVideo(
                      platform?.label ?? l10n.importerSocialNetwork,
                    ),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              Row(
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: i < activeIndex
                        ? Icon(
                            Icons.check_circle_rounded,
                            size: 20,
                            color: colorScheme.secondary,
                          )
                        : i == activeIndex
                        ? CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: colorScheme.primary,
                          )
                        : Icon(
                            Icons.radio_button_unchecked_rounded,
                            size: 20,
                            color: colorScheme.outlineVariant,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      steps[i].localizedLabel(l10n),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: i == activeIndex
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: i <= activeIndex
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (isSlowBackendWait) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.tertiaryContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.hourglass_top_rounded,
                      size: 18,
                      color: colorScheme.onTertiaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.backendWakingHint,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onTertiaryContainer,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ImportErrorCard extends StatelessWidget {
  const _ImportErrorCard({
    required this.message,
    this.errorKind,
    this.sourceMode = ImportSourceMode.videoLink,
    required this.isConnectionError,
    required this.isAuthError,
    required this.onRetry,
    required this.onConfigureKey,
    required this.onOpenSettings,
  });

  final String message;
  final RecipeImportErrorKind? errorKind;
  final ImportSourceMode sourceMode;
  final bool isConnectionError;
  final bool isAuthError;
  final VoidCallback onRetry;
  final VoidCallback onConfigureKey;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final displayMessage =
        (sourceMode == ImportSourceMode.imageOcr &&
            errorKind == RecipeImportErrorKind.noRecipeFound)
        ? (message.isNotEmpty ? message : l10n.importerOcrNoRecipe)
        : (errorKind?.localizedMessage(l10n) ?? message);
    final isBackendDown =
        isConnectionError ||
        errorKind == RecipeImportErrorKind.serviceUnavailable ||
        errorKind == RecipeImportErrorKind.ocrNetworkError;

    return Card(
      color: colorScheme.errorContainer.withValues(alpha: 0.6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isAuthError
                      ? Icons.vpn_key_off_outlined
                      : isBackendDown
                      ? Icons.cloud_off_rounded
                      : Icons.error_outline_rounded,
                  color: colorScheme.onErrorContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayMessage,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onErrorContainer,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                      if (isBackendDown) ...[
                        const SizedBox(height: 6),
                        Text(
                          l10n.backendOfflineLocalFallbackNote,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer.withValues(
                              alpha: 0.88,
                            ),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isAuthError) ...[
                  FilledButton.icon(
                    onPressed: onConfigureKey,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    icon: const Icon(Icons.key_rounded, size: 18),
                    label: Text(l10n.byokConfigureKeyBtn),
                  ),
                  OutlinedButton.icon(
                    onPressed: onOpenSettings,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: Text(l10n.importerGoToSettings),
                  ),
                ],
                FilledButton.tonalIcon(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(l10n.exploreRetry),
                ),
                if (isBackendDown &&
                    !isAuthError &&
                    sourceMode != ImportSourceMode.imageOcr)
                  OutlinedButton.icon(
                    onPressed: onOpenSettings,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: Text(l10n.importerConfigureServer),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EditableRecipePreviewCard extends StatefulWidget {
  const _EditableRecipePreviewCard({
    super.key,
    required this.recipe,
    required this.isSaved,
    required this.onChanged,
    required this.onSave,
    required this.onOpenDetail,
    required this.onReset,
  });

  final Recipe recipe;
  final bool isSaved;
  final ValueChanged<Recipe> onChanged;
  final VoidCallback onSave;
  final VoidCallback onOpenDetail;
  final VoidCallback onReset;

  @override
  State<_EditableRecipePreviewCard> createState() =>
      _EditableRecipePreviewCardState();
}

class _EditableRecipePreviewCardState
    extends State<_EditableRecipePreviewCard> {
  late final TextEditingController _titleController;
  final TextEditingController _newIngredientController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.recipe.title);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _newIngredientController.dispose();
    super.dispose();
  }

  void _updateServings(int next) {
    final clamped = next.clamp(1, 24);
    if (clamped == widget.recipe.servings) return;
    widget.onChanged(widget.recipe.copyWith(servings: clamped));
  }

  void _removeIngredientAt(int index) {
    if (widget.recipe.ingredients.length <= 1) return;
    final next = List<Ingredient>.from(widget.recipe.ingredients)
      ..removeAt(index);
    widget.onChanged(widget.recipe.copyWith(ingredients: next));
  }

  void _addQuickIngredient() {
    final name = _newIngredientController.text.trim();
    if (name.isEmpty) return;
    final next = [
      ...widget.recipe.ingredients,
      Ingredient(
        name: name,
        amount: 1,
        unit: context.l10n.importerTasteUnit,
        metricAmount: 10,
        metricUnit: 'g',
      ),
    ];
    _newIngredientController.clear();
    widget.onChanged(widget.recipe.copyWith(ingredients: next));
  }

  Future<void> _editIngredientDialog(int index) async {
    final current = widget.recipe.ingredients[index];
    final nameController = TextEditingController(text: current.name);
    final amountController = TextEditingController(
      text: current.amount == current.amount.roundToDouble()
          ? current.amount.toInt().toString()
          : current.amount.toString(),
    );
    final unitController = TextEditingController(text: current.unit);

    final updated = await showDialog<Ingredient>(
      context: context,
      builder: (dialogContext) {
        final l10n = dialogContext.l10n;
        return AlertDialog(
          title: Text(l10n.importerEditIngredientTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: l10n.importerIngredientNameLabel,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.importerAmountLabel,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: unitController,
                      decoration: InputDecoration(
                        labelText: l10n.importerUnitLabel,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                final newName = nameController.text.trim();
                final newAmount =
                    double.tryParse(
                      amountController.text.trim().replaceAll(',', '.'),
                    ) ??
                    current.amount;
                final newUnit = unitController.text.trim();
                final scale = current.amount > 0
                    ? newAmount / current.amount
                    : 1.0;

                Navigator.of(dialogContext).pop(
                  Ingredient(
                    name: newName.isEmpty ? current.name : newName,
                    amount: newAmount,
                    unit: newUnit.isEmpty ? current.unit : newUnit,
                    metricAmount: current.metricAmount * scale,
                    metricUnit: current.metricUnit,
                    optional: current.optional,
                  ),
                );
              },
              child: Text(l10n.importerApplyBtn),
            ),
          ],
        );
      },
    );

    nameController.dispose();
    amountController.dispose();
    unitController.dispose();

    if (updated != null && mounted) {
      final next = List<Ingredient>.from(widget.recipe.ingredients);
      next[index] = updated;
      widget.onChanged(widget.recipe.copyWith(ingredients: next));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final recipe = widget.recipe;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: colorScheme.secondaryContainer,
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.importerPreviewBanner,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          AspectRatio(
            aspectRatio: 16 / 9,
            child: RecipeImage(
              imageUrl: recipe.imageUrl,
              category: recipe.category,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PlatformBadge(
                      platform: recipe.sourcePlatform,
                      compact: true,
                    ),
                    Chip(
                      label: Text(
                        localizedExploreCategory(recipe.category, context.l10n),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    Text(
                      context.l10n.importerPreviewMeta(
                        recipe.instructions.length,
                        recipe.nutrition.calories,
                      ),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _titleController,
                  onChanged: (value) {
                    if (value.trim().isNotEmpty) {
                      widget.onChanged(recipe.copyWith(title: value.trim()));
                    }
                  },
                  decoration: InputDecoration(
                    labelText: context.l10n.importerPreviewTitleLabel,
                    prefixIcon: const Icon(Icons.edit_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      Icons.people_outline_rounded,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.l10n.importerPreviewServings,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: context.l10n.detailDecreaseServingsTooltip,
                      visualDensity: VisualDensity.compact,
                      onPressed: recipe.servings > 1
                          ? () => _updateServings(recipe.servings - 1)
                          : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    SizedBox(
                      width: 36,
                      child: Text(
                        '${recipe.servings}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: context.l10n.detailIncreaseServingsTooltip,
                      visualDensity: VisualDensity.compact,
                      onPressed: recipe.servings < 24
                          ? () => _updateServings(recipe.servings + 1)
                          : null,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  context.l10n.importerPreviewIngredients(
                    recipe.ingredients.length,
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.l10n.importerPreviewIngredientsHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < recipe.ingredients.length; i++) ...[
                  if (i > 0) const Divider(),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    onTap: () => _editIngredientDialog(i),
                    title: Text(
                      recipe.ingredients[i].name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${recipe.ingredients[i].formatQuantity(MeasurementUnit.cups)} · ${recipe.ingredients[i].formatQuantity(MeasurementUnit.metric)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: context.l10n.importerEditIngredientTitle,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _editIngredientDialog(i),
                        ),
                        if (recipe.ingredients.length > 1)
                          IconButton(
                            tooltip:
                                context.l10n.importerRemoveIngredientTooltip,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            onPressed: () => _removeIngredientAt(i),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newIngredientController,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addQuickIngredient(),
                        decoration: InputDecoration(
                          hintText: context.l10n.importerAddIngredientHint,
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: _addQuickIngredient,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      child: Text(context.l10n.pantryAddButton),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: widget.onSave,
                    icon: Icon(
                      widget.isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_add_outlined,
                    ),
                    label: Text(
                      widget.isSaved
                          ? context.l10n.importerSavedInLibrary
                          : context.l10n.importerSaveToLibrary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: widget.onOpenDetail,
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: Text(context.l10n.importerOpenDetail),
                      ),
                    ),
                    const SizedBox(width: 10),
                    TextButton(
                      onPressed: widget.onReset,
                      child: Text(context.l10n.importerImportAnother),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
