import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In es, this message translates to:
  /// **'ChefLab'**
  String get appTitle;

  /// No description provided for @splashTagline.
  ///
  /// In es, this message translates to:
  /// **'Tu cocina inteligente'**
  String get splashTagline;

  /// No description provided for @commonCancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get commonCancel;

  /// No description provided for @commonGoToSettings.
  ///
  /// In es, this message translates to:
  /// **'Ir a Ajustes'**
  String get commonGoToSettings;

  /// No description provided for @navExplore.
  ///
  /// In es, this message translates to:
  /// **'Explorar'**
  String get navExplore;

  /// No description provided for @navImport.
  ///
  /// In es, this message translates to:
  /// **'Importar'**
  String get navImport;

  /// No description provided for @navSaved.
  ///
  /// In es, this message translates to:
  /// **'Mis recetas'**
  String get navSaved;

  /// No description provided for @navPantry.
  ///
  /// In es, this message translates to:
  /// **'Mi despensa'**
  String get navPantry;

  /// No description provided for @navSettings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get navSettings;

  /// No description provided for @categoryAll.
  ///
  /// In es, this message translates to:
  /// **'Todas'**
  String get categoryAll;

  /// No description provided for @categoryBreakfast.
  ///
  /// In es, this message translates to:
  /// **'Desayuno'**
  String get categoryBreakfast;

  /// No description provided for @categoryLunch.
  ///
  /// In es, this message translates to:
  /// **'Almuerzo'**
  String get categoryLunch;

  /// No description provided for @categoryDinner.
  ///
  /// In es, this message translates to:
  /// **'Cena'**
  String get categoryDinner;

  /// No description provided for @categorySweet.
  ///
  /// In es, this message translates to:
  /// **'Dulce'**
  String get categorySweet;

  /// No description provided for @dietKeto.
  ///
  /// In es, this message translates to:
  /// **'Keto'**
  String get dietKeto;

  /// No description provided for @dietSugarFree.
  ///
  /// In es, this message translates to:
  /// **'Sin azúcar'**
  String get dietSugarFree;

  /// No description provided for @dietVegetarian.
  ///
  /// In es, this message translates to:
  /// **'Vegetariana'**
  String get dietVegetarian;

  /// No description provided for @dietVegan.
  ///
  /// In es, this message translates to:
  /// **'Vegana'**
  String get dietVegan;

  /// No description provided for @dietHighProtein.
  ///
  /// In es, this message translates to:
  /// **'Alta en proteína'**
  String get dietHighProtein;

  /// No description provided for @exploreSubtitle.
  ///
  /// In es, this message translates to:
  /// **'¿Qué vamos a cocinar hoy?'**
  String get exploreSubtitle;

  /// No description provided for @explorePantryChip.
  ///
  /// In es, this message translates to:
  /// **'Mi despensa'**
  String get explorePantryChip;

  /// No description provided for @explorePantryChipCount.
  ///
  /// In es, this message translates to:
  /// **'Mi despensa ({count})'**
  String explorePantryChipCount(int count);

  /// No description provided for @exploreSearchHint.
  ///
  /// In es, this message translates to:
  /// **'Buscar recetas en línea o ingredientes...'**
  String get exploreSearchHint;

  /// No description provided for @exploreClearSearchTooltip.
  ///
  /// In es, this message translates to:
  /// **'Limpiar búsqueda'**
  String get exploreClearSearchTooltip;

  /// No description provided for @exploreSearchingOnline.
  ///
  /// In es, this message translates to:
  /// **'Buscando recetas en línea...'**
  String get exploreSearchingOnline;

  /// No description provided for @exploreEmptyTitle.
  ///
  /// In es, this message translates to:
  /// **'No encontramos recetas con ese filtro'**
  String get exploreEmptyTitle;

  /// No description provided for @exploreEmptyWithQuery.
  ///
  /// In es, this message translates to:
  /// **'No encontramos resultados en línea para \"{query}\". Puedes generar 5 recetas al instante con IA.'**
  String exploreEmptyWithQuery(String query);

  /// No description provided for @exploreEmptyDefault.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otro ingrediente o vuelve a explorar todas las categorías.'**
  String get exploreEmptyDefault;

  /// No description provided for @exploreGeneratingWithAi.
  ///
  /// In es, this message translates to:
  /// **'Generando 5 recetas con IA...'**
  String get exploreGeneratingWithAi;

  /// No description provided for @exploreGenerateForQuery.
  ///
  /// In es, this message translates to:
  /// **'Generar 5 recetas con IA para \"{query}\"'**
  String exploreGenerateForQuery(String query);

  /// No description provided for @exploreNotWhatLookingFor.
  ///
  /// In es, this message translates to:
  /// **'¿No es lo que buscas? Genera 5 recetas con IA para \"{query}\"'**
  String exploreNotWhatLookingFor(String query);

  /// No description provided for @exploreMinCharsToGenerate.
  ///
  /// In es, this message translates to:
  /// **'Escribe al menos 2 caracteres para generar una receta con ChefLab.'**
  String get exploreMinCharsToGenerate;

  /// No description provided for @exploreClearFilters.
  ///
  /// In es, this message translates to:
  /// **'Limpiar filtros'**
  String get exploreClearFilters;

  /// No description provided for @exploreWithYourIngredients.
  ///
  /// In es, this message translates to:
  /// **'Con tus ingredientes'**
  String get exploreWithYourIngredients;

  /// No description provided for @exploreWithYourIngredientsSub.
  ///
  /// In es, this message translates to:
  /// **'Ordenadas por mayor número de coincidencias con tu despensa'**
  String get exploreWithYourIngredientsSub;

  /// No description provided for @exploreWithYourIngredientsEmpty.
  ///
  /// In es, this message translates to:
  /// **'Ninguna receta de esta vista coincide aún con tu despensa'**
  String get exploreWithYourIngredientsEmpty;

  /// No description provided for @exploreMoreInspiration.
  ///
  /// In es, this message translates to:
  /// **'Más inspiración'**
  String get exploreMoreInspiration;

  /// No description provided for @exploreOtherRecipes.
  ///
  /// In es, this message translates to:
  /// **'Otras recetas para descubrir'**
  String get exploreOtherRecipes;

  /// No description provided for @exploreOtherRecipesSub.
  ///
  /// In es, this message translates to:
  /// **'Sin coincidencias directas con tu despensa'**
  String get exploreOtherRecipesSub;

  /// No description provided for @exploreDiscoverRecipes.
  ///
  /// In es, this message translates to:
  /// **'Descubre recetas'**
  String get exploreDiscoverRecipes;

  /// No description provided for @exploreShuffle.
  ///
  /// In es, this message translates to:
  /// **'Mezclar'**
  String get exploreShuffle;

  /// No description provided for @exploreRecipeCountOne.
  ///
  /// In es, this message translates to:
  /// **'1 receta'**
  String get exploreRecipeCountOne;

  /// No description provided for @exploreRecipeCountMany.
  ///
  /// In es, this message translates to:
  /// **'{count} recetas'**
  String exploreRecipeCountMany(int count);

  /// No description provided for @exploreRetry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get exploreRetry;

  /// No description provided for @explorePostWorkoutKcal.
  ///
  /// In es, this message translates to:
  /// **'Post-entreno: ~{kcal} kcal quemadas'**
  String explorePostWorkoutKcal(int kcal);

  /// No description provided for @explorePostWorkoutDefault.
  ///
  /// In es, this message translates to:
  /// **'Post-entreno: recetas recomendadas para recuperarte'**
  String get explorePostWorkoutDefault;

  /// No description provided for @explorePostWorkoutSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Sugerencias de recuperación desde FormLab'**
  String get explorePostWorkoutSubtitle;

  /// No description provided for @explorePostWorkoutDismissTooltip.
  ///
  /// In es, this message translates to:
  /// **'Ocultar aviso post-entreno'**
  String get explorePostWorkoutDismissTooltip;

  /// No description provided for @recipeCardRemoveTooltip.
  ///
  /// In es, this message translates to:
  /// **'Quitar de Mis Recetas'**
  String get recipeCardRemoveTooltip;

  /// No description provided for @recipeCardSaveTooltip.
  ///
  /// In es, this message translates to:
  /// **'Guardar en Mis Recetas'**
  String get recipeCardSaveTooltip;

  /// No description provided for @recipeCardPantryMatchOne.
  ///
  /// In es, this message translates to:
  /// **'Tienes 1 ingrediente'**
  String get recipeCardPantryMatchOne;

  /// No description provided for @recipeCardPantryMatchMany.
  ///
  /// In es, this message translates to:
  /// **'Tienes {count} ingredientes'**
  String recipeCardPantryMatchMany(int count);

  /// No description provided for @recipeCardServingsOne.
  ///
  /// In es, this message translates to:
  /// **'1 porción'**
  String get recipeCardServingsOne;

  /// No description provided for @recipeCardServingsMany.
  ///
  /// In es, this message translates to:
  /// **'{count} porciones'**
  String recipeCardServingsMany(int count);

  /// No description provided for @snackRemovedFromSaved.
  ///
  /// In es, this message translates to:
  /// **'Quitaste \"{title}\" de Mis recetas.'**
  String snackRemovedFromSaved(String title);

  /// No description provided for @snackSavedToSaved.
  ///
  /// In es, this message translates to:
  /// **'\"{title}\" guardada en Mis recetas.'**
  String snackSavedToSaved(String title);

  /// No description provided for @savedTitle.
  ///
  /// In es, this message translates to:
  /// **'Mis Recetas'**
  String get savedTitle;

  /// No description provided for @savedShoppingChip.
  ///
  /// In es, this message translates to:
  /// **'Compras'**
  String get savedShoppingChip;

  /// No description provided for @savedShoppingChipCount.
  ///
  /// In es, this message translates to:
  /// **'Compras ({count})'**
  String savedShoppingChipCount(int count);

  /// No description provided for @savedEmptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Aún no tienes recetas guardadas'**
  String get savedEmptyTitle;

  /// No description provided for @savedEmptyBody.
  ///
  /// In es, this message translates to:
  /// **'Guarda tus platos favoritos desde Explorar o importa un enlace para tenerlos siempre a mano.'**
  String get savedEmptyBody;

  /// No description provided for @savedExploreButton.
  ///
  /// In es, this message translates to:
  /// **'Explorar recetas'**
  String get savedExploreButton;

  /// No description provided for @pantryTitle.
  ///
  /// In es, this message translates to:
  /// **'Mi despensa'**
  String get pantryTitle;

  /// No description provided for @pantryViewRecipes.
  ///
  /// In es, this message translates to:
  /// **'Ver recetas'**
  String get pantryViewRecipes;

  /// No description provided for @pantryClearTooltip.
  ///
  /// In es, this message translates to:
  /// **'Vaciar Mi despensa'**
  String get pantryClearTooltip;

  /// No description provided for @pantryClearedSnack.
  ///
  /// In es, this message translates to:
  /// **'Se vació Mi despensa.'**
  String get pantryClearedSnack;

  /// No description provided for @pantryBannerEmpty.
  ///
  /// In es, this message translates to:
  /// **'Marca los ingredientes que tienes en casa y en Explorar verás primero recetas que puedes cocinar hoy.'**
  String get pantryBannerEmpty;

  /// No description provided for @pantryBannerCountOne.
  ///
  /// In es, this message translates to:
  /// **'Tienes 1 ingrediente en casa. Explorar ya prioriza recetas con tus coincidencias.'**
  String get pantryBannerCountOne;

  /// No description provided for @pantryBannerCountMany.
  ///
  /// In es, this message translates to:
  /// **'Tienes {count} ingredientes en casa. Explorar ya prioriza recetas con tus coincidencias.'**
  String pantryBannerCountMany(int count);

  /// No description provided for @pantrySearchHint.
  ///
  /// In es, this message translates to:
  /// **'Buscar o añadir ingrediente...'**
  String get pantrySearchHint;

  /// No description provided for @pantryAddButton.
  ///
  /// In es, this message translates to:
  /// **'Añadir'**
  String get pantryAddButton;

  /// No description provided for @pantryQuickAdd.
  ///
  /// In es, this message translates to:
  /// **'Añadir \"{name}\" a Mi despensa'**
  String pantryQuickAdd(String name);

  /// No description provided for @pantryAddedSnack.
  ///
  /// In es, this message translates to:
  /// **'{emoji} {name} agregado a Mi despensa.'**
  String pantryAddedSnack(String emoji, String name);

  /// No description provided for @pantryAlreadyAddedSnack.
  ///
  /// In es, this message translates to:
  /// **'{emoji} {name} ya está en Mi despensa.'**
  String pantryAlreadyAddedSnack(String emoji, String name);

  /// No description provided for @pantryInYourPantry.
  ///
  /// In es, this message translates to:
  /// **'En tu despensa'**
  String get pantryInYourPantry;

  /// No description provided for @pantryNoSelectedMatch.
  ///
  /// In es, this message translates to:
  /// **'Ningún ingrediente marcado coincide con \"{query}\".'**
  String pantryNoSelectedMatch(String query);

  /// No description provided for @pantryRemoveChipTooltip.
  ///
  /// In es, this message translates to:
  /// **'Quitar de Mi despensa'**
  String get pantryRemoveChipTooltip;

  /// No description provided for @pantryNotFoundTitle.
  ///
  /// In es, this message translates to:
  /// **'No encontramos \"{query}\" en el catálogo'**
  String pantryNotFoundTitle(String query);

  /// No description provided for @pantryNotFoundBody.
  ///
  /// In es, this message translates to:
  /// **'Puedes agregarlo como ingrediente personalizado con el botón de arriba.'**
  String get pantryNotFoundBody;

  /// No description provided for @pantrySelectAll.
  ///
  /// In es, this message translates to:
  /// **'Marcar todas'**
  String get pantrySelectAll;

  /// No description provided for @pantryDeselectAll.
  ///
  /// In es, this message translates to:
  /// **'Desmarcar todas'**
  String get pantryDeselectAll;

  /// No description provided for @pantryCatProteins.
  ///
  /// In es, this message translates to:
  /// **'Proteínas'**
  String get pantryCatProteins;

  /// No description provided for @pantryCatComplexCarbs.
  ///
  /// In es, this message translates to:
  /// **'Carbohidratos complejos'**
  String get pantryCatComplexCarbs;

  /// No description provided for @pantryCatVegetables.
  ///
  /// In es, this message translates to:
  /// **'Verduras'**
  String get pantryCatVegetables;

  /// No description provided for @pantryCatFruits.
  ///
  /// In es, this message translates to:
  /// **'Frutas'**
  String get pantryCatFruits;

  /// No description provided for @pantryCatDairyEggs.
  ///
  /// In es, this message translates to:
  /// **'Lácteos y huevos'**
  String get pantryCatDairyEggs;

  /// No description provided for @pantryCatFatsSauces.
  ///
  /// In es, this message translates to:
  /// **'Grasas, aceites y salsas'**
  String get pantryCatFatsSauces;

  /// No description provided for @pantryCatBasicsSpices.
  ///
  /// In es, this message translates to:
  /// **'Básicos y especias'**
  String get pantryCatBasicsSpices;

  /// No description provided for @importerTitle.
  ///
  /// In es, this message translates to:
  /// **'Importar receta'**
  String get importerTitle;

  /// No description provided for @importerHeroTitle.
  ///
  /// In es, this message translates to:
  /// **'Convierte cualquier video o blog en una receta clara'**
  String get importerHeroTitle;

  /// No description provided for @importerHeroBody.
  ///
  /// In es, this message translates to:
  /// **'Pega un enlace de YouTube, Instagram, TikTok, Facebook o cualquier blog/sitio web de recetas (JSON-LD sin gastar cuota + fallback con IA).'**
  String get importerHeroBody;

  /// No description provided for @importerReceivedFromShare.
  ///
  /// In es, this message translates to:
  /// **'Enlace recibido desde otra aplicación.'**
  String get importerReceivedFromShare;

  /// No description provided for @importerLinkLabel.
  ///
  /// In es, this message translates to:
  /// **'Enlace del video o sitio web'**
  String get importerLinkLabel;

  /// No description provided for @importerClearLinkTooltip.
  ///
  /// In es, this message translates to:
  /// **'Borrar enlace'**
  String get importerClearLinkTooltip;

  /// No description provided for @importerPasteTooltip.
  ///
  /// In es, this message translates to:
  /// **'Pegar del portapapeles'**
  String get importerPasteTooltip;

  /// No description provided for @importerClipboardEmpty.
  ///
  /// In es, this message translates to:
  /// **'El portapapeles está vacío.'**
  String get importerClipboardEmpty;

  /// No description provided for @importerDetectedPlatform.
  ///
  /// In es, this message translates to:
  /// **'Plataforma detectada:'**
  String get importerDetectedPlatform;

  /// No description provided for @importerButtonImporting.
  ///
  /// In es, this message translates to:
  /// **'Importando...'**
  String get importerButtonImporting;

  /// No description provided for @importerButtonImport.
  ///
  /// In es, this message translates to:
  /// **'Importar receta'**
  String get importerButtonImport;

  /// No description provided for @importerButtonPaste.
  ///
  /// In es, this message translates to:
  /// **'Pegar'**
  String get importerButtonPaste;

  /// No description provided for @importerServerLabel.
  ///
  /// In es, this message translates to:
  /// **'Servidor: {url}'**
  String importerServerLabel(String url);

  /// No description provided for @importerChangeServer.
  ///
  /// In es, this message translates to:
  /// **'Cambiar'**
  String get importerChangeServer;

  /// No description provided for @importerSavedSnack.
  ///
  /// In es, this message translates to:
  /// **'\"{title}\" guardada en Mis Recetas'**
  String importerSavedSnack(String title);

  /// No description provided for @importerViewAction.
  ///
  /// In es, this message translates to:
  /// **'Ver'**
  String get importerViewAction;

  /// No description provided for @importerProcessingVideo.
  ///
  /// In es, this message translates to:
  /// **'Procesando video de {platform}'**
  String importerProcessingVideo(String platform);

  /// No description provided for @importerSocialNetwork.
  ///
  /// In es, this message translates to:
  /// **'red social'**
  String get importerSocialNetwork;

  /// No description provided for @importerStepAnalyzing.
  ///
  /// In es, this message translates to:
  /// **'Analizando enlace...'**
  String get importerStepAnalyzing;

  /// No description provided for @importerStepExtracting.
  ///
  /// In es, this message translates to:
  /// **'Extrayendo información del video...'**
  String get importerStepExtracting;

  /// No description provided for @importerStepParsing.
  ///
  /// In es, this message translates to:
  /// **'Interpretando ingredientes y nutrición con IA...'**
  String get importerStepParsing;

  /// No description provided for @importerGoToSettings.
  ///
  /// In es, this message translates to:
  /// **'Ir a Ajustes'**
  String get importerGoToSettings;

  /// No description provided for @importerConfigureServer.
  ///
  /// In es, this message translates to:
  /// **'Configurar servidor'**
  String get importerConfigureServer;

  /// No description provided for @importerPreviewHeader.
  ///
  /// In es, this message translates to:
  /// **'Vista previa editable'**
  String get importerPreviewHeader;

  /// No description provided for @importerPreviewReady.
  ///
  /// In es, this message translates to:
  /// **'Revisa y ajusta antes de guardar'**
  String get importerPreviewReady;

  /// No description provided for @importerPreviewTitleLabel.
  ///
  /// In es, this message translates to:
  /// **'Título de la receta'**
  String get importerPreviewTitleLabel;

  /// No description provided for @importerPreviewServings.
  ///
  /// In es, this message translates to:
  /// **'Porciones'**
  String get importerPreviewServings;

  /// No description provided for @importerPreviewIngredients.
  ///
  /// In es, this message translates to:
  /// **'Ingredientes ({count})'**
  String importerPreviewIngredients(int count);

  /// No description provided for @importerEditIngredientTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar ingrediente'**
  String get importerEditIngredientTitle;

  /// No description provided for @importerIngredientLabel.
  ///
  /// In es, this message translates to:
  /// **'Ingrediente'**
  String get importerIngredientLabel;

  /// No description provided for @importerAmountLabel.
  ///
  /// In es, this message translates to:
  /// **'Cantidad'**
  String get importerAmountLabel;

  /// No description provided for @importerUnitLabel.
  ///
  /// In es, this message translates to:
  /// **'Unidad'**
  String get importerUnitLabel;

  /// No description provided for @importerAddIngredientHint.
  ///
  /// In es, this message translates to:
  /// **'Agregar ingrediente rápido...'**
  String get importerAddIngredientHint;

  /// No description provided for @importerSaveToLibrary.
  ///
  /// In es, this message translates to:
  /// **'Guardar en Mis Recetas'**
  String get importerSaveToLibrary;

  /// No description provided for @importerSavedInLibrary.
  ///
  /// In es, this message translates to:
  /// **'Guardada en Mis Recetas'**
  String get importerSavedInLibrary;

  /// No description provided for @importerOpenDetail.
  ///
  /// In es, this message translates to:
  /// **'Ver detalle'**
  String get importerOpenDetail;

  /// No description provided for @importerImportAnother.
  ///
  /// In es, this message translates to:
  /// **'Importar otra'**
  String get importerImportAnother;

  /// No description provided for @importerCancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get importerCancel;

  /// No description provided for @importerSave.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get importerSave;

  /// No description provided for @settingsTitle.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get settingsTitle;

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In es, this message translates to:
  /// **'Apariencia'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsThemeTitle.
  ///
  /// In es, this message translates to:
  /// **'Tema de la aplicación'**
  String get settingsThemeTitle;

  /// No description provided for @settingsThemeSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Elige entre claro, oscuro o seguir el tema del dispositivo.'**
  String get settingsThemeSubtitle;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In es, this message translates to:
  /// **'Sistema'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In es, this message translates to:
  /// **'Claro'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In es, this message translates to:
  /// **'Oscuro'**
  String get settingsThemeDark;

  /// No description provided for @settingsSectionLanguage.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get settingsSectionLanguage;

  /// No description provided for @settingsLanguageTitle.
  ///
  /// In es, this message translates to:
  /// **'Idioma de la aplicación'**
  String get settingsLanguageTitle;

  /// No description provided for @settingsLanguageSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Cambia el idioma de la interfaz y las recetas generadas con IA en tiempo real.'**
  String get settingsLanguageSubtitle;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In es, this message translates to:
  /// **'Sistema'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLanguageSpanish.
  ///
  /// In es, this message translates to:
  /// **'Español'**
  String get settingsLanguageSpanish;

  /// No description provided for @settingsLanguageEnglish.
  ///
  /// In es, this message translates to:
  /// **'Inglés'**
  String get settingsLanguageEnglish;

  /// No description provided for @settingsSectionKitchen.
  ///
  /// In es, this message translates to:
  /// **'Cocina y medidas'**
  String get settingsSectionKitchen;

  /// No description provided for @settingsUnitTitle.
  ///
  /// In es, this message translates to:
  /// **'Unidad predeterminada'**
  String get settingsUnitTitle;

  /// No description provided for @settingsUnitSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Se aplicará automáticamente al abrir cualquier receta.'**
  String get settingsUnitSubtitle;

  /// No description provided for @settingsUnitCups.
  ///
  /// In es, this message translates to:
  /// **'Tazas y cdas'**
  String get settingsUnitCups;

  /// No description provided for @settingsUnitMetric.
  ///
  /// In es, this message translates to:
  /// **'g / ml'**
  String get settingsUnitMetric;

  /// No description provided for @settingsUnitImperial.
  ///
  /// In es, this message translates to:
  /// **'oz / °F'**
  String get settingsUnitImperial;

  /// No description provided for @settingsSectionServer.
  ///
  /// In es, this message translates to:
  /// **'Servidor de importación'**
  String get settingsSectionServer;

  /// No description provided for @settingsServerTitle.
  ///
  /// In es, this message translates to:
  /// **'URL del backend FastAPI'**
  String get settingsServerTitle;

  /// No description provided for @settingsServerSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Por defecto apunta al backend en producción. Para depurar en local usa http://10.0.2.2:8000 o la IP Wi-Fi de tu PC.'**
  String get settingsServerSubtitle;

  /// No description provided for @settingsServerFieldLabel.
  ///
  /// In es, this message translates to:
  /// **'URL del servidor'**
  String get settingsServerFieldLabel;

  /// No description provided for @settingsServerInvalidUrl.
  ///
  /// In es, this message translates to:
  /// **'La URL debe comenzar con http:// o https:// (ej. https://chefia-iodb.onrender.com).'**
  String get settingsServerInvalidUrl;

  /// No description provided for @settingsServerSavedSnack.
  ///
  /// In es, this message translates to:
  /// **'URL del servidor guardada: {url}'**
  String settingsServerSavedSnack(String url);

  /// No description provided for @settingsServerResetSnack.
  ///
  /// In es, this message translates to:
  /// **'URL restablecida a {url}'**
  String settingsServerResetSnack(String url);

  /// No description provided for @settingsServerSaveBtn.
  ///
  /// In es, this message translates to:
  /// **'Guardar URL'**
  String get settingsServerSaveBtn;

  /// No description provided for @settingsServerTestingBtn.
  ///
  /// In es, this message translates to:
  /// **'Probando...'**
  String get settingsServerTestingBtn;

  /// No description provided for @settingsServerTestBtn.
  ///
  /// In es, this message translates to:
  /// **'Probar'**
  String get settingsServerTestBtn;

  /// No description provided for @settingsServerResetBtn.
  ///
  /// In es, this message translates to:
  /// **'Restablecer'**
  String get settingsServerResetBtn;

  /// No description provided for @settingsServerTestOk.
  ///
  /// In es, this message translates to:
  /// **'Conexión exitosa con {url}'**
  String settingsServerTestOk(String url);

  /// No description provided for @settingsServerTestFail.
  ///
  /// In es, this message translates to:
  /// **'El servicio de IA en {url} no está disponible o está despertando, intenta en unos segundos.'**
  String settingsServerTestFail(String url);

  /// No description provided for @settingsSectionGeminiKey.
  ///
  /// In es, this message translates to:
  /// **'API Key de Gemini'**
  String get settingsSectionGeminiKey;

  /// No description provided for @settingsGeminiKeyTitle.
  ///
  /// In es, this message translates to:
  /// **'Tu clave personal de Gemini'**
  String get settingsGeminiKeyTitle;

  /// No description provided for @settingsGeminiKeyActive.
  ///
  /// In es, this message translates to:
  /// **'Activa: lista para usar funciones con IA.'**
  String get settingsGeminiKeyActive;

  /// No description provided for @settingsGeminiKeyRequired.
  ///
  /// In es, this message translates to:
  /// **'Requerida para generar, adaptar, traducir e importar recetas con IA.'**
  String get settingsGeminiKeyRequired;

  /// No description provided for @settingsGeminiKeyHelp.
  ///
  /// In es, this message translates to:
  /// **'Puedes crear una API key gratis en Google AI Studio (aistudio.google.com). Tu clave solo se guarda de forma segura en este dispositivo y nunca se almacena en el servidor.'**
  String get settingsGeminiKeyHelp;

  /// No description provided for @settingsGeminiOpenAiStudio.
  ///
  /// In es, this message translates to:
  /// **'Abrir aistudio.google.com'**
  String get settingsGeminiOpenAiStudio;

  /// No description provided for @settingsGeminiOpenBrowserFallback.
  ///
  /// In es, this message translates to:
  /// **'Abre aistudio.google.com desde tu navegador.'**
  String get settingsGeminiOpenBrowserFallback;

  /// No description provided for @settingsGeminiFieldLabel.
  ///
  /// In es, this message translates to:
  /// **'Clave de Google AI Studio (AIza...)'**
  String get settingsGeminiFieldLabel;

  /// No description provided for @settingsGeminiShowTooltip.
  ///
  /// In es, this message translates to:
  /// **'Mostrar API key'**
  String get settingsGeminiShowTooltip;

  /// No description provided for @settingsGeminiHideTooltip.
  ///
  /// In es, this message translates to:
  /// **'Ocultar API key'**
  String get settingsGeminiHideTooltip;

  /// No description provided for @settingsGeminiSaveBtn.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get settingsGeminiSaveBtn;

  /// No description provided for @settingsGeminiDeleteBtn.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get settingsGeminiDeleteBtn;

  /// No description provided for @settingsGeminiSavedSnack.
  ///
  /// In es, this message translates to:
  /// **'API key de Gemini guardada de forma segura en este dispositivo.'**
  String get settingsGeminiSavedSnack;

  /// No description provided for @settingsGeminiDeletedSnack.
  ///
  /// In es, this message translates to:
  /// **'API key de Gemini eliminada de este dispositivo.'**
  String get settingsGeminiDeletedSnack;

  /// No description provided for @settingsGeminiEmptyTestSnack.
  ///
  /// In es, this message translates to:
  /// **'Escribe tu API key de Gemini antes de probarla.'**
  String get settingsGeminiEmptyTestSnack;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In es, this message translates to:
  /// **'Acerca de ChefLab'**
  String get settingsSectionAbout;

  /// No description provided for @settingsSectionDataBackup.
  ///
  /// In es, this message translates to:
  /// **'Datos y respaldo'**
  String get settingsSectionDataBackup;

  /// No description provided for @settingsDataBackupTitle.
  ///
  /// In es, this message translates to:
  /// **'Respaldo local en JSON'**
  String get settingsDataBackupTitle;

  /// No description provided for @settingsDataBackupSummary.
  ///
  /// In es, this message translates to:
  /// **'{recipes} recetas guardadas · {meals} comidas en plan · {pantry} en despensa'**
  String settingsDataBackupSummary(int recipes, int meals, int pantry);

  /// No description provided for @settingsDataBackupHelp.
  ///
  /// In es, this message translates to:
  /// **'Exporta o restaura tus recetas guardadas, plan semanal y Mi despensa en formato JSON versionado. Tu API key de Gemini nunca se exporta.'**
  String get settingsDataBackupHelp;

  /// No description provided for @settingsExportBackupBtn.
  ///
  /// In es, this message translates to:
  /// **'Exportar biblioteca (JSON)'**
  String get settingsExportBackupBtn;

  /// No description provided for @settingsImportBackupBtn.
  ///
  /// In es, this message translates to:
  /// **'Importar respaldo (JSON)'**
  String get settingsImportBackupBtn;

  /// No description provided for @settingsExportBackupSuccessSnack.
  ///
  /// In es, this message translates to:
  /// **'Respaldo JSON listo para guardar o compartir.'**
  String get settingsExportBackupSuccessSnack;

  /// No description provided for @settingsExportBackupCopiedSnack.
  ///
  /// In es, this message translates to:
  /// **'Respaldo JSON copiado al portapapeles.'**
  String get settingsExportBackupCopiedSnack;

  /// No description provided for @settingsImportDialogTitle.
  ///
  /// In es, this message translates to:
  /// **'Restaurar respaldo de ChefLab'**
  String get settingsImportDialogTitle;

  /// No description provided for @settingsImportDialogSummary.
  ///
  /// In es, this message translates to:
  /// **'El archivo contiene {recipes} recetas, {meals} comidas en el plan semanal y {pantry} ingredientes en despensa. ¿Cómo deseas restaurarlo?'**
  String settingsImportDialogSummary(int recipes, int meals, int pantry);

  /// No description provided for @settingsImportMergeBtn.
  ///
  /// In es, this message translates to:
  /// **'Combinar'**
  String get settingsImportMergeBtn;

  /// No description provided for @settingsImportReplaceBtn.
  ///
  /// In es, this message translates to:
  /// **'Reemplazar'**
  String get settingsImportReplaceBtn;

  /// No description provided for @settingsImportSuccessSnack.
  ///
  /// In es, this message translates to:
  /// **'Respaldo restaurado ({recipes} recetas, {meals} comidas, {pantry} en despensa).'**
  String settingsImportSuccessSnack(int recipes, int meals, int pantry);

  /// No description provided for @settingsImportErrorInvalidJson.
  ///
  /// In es, this message translates to:
  /// **'El archivo seleccionado no es un JSON válido.'**
  String get settingsImportErrorInvalidJson;

  /// No description provided for @settingsImportErrorWrongApp.
  ///
  /// In es, this message translates to:
  /// **'Este archivo no corresponde a un respaldo de ChefLab.'**
  String get settingsImportErrorWrongApp;

  /// No description provided for @settingsImportErrorUnsupportedSchema.
  ///
  /// In es, this message translates to:
  /// **'Versión de esquema de respaldo no soportada.'**
  String get settingsImportErrorUnsupportedSchema;

  /// No description provided for @settingsImportErrorEmpty.
  ///
  /// In es, this message translates to:
  /// **'El respaldo está vacío y no contiene datos para restaurar.'**
  String get settingsImportErrorEmpty;

  /// No description provided for @settingsImportErrorGeneric.
  ///
  /// In es, this message translates to:
  /// **'No se pudo leer el archivo de respaldo.'**
  String get settingsImportErrorGeneric;

  /// No description provided for @settingsAboutSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Tu asistente de cocina inteligente'**
  String get settingsAboutSubtitle;

  /// No description provided for @settingsOfflineTitle.
  ///
  /// In es, this message translates to:
  /// **'Almacenamiento local activo'**
  String get settingsOfflineTitle;

  /// No description provided for @settingsOfflineSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Tus recetas guardadas, Mi Despensa y ajustes se conservan en el dispositivo.'**
  String get settingsOfflineSubtitle;

  /// No description provided for @byokMissingKeyMessage.
  ///
  /// In es, this message translates to:
  /// **'Configura tu propia API key de Gemini en Ajustes para usar esta función.'**
  String get byokMissingKeyMessage;

  /// No description provided for @byokDialogTitle.
  ///
  /// In es, this message translates to:
  /// **'API Key de Gemini requerida'**
  String get byokDialogTitle;

  /// No description provided for @byokOnboardingTitle.
  ///
  /// In es, this message translates to:
  /// **'Configura tu clave gratuita de Gemini'**
  String get byokOnboardingTitle;

  /// No description provided for @byokOnboardingUpdateTitle.
  ///
  /// In es, this message translates to:
  /// **'Actualiza tu clave de Gemini'**
  String get byokOnboardingUpdateTitle;

  /// No description provided for @byokOnboardingSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Las funciones con IA (importar videos, generar, adaptar y traducir recetas) usan tu propia clave de Google AI Studio.'**
  String get byokOnboardingSubtitle;

  /// No description provided for @byokOnboardingInvalidNotice.
  ///
  /// In es, this message translates to:
  /// **'La clave guardada no fue aceptada o venció. Pega una clave válida para continuar.'**
  String get byokOnboardingInvalidNotice;

  /// No description provided for @byokBenefitPrivacyTitle.
  ///
  /// In es, this message translates to:
  /// **'Privacidad total'**
  String get byokBenefitPrivacyTitle;

  /// No description provided for @byokBenefitPrivacyBody.
  ///
  /// In es, this message translates to:
  /// **'Tu clave se guarda cifrada solo en este dispositivo y nunca se almacena en el servidor.'**
  String get byokBenefitPrivacyBody;

  /// No description provided for @byokBenefitFreeTitle.
  ///
  /// In es, this message translates to:
  /// **'Costo cero'**
  String get byokBenefitFreeTitle;

  /// No description provided for @byokBenefitFreeBody.
  ///
  /// In es, this message translates to:
  /// **'Crea una clave gratuita en Google AI Studio en menos de 1 minuto, sin costos ni límites compartidos.'**
  String get byokBenefitFreeBody;

  /// No description provided for @byokOfflineReassurance.
  ///
  /// In es, this message translates to:
  /// **'Sin clave puedes seguir consultando tus recetas locales, Mi despensa y enlaces desde FormLab.'**
  String get byokOfflineReassurance;

  /// No description provided for @byokOpenAiStudioBtn.
  ///
  /// In es, this message translates to:
  /// **'Abrir Google AI Studio'**
  String get byokOpenAiStudioBtn;

  /// No description provided for @byokPasteKeyTooltip.
  ///
  /// In es, this message translates to:
  /// **'Pegar clave del portapapeles'**
  String get byokPasteKeyTooltip;

  /// No description provided for @byokSaveAndContinueBtn.
  ///
  /// In es, this message translates to:
  /// **'Guardar y continuar'**
  String get byokSaveAndContinueBtn;

  /// No description provided for @byokNotNowBtn.
  ///
  /// In es, this message translates to:
  /// **'Ahora no'**
  String get byokNotNowBtn;

  /// No description provided for @byokEmptyKeyError.
  ///
  /// In es, this message translates to:
  /// **'Pega tu clave de Gemini antes de guardar.'**
  String get byokEmptyKeyError;

  /// No description provided for @byokConfigureKeyBtn.
  ///
  /// In es, this message translates to:
  /// **'Configurar API key'**
  String get byokConfigureKeyBtn;

  /// No description provided for @byokInvalidKeyMessage.
  ///
  /// In es, this message translates to:
  /// **'Tu clave de Gemini no es válida o venció. Actualízala para seguir usando la IA.'**
  String get byokInvalidKeyMessage;

  /// No description provided for @importerNoKeyBannerTitle.
  ///
  /// In es, this message translates to:
  /// **'Clave de Gemini no configurada'**
  String get importerNoKeyBannerTitle;

  /// No description provided for @importerNoKeyBannerBody.
  ///
  /// In es, this message translates to:
  /// **'Para importar recetas desde videos necesitas tu clave gratuita de Google AI Studio. Tus recetas locales funcionan sin clave.'**
  String get importerNoKeyBannerBody;

  /// No description provided for @backendWakingOrUnavailable.
  ///
  /// In es, this message translates to:
  /// **'El servicio de IA no está disponible o está despertando, intenta en unos segundos.'**
  String get backendWakingOrUnavailable;

  /// No description provided for @backendWakingHint.
  ///
  /// In es, this message translates to:
  /// **'El servicio de IA está despertando (puede tardar hasta 45 s la primera vez). Tus recetas locales siguen disponibles.'**
  String get backendWakingHint;

  /// No description provided for @backendOfflineLocalFallbackNote.
  ///
  /// In es, this message translates to:
  /// **'Mientras tanto, tus recetas locales, guardadas y los enlaces de FormLab siguen disponibles.'**
  String get backendOfflineLocalFallbackNote;

  /// No description provided for @backendRateLimited.
  ///
  /// In es, this message translates to:
  /// **'Se alcanzó temporalmente el límite de solicitudes de IA. Intenta en unos segundos.'**
  String get backendRateLimited;

  /// No description provided for @detailNotFoundTitle.
  ///
  /// In es, this message translates to:
  /// **'Receta no encontrada'**
  String get detailNotFoundTitle;

  /// No description provided for @detailNotFoundBody.
  ///
  /// In es, this message translates to:
  /// **'Esta receta ya no está disponible.'**
  String get detailNotFoundBody;

  /// No description provided for @detailBack.
  ///
  /// In es, this message translates to:
  /// **'Volver'**
  String get detailBack;

  /// No description provided for @detailShareTooltip.
  ///
  /// In es, this message translates to:
  /// **'Compartir receta'**
  String get detailShareTooltip;

  /// No description provided for @detailShareBtn.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get detailShareBtn;

  /// No description provided for @detailSaveTooltip.
  ///
  /// In es, this message translates to:
  /// **'Guardar en Mis Recetas'**
  String get detailSaveTooltip;

  /// No description provided for @detailRemoveTooltip.
  ///
  /// In es, this message translates to:
  /// **'Quitar de Mis Recetas'**
  String get detailRemoveTooltip;

  /// No description provided for @detailTranslateBtn.
  ///
  /// In es, this message translates to:
  /// **'Traducir al español'**
  String get detailTranslateBtn;

  /// No description provided for @detailTranslating.
  ///
  /// In es, this message translates to:
  /// **'Traduciendo...'**
  String get detailTranslating;

  /// No description provided for @detailTranslatedSnack.
  ///
  /// In es, this message translates to:
  /// **'Receta traducida al español. Puedes guardarla en Mis recetas.'**
  String get detailTranslatedSnack;

  /// No description provided for @detailTranslateError.
  ///
  /// In es, this message translates to:
  /// **'No pudimos traducir la receta en este momento. Inténtalo de nuevo.'**
  String get detailTranslateError;

  /// No description provided for @detailAdaptBtn.
  ///
  /// In es, this message translates to:
  /// **'Adaptar receta'**
  String get detailAdaptBtn;

  /// No description provided for @detailAdapting.
  ///
  /// In es, this message translates to:
  /// **'Adaptando...'**
  String get detailAdapting;

  /// No description provided for @detailAdaptSheetTitle.
  ///
  /// In es, this message translates to:
  /// **'Adaptar receta con ChefLab'**
  String get detailAdaptSheetTitle;

  /// No description provided for @detailAdaptSheetSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Elige la dieta objetivo. ChefLab evaluará si la adaptación tiene sentido culinario antes de modificarla.'**
  String get detailAdaptSheetSubtitle;

  /// No description provided for @detailAdaptedBannerTitle.
  ///
  /// In es, this message translates to:
  /// **'Receta adaptada a {diet}'**
  String detailAdaptedBannerTitle(String diet);

  /// No description provided for @detailViewOriginal.
  ///
  /// In es, this message translates to:
  /// **'Volver a la original'**
  String get detailViewOriginal;

  /// No description provided for @detailSaveAdapted.
  ///
  /// In es, this message translates to:
  /// **'Guardar versión adaptada'**
  String get detailSaveAdapted;

  /// No description provided for @detailAdaptedSavedSnack.
  ///
  /// In es, this message translates to:
  /// **'Versión adaptada guardada en Mis recetas.'**
  String get detailAdaptedSavedSnack;

  /// No description provided for @detailAdaptError.
  ///
  /// In es, this message translates to:
  /// **'No pudimos adaptar la receta en este momento. Inténtalo de nuevo.'**
  String get detailAdaptError;

  /// No description provided for @detailInfeasibleTitle.
  ///
  /// In es, this message translates to:
  /// **'No recomendamos adaptarla a {diet}'**
  String detailInfeasibleTitle(String diet);

  /// No description provided for @detailExploreNativeDiet.
  ///
  /// In es, this message translates to:
  /// **'Buscar recetas {diet}'**
  String detailExploreNativeDiet(String diet);

  /// No description provided for @detailCookingMode.
  ///
  /// In es, this message translates to:
  /// **'Modo Cocina'**
  String get detailCookingMode;

  /// No description provided for @detailAddToShoppingList.
  ///
  /// In es, this message translates to:
  /// **'Agregar a lista de compras'**
  String get detailAddToShoppingList;

  /// No description provided for @detailShoppingAddedSnack.
  ///
  /// In es, this message translates to:
  /// **'{count} ingredientes agregados a la Lista de Compras.'**
  String detailShoppingAddedSnack(int count);

  /// No description provided for @detailShoppingAllInPantrySnack.
  ///
  /// In es, this message translates to:
  /// **'¡Ya tienes todos los ingredientes en Mi despensa!'**
  String get detailShoppingAllInPantrySnack;

  /// No description provided for @detailViewListAction.
  ///
  /// In es, this message translates to:
  /// **'Ver lista'**
  String get detailViewListAction;

  /// No description provided for @detailServingsLabel.
  ///
  /// In es, this message translates to:
  /// **'Porciones'**
  String get detailServingsLabel;

  /// No description provided for @detailIngredientsTitle.
  ///
  /// In es, this message translates to:
  /// **'Ingredientes'**
  String get detailIngredientsTitle;

  /// No description provided for @detailInPantryBadge.
  ///
  /// In es, this message translates to:
  /// **'En tu despensa'**
  String get detailInPantryBadge;

  /// No description provided for @detailOptionalBadge.
  ///
  /// In es, this message translates to:
  /// **'Opcional'**
  String get detailOptionalBadge;

  /// No description provided for @detailStepsTitle.
  ///
  /// In es, this message translates to:
  /// **'Preparación'**
  String get detailStepsTitle;

  /// No description provided for @detailStepsProgress.
  ///
  /// In es, this message translates to:
  /// **'{done} de {total} pasos'**
  String detailStepsProgress(int done, int total);

  /// No description provided for @detailNutritionTitle.
  ///
  /// In es, this message translates to:
  /// **'Información nutricional'**
  String get detailNutritionTitle;

  /// No description provided for @detailPerServing.
  ///
  /// In es, this message translates to:
  /// **'Por porción'**
  String get detailPerServing;

  /// No description provided for @detailPer100g.
  ///
  /// In es, this message translates to:
  /// **'Por 100 g'**
  String get detailPer100g;

  /// No description provided for @detailNutritionSubServing.
  ///
  /// In es, this message translates to:
  /// **'Valores estimados por porción'**
  String get detailNutritionSubServing;

  /// No description provided for @detailNutritionSubScaled.
  ///
  /// In es, this message translates to:
  /// **'Valores estimados escalados ({multiplier})'**
  String detailNutritionSubScaled(String multiplier);

  /// No description provided for @detailNutritionSub100g.
  ///
  /// In es, this message translates to:
  /// **'Valores estimados por cada 100 g'**
  String get detailNutritionSub100g;

  /// No description provided for @detailNutritionLowConfidence.
  ///
  /// In es, this message translates to:
  /// **'Estimación aproximada basada en el peso calculado de los ingredientes.'**
  String get detailNutritionLowConfidence;

  /// No description provided for @detailLogInMacroLab.
  ///
  /// In es, this message translates to:
  /// **'Registrar en MacroLab'**
  String get detailLogInMacroLab;

  /// No description provided for @detailMacroLabNotInstalled.
  ///
  /// In es, this message translates to:
  /// **'MacroLab no está instalada en este dispositivo'**
  String get detailMacroLabNotInstalled;

  /// No description provided for @detailPhotoByPrefix.
  ///
  /// In es, this message translates to:
  /// **'Foto por '**
  String get detailPhotoByPrefix;

  /// No description provided for @detailPhotoByMiddle.
  ///
  /// In es, this message translates to:
  /// **' en '**
  String get detailPhotoByMiddle;

  /// No description provided for @detailCalories.
  ///
  /// In es, this message translates to:
  /// **'Calorías'**
  String get detailCalories;

  /// No description provided for @detailProtein.
  ///
  /// In es, this message translates to:
  /// **'Proteína'**
  String get detailProtein;

  /// No description provided for @detailCarbs.
  ///
  /// In es, this message translates to:
  /// **'Carbohidratos'**
  String get detailCarbs;

  /// No description provided for @detailFat.
  ///
  /// In es, this message translates to:
  /// **'Grasas'**
  String get detailFat;

  /// No description provided for @detailFiber.
  ///
  /// In es, this message translates to:
  /// **'Fibra'**
  String get detailFiber;

  /// No description provided for @detailSugar.
  ///
  /// In es, this message translates to:
  /// **'Azúcar'**
  String get detailSugar;

  /// No description provided for @detailSodium.
  ///
  /// In es, this message translates to:
  /// **'Sodio'**
  String get detailSodium;

  /// No description provided for @detailPrepTime.
  ///
  /// In es, this message translates to:
  /// **'Prep'**
  String get detailPrepTime;

  /// No description provided for @detailCookTime.
  ///
  /// In es, this message translates to:
  /// **'Cocción'**
  String get detailCookTime;

  /// No description provided for @detailTotalTime.
  ///
  /// In es, this message translates to:
  /// **'Total'**
  String get detailTotalTime;

  /// No description provided for @cookingModeTitle.
  ///
  /// In es, this message translates to:
  /// **'Modo Cocina'**
  String get cookingModeTitle;

  /// No description provided for @cookingModeExitTooltip.
  ///
  /// In es, this message translates to:
  /// **'Salir de Modo Cocina'**
  String get cookingModeExitTooltip;

  /// No description provided for @cookingModeViewIngredients.
  ///
  /// In es, this message translates to:
  /// **'Ver ingredientes'**
  String get cookingModeViewIngredients;

  /// No description provided for @cookingModeScreenOnTooltip.
  ///
  /// In es, this message translates to:
  /// **'Mantener pantalla encendida: activado'**
  String get cookingModeScreenOnTooltip;

  /// No description provided for @cookingModeScreenOffTooltip.
  ///
  /// In es, this message translates to:
  /// **'Mantener pantalla encendida: desactivado'**
  String get cookingModeScreenOffTooltip;

  /// No description provided for @cookingModeScreenOnSnack.
  ///
  /// In es, this message translates to:
  /// **'Pantalla encendida activada mientras cocinas.'**
  String get cookingModeScreenOnSnack;

  /// No description provided for @cookingModeScreenOffSnack.
  ///
  /// In es, this message translates to:
  /// **'Modo de pantalla normal restaurado.'**
  String get cookingModeScreenOffSnack;

  /// No description provided for @cookingModeStepOf.
  ///
  /// In es, this message translates to:
  /// **'Paso {current} de {total}'**
  String cookingModeStepOf(int current, int total);

  /// No description provided for @cookingModeScreenOnLabel.
  ///
  /// In es, this message translates to:
  /// **'Pantalla encendida'**
  String get cookingModeScreenOnLabel;

  /// No description provided for @cookingModeScreenNormalLabel.
  ///
  /// In es, this message translates to:
  /// **'Pantalla normal'**
  String get cookingModeScreenNormalLabel;

  /// No description provided for @cookingModeStepBadge.
  ///
  /// In es, this message translates to:
  /// **'PASO {number}'**
  String cookingModeStepBadge(int number);

  /// No description provided for @cookingModeStepDone.
  ///
  /// In es, this message translates to:
  /// **'Paso completado'**
  String get cookingModeStepDone;

  /// No description provided for @cookingModeMarkLastDone.
  ///
  /// In es, this message translates to:
  /// **'Marcar último paso completado'**
  String get cookingModeMarkLastDone;

  /// No description provided for @cookingModeCompleteAndNext.
  ///
  /// In es, this message translates to:
  /// **'Completar paso y continuar'**
  String get cookingModeCompleteAndNext;

  /// No description provided for @cookingModePrevious.
  ///
  /// In es, this message translates to:
  /// **'Anterior'**
  String get cookingModePrevious;

  /// No description provided for @cookingModeNext.
  ///
  /// In es, this message translates to:
  /// **'Siguiente'**
  String get cookingModeNext;

  /// No description provided for @cookingModeFinish.
  ///
  /// In es, this message translates to:
  /// **'Finalizar'**
  String get cookingModeFinish;

  /// No description provided for @cookingModeIngredientsChip.
  ///
  /// In es, this message translates to:
  /// **'Ingredientes ({done}/{total})'**
  String cookingModeIngredientsChip(int done, int total);

  /// No description provided for @cookingModeIngredientsProgress.
  ///
  /// In es, this message translates to:
  /// **'{done} de {total} listos'**
  String cookingModeIngredientsProgress(int done, int total);

  /// No description provided for @cookingModeIngredientsReset.
  ///
  /// In es, this message translates to:
  /// **'Desmarcar'**
  String get cookingModeIngredientsReset;

  /// No description provided for @cookingModeDetectedTimers.
  ///
  /// In es, this message translates to:
  /// **'Temporizadores detectados'**
  String get cookingModeDetectedTimers;

  /// No description provided for @cookingModeStartTimer.
  ///
  /// In es, this message translates to:
  /// **'Iniciar {duration}'**
  String cookingModeStartTimer(String duration);

  /// No description provided for @cookingModeTimerRunningForStep.
  ///
  /// In es, this message translates to:
  /// **'Temporizador · Paso {step}'**
  String cookingModeTimerRunningForStep(int step);

  /// No description provided for @cookingModeTimerPaused.
  ///
  /// In es, this message translates to:
  /// **'En pausa'**
  String get cookingModeTimerPaused;

  /// No description provided for @cookingModeTimerPause.
  ///
  /// In es, this message translates to:
  /// **'Pausar'**
  String get cookingModeTimerPause;

  /// No description provided for @cookingModeTimerResume.
  ///
  /// In es, this message translates to:
  /// **'Reanudar'**
  String get cookingModeTimerResume;

  /// No description provided for @cookingModeTimerReset.
  ///
  /// In es, this message translates to:
  /// **'Reiniciar'**
  String get cookingModeTimerReset;

  /// No description provided for @cookingModeTimerDismiss.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get cookingModeTimerDismiss;

  /// No description provided for @cookingModeTimerDoneTitle.
  ///
  /// In es, this message translates to:
  /// **'¡Tiempo terminado!'**
  String get cookingModeTimerDoneTitle;

  /// No description provided for @cookingModeTimerDoneBody.
  ///
  /// In es, this message translates to:
  /// **'El temporizador del paso {step} ({duration}) ha finalizado.'**
  String cookingModeTimerDoneBody(int step, String duration);

  /// No description provided for @shoppingListTitle.
  ///
  /// In es, this message translates to:
  /// **'Lista de Compras'**
  String get shoppingListTitle;

  /// No description provided for @shoppingListClearPurchased.
  ///
  /// In es, this message translates to:
  /// **'Limpiar comprados'**
  String get shoppingListClearPurchased;

  /// No description provided for @shoppingListClearAllTooltip.
  ///
  /// In es, this message translates to:
  /// **'Vaciar lista'**
  String get shoppingListClearAllTooltip;

  /// No description provided for @shoppingListClearedSnack.
  ///
  /// In es, this message translates to:
  /// **'Se vació la Lista de Compras.'**
  String get shoppingListClearedSnack;

  /// No description provided for @shoppingListAddHint.
  ///
  /// In es, this message translates to:
  /// **'Agregar producto manualmente...'**
  String get shoppingListAddHint;

  /// No description provided for @shoppingListAddBtn.
  ///
  /// In es, this message translates to:
  /// **'Agregar'**
  String get shoppingListAddBtn;

  /// No description provided for @shoppingListEmptyTitle.
  ///
  /// In es, this message translates to:
  /// **'Tu lista de compras está vacía'**
  String get shoppingListEmptyTitle;

  /// No description provided for @shoppingListEmptyBody.
  ///
  /// In es, this message translates to:
  /// **'Abre cualquier receta y pulsa \"Agregar a lista de compras\" para añadir automáticamente los ingredientes que te faltan.'**
  String get shoppingListEmptyBody;

  /// No description provided for @shoppingListToBuy.
  ///
  /// In es, this message translates to:
  /// **'Por comprar'**
  String get shoppingListToBuy;

  /// No description provided for @shoppingListPurchased.
  ///
  /// In es, this message translates to:
  /// **'Comprados'**
  String get shoppingListPurchased;

  /// No description provided for @shoppingListRemoveTooltip.
  ///
  /// In es, this message translates to:
  /// **'Quitar de la lista'**
  String get shoppingListRemoveTooltip;

  /// No description provided for @shoppingListInPantryBanner.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 artículo ya está en Mi despensa} other{{count} artículos ya están en Mi despensa}}'**
  String shoppingListInPantryBanner(int count);

  /// No description provided for @shoppingListHideInPantry.
  ///
  /// In es, this message translates to:
  /// **'Ocultar en despensa'**
  String get shoppingListHideInPantry;

  /// No description provided for @shoppingListInPantryTag.
  ///
  /// In es, this message translates to:
  /// **'En tu despensa'**
  String get shoppingListInPantryTag;

  /// No description provided for @shoppingListAllHiddenInPantry.
  ///
  /// In es, this message translates to:
  /// **'Todos los artículos pendientes ya están en Mi despensa.'**
  String get shoppingListAllHiddenInPantry;

  /// No description provided for @mealPlannerTitle.
  ///
  /// In es, this message translates to:
  /// **'Planificador semanal'**
  String get mealPlannerTitle;

  /// No description provided for @mealPlannerChip.
  ///
  /// In es, this message translates to:
  /// **'Plan semanal'**
  String get mealPlannerChip;

  /// No description provided for @mealPlannerChipCount.
  ///
  /// In es, this message translates to:
  /// **'Plan ({count})'**
  String mealPlannerChipCount(int count);

  /// No description provided for @mealSlotBreakfast.
  ///
  /// In es, this message translates to:
  /// **'Desayuno'**
  String get mealSlotBreakfast;

  /// No description provided for @mealSlotLunch.
  ///
  /// In es, this message translates to:
  /// **'Almuerzo'**
  String get mealSlotLunch;

  /// No description provided for @mealSlotDinner.
  ///
  /// In es, this message translates to:
  /// **'Cena'**
  String get mealSlotDinner;

  /// No description provided for @mealSlotSnack.
  ///
  /// In es, this message translates to:
  /// **'Snack'**
  String get mealSlotSnack;

  /// No description provided for @weekdayMonShort.
  ///
  /// In es, this message translates to:
  /// **'Lun'**
  String get weekdayMonShort;

  /// No description provided for @weekdayTueShort.
  ///
  /// In es, this message translates to:
  /// **'Mar'**
  String get weekdayTueShort;

  /// No description provided for @weekdayWedShort.
  ///
  /// In es, this message translates to:
  /// **'Mié'**
  String get weekdayWedShort;

  /// No description provided for @weekdayThuShort.
  ///
  /// In es, this message translates to:
  /// **'Jue'**
  String get weekdayThuShort;

  /// No description provided for @weekdayFriShort.
  ///
  /// In es, this message translates to:
  /// **'Vie'**
  String get weekdayFriShort;

  /// No description provided for @weekdaySatShort.
  ///
  /// In es, this message translates to:
  /// **'Sáb'**
  String get weekdaySatShort;

  /// No description provided for @weekdaySunShort.
  ///
  /// In es, this message translates to:
  /// **'Dom'**
  String get weekdaySunShort;

  /// No description provided for @weekdayMon.
  ///
  /// In es, this message translates to:
  /// **'Lunes'**
  String get weekdayMon;

  /// No description provided for @weekdayTue.
  ///
  /// In es, this message translates to:
  /// **'Martes'**
  String get weekdayTue;

  /// No description provided for @weekdayWed.
  ///
  /// In es, this message translates to:
  /// **'Miércoles'**
  String get weekdayWed;

  /// No description provided for @weekdayThu.
  ///
  /// In es, this message translates to:
  /// **'Jueves'**
  String get weekdayThu;

  /// No description provided for @weekdayFri.
  ///
  /// In es, this message translates to:
  /// **'Viernes'**
  String get weekdayFri;

  /// No description provided for @weekdaySat.
  ///
  /// In es, this message translates to:
  /// **'Sábado'**
  String get weekdaySat;

  /// No description provided for @weekdaySun.
  ///
  /// In es, this message translates to:
  /// **'Domingo'**
  String get weekdaySun;

  /// No description provided for @mealPlannerAddRecipe.
  ///
  /// In es, this message translates to:
  /// **'Agregar receta'**
  String get mealPlannerAddRecipe;

  /// No description provided for @mealPlannerEmptySlot.
  ///
  /// In es, this message translates to:
  /// **'Sin receta asignada'**
  String get mealPlannerEmptySlot;

  /// No description provided for @mealPlannerEmptyWeekTitle.
  ///
  /// In es, this message translates to:
  /// **'Tu semana está vacía'**
  String get mealPlannerEmptyWeekTitle;

  /// No description provided for @mealPlannerEmptyWeekBody.
  ///
  /// In es, this message translates to:
  /// **'Asigna recetas a cada día para organizar tus comidas y generar una lista de compras consolidada.'**
  String get mealPlannerEmptyWeekBody;

  /// No description provided for @mealPlannerGenerateShoppingBtn.
  ///
  /// In es, this message translates to:
  /// **'Generar lista de compras'**
  String get mealPlannerGenerateShoppingBtn;

  /// No description provided for @mealPlannerGenerateShoppingCount.
  ///
  /// In es, this message translates to:
  /// **'Generar lista de compras ({count})'**
  String mealPlannerGenerateShoppingCount(int count);

  /// No description provided for @mealPlannerGenerateSheetTitle.
  ///
  /// In es, this message translates to:
  /// **'Generar lista consolidada'**
  String get mealPlannerGenerateSheetTitle;

  /// No description provided for @mealPlannerGenerateSheetSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Elige los días a incluir. Sumaremos ingredientes repetidos automáticamente.'**
  String get mealPlannerGenerateSheetSubtitle;

  /// No description provided for @mealPlannerSelectAllDays.
  ///
  /// In es, this message translates to:
  /// **'Toda la semana'**
  String get mealPlannerSelectAllDays;

  /// No description provided for @mealPlannerSkipPantryOption.
  ///
  /// In es, this message translates to:
  /// **'Omitir ingredientes ya en Mi despensa'**
  String get mealPlannerSkipPantryOption;

  /// No description provided for @mealPlannerSkipPantryHint.
  ///
  /// In es, this message translates to:
  /// **'{count} ya están en tu despensa'**
  String mealPlannerSkipPantryHint(int count);

  /// No description provided for @mealPlannerGeneratedSnack.
  ///
  /// In es, this message translates to:
  /// **'{count} ingredientes consolidados agregados a la Lista de Compras.'**
  String mealPlannerGeneratedSnack(int count);

  /// No description provided for @mealPlannerPickRecipeTitle.
  ///
  /// In es, this message translates to:
  /// **'Elegir receta'**
  String get mealPlannerPickRecipeTitle;

  /// No description provided for @mealPlannerPickRecipeSearchHint.
  ///
  /// In es, this message translates to:
  /// **'Buscar en Mis recetas o catálogo...'**
  String get mealPlannerPickRecipeSearchHint;

  /// No description provided for @mealPlannerMyRecipesSection.
  ///
  /// In es, this message translates to:
  /// **'Mis recetas guardadas'**
  String get mealPlannerMyRecipesSection;

  /// No description provided for @mealPlannerCatalogSection.
  ///
  /// In es, this message translates to:
  /// **'Catálogo local'**
  String get mealPlannerCatalogSection;

  /// No description provided for @mealPlannerScaleLabel.
  ///
  /// In es, this message translates to:
  /// **'Porciones / escala:'**
  String get mealPlannerScaleLabel;

  /// No description provided for @mealPlannerMoveAction.
  ///
  /// In es, this message translates to:
  /// **'Mover'**
  String get mealPlannerMoveAction;

  /// No description provided for @mealPlannerAdjustScaleAction.
  ///
  /// In es, this message translates to:
  /// **'Cambiar escala'**
  String get mealPlannerAdjustScaleAction;

  /// No description provided for @mealPlannerRemoveAction.
  ///
  /// In es, this message translates to:
  /// **'Quitar'**
  String get mealPlannerRemoveAction;

  /// No description provided for @mealPlannerMoveDialogTitle.
  ///
  /// In es, this message translates to:
  /// **'Mover comida'**
  String get mealPlannerMoveDialogTitle;

  /// No description provided for @mealPlannerSavedPlansTooltip.
  ///
  /// In es, this message translates to:
  /// **'Planes guardados'**
  String get mealPlannerSavedPlansTooltip;

  /// No description provided for @mealPlannerSavedPlansTitle.
  ///
  /// In es, this message translates to:
  /// **'Planes semanales guardados'**
  String get mealPlannerSavedPlansTitle;

  /// No description provided for @mealPlannerSaveCurrentPlanBtn.
  ///
  /// In es, this message translates to:
  /// **'Guardar semana actual'**
  String get mealPlannerSaveCurrentPlanBtn;

  /// No description provided for @mealPlannerSavePlanNameHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. Semana alta en proteína'**
  String get mealPlannerSavePlanNameHint;

  /// No description provided for @mealPlannerPlanSavedSnack.
  ///
  /// In es, this message translates to:
  /// **'Plan \"{name}\" guardado localmente.'**
  String mealPlannerPlanSavedSnack(String name);

  /// No description provided for @mealPlannerPlanLoadedSnack.
  ///
  /// In es, this message translates to:
  /// **'Plan \"{name}\" cargado.'**
  String mealPlannerPlanLoadedSnack(String name);

  /// No description provided for @mealPlannerNoSavedPlans.
  ///
  /// In es, this message translates to:
  /// **'Aún no tienes planes guardados para reutilizar.'**
  String get mealPlannerNoSavedPlans;

  /// No description provided for @mealPlannerPlanMealsCount.
  ///
  /// In es, this message translates to:
  /// **'{count} comidas'**
  String mealPlannerPlanMealsCount(int count);

  /// No description provided for @mealPlannerLoadBtn.
  ///
  /// In es, this message translates to:
  /// **'Cargar'**
  String get mealPlannerLoadBtn;

  /// No description provided for @mealPlannerClearWeekTooltip.
  ///
  /// In es, this message translates to:
  /// **'Vaciar semana'**
  String get mealPlannerClearWeekTooltip;

  /// No description provided for @mealPlannerClearedSnack.
  ///
  /// In es, this message translates to:
  /// **'Se vació el plan semanal.'**
  String get mealPlannerClearedSnack;

  /// No description provided for @detailAddToMealPlanBtn.
  ///
  /// In es, this message translates to:
  /// **'Agregar al plan'**
  String get detailAddToMealPlanBtn;

  /// No description provided for @detailAddToMealPlanTitle.
  ///
  /// In es, this message translates to:
  /// **'Agregar al plan semanal'**
  String get detailAddToMealPlanTitle;

  /// No description provided for @detailAddedToMealPlanSnack.
  ///
  /// In es, this message translates to:
  /// **'\"{title}\" agregada a {day} ({slot}).'**
  String detailAddedToMealPlanSnack(String title, String day, String slot);

  /// No description provided for @detailViewMealPlanAction.
  ///
  /// In es, this message translates to:
  /// **'Ver plan'**
  String get detailViewMealPlanAction;

  /// No description provided for @importerIngredientNameLabel.
  ///
  /// In es, this message translates to:
  /// **'Ingrediente'**
  String get importerIngredientNameLabel;

  /// No description provided for @importerApplyBtn.
  ///
  /// In es, this message translates to:
  /// **'Aplicar'**
  String get importerApplyBtn;

  /// No description provided for @importerPreviewBanner.
  ///
  /// In es, this message translates to:
  /// **'Receta extraída · revisa o edita antes de guardar'**
  String get importerPreviewBanner;

  /// No description provided for @importerPreviewMeta.
  ///
  /// In es, this message translates to:
  /// **'{steps} pasos · {calories} kcal'**
  String importerPreviewMeta(int steps, int calories);

  /// No description provided for @importerPreviewIngredientsHint.
  ///
  /// In es, this message translates to:
  /// **'Toca un ingrediente para editarlo o agrega los que falten.'**
  String get importerPreviewIngredientsHint;

  /// No description provided for @importerRemoveIngredientTooltip.
  ///
  /// In es, this message translates to:
  /// **'Quitar ingrediente'**
  String get importerRemoveIngredientTooltip;

  /// No description provided for @importerTasteUnit.
  ///
  /// In es, this message translates to:
  /// **'al gusto'**
  String get importerTasteUnit;

  /// No description provided for @importerScanTitle.
  ///
  /// In es, this message translates to:
  /// **'Escanear foto o captura'**
  String get importerScanTitle;

  /// No description provided for @importerScanSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Extrae recetas de libros, notas o capturas directamente con tu clave de Gemini Vision (sin subir la imagen a Render).'**
  String get importerScanSubtitle;

  /// No description provided for @importerScanCameraBtn.
  ///
  /// In es, this message translates to:
  /// **'Cámara'**
  String get importerScanCameraBtn;

  /// No description provided for @importerScanGalleryBtn.
  ///
  /// In es, this message translates to:
  /// **'Galería'**
  String get importerScanGalleryBtn;

  /// No description provided for @importerOcrAnalyzingTitle.
  ///
  /// In es, this message translates to:
  /// **'Analizando imagen con Gemini Vision...'**
  String get importerOcrAnalyzingTitle;

  /// No description provided for @importerOcrAnalyzingSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Leyendo ingredientes, cantidades, pasos y estimación nutricional directamente desde tu dispositivo.'**
  String get importerOcrAnalyzingSubtitle;

  /// No description provided for @importerOcrPickError.
  ///
  /// In es, this message translates to:
  /// **'No pudimos abrir la cámara o galería. Verifica los permisos e inténtalo de nuevo.'**
  String get importerOcrPickError;

  /// No description provided for @importerOcrNoRecipe.
  ///
  /// In es, this message translates to:
  /// **'No detectamos una receta clara en esta imagen. Prueba con una foto más nítida.'**
  String get importerOcrNoRecipe;

  /// No description provided for @importerOcrMalformed.
  ///
  /// In es, this message translates to:
  /// **'La respuesta de Gemini llegó incompleta o con formato inválido. Inténtalo de nuevo.'**
  String get importerOcrMalformed;

  /// No description provided for @importerOcrNetworkError.
  ///
  /// In es, this message translates to:
  /// **'No pudimos conectar con Gemini Vision. Verifica tu conexión a internet e inténtalo de nuevo.'**
  String get importerOcrNetworkError;

  /// No description provided for @detailSaveShort.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get detailSaveShort;

  /// No description provided for @detailSavedShort.
  ///
  /// In es, this message translates to:
  /// **'Guardada'**
  String get detailSavedShort;

  /// No description provided for @detailTotalMinutes.
  ///
  /// In es, this message translates to:
  /// **'{minutes} min totales'**
  String detailTotalMinutes(int minutes);

  /// No description provided for @detailPrepMinutes.
  ///
  /// In es, this message translates to:
  /// **'Prep {minutes} min'**
  String detailPrepMinutes(int minutes);

  /// No description provided for @detailCookMinutes.
  ///
  /// In es, this message translates to:
  /// **'Cocción {minutes} min'**
  String detailCookMinutes(int minutes);

  /// No description provided for @detailServingsCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 porción} other{{count} porciones}}'**
  String detailServingsCount(int count);

  /// No description provided for @detailAlreadyMatchesDiet.
  ///
  /// In es, this message translates to:
  /// **'Esta receta ya cumple esta dieta'**
  String get detailAlreadyMatchesDiet;

  /// No description provided for @detailInfeasibleFallback.
  ///
  /// In es, this message translates to:
  /// **'Esta receta no se puede adaptar a {diet} sin arruinar su resultado. Te recomendamos buscar una receta nativa.'**
  String detailInfeasibleFallback(String diet);

  /// No description provided for @detailCopiedToShareSnack.
  ///
  /// In es, this message translates to:
  /// **'Receta copiada al portapapeles para compartir.'**
  String get detailCopiedToShareSnack;

  /// No description provided for @detailShoppingAlreadyInListSnack.
  ///
  /// In es, this message translates to:
  /// **'Esos ingredientes faltantes ya estaban en tu Lista de Compras.'**
  String get detailShoppingAlreadyInListSnack;

  /// No description provided for @detailRemovedFromSavedSnack.
  ///
  /// In es, this message translates to:
  /// **'Receta quitada de Mis recetas.'**
  String get detailRemovedFromSavedSnack;

  /// No description provided for @detailSavedToMyRecipesSnack.
  ///
  /// In es, this message translates to:
  /// **'Receta guardada en Mis recetas.'**
  String get detailSavedToMyRecipesSnack;

  /// No description provided for @detailIngredientsWithPantry.
  ///
  /// In es, this message translates to:
  /// **'{total} ingredientes · tienes {have} en tu despensa'**
  String detailIngredientsWithPantry(int total, int have);

  /// No description provided for @detailIngredientsTapToCheck.
  ///
  /// In es, this message translates to:
  /// **'{total} ingredientes · toca para marcar'**
  String detailIngredientsTapToCheck(int total);

  /// No description provided for @detailCupsUnitShort.
  ///
  /// In es, this message translates to:
  /// **'Tazas'**
  String get detailCupsUnitShort;

  /// No description provided for @detailImperialUnitShort.
  ///
  /// In es, this message translates to:
  /// **'oz / °F'**
  String get detailImperialUnitShort;

  /// No description provided for @detailServingsDecimalCount.
  ///
  /// In es, this message translates to:
  /// **'{count} porciones'**
  String detailServingsDecimalCount(String count);

  /// No description provided for @detailAddToShoppingListMissing.
  ///
  /// In es, this message translates to:
  /// **'Agregar a lista de compras ({count} faltantes)'**
  String detailAddToShoppingListMissing(int count);

  /// No description provided for @detailStepsCompleted.
  ///
  /// In es, this message translates to:
  /// **'{done} de {total} pasos completados'**
  String detailStepsCompleted(int done, int total);

  /// No description provided for @detailResetSteps.
  ///
  /// In es, this message translates to:
  /// **'Reiniciar'**
  String get detailResetSteps;

  /// No description provided for @detailStepLabel.
  ///
  /// In es, this message translates to:
  /// **'Paso {number}'**
  String detailStepLabel(int number);

  /// No description provided for @detailNutritionStdEstimate.
  ///
  /// In es, this message translates to:
  /// **'Estimación aproximada basada en peso estándar (~{grams} g totales).'**
  String detailNutritionStdEstimate(int grams);

  /// No description provided for @detailNutritionIngEstimate.
  ///
  /// In es, this message translates to:
  /// **'Estimación calculada con el peso total de los ingredientes (~{grams} g).'**
  String detailNutritionIngEstimate(int grams);

  /// No description provided for @detailDismissNoticeTooltip.
  ///
  /// In es, this message translates to:
  /// **'Cerrar aviso'**
  String get detailDismissNoticeTooltip;

  /// No description provided for @detailServingsOriginalReset.
  ///
  /// In es, this message translates to:
  /// **'Original: {count} · Restablecer'**
  String detailServingsOriginalReset(int count);

  /// No description provided for @detailServingsAdjustHint.
  ///
  /// In es, this message translates to:
  /// **'Ajusta las cantidades al instante'**
  String get detailServingsAdjustHint;

  /// No description provided for @detailDecreaseServingsTooltip.
  ///
  /// In es, this message translates to:
  /// **'Reducir porciones'**
  String get detailDecreaseServingsTooltip;

  /// No description provided for @detailIncreaseServingsTooltip.
  ///
  /// In es, this message translates to:
  /// **'Aumentar porciones'**
  String get detailIncreaseServingsTooltip;

  /// No description provided for @detailCarbsShort.
  ///
  /// In es, this message translates to:
  /// **'Carbos'**
  String get detailCarbsShort;

  /// No description provided for @detailAdaptedSavedBadge.
  ///
  /// In es, this message translates to:
  /// **'Guardada en Mis recetas'**
  String get detailAdaptedSavedBadge;

  /// No description provided for @exploreAiSuggestionsTitle.
  ///
  /// In es, this message translates to:
  /// **'Sugerencias con IA'**
  String get exploreAiSuggestionsTitle;

  /// No description provided for @exploreAiSuggestionsSubtitle.
  ///
  /// In es, this message translates to:
  /// **'5 ideas distintas según tus filtros'**
  String get exploreAiSuggestionsSubtitle;

  /// No description provided for @exploreAiSuggestionsForQuery.
  ///
  /// In es, this message translates to:
  /// **'5 variaciones distintas para \"{query}\"'**
  String exploreAiSuggestionsForQuery(String query);

  /// No description provided for @exploreAiGenerateFiveBtn.
  ///
  /// In es, this message translates to:
  /// **'Generar 5'**
  String get exploreAiGenerateFiveBtn;

  /// No description provided for @exploreAiRefreshFiveBtn.
  ///
  /// In es, this message translates to:
  /// **'Nuevas 5'**
  String get exploreAiRefreshFiveBtn;

  /// No description provided for @exploreAiLoadingFive.
  ///
  /// In es, this message translates to:
  /// **'Generando 5 variaciones con IA...'**
  String get exploreAiLoadingFive;

  /// No description provided for @exploreAiNoKeyTitle.
  ///
  /// In es, this message translates to:
  /// **'Activa 5 sugerencias con IA'**
  String get exploreAiNoKeyTitle;

  /// No description provided for @exploreAiNoKeyBody.
  ///
  /// In es, this message translates to:
  /// **'Configura tu API key gratuita en Ajustes → API Key de Gemini para generar 5 variaciones de lo que busques.'**
  String get exploreAiNoKeyBody;

  /// No description provided for @exploreAiEmptyPrompt.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Generar 5\" o desliza hacia abajo para crear 5 variaciones con IA.'**
  String get exploreAiEmptyPrompt;

  /// No description provided for @exploreAiEmptyPromptForQuery.
  ///
  /// In es, this message translates to:
  /// **'Toca \"Generar 5\" o desliza hacia abajo para crear 5 variaciones de \"{query}\".'**
  String exploreAiEmptyPromptForQuery(String query);

  /// No description provided for @recipeEditAction.
  ///
  /// In es, this message translates to:
  /// **'Editar'**
  String get recipeEditAction;

  /// No description provided for @recipeDeleteAction.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get recipeDeleteAction;

  /// No description provided for @recipeEditTooltip.
  ///
  /// In es, this message translates to:
  /// **'Editar receta'**
  String get recipeEditTooltip;

  /// No description provided for @recipeDeleteTooltip.
  ///
  /// In es, this message translates to:
  /// **'Eliminar receta'**
  String get recipeDeleteTooltip;

  /// No description provided for @recipeEditorTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar receta'**
  String get recipeEditorTitle;

  /// No description provided for @recipeEditorSaveBtn.
  ///
  /// In es, this message translates to:
  /// **'Guardar cambios'**
  String get recipeEditorSaveBtn;

  /// No description provided for @recipeEditorDescriptionLabel.
  ///
  /// In es, this message translates to:
  /// **'Descripción'**
  String get recipeEditorDescriptionLabel;

  /// No description provided for @recipeEditorCategoryLabel.
  ///
  /// In es, this message translates to:
  /// **'Categoría'**
  String get recipeEditorCategoryLabel;

  /// No description provided for @recipeEditorPrepMinLabel.
  ///
  /// In es, this message translates to:
  /// **'Prep (min)'**
  String get recipeEditorPrepMinLabel;

  /// No description provided for @recipeEditorCookMinLabel.
  ///
  /// In es, this message translates to:
  /// **'Cocción (min)'**
  String get recipeEditorCookMinLabel;

  /// No description provided for @recipeEditorStepsSection.
  ///
  /// In es, this message translates to:
  /// **'Pasos ({count})'**
  String recipeEditorStepsSection(int count);

  /// No description provided for @recipeEditorAddStepHint.
  ///
  /// In es, this message translates to:
  /// **'Agregar un nuevo paso...'**
  String get recipeEditorAddStepHint;

  /// No description provided for @recipeEditorEditStepTitle.
  ///
  /// In es, this message translates to:
  /// **'Editar paso'**
  String get recipeEditorEditStepTitle;

  /// No description provided for @recipeEditorStepFieldLabel.
  ///
  /// In es, this message translates to:
  /// **'Instrucción'**
  String get recipeEditorStepFieldLabel;

  /// No description provided for @recipeEditorRemoveStepTooltip.
  ///
  /// In es, this message translates to:
  /// **'Quitar paso'**
  String get recipeEditorRemoveStepTooltip;

  /// No description provided for @recipeEditorTitleRequired.
  ///
  /// In es, this message translates to:
  /// **'Escribe un título para la receta.'**
  String get recipeEditorTitleRequired;

  /// No description provided for @recipeUpdatedSnack.
  ///
  /// In es, this message translates to:
  /// **'Receta actualizada correctamente.'**
  String get recipeUpdatedSnack;

  /// No description provided for @recipeDeleteConfirmTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar receta?'**
  String get recipeDeleteConfirmTitle;

  /// No description provided for @recipeDeleteConfirmBody.
  ///
  /// In es, this message translates to:
  /// **'¿Seguro que deseas eliminar \"{title}\" de tus recetas guardadas?'**
  String recipeDeleteConfirmBody(String title);

  /// No description provided for @recipeDeletedSnack.
  ///
  /// In es, this message translates to:
  /// **'\"{title}\" eliminada.'**
  String recipeDeletedSnack(String title);

  /// No description provided for @cookingModeAddTimerBtn.
  ///
  /// In es, this message translates to:
  /// **'+ Temporizador'**
  String get cookingModeAddTimerBtn;

  /// No description provided for @cookingModeAddTimerTitle.
  ///
  /// In es, this message translates to:
  /// **'Nuevo temporizador'**
  String get cookingModeAddTimerTitle;

  /// No description provided for @cookingModeTimerLabelField.
  ///
  /// In es, this message translates to:
  /// **'Etiqueta (ej. Arroz, Salsa)'**
  String get cookingModeTimerLabelField;

  /// No description provided for @cookingModeTimerMinutesField.
  ///
  /// In es, this message translates to:
  /// **'Minutos'**
  String get cookingModeTimerMinutesField;

  /// No description provided for @cookingModeTimerSecondsField.
  ///
  /// In es, this message translates to:
  /// **'Segundos'**
  String get cookingModeTimerSecondsField;

  /// No description provided for @cookingModeTimerAddAction.
  ///
  /// In es, this message translates to:
  /// **'Iniciar'**
  String get cookingModeTimerAddAction;

  /// No description provided for @cookingModeActiveTimersCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 temporizador activo} other{{count} temporizadores activos}}'**
  String cookingModeActiveTimersCount(int count);

  /// No description provided for @cookingModeTimerNotificationBody.
  ///
  /// In es, this message translates to:
  /// **'El temporizador \"{label}\" ha terminado.'**
  String cookingModeTimerNotificationBody(String label);

  /// No description provided for @detailICookedThisBtn.
  ///
  /// In es, this message translates to:
  /// **'Ya la cociné'**
  String get detailICookedThisBtn;

  /// No description provided for @detailCookedCountLabel.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Cocinada 1 vez} other{Cocinada {count} veces}}'**
  String detailCookedCountLabel(int count);

  /// No description provided for @detailLastCookedLabel.
  ///
  /// In es, this message translates to:
  /// **'Última vez: {date}'**
  String detailLastCookedLabel(String date);

  /// No description provided for @detailCookedLoggedSnack.
  ///
  /// In es, this message translates to:
  /// **'¡Genial! Registramos que cocinaste esta receta hoy.'**
  String get detailCookedLoggedSnack;

  /// No description provided for @detailPersonalNotesTitle.
  ///
  /// In es, this message translates to:
  /// **'Notas personales y valoración'**
  String get detailPersonalNotesTitle;

  /// No description provided for @detailPersonalNotesEmpty.
  ///
  /// In es, this message translates to:
  /// **'Guarda tus ajustes locales (ej. \"usar menos sal\", \"hornear 5 min menos\") sin alterar la receta original.'**
  String get detailPersonalNotesEmpty;

  /// No description provided for @detailEditNoteBtn.
  ///
  /// In es, this message translates to:
  /// **'Editar nota'**
  String get detailEditNoteBtn;

  /// No description provided for @detailAddNoteBtn.
  ///
  /// In es, this message translates to:
  /// **'Agregar nota'**
  String get detailAddNoteBtn;

  /// No description provided for @detailNoteDialogTitle.
  ///
  /// In es, this message translates to:
  /// **'Notas personales'**
  String get detailNoteDialogTitle;

  /// No description provided for @detailNoteDialogHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. usar menos sal, hornear 5 min menos...'**
  String get detailNoteDialogHint;

  /// No description provided for @detailNoteSavedSnack.
  ///
  /// In es, this message translates to:
  /// **'Notas personales guardadas localmente.'**
  String get detailNoteSavedSnack;

  /// No description provided for @detailRatingLabel.
  ///
  /// In es, this message translates to:
  /// **'Tu valoración'**
  String get detailRatingLabel;

  /// No description provided for @detailRatingClearTooltip.
  ///
  /// In es, this message translates to:
  /// **'Quitar valoración'**
  String get detailRatingClearTooltip;

  /// No description provided for @collectionsTitle.
  ///
  /// In es, this message translates to:
  /// **'Colecciones'**
  String get collectionsTitle;

  /// No description provided for @collectionsAllFilter.
  ///
  /// In es, this message translates to:
  /// **'Todas'**
  String get collectionsAllFilter;

  /// No description provided for @collectionsNewBtn.
  ///
  /// In es, this message translates to:
  /// **'Nueva colección'**
  String get collectionsNewBtn;

  /// No description provided for @collectionsCreateTitle.
  ///
  /// In es, this message translates to:
  /// **'Nueva colección'**
  String get collectionsCreateTitle;

  /// No description provided for @collectionsNameLabel.
  ///
  /// In es, this message translates to:
  /// **'Nombre de la colección'**
  String get collectionsNameLabel;

  /// No description provided for @collectionsNameHint.
  ///
  /// In es, this message translates to:
  /// **'Ej. Favoritas, Almuerzos rápidos, Meal Prep'**
  String get collectionsNameHint;

  /// No description provided for @collectionsEmojiLabel.
  ///
  /// In es, this message translates to:
  /// **'Ícono'**
  String get collectionsEmojiLabel;

  /// No description provided for @collectionsCreateAction.
  ///
  /// In es, this message translates to:
  /// **'Crear'**
  String get collectionsCreateAction;

  /// No description provided for @collectionsAssignTitle.
  ///
  /// In es, this message translates to:
  /// **'Guardar en colecciones'**
  String get collectionsAssignTitle;

  /// No description provided for @collectionsAssignEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no tienes colecciones. Crea la primera abajo.'**
  String get collectionsAssignEmpty;

  /// No description provided for @collectionsDeleteConfirmTitle.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar colección?'**
  String get collectionsDeleteConfirmTitle;

  /// No description provided for @collectionsDeleteConfirmBody.
  ///
  /// In es, this message translates to:
  /// **'Se eliminará la colección \"{name}\", pero tus recetas seguirán guardadas.'**
  String collectionsDeleteConfirmBody(String name);

  /// No description provided for @collectionsEmptyFilterTitle.
  ///
  /// In es, this message translates to:
  /// **'Esta colección no tiene recetas aún'**
  String get collectionsEmptyFilterTitle;

  /// No description provided for @collectionsEmptyFilterBody.
  ///
  /// In es, this message translates to:
  /// **'Abre cualquier receta o toca \"Colecciones\" en una tarjeta para añadirla aquí.'**
  String get collectionsEmptyFilterBody;

  /// No description provided for @collectionsShowAllBtn.
  ///
  /// In es, this message translates to:
  /// **'Ver todas'**
  String get collectionsShowAllBtn;

  /// No description provided for @detailNutritionAiEstimatedBadge.
  ///
  /// In es, this message translates to:
  /// **'Estimación por IA'**
  String get detailNutritionAiEstimatedBadge;

  /// No description provided for @cookingModeAskAssistantTooltip.
  ///
  /// In es, this message translates to:
  /// **'Preguntar al asistente'**
  String get cookingModeAskAssistantTooltip;

  /// No description provided for @cookingModeAskAssistantTitle.
  ///
  /// In es, this message translates to:
  /// **'Asistente de cocina'**
  String get cookingModeAskAssistantTitle;

  /// No description provided for @cookingModeAskAssistantSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Contexto: Paso {step} de {total} · {title}'**
  String cookingModeAskAssistantSubtitle(int step, int total, String title);

  /// No description provided for @cookingModeAssistantQuickSub.
  ///
  /// In es, this message translates to:
  /// **'¿Cómo sustituyo un ingrediente?'**
  String get cookingModeAssistantQuickSub;

  /// No description provided for @cookingModeAssistantQuickTechnique.
  ///
  /// In es, this message translates to:
  /// **'¿Qué significa la técnica de este paso?'**
  String get cookingModeAssistantQuickTechnique;

  /// No description provided for @cookingModeAssistantQuickDone.
  ///
  /// In es, this message translates to:
  /// **'¿Cómo sé si ya está listo?'**
  String get cookingModeAssistantQuickDone;

  /// No description provided for @cookingModeAssistantQuickTexture.
  ///
  /// In es, this message translates to:
  /// **'¿Por qué me quedó muy líquido/espeso?'**
  String get cookingModeAssistantQuickTexture;

  /// No description provided for @cookingModeAssistantInputHint.
  ///
  /// In es, this message translates to:
  /// **'Escribe tu duda sobre este paso...'**
  String get cookingModeAssistantInputHint;

  /// No description provided for @cookingModeAssistantSendTooltip.
  ///
  /// In es, this message translates to:
  /// **'Enviar pregunta'**
  String get cookingModeAssistantSendTooltip;

  /// No description provided for @cookingModeAssistantThinking.
  ///
  /// In es, this message translates to:
  /// **'Consultando con tu asistente culinario...'**
  String get cookingModeAssistantThinking;

  /// No description provided for @cookingModeAssistantNoKeyBody.
  ///
  /// In es, this message translates to:
  /// **'Configura tu clave gratuita en Ajustes → API Key de Gemini para hacer preguntas contextuales directamente desde tu dispositivo.'**
  String get cookingModeAssistantNoKeyBody;

  /// No description provided for @pantryRescueBtn.
  ///
  /// In es, this message translates to:
  /// **'¿Qué puedo cocinar con esto?'**
  String get pantryRescueBtn;

  /// No description provided for @pantryRescueTitle.
  ///
  /// In es, this message translates to:
  /// **'Aprovechar mi despensa'**
  String get pantryRescueTitle;

  /// No description provided for @pantryRescueSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Recetas ordenadas por mayor coincidencia con lo que ya tienes en casa.'**
  String get pantryRescueSubtitle;

  /// No description provided for @pantryRescueLocalSection.
  ///
  /// In es, this message translates to:
  /// **'En tu biblioteca y catálogo ({count})'**
  String pantryRescueLocalSection(int count);

  /// No description provided for @pantryRescueLocalEmpty.
  ///
  /// In es, this message translates to:
  /// **'No encontramos coincidencias locales aún. Prueba pedir 5 ideas con IA usando tu despensa.'**
  String get pantryRescueLocalEmpty;

  /// No description provided for @pantryRescueHaveAllBadge.
  ///
  /// In es, this message translates to:
  /// **'¡Tienes todo!'**
  String get pantryRescueHaveAllBadge;

  /// No description provided for @pantryRescueMissingCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Falta 1} other{Faltan {count}}}'**
  String pantryRescueMissingCount(int count);

  /// No description provided for @pantryRescueAiSectionTitle.
  ///
  /// In es, this message translates to:
  /// **'5 ideas con IA para tu despensa'**
  String get pantryRescueAiSectionTitle;

  /// No description provided for @pantryRescueAiBtn.
  ///
  /// In es, this message translates to:
  /// **'Pedir 5 recetas con IA'**
  String get pantryRescueAiBtn;

  /// No description provided for @pantryRescueAiLoading.
  ///
  /// In es, this message translates to:
  /// **'Creando 5 recetas con tus ingredientes...'**
  String get pantryRescueAiLoading;

  /// No description provided for @pantryRescueEmptyPantry.
  ///
  /// In es, this message translates to:
  /// **'Agrega ingredientes en Mi despensa para descubrir qué puedes cocinar hoy.'**
  String get pantryRescueEmptyPantry;

  /// No description provided for @smartPlanBtn.
  ///
  /// In es, this message translates to:
  /// **'Generar semana con IA'**
  String get smartPlanBtn;

  /// No description provided for @smartPlanDialogTitle.
  ///
  /// In es, this message translates to:
  /// **'Menú semanal con IA'**
  String get smartPlanDialogTitle;

  /// No description provided for @smartPlanDialogSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Una sola llamada BYOK a Gemini para llenar tu semana según tus preferencias.'**
  String get smartPlanDialogSubtitle;

  /// No description provided for @smartPlanDaysLabel.
  ///
  /// In es, this message translates to:
  /// **'Días a llenar'**
  String get smartPlanDaysLabel;

  /// No description provided for @smartPlanSlotsLabel.
  ///
  /// In es, this message translates to:
  /// **'Comidas'**
  String get smartPlanSlotsLabel;

  /// No description provided for @smartPlanDietsLabel.
  ///
  /// In es, this message translates to:
  /// **'Dietas (opcional)'**
  String get smartPlanDietsLabel;

  /// No description provided for @smartPlanPrioritizePantry.
  ///
  /// In es, this message translates to:
  /// **'Priorizar Mi despensa'**
  String get smartPlanPrioritizePantry;

  /// No description provided for @smartPlanPrioritizePantrySub.
  ///
  /// In es, this message translates to:
  /// **'Usa los {count} ingredientes que ya tienes en casa'**
  String smartPlanPrioritizePantrySub(int count);

  /// No description provided for @smartPlanMixSaved.
  ///
  /// In es, this message translates to:
  /// **'Mezclar con Mis recetas guardadas'**
  String get smartPlanMixSaved;

  /// No description provided for @smartPlanGenerateAction.
  ///
  /// In es, this message translates to:
  /// **'Generar menú'**
  String get smartPlanGenerateAction;

  /// No description provided for @smartPlanGenerating.
  ///
  /// In es, this message translates to:
  /// **'Diseñando tu semana con IA...'**
  String get smartPlanGenerating;

  /// No description provided for @smartPlanPreviewTitle.
  ///
  /// In es, this message translates to:
  /// **'Vista previa del menú ({count} comidas)'**
  String smartPlanPreviewTitle(int count);

  /// No description provided for @smartPlanSavedBadge.
  ///
  /// In es, this message translates to:
  /// **'Guardada'**
  String get smartPlanSavedBadge;

  /// No description provided for @smartPlanNewAiBadge.
  ///
  /// In es, this message translates to:
  /// **'Nueva IA'**
  String get smartPlanNewAiBadge;

  /// No description provided for @smartPlanReplaceBtn.
  ///
  /// In es, this message translates to:
  /// **'Reemplazar semana'**
  String get smartPlanReplaceBtn;

  /// No description provided for @smartPlanMergeBtn.
  ///
  /// In es, this message translates to:
  /// **'Combinar'**
  String get smartPlanMergeBtn;

  /// No description provided for @smartPlanAppliedSnack.
  ///
  /// In es, this message translates to:
  /// **'Se aplicaron {count} comidas a tu plan semanal.'**
  String smartPlanAppliedSnack(int count);

  /// No description provided for @adaptTabDiet.
  ///
  /// In es, this message translates to:
  /// **'Dieta'**
  String get adaptTabDiet;

  /// No description provided for @adaptTabSwap.
  ///
  /// In es, this message translates to:
  /// **'Sustituir ingredientes'**
  String get adaptTabSwap;

  /// No description provided for @swapSheetSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Selecciona uno o más ingredientes actuales y escribe por cuál deseas reemplazarlos. ChefLab ajustará pasos, tiempos y nutrición con IA.'**
  String get swapSheetSubtitle;

  /// No description provided for @swapReplacementHint.
  ///
  /// In es, this message translates to:
  /// **'Reemplazar por (ej. cerdo, pollo, berenjena)'**
  String get swapReplacementHint;

  /// No description provided for @swapConfirmBtn.
  ///
  /// In es, this message translates to:
  /// **'Adaptar con sustituciones'**
  String get swapConfirmBtn;

  /// No description provided for @swapSelectedCount.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 sustitución lista} other{{count} sustituciones listas}}'**
  String swapSelectedCount(int count);

  /// No description provided for @swapAdaptedBannerTitle.
  ///
  /// In es, this message translates to:
  /// **'Receta adaptada por sustitución'**
  String get swapAdaptedBannerTitle;

  /// No description provided for @swapPreviewModalTitle.
  ///
  /// In es, this message translates to:
  /// **'Revisar receta adaptada'**
  String get swapPreviewModalTitle;

  /// No description provided for @swapPreviewEditHint.
  ///
  /// In es, this message translates to:
  /// **'Puedes ajustar el título, tiempos, ingredientes o pasos antes de guardar.'**
  String get swapPreviewEditHint;

  /// No description provided for @swapSaveAsNewBtn.
  ///
  /// In es, this message translates to:
  /// **'Guardar como nueva versión'**
  String get swapSaveAsNewBtn;

  /// No description provided for @swapReplaceCurrentBtn.
  ///
  /// In es, this message translates to:
  /// **'Reemplazar receta actual'**
  String get swapReplaceCurrentBtn;

  /// No description provided for @swapReviewAndSaveBtn.
  ///
  /// In es, this message translates to:
  /// **'Revisar y guardar'**
  String get swapReviewAndSaveBtn;

  /// No description provided for @swapSavedAsNewSnack.
  ///
  /// In es, this message translates to:
  /// **'Nueva versión guardada en Mis recetas (original intacta).'**
  String get swapSavedAsNewSnack;

  /// No description provided for @swapReplacedCurrentSnack.
  ///
  /// In es, this message translates to:
  /// **'Receta actual actualizada con las sustituciones.'**
  String get swapReplacedCurrentSnack;

  /// No description provided for @swapNeedOnePairError.
  ///
  /// In es, this message translates to:
  /// **'Selecciona al menos un ingrediente y escribe su reemplazo.'**
  String get swapNeedOnePairError;

  /// No description provided for @shoppingViewGrouped.
  ///
  /// In es, this message translates to:
  /// **'Por pasillos'**
  String get shoppingViewGrouped;

  /// No description provided for @shoppingViewSimple.
  ///
  /// In es, this message translates to:
  /// **'Lista simple'**
  String get shoppingViewSimple;

  /// No description provided for @aisleProduce.
  ///
  /// In es, this message translates to:
  /// **'Frutas y verduras'**
  String get aisleProduce;

  /// No description provided for @aisleMeatAndProtein.
  ///
  /// In es, this message translates to:
  /// **'Carnes y proteínas'**
  String get aisleMeatAndProtein;

  /// No description provided for @aisleDairyAndEggs.
  ///
  /// In es, this message translates to:
  /// **'Lácteos y huevos'**
  String get aisleDairyAndEggs;

  /// No description provided for @aislePantryAndGrains.
  ///
  /// In es, this message translates to:
  /// **'Despensa y granos'**
  String get aislePantryAndGrains;

  /// No description provided for @aisleCondimentsAndOils.
  ///
  /// In es, this message translates to:
  /// **'Condimentos y aceites'**
  String get aisleCondimentsAndOils;

  /// No description provided for @aisleOther.
  ///
  /// In es, this message translates to:
  /// **'Otros'**
  String get aisleOther;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
