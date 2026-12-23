import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/api_config.dart';
import '../../core/l10n/l10n_extension.dart';
import '../../core/models/measurement_unit.dart';
import '../../core/providers/gemini_key_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../importer/importer_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static final Uri _aiStudioUri = Uri.parse('https://aistudio.google.com/apikey');

  late final TextEditingController _serverUrlController;
  late final TextEditingController _geminiKeyController;
  bool _testingConnection = false;
  bool _testingGeminiKey = false;
  bool _obscureGeminiKey = true;
  bool _hasEditedGeminiKey = false;

  @override
  void initState() {
    super.initState();
    _serverUrlController = TextEditingController(
      text: ref.read(settingsProvider).importApiBaseUrl,
    );
    _geminiKeyController = TextEditingController(
      text: ref.read(geminiApiKeyProvider).apiKey ?? '',
    );
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    _geminiKeyController.dispose();
    super.dispose();
  }

  Future<void> _saveGeminiApiKey() async {
    final l10n = context.l10n;
    final raw = _geminiKeyController.text.trim();
    if (raw.isEmpty) {
      await _deleteGeminiApiKey();
      return;
    }

    await ref.read(geminiApiKeyProvider.notifier).saveKey(raw);
    if (!mounted) return;
    _hasEditedGeminiKey = false;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(l10n.settingsGeminiSavedSnack),
        ),
      );
  }

  Future<void> _deleteGeminiApiKey() async {
    final l10n = context.l10n;
    await ref.read(geminiApiKeyProvider.notifier).deleteKey();
    if (!mounted) return;
    _geminiKeyController.clear();
    _hasEditedGeminiKey = false;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(l10n.settingsGeminiDeletedSnack),
        ),
      );
  }

  Future<void> _testGeminiApiKey() async {
    final l10n = context.l10n;
    final candidateKey = _geminiKeyController.text.trim();
    if (candidateKey.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(l10n.settingsGeminiEmptyTestSnack),
          ),
        );
      return;
    }

    final baseUrl = ApiConfig.normalizeBaseUrl(_serverUrlController.text);
    setState(() => _testingGeminiKey = true);
    final result = await ref
        .read(recipeImportServiceProvider)
        .validateGeminiKey(baseUrl: baseUrl, apiKey: candidateKey);
    if (!mounted) return;
    setState(() => _testingGeminiKey = false);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(result.message),
        ),
      );
  }

  Future<void> _openAiStudio() async {
    final l10n = context.l10n;
    try {
      await launchUrl(_aiStudioUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(l10n.settingsGeminiOpenBrowserFallback),
          ),
        );
    }
  }

  void _saveServerUrl() {
    final l10n = context.l10n;
    final raw = _serverUrlController.text.trim();
    if (raw.isNotEmpty &&
        !raw.startsWith('http://') &&
        !raw.startsWith('https://')) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.settingsServerInvalidUrl),
          ),
        );
      return;
    }

    ref.read(settingsProvider.notifier).setImportApiBaseUrl(raw);
    final updated = ref.read(settingsProvider).importApiBaseUrl;
    _serverUrlController.text = updated;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.settingsServerSavedSnack(updated)),
        ),
      );
  }

  void _resetServerUrl() {
    final l10n = context.l10n;
    ref.read(settingsProvider.notifier).resetImportApiBaseUrl();
    final defaultUrl = ref.read(settingsProvider).importApiBaseUrl;
    _serverUrlController.text = defaultUrl;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.settingsServerResetSnack(defaultUrl)),
        ),
      );
  }

  Future<void> _testConnection() async {
    final l10n = context.l10n;
    final candidateUrl = ApiConfig.normalizeBaseUrl(_serverUrlController.text);
    setState(() => _testingConnection = true);
    final ok = await ref
        .read(recipeImportServiceProvider)
        .checkHealth(candidateUrl);
    if (!mounted) return;
    setState(() => _testingConnection = false);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? l10n.settingsServerTestOk(candidateUrl)
                : l10n.settingsServerTestFail(candidateUrl),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final settings = ref.watch(settingsProvider);
    final geminiKeyState = ref.watch(geminiApiKeyProvider);

    ref.listen<GeminiApiKeyState>(geminiApiKeyProvider, (previous, next) {
      if (!_hasEditedGeminiKey &&
          next.isLoaded &&
          _geminiKeyController.text != (next.apiKey ?? '')) {
        _geminiKeyController.text = next.apiKey ?? '';
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          _SectionHeader(title: l10n.settingsSectionAppearance),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.palette_outlined,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.settingsThemeTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              l10n.settingsThemeSubtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: [
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: const Icon(
                            Icons.brightness_auto_outlined,
                            size: 18,
                          ),
                          label: Text(l10n.settingsThemeSystem),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: const Icon(Icons.light_mode_outlined, size: 18),
                          label: Text(l10n.settingsThemeLight),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: const Icon(Icons.dark_mode_outlined, size: 18),
                          label: Text(l10n.settingsThemeDark),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (selection) {
                        ref
                            .read(settingsProvider.notifier)
                            .setThemeMode(selection.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeader(title: l10n.settingsSectionLanguage),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.translate_rounded,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.settingsLanguageTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              l10n.settingsLanguageSubtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<AppLanguage>(
                      key: const Key('language_selector'),
                      segments: [
                        ButtonSegment(
                          value: AppLanguage.system,
                          label: Text(l10n.settingsLanguageSystem),
                        ),
                        ButtonSegment(
                          value: AppLanguage.es,
                          label: Text(l10n.settingsLanguageSpanish),
                        ),
                        ButtonSegment(
                          value: AppLanguage.en,
                          label: Text(l10n.settingsLanguageEnglish),
                        ),
                      ],
                      selected: {settings.language},
                      onSelectionChanged: (selection) {
                        ref
                            .read(settingsProvider.notifier)
                            .setLanguage(selection.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeader(title: l10n.settingsSectionKitchen),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.straighten_rounded,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.settingsUnitTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              l10n.settingsUnitSubtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<MeasurementUnit>(
                      key: const Key('settings_unit_selector'),
                      segments: [
                        ButtonSegment(
                          value: MeasurementUnit.cups,
                          icon: const Icon(Icons.local_cafe_outlined, size: 17),
                          label: Text(l10n.settingsUnitCups),
                        ),
                        ButtonSegment(
                          value: MeasurementUnit.metric,
                          icon: const Icon(Icons.scale_outlined, size: 17),
                          label: Text(l10n.settingsUnitMetric),
                        ),
                        ButtonSegment(
                          value: MeasurementUnit.imperial,
                          icon: const Icon(Icons.straighten_rounded, size: 17),
                          label: Text(l10n.settingsUnitImperial),
                        ),
                      ],
                      selected: {settings.defaultUnit},
                      onSelectionChanged: (selection) {
                        ref
                            .read(settingsProvider.notifier)
                            .setDefaultUnit(selection.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeader(title: l10n.settingsSectionServer),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.cloud_sync_outlined,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.settingsServerTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              l10n.settingsServerSubtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('server_url_field'),
                    controller: _serverUrlController,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _saveServerUrl(),
                    decoration: InputDecoration(
                      labelText: l10n.settingsServerFieldLabel,
                      hintText: 'https://chefia-iodb.onrender.com',
                      prefixIcon: const Icon(Icons.dns_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _saveServerUrl,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: Text(l10n.settingsServerSaveBtn),
                      ),
                      OutlinedButton.icon(
                        onPressed: _testingConnection ? null : _testConnection,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: _testingConnection
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.network_check_rounded,
                                size: 18,
                              ),
                        label: Text(
                          _testingConnection
                              ? l10n.settingsServerTestingBtn
                              : l10n.settingsServerTestBtn,
                        ),
                      ),
                      TextButton(
                        onPressed: _resetServerUrl,
                        child: Text(l10n.settingsServerResetBtn),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeader(title: l10n.settingsSectionGeminiKey),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.vpn_key_outlined,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.settingsGeminiKeyTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              geminiKeyState.hasKey
                                  ? l10n.settingsGeminiKeyActive
                                  : l10n.settingsGeminiKeyRequired,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: geminiKeyState.hasKey
                                    ? colorScheme.primary
                                    : colorScheme.onSurfaceVariant,
                                fontWeight: geminiKeyState.hasKey
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.settingsGeminiKeyHelp,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _openAiStudio,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: Text(l10n.settingsGeminiOpenAiStudio),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('gemini_api_key_field'),
                    controller: _geminiKeyController,
                    obscureText: _obscureGeminiKey,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => _hasEditedGeminiKey = true,
                    onSubmitted: (_) => _saveGeminiApiKey(),
                    decoration: InputDecoration(
                      labelText: l10n.settingsGeminiFieldLabel,
                      hintText: 'AIza...',
                      prefixIcon: const Icon(Icons.key_rounded),
                      suffixIcon: IconButton(
                        tooltip: _obscureGeminiKey
                            ? l10n.settingsGeminiShowTooltip
                            : l10n.settingsGeminiHideTooltip,
                        onPressed: () {
                          setState(() {
                            _obscureGeminiKey = !_obscureGeminiKey;
                          });
                        },
                        icon: Icon(
                          _obscureGeminiKey
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _saveGeminiApiKey,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: Text(l10n.settingsGeminiSaveBtn),
                      ),
                      OutlinedButton.icon(
                        onPressed: _testingGeminiKey ? null : _testGeminiApiKey,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: _testingGeminiKey
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.verified_user_outlined, size: 18),
                        label: Text(
                          _testingGeminiKey
                              ? l10n.settingsServerTestingBtn
                              : l10n.settingsServerTestBtn,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _deleteGeminiApiKey,
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: Text(l10n.settingsGeminiDeleteBtn),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeader(title: l10n.settingsSectionAbout),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.soup_kitchen_rounded,
                    color: colorScheme.primary,
                  ),
                  title: Text(l10n.appTitle),
                  subtitle: Text(l10n.settingsAboutSubtitle),
                  trailing: Text(
                    'v1.5.0',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.offline_pin_outlined,
                    color: colorScheme.secondary,
                  ),
                  title: Text(l10n.settingsOfflineTitle),
                  subtitle: Text(l10n.settingsOfflineSubtitle),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
