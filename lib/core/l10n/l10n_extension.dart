import 'package:material_ui/material_ui.dart';

import '../../features/importer/data/recipe_import_service.dart';
import '../../features/importer/importer_providers.dart';
import '../../features/pantry/pantry_catalog.dart';
import '../../l10n/generated/app_localizations.dart';
import '../models/diet_tag.dart';
import '../models/meal_plan.dart';

export '../../l10n/generated/app_localizations.dart';

/// Resolves the app locale respecting `en` and `es` and falling back to Spanish (`es`)
/// for any other device language.
Locale resolveChefIaLocale(
  Locale? deviceLocale,
  Iterable<Locale> supportedLocales,
) {
  final langCode = deviceLocale?.languageCode.toLowerCase();
  if (langCode == 'en') return const Locale('en');
  return const Locale('es');
}

/// Preferred-locale list resolver so primary device language (or explicit [MaterialApp.locale])
/// wins and unsupported languages like French/Portuguese fall back to Spanish (`es`).
Locale resolveChefIaLocaleList(
  List<Locale>? deviceLocales,
  Iterable<Locale> supportedLocales,
) {
  final primary = (deviceLocales != null && deviceLocales.isNotEmpty)
      ? deviceLocales.first
      : null;
  return resolveChefIaLocale(primary, supportedLocales);
}

extension ChefIaL10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

extension LocalizedDietTag on DietTag {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    DietTag.keto => l10n.dietKeto,
    DietTag.sinAzucar => l10n.dietSugarFree,
    DietTag.vegetariana => l10n.dietVegetarian,
    DietTag.vegana => l10n.dietVegan,
    DietTag.altaProteina => l10n.dietHighProtein,
  };
}

extension LocalizedImportProgressStep on ImportProgressStep {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    ImportProgressStep.analyzingLink => l10n.importerStepAnalyzing,
    ImportProgressStep.extractingVideo => l10n.importerStepExtracting,
    ImportProgressStep.parsingWithAi => l10n.importerStepParsing,
  };
}

extension LocalizedPantryCategory on PantryCategory {
  String localizedTitle(AppLocalizations l10n) => switch (id) {
    'proteinas' => l10n.pantryCatProteins,
    'carbohidratos' => l10n.pantryCatComplexCarbs,
    'verduras' => l10n.pantryCatVegetables,
    'frutas' => l10n.pantryCatFruits,
    'lacteos_huevos' => l10n.pantryCatDairyEggs,
    'grasas_salsas' => l10n.pantryCatFatsSauces,
    'basicos_especias' => l10n.pantryCatBasicsSpices,
    _ => title,
  };
}

extension LocalizedImportErrorKind on RecipeImportErrorKind {
  String? localizedMessage(AppLocalizations l10n) => switch (this) {
    RecipeImportErrorKind.missingApiKey => l10n.byokMissingKeyMessage,
    RecipeImportErrorKind.invalidApiKey => l10n.byokInvalidKeyMessage,
    RecipeImportErrorKind.serviceUnavailable => l10n.backendWakingOrUnavailable,
    RecipeImportErrorKind.ocrNetworkError => l10n.importerOcrNetworkError,
    RecipeImportErrorKind.malformedResponse => l10n.importerOcrMalformed,
    RecipeImportErrorKind.rateLimited => l10n.backendRateLimited,
    _ => null,
  };
}

extension LocalizedMealSlot on MealSlot {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    MealSlot.breakfast => l10n.mealSlotBreakfast,
    MealSlot.lunch => l10n.mealSlotLunch,
    MealSlot.dinner => l10n.mealSlotDinner,
    MealSlot.snack => l10n.mealSlotSnack,
  };
}

String localizedWeekdayShort(int dayOfWeek, AppLocalizations l10n) {
  return switch (dayOfWeek) {
    1 => l10n.weekdayMonShort,
    2 => l10n.weekdayTueShort,
    3 => l10n.weekdayWedShort,
    4 => l10n.weekdayThuShort,
    5 => l10n.weekdayFriShort,
    6 => l10n.weekdaySatShort,
    7 => l10n.weekdaySunShort,
    _ => l10n.weekdayMonShort,
  };
}

String localizedWeekdayFull(int dayOfWeek, AppLocalizations l10n) {
  return switch (dayOfWeek) {
    1 => l10n.weekdayMon,
    2 => l10n.weekdayTue,
    3 => l10n.weekdayWed,
    4 => l10n.weekdayThu,
    5 => l10n.weekdayFri,
    6 => l10n.weekdaySat,
    7 => l10n.weekdaySun,
    _ => l10n.weekdayMon,
  };
}

/// Maps internal Spanish meal category keys (`Todas`, `Desayuno`, `Almuerzo`, `Cena`, `Dulce`)
/// to their localized display label.
String localizedExploreCategory(String rawCategory, AppLocalizations l10n) {
  return switch (rawCategory) {
    'Todas' => l10n.categoryAll,
    'Desayuno' || 'Desayunos' => l10n.categoryBreakfast,
    'Almuerzo' || 'Almuerzos' => l10n.categoryLunch,
    'Cena' || 'Cenas' => l10n.categoryDinner,
    'Dulce' || 'Postres' => l10n.categorySweet,
    _ => rawCategory,
  };
}
