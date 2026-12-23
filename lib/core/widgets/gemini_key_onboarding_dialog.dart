import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n_extension.dart';
import '../providers/gemini_key_provider.dart';

/// Direct URL to create a free personal Gemini API key in Google AI Studio.
final Uri googleAiStudioKeyUri = Uri.parse('https://aistudio.google.com/apikey');

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

/// Checks whether a Gemini API key is configured locally before calling an AI endpoint.
///
/// If missing, opens [GeminiKeyOnboardingDialog] so the user can create/paste a key
/// on the spot without hitting a raw `401 Unauthorized` error. Returns `true` when
/// a key is ready (already present or just saved), `false` if the user dismissed it.
Future<bool> ensureGeminiApiKeyConfigured(
  BuildContext context,
  WidgetRef ref, {
  ExternalUrlLauncher? urlLauncher,
  VoidCallback? onOpenSettings,
}) async {
  final existing = await ref.read(geminiApiKeyProvider.notifier).ensureLoaded();
  if (existing != null && existing.isNotEmpty) {
    return true;
  }
  if (!context.mounted) return false;
  return showGeminiKeyOnboardingDialog(
    context,
    urlLauncher: urlLauncher,
    onOpenSettings: onOpenSettings,
  );
}

/// Shows the friendly BYOK onboarding dialog explaining privacy and zero cost,
/// with a direct Google AI Studio button and an inline field to paste & save the key.
///
/// Returns `true` if the user saved a non-empty key, `false` otherwise.
Future<bool> showGeminiKeyOnboardingDialog(
  BuildContext context, {
  bool isInvalidKey = false,
  ExternalUrlLauncher? urlLauncher,
  VoidCallback? onOpenSettings,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => GeminiKeyOnboardingDialog(
      isInvalidKey: isInvalidKey,
      urlLauncher: urlLauncher,
      onOpenSettings: onOpenSettings,
    ),
  );
  return saved == true;
}

class GeminiKeyOnboardingDialog extends ConsumerStatefulWidget {
  const GeminiKeyOnboardingDialog({
    super.key,
    this.isInvalidKey = false,
    this.urlLauncher,
    this.onOpenSettings,
  });

  final bool isInvalidKey;
  final ExternalUrlLauncher? urlLauncher;
  final VoidCallback? onOpenSettings;

  @override
  ConsumerState<GeminiKeyOnboardingDialog> createState() =>
      _GeminiKeyOnboardingDialogState();
}

class _GeminiKeyOnboardingDialogState
    extends ConsumerState<GeminiKeyOnboardingDialog> {
  final TextEditingController _keyController = TextEditingController();
  bool _obscureKey = true;
  bool _isSaving = false;
  String? _validationError;
  String? _browserFallbackNotice;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _openAiStudio() async {
    final l10n = context.l10n;
    var launched = false;
    try {
      final launcher = widget.urlLauncher;
      if (launcher != null) {
        launched = await launcher(googleAiStudioKeyUri);
      } else {
        launched = await launchUrl(
          googleAiStudioKeyUri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (_) {
      launched = false;
    }

    if (!mounted) return;
    if (!launched) {
      setState(() {
        _browserFallbackNotice = l10n.settingsGeminiOpenBrowserFallback;
      });
    } else if (_browserFallbackNotice != null) {
      setState(() => _browserFallbackNotice = null);
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted || text.isEmpty) return;
    _keyController.text = text;
    _keyController.selection = TextSelection.collapsed(offset: text.length);
    if (_validationError != null) {
      setState(() => _validationError = null);
    }
  }

  Future<void> _saveKey() async {
    if (_isSaving) return;
    final l10n = context.l10n;
    final raw = _keyController.text.trim();
    if (raw.isEmpty) {
      setState(() => _validationError = l10n.byokEmptyKeyError);
      return;
    }

    setState(() {
      _isSaving = true;
      _validationError = null;
    });

    await ref.read(geminiApiKeyProvider.notifier).saveKey(raw);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AlertDialog(
      key: const Key('byok_onboarding_dialog'),
      icon: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          widget.isInvalidKey
              ? Icons.vpn_key_off_outlined
              : Icons.vpn_key_rounded,
          color: colorScheme.onPrimaryContainer,
        ),
      ),
      title: Text(
        widget.isInvalidKey
            ? l10n.byokOnboardingUpdateTitle
            : l10n.byokOnboardingTitle,
        textAlign: TextAlign.center,
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.byokOnboardingSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              if (widget.isInvalidKey) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.byokOnboardingInvalidNotice,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              _BenefitTile(
                icon: Icons.lock_outline_rounded,
                title: l10n.byokBenefitPrivacyTitle,
                body: l10n.byokBenefitPrivacyBody,
              ),
              const SizedBox(height: 8),
              _BenefitTile(
                icon: Icons.savings_outlined,
                title: l10n.byokBenefitFreeTitle,
                body: l10n.byokBenefitFreeBody,
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const Key('byok_open_ai_studio_btn'),
                onPressed: _openAiStudio,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(l10n.byokOpenAiStudioBtn),
              ),
              if (_browserFallbackNotice != null) ...[
                const SizedBox(height: 6),
                Text(
                  _browserFallbackNotice!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                key: const Key('byok_onboarding_key_field'),
                controller: _keyController,
                obscureText: _obscureKey,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_validationError != null) {
                    setState(() => _validationError = null);
                  }
                },
                onSubmitted: (_) => _saveKey(),
                decoration: InputDecoration(
                  labelText: l10n.settingsGeminiFieldLabel,
                  hintText: 'AIza...',
                  errorText: _validationError,
                  prefixIcon: const Icon(Icons.key_rounded),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: l10n.byokPasteKeyTooltip,
                        onPressed: _pasteFromClipboard,
                        icon: const Icon(Icons.content_paste_rounded, size: 20),
                      ),
                      IconButton(
                        tooltip: _obscureKey
                            ? l10n.settingsGeminiShowTooltip
                            : l10n.settingsGeminiHideTooltip,
                        onPressed: () {
                          setState(() => _obscureKey = !_obscureKey);
                        },
                        icon: Icon(
                          _obscureKey
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.offline_pin_outlined,
                    size: 16,
                    color: colorScheme.secondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.byokOfflineReassurance,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.onOpenSettings != null)
          TextButton.icon(
            key: const Key('byok_open_settings_btn'),
            onPressed: _isSaving
                ? null
                : () {
                    Navigator.of(context).pop(false);
                    widget.onOpenSettings!();
                  },
            icon: const Icon(Icons.settings_outlined, size: 18),
            label: Text(l10n.commonGoToSettings),
          ),
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.byokNotNowBtn),
        ),
        FilledButton.icon(
          key: const Key('byok_save_continue_btn'),
          onPressed: _isSaving ? null : _saveKey,
          icon: _isSaving
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colorScheme.onPrimary,
                  ),
                )
              : const Icon(Icons.check_rounded, size: 18),
          label: Text(l10n.byokSaveAndContinueBtn),
        ),
      ],
    );
  }
}

class _BenefitTile extends StatelessWidget {
  const _BenefitTile({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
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
    );
  }
}
