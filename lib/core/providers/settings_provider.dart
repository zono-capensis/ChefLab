import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/api_config.dart';
import '../models/models.dart';
import '../services/local_storage_service.dart';

/// User-selected app language mode persisted in SharedPreferences.
enum AppLanguage {
  system,
  es,
  en;

  String? get localeCode => switch (this) {
    AppLanguage.system => null,
    AppLanguage.es => 'es',
    AppLanguage.en => 'en',
  };

  Locale? get locale => switch (this) {
    AppLanguage.system => null,
    AppLanguage.es => const Locale('es'),
    AppLanguage.en => const Locale('en'),
  };

  static AppLanguage fromCode(String? code) {
    return switch (code?.trim().toLowerCase()) {
      'es' => AppLanguage.es,
      'en' => AppLanguage.en,
      _ => AppLanguage.system,
    };
  }
}

/// User preferences persisted offline via SharedPreferences.
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.defaultUnit = MeasurementUnit.cups,
    this.language = AppLanguage.system,
    this.importApiBaseUrl = ApiConfig.defaultImportApiBaseUrl,
    this.hasCustomImportApiUrl = false,
  });

  final ThemeMode themeMode;
  final MeasurementUnit defaultUnit;
  final AppLanguage language;
  final String importApiBaseUrl;
  final bool hasCustomImportApiUrl;

  /// Resolves the active `'es'` or `'en'` language code (for backend AI prompts),
  /// falling back to `'es'` when the device uses an unsupported language.
  String get effectiveLanguageCode {
    final explicit = language.localeCode;
    if (explicit != null) return explicit;
    final systemLang = PlatformDispatcher.instance.locale.languageCode
        .toLowerCase();
    return systemLang == 'en' ? 'en' : 'es';
  }

  AppSettings copyWith({
    ThemeMode? themeMode,
    MeasurementUnit? defaultUnit,
    AppLanguage? language,
    String? importApiBaseUrl,
    bool? hasCustomImportApiUrl,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      defaultUnit: defaultUnit ?? this.defaultUnit,
      language: language ?? this.language,
      importApiBaseUrl: importApiBaseUrl ?? this.importApiBaseUrl,
      hasCustomImportApiUrl:
          hasCustomImportApiUrl ?? this.hasCustomImportApiUrl,
    );
  }
}

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final storage = ref.watch(localStorageServiceProvider);
    final customUrl = storage.loadImportApiBaseUrl();
    final hasMigrated = storage.hasMigratedProdBackendUrl();
    final resolved = ApiConfig.resolveStartupBaseUrl(
      storedUrl: customUrl,
      isReleaseMode: kReleaseMode,
      hasMigratedProdUrl: hasMigrated,
    );

    if (resolved.wasMigrated) {
      storage.saveImportApiBaseUrl(resolved.url);
      storage.markMigratedProdBackendUrl();
    } else if (!hasMigrated) {
      storage.markMigratedProdBackendUrl();
    }

    return AppSettings(
      themeMode: storage.loadThemeMode(),
      defaultUnit: storage.loadDefaultUnit(),
      language: AppLanguage.fromCode(storage.loadLocaleCode()),
      importApiBaseUrl: resolved.url,
      hasCustomImportApiUrl: resolved.isCustom,
    );
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    ref.read(localStorageServiceProvider).saveThemeMode(mode);
  }

  void setDefaultUnit(MeasurementUnit unit) {
    state = state.copyWith(defaultUnit: unit);
    ref.read(localStorageServiceProvider).saveDefaultUnit(unit);
  }

  void setLanguage(AppLanguage language) {
    state = state.copyWith(language: language);
    ref.read(localStorageServiceProvider).saveLocaleCode(language.localeCode);
  }

  void setImportApiBaseUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      resetImportApiBaseUrl();
      return;
    }
    final normalized = ApiConfig.normalizeBaseUrl(trimmed);
    final defaultUrl = ApiConfig.normalizeBaseUrl(
      ApiConfig.defaultImportApiBaseUrl,
    );
    state = state.copyWith(
      importApiBaseUrl: normalized,
      hasCustomImportApiUrl: normalized != defaultUrl,
    );
    ref.read(localStorageServiceProvider).saveImportApiBaseUrl(normalized);
  }

  void resetImportApiBaseUrl() {
    final defaultUrl = ApiConfig.normalizeBaseUrl(
      ApiConfig.defaultImportApiBaseUrl,
    );
    state = state.copyWith(
      importApiBaseUrl: defaultUrl,
      hasCustomImportApiUrl: false,
    );
    ref.read(localStorageServiceProvider).saveImportApiBaseUrl(null);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
