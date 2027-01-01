// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'ChefLab';

  @override
  String get splashTagline => 'Tu cocina inteligente';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonGoToSettings => 'Ir a Ajustes';

  @override
  String get navExplore => 'Explorar';

  @override
  String get navImport => 'Importar';

  @override
  String get navSaved => 'Mis recetas';

  @override
  String get navPantry => 'Mi despensa';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get categoryAll => 'Todas';

  @override
  String get categoryBreakfast => 'Desayuno';

  @override
  String get categoryLunch => 'Almuerzo';

  @override
  String get categoryDinner => 'Cena';

  @override
  String get categorySweet => 'Dulce';

  @override
  String get dietKeto => 'Keto';

  @override
  String get dietSugarFree => 'Sin azúcar';

  @override
  String get dietVegetarian => 'Vegetariana';

  @override
  String get dietVegan => 'Vegana';

  @override
  String get dietHighProtein => 'Alta en proteína';

  @override
  String get exploreSubtitle => '¿Qué vamos a cocinar hoy?';

  @override
  String get explorePantryChip => 'Mi despensa';

  @override
  String explorePantryChipCount(int count) {
    return 'Mi despensa ($count)';
  }

  @override
  String get exploreSearchHint => 'Buscar recetas en línea o ingredientes...';

  @override
  String get exploreClearSearchTooltip => 'Limpiar búsqueda';

  @override
  String get exploreSearchingOnline => 'Buscando recetas en línea...';

  @override
  String get exploreEmptyTitle => 'No encontramos recetas con ese filtro';

  @override
  String exploreEmptyWithQuery(String query) {
    return 'No encontramos resultados en línea para \"$query\". Puedes generar 5 recetas al instante con IA.';
  }

  @override
  String get exploreEmptyDefault =>
      'Prueba con otro ingrediente o vuelve a explorar todas las categorías.';

  @override
  String get exploreGeneratingWithAi => 'Generando 5 recetas con IA...';

  @override
  String exploreGenerateForQuery(String query) {
    return 'Generar 5 recetas con IA para \"$query\"';
  }

  @override
  String exploreNotWhatLookingFor(String query) {
    return '¿No es lo que buscas? Genera 5 recetas con IA para \"$query\"';
  }

  @override
  String get exploreMinCharsToGenerate =>
      'Escribe al menos 2 caracteres para generar una receta con ChefLab.';

  @override
  String get exploreClearFilters => 'Limpiar filtros';

  @override
  String get exploreWithYourIngredients => 'Con tus ingredientes';

  @override
  String get exploreWithYourIngredientsSub =>
      'Ordenadas por mayor número de coincidencias con tu despensa';

  @override
  String get exploreWithYourIngredientsEmpty =>
      'Ninguna receta de esta vista coincide aún con tu despensa';

  @override
  String get exploreMoreInspiration => 'Más inspiración';

  @override
  String get exploreOtherRecipes => 'Otras recetas para descubrir';

  @override
  String get exploreOtherRecipesSub =>
      'Sin coincidencias directas con tu despensa';

  @override
  String get exploreDiscoverRecipes => 'Descubre recetas';

  @override
  String get exploreShuffle => 'Mezclar';

  @override
  String get exploreRecipeCountOne => '1 receta';

  @override
  String exploreRecipeCountMany(int count) {
    return '$count recetas';
  }

  @override
  String get exploreRetry => 'Reintentar';

  @override
  String explorePostWorkoutKcal(int kcal) {
    return 'Post-entreno: ~$kcal kcal quemadas';
  }

  @override
  String get explorePostWorkoutDefault =>
      'Post-entreno: recetas recomendadas para recuperarte';

  @override
  String get explorePostWorkoutSubtitle =>
      'Sugerencias de recuperación desde FormLab';

  @override
  String get explorePostWorkoutDismissTooltip => 'Ocultar aviso post-entreno';

  @override
  String get recipeCardRemoveTooltip => 'Quitar de Mis Recetas';

  @override
  String get recipeCardSaveTooltip => 'Guardar en Mis Recetas';

  @override
  String get recipeCardPantryMatchOne => 'Tienes 1 ingrediente';

  @override
  String recipeCardPantryMatchMany(int count) {
    return 'Tienes $count ingredientes';
  }

  @override
  String get recipeCardServingsOne => '1 porción';

  @override
  String recipeCardServingsMany(int count) {
    return '$count porciones';
  }

  @override
  String snackRemovedFromSaved(String title) {
    return 'Quitaste \"$title\" de Mis recetas.';
  }

  @override
  String snackSavedToSaved(String title) {
    return '\"$title\" guardada en Mis recetas.';
  }

  @override
  String get savedTitle => 'Mis Recetas';

  @override
  String get savedShoppingChip => 'Compras';

  @override
  String savedShoppingChipCount(int count) {
    return 'Compras ($count)';
  }

  @override
  String get savedEmptyTitle => 'Aún no tienes recetas guardadas';

  @override
  String get savedEmptyBody =>
      'Guarda tus platos favoritos desde Explorar o importa un enlace para tenerlos siempre a mano.';

  @override
  String get savedExploreButton => 'Explorar recetas';

  @override
  String get pantryTitle => 'Mi despensa';

  @override
  String get pantryViewRecipes => 'Ver recetas';

  @override
  String get pantryClearTooltip => 'Vaciar Mi despensa';

  @override
  String get pantryClearedSnack => 'Se vació Mi despensa.';

  @override
  String get pantryBannerEmpty =>
      'Marca los ingredientes que tienes en casa y en Explorar verás primero recetas que puedes cocinar hoy.';

  @override
  String get pantryBannerCountOne =>
      'Tienes 1 ingrediente en casa. Explorar ya prioriza recetas con tus coincidencias.';

  @override
  String pantryBannerCountMany(int count) {
    return 'Tienes $count ingredientes en casa. Explorar ya prioriza recetas con tus coincidencias.';
  }

  @override
  String get pantrySearchHint => 'Buscar o añadir ingrediente...';

  @override
  String get pantryAddButton => 'Añadir';

  @override
  String pantryQuickAdd(String name) {
    return 'Añadir \"$name\" a Mi despensa';
  }

  @override
  String pantryAddedSnack(String emoji, String name) {
    return '$emoji $name agregado a Mi despensa.';
  }

  @override
  String pantryAlreadyAddedSnack(String emoji, String name) {
    return '$emoji $name ya está en Mi despensa.';
  }

  @override
  String get pantryInYourPantry => 'En tu despensa';

  @override
  String pantryNoSelectedMatch(String query) {
    return 'Ningún ingrediente marcado coincide con \"$query\".';
  }

  @override
  String get pantryRemoveChipTooltip => 'Quitar de Mi despensa';

  @override
  String pantryNotFoundTitle(String query) {
    return 'No encontramos \"$query\" en el catálogo';
  }

  @override
  String get pantryNotFoundBody =>
      'Puedes agregarlo como ingrediente personalizado con el botón de arriba.';

  @override
  String get pantrySelectAll => 'Marcar todas';

  @override
  String get pantryDeselectAll => 'Desmarcar todas';

  @override
  String get pantryCatProteins => 'Proteínas';

  @override
  String get pantryCatComplexCarbs => 'Carbohidratos complejos';

  @override
  String get pantryCatVegetables => 'Verduras';

  @override
  String get pantryCatFruits => 'Frutas';

  @override
  String get pantryCatDairyEggs => 'Lácteos y huevos';

  @override
  String get pantryCatFatsSauces => 'Grasas, aceites y salsas';

  @override
  String get pantryCatBasicsSpices => 'Básicos y especias';

  @override
  String get importerTitle => 'Importar receta';

  @override
  String get importerHeroTitle =>
      'Convierte cualquier video o blog en una receta clara';

  @override
  String get importerHeroBody =>
      'Pega un enlace de YouTube, Instagram, TikTok, Facebook o cualquier blog/sitio web de recetas (JSON-LD sin gastar cuota + fallback con IA).';

  @override
  String get importerReceivedFromShare =>
      'Enlace recibido desde otra aplicación.';

  @override
  String get importerLinkLabel => 'Enlace del video o sitio web';

  @override
  String get importerClearLinkTooltip => 'Borrar enlace';

  @override
  String get importerPasteTooltip => 'Pegar del portapapeles';

  @override
  String get importerClipboardEmpty => 'El portapapeles está vacío.';

  @override
  String get importerDetectedPlatform => 'Plataforma detectada:';

  @override
  String get importerButtonImporting => 'Importando...';

  @override
  String get importerButtonImport => 'Importar receta';

  @override
  String get importerButtonPaste => 'Pegar';

  @override
  String importerServerLabel(String url) {
    return 'Servidor: $url';
  }

  @override
  String get importerChangeServer => 'Cambiar';

  @override
  String importerSavedSnack(String title) {
    return '\"$title\" guardada en Mis Recetas';
  }

  @override
  String get importerViewAction => 'Ver';

  @override
  String importerProcessingVideo(String platform) {
    return 'Procesando video de $platform';
  }

  @override
  String get importerSocialNetwork => 'red social';

  @override
  String get importerStepAnalyzing => 'Analizando enlace...';

  @override
  String get importerStepExtracting => 'Extrayendo información del video...';

  @override
  String get importerStepParsing =>
      'Interpretando ingredientes y nutrición con IA...';

  @override
  String get importerGoToSettings => 'Ir a Ajustes';

  @override
  String get importerConfigureServer => 'Configurar servidor';

  @override
  String get importerPreviewHeader => 'Vista previa editable';

  @override
  String get importerPreviewReady => 'Revisa y ajusta antes de guardar';

  @override
  String get importerPreviewTitleLabel => 'Título de la receta';

  @override
  String get importerPreviewServings => 'Porciones';

  @override
  String importerPreviewIngredients(int count) {
    return 'Ingredientes ($count)';
  }

  @override
  String get importerEditIngredientTitle => 'Editar ingrediente';

  @override
  String get importerIngredientLabel => 'Ingrediente';

  @override
  String get importerAmountLabel => 'Cantidad';

  @override
  String get importerUnitLabel => 'Unidad';

  @override
  String get importerAddIngredientHint => 'Agregar ingrediente rápido...';

  @override
  String get importerSaveToLibrary => 'Guardar en Mis Recetas';

  @override
  String get importerSavedInLibrary => 'Guardada en Mis Recetas';

  @override
  String get importerOpenDetail => 'Ver detalle';

  @override
  String get importerImportAnother => 'Importar otra';

  @override
  String get importerCancel => 'Cancelar';

  @override
  String get importerSave => 'Guardar';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsSectionAppearance => 'Apariencia';

  @override
  String get settingsThemeTitle => 'Tema de la aplicación';

  @override
  String get settingsThemeSubtitle =>
      'Elige entre claro, oscuro o seguir el tema del dispositivo.';

  @override
  String get settingsThemeSystem => 'Sistema';

  @override
  String get settingsThemeLight => 'Claro';

  @override
  String get settingsThemeDark => 'Oscuro';

  @override
  String get settingsSectionLanguage => 'Idioma';

  @override
  String get settingsLanguageTitle => 'Idioma de la aplicación';

  @override
  String get settingsLanguageSubtitle =>
      'Cambia el idioma de la interfaz y las recetas generadas con IA en tiempo real.';

  @override
  String get settingsLanguageSystem => 'Sistema';

  @override
  String get settingsLanguageSpanish => 'Español';

  @override
  String get settingsLanguageEnglish => 'Inglés';

  @override
  String get settingsSectionKitchen => 'Cocina y medidas';

  @override
  String get settingsUnitTitle => 'Unidad predeterminada';

  @override
  String get settingsUnitSubtitle =>
      'Se aplicará automáticamente al abrir cualquier receta.';

  @override
  String get settingsUnitCups => 'Tazas y cdas';

  @override
  String get settingsUnitMetric => 'g / ml';

  @override
  String get settingsUnitImperial => 'oz / °F';

  @override
  String get settingsSectionServer => 'Servidor de importación';

  @override
  String get settingsServerTitle => 'URL del backend FastAPI';

  @override
  String get settingsServerSubtitle =>
      'Por defecto apunta al backend en producción. Para depurar en local usa http://10.0.2.2:8000 o la IP Wi-Fi de tu PC.';

  @override
  String get settingsServerFieldLabel => 'URL del servidor';

  @override
  String get settingsServerInvalidUrl =>
      'La URL debe comenzar con http:// o https:// (ej. https://chefia-iodb.onrender.com).';

  @override
  String settingsServerSavedSnack(String url) {
    return 'URL del servidor guardada: $url';
  }

  @override
  String settingsServerResetSnack(String url) {
    return 'URL restablecida a $url';
  }

  @override
  String get settingsServerSaveBtn => 'Guardar URL';

  @override
  String get settingsServerTestingBtn => 'Probando...';

  @override
  String get settingsServerTestBtn => 'Probar';

  @override
  String get settingsServerResetBtn => 'Restablecer';

  @override
  String settingsServerTestOk(String url) {
    return 'Conexión exitosa con $url';
  }

  @override
  String settingsServerTestFail(String url) {
    return 'El servicio de IA en $url no está disponible o está despertando, intenta en unos segundos.';
  }

  @override
  String get settingsSectionGeminiKey => 'API Key de Gemini';

  @override
  String get settingsGeminiKeyTitle => 'Tu clave personal de Gemini';

  @override
  String get settingsGeminiKeyActive =>
      'Activa: lista para usar funciones con IA.';

  @override
  String get settingsGeminiKeyRequired =>
      'Requerida para generar, adaptar, traducir e importar recetas con IA.';

  @override
  String get settingsGeminiKeyHelp =>
      'Puedes crear una API key gratis en Google AI Studio (aistudio.google.com). Tu clave solo se guarda de forma segura en este dispositivo y nunca se almacena en el servidor.';

  @override
  String get settingsGeminiOpenAiStudio => 'Abrir aistudio.google.com';

  @override
  String get settingsGeminiOpenBrowserFallback =>
      'Abre aistudio.google.com desde tu navegador.';

  @override
  String get settingsGeminiFieldLabel => 'Clave de Google AI Studio (AIza...)';

  @override
  String get settingsGeminiShowTooltip => 'Mostrar API key';

  @override
  String get settingsGeminiHideTooltip => 'Ocultar API key';

  @override
  String get settingsGeminiSaveBtn => 'Guardar';

  @override
  String get settingsGeminiDeleteBtn => 'Eliminar';

  @override
  String get settingsGeminiSavedSnack =>
      'API key de Gemini guardada de forma segura en este dispositivo.';

  @override
  String get settingsGeminiDeletedSnack =>
      'API key de Gemini eliminada de este dispositivo.';

  @override
  String get settingsGeminiEmptyTestSnack =>
      'Escribe tu API key de Gemini antes de probarla.';

  @override
  String get settingsSectionAbout => 'Acerca de ChefLab';

  @override
  String get settingsSectionDataBackup => 'Datos y respaldo';

  @override
  String get settingsDataBackupTitle => 'Respaldo local en JSON';

  @override
  String settingsDataBackupSummary(int recipes, int meals, int pantry) {
    return '$recipes recetas guardadas · $meals comidas en plan · $pantry en despensa';
  }

  @override
  String get settingsDataBackupHelp =>
      'Exporta o restaura tus recetas guardadas, plan semanal y Mi despensa en formato JSON versionado. Tu API key de Gemini nunca se exporta.';

  @override
  String get settingsExportBackupBtn => 'Exportar biblioteca (JSON)';

  @override
  String get settingsImportBackupBtn => 'Importar respaldo (JSON)';

  @override
  String get settingsExportBackupSuccessSnack =>
      'Respaldo JSON listo para guardar o compartir.';

  @override
  String get settingsExportBackupCopiedSnack =>
      'Respaldo JSON copiado al portapapeles.';

  @override
  String get settingsImportDialogTitle => 'Restaurar respaldo de ChefLab';

  @override
  String settingsImportDialogSummary(int recipes, int meals, int pantry) {
    return 'El archivo contiene $recipes recetas, $meals comidas en el plan semanal y $pantry ingredientes en despensa. ¿Cómo deseas restaurarlo?';
  }

  @override
  String get settingsImportMergeBtn => 'Combinar';

  @override
  String get settingsImportReplaceBtn => 'Reemplazar';

  @override
  String settingsImportSuccessSnack(int recipes, int meals, int pantry) {
    return 'Respaldo restaurado ($recipes recetas, $meals comidas, $pantry en despensa).';
  }

  @override
  String get settingsImportErrorInvalidJson =>
      'El archivo seleccionado no es un JSON válido.';

  @override
  String get settingsImportErrorWrongApp =>
      'Este archivo no corresponde a un respaldo de ChefLab.';

  @override
  String get settingsImportErrorUnsupportedSchema =>
      'Versión de esquema de respaldo no soportada.';

  @override
  String get settingsImportErrorEmpty =>
      'El respaldo está vacío y no contiene datos para restaurar.';

  @override
  String get settingsImportErrorGeneric =>
      'No se pudo leer el archivo de respaldo.';

  @override
  String get settingsAboutSubtitle => 'Tu asistente de cocina inteligente';

  @override
  String get settingsOfflineTitle => 'Almacenamiento local activo';

  @override
  String get settingsOfflineSubtitle =>
      'Tus recetas guardadas, Mi Despensa y ajustes se conservan en el dispositivo.';

  @override
  String get byokMissingKeyMessage =>
      'Configura tu propia API key de Gemini en Ajustes para usar esta función.';

  @override
  String get byokDialogTitle => 'API Key de Gemini requerida';

  @override
  String get byokOnboardingTitle => 'Configura tu clave gratuita de Gemini';

  @override
  String get byokOnboardingUpdateTitle => 'Actualiza tu clave de Gemini';

  @override
  String get byokOnboardingSubtitle =>
      'Las funciones con IA (importar videos, generar, adaptar y traducir recetas) usan tu propia clave de Google AI Studio.';

  @override
  String get byokOnboardingInvalidNotice =>
      'La clave guardada no fue aceptada o venció. Pega una clave válida para continuar.';

  @override
  String get byokBenefitPrivacyTitle => 'Privacidad total';

  @override
  String get byokBenefitPrivacyBody =>
      'Tu clave se guarda cifrada solo en este dispositivo y nunca se almacena en el servidor.';

  @override
  String get byokBenefitFreeTitle => 'Costo cero';

  @override
  String get byokBenefitFreeBody =>
      'Crea una clave gratuita en Google AI Studio en menos de 1 minuto, sin costos ni límites compartidos.';

  @override
  String get byokOfflineReassurance =>
      'Sin clave puedes seguir consultando tus recetas locales, Mi despensa y enlaces desde FormLab.';

  @override
  String get byokOpenAiStudioBtn => 'Abrir Google AI Studio';

  @override
  String get byokPasteKeyTooltip => 'Pegar clave del portapapeles';

  @override
  String get byokSaveAndContinueBtn => 'Guardar y continuar';

  @override
  String get byokNotNowBtn => 'Ahora no';

  @override
  String get byokEmptyKeyError => 'Pega tu clave de Gemini antes de guardar.';

  @override
  String get byokConfigureKeyBtn => 'Configurar API key';

  @override
  String get byokInvalidKeyMessage =>
      'Tu clave de Gemini no es válida o venció. Actualízala para seguir usando la IA.';

  @override
  String get importerNoKeyBannerTitle => 'Clave de Gemini no configurada';

  @override
  String get importerNoKeyBannerBody =>
      'Para importar recetas desde videos necesitas tu clave gratuita de Google AI Studio. Tus recetas locales funcionan sin clave.';

  @override
  String get backendWakingOrUnavailable =>
      'El servicio de IA no está disponible o está despertando, intenta en unos segundos.';

  @override
  String get backendWakingHint =>
      'El servicio de IA está despertando (puede tardar hasta 45 s la primera vez). Tus recetas locales siguen disponibles.';

  @override
  String get backendOfflineLocalFallbackNote =>
      'Mientras tanto, tus recetas locales, guardadas y los enlaces de FormLab siguen disponibles.';

  @override
  String get backendRateLimited =>
      'Se alcanzó temporalmente el límite de solicitudes de IA. Intenta en unos segundos.';

  @override
  String get detailNotFoundTitle => 'Receta no encontrada';

  @override
  String get detailNotFoundBody => 'Esta receta ya no está disponible.';

  @override
  String get detailBack => 'Volver';

  @override
  String get detailShareTooltip => 'Compartir receta';

  @override
  String get detailShareBtn => 'Compartir';

  @override
  String get detailSaveTooltip => 'Guardar en Mis Recetas';

  @override
  String get detailRemoveTooltip => 'Quitar de Mis Recetas';

  @override
  String get detailTranslateBtn => 'Traducir al español';

  @override
  String get detailTranslating => 'Traduciendo...';

  @override
  String get detailTranslatedSnack =>
      'Receta traducida al español. Puedes guardarla en Mis recetas.';

  @override
  String get detailTranslateError =>
      'No pudimos traducir la receta en este momento. Inténtalo de nuevo.';

  @override
  String get detailAdaptBtn => 'Adaptar receta';

  @override
  String get detailAdapting => 'Adaptando...';

  @override
  String get detailAdaptSheetTitle => 'Adaptar receta con ChefLab';

  @override
  String get detailAdaptSheetSubtitle =>
      'Elige la dieta objetivo. ChefLab evaluará si la adaptación tiene sentido culinario antes de modificarla.';

  @override
  String detailAdaptedBannerTitle(String diet) {
    return 'Receta adaptada a $diet';
  }

  @override
  String get detailViewOriginal => 'Volver a la original';

  @override
  String get detailSaveAdapted => 'Guardar versión adaptada';

  @override
  String get detailAdaptedSavedSnack =>
      'Versión adaptada guardada en Mis recetas.';

  @override
  String get detailAdaptError =>
      'No pudimos adaptar la receta en este momento. Inténtalo de nuevo.';

  @override
  String detailInfeasibleTitle(String diet) {
    return 'No recomendamos adaptarla a $diet';
  }

  @override
  String detailExploreNativeDiet(String diet) {
    return 'Buscar recetas $diet';
  }

  @override
  String get detailCookingMode => 'Modo Cocina';

  @override
  String get detailAddToShoppingList => 'Agregar a lista de compras';

  @override
  String detailShoppingAddedSnack(int count) {
    return '$count ingredientes agregados a la Lista de Compras.';
  }

  @override
  String get detailShoppingAllInPantrySnack =>
      '¡Ya tienes todos los ingredientes en Mi despensa!';

  @override
  String get detailViewListAction => 'Ver lista';

  @override
  String get detailServingsLabel => 'Porciones';

  @override
  String get detailIngredientsTitle => 'Ingredientes';

  @override
  String get detailInPantryBadge => 'En tu despensa';

  @override
  String get detailOptionalBadge => 'Opcional';

  @override
  String get detailStepsTitle => 'Preparación';

  @override
  String detailStepsProgress(int done, int total) {
    return '$done de $total pasos';
  }

  @override
  String get detailNutritionTitle => 'Información nutricional';

  @override
  String get detailPerServing => 'Por porción';

  @override
  String get detailPer100g => 'Por 100 g';

  @override
  String get detailNutritionSubServing => 'Valores estimados por porción';

  @override
  String detailNutritionSubScaled(String multiplier) {
    return 'Valores estimados escalados ($multiplier)';
  }

  @override
  String get detailNutritionSub100g => 'Valores estimados por cada 100 g';

  @override
  String get detailNutritionLowConfidence =>
      'Estimación aproximada basada en el peso calculado de los ingredientes.';

  @override
  String get detailLogInMacroLab => 'Registrar en MacroLab';

  @override
  String get detailMacroLabNotInstalled =>
      'MacroLab no está instalada en este dispositivo';

  @override
  String get detailPhotoByPrefix => 'Foto por ';

  @override
  String get detailPhotoByMiddle => ' en ';

  @override
  String get detailCalories => 'Calorías';

  @override
  String get detailProtein => 'Proteína';

  @override
  String get detailCarbs => 'Carbohidratos';

  @override
  String get detailFat => 'Grasas';

  @override
  String get detailFiber => 'Fibra';

  @override
  String get detailSugar => 'Azúcar';

  @override
  String get detailSodium => 'Sodio';

  @override
  String get detailPrepTime => 'Prep';

  @override
  String get detailCookTime => 'Cocción';

  @override
  String get detailTotalTime => 'Total';

  @override
  String get cookingModeTitle => 'Modo Cocina';

  @override
  String get cookingModeExitTooltip => 'Salir de Modo Cocina';

  @override
  String get cookingModeViewIngredients => 'Ver ingredientes';

  @override
  String get cookingModeScreenOnTooltip =>
      'Mantener pantalla encendida: activado';

  @override
  String get cookingModeScreenOffTooltip =>
      'Mantener pantalla encendida: desactivado';

  @override
  String get cookingModeScreenOnSnack =>
      'Pantalla encendida activada mientras cocinas.';

  @override
  String get cookingModeScreenOffSnack => 'Modo de pantalla normal restaurado.';

  @override
  String cookingModeStepOf(int current, int total) {
    return 'Paso $current de $total';
  }

  @override
  String get cookingModeScreenOnLabel => 'Pantalla encendida';

  @override
  String get cookingModeScreenNormalLabel => 'Pantalla normal';

  @override
  String cookingModeStepBadge(int number) {
    return 'PASO $number';
  }

  @override
  String get cookingModeStepDone => 'Paso completado';

  @override
  String get cookingModeMarkLastDone => 'Marcar último paso completado';

  @override
  String get cookingModeCompleteAndNext => 'Completar paso y continuar';

  @override
  String get cookingModePrevious => 'Anterior';

  @override
  String get cookingModeNext => 'Siguiente';

  @override
  String get cookingModeFinish => 'Finalizar';

  @override
  String cookingModeIngredientsChip(int done, int total) {
    return 'Ingredientes ($done/$total)';
  }

  @override
  String cookingModeIngredientsProgress(int done, int total) {
    return '$done de $total listos';
  }

  @override
  String get cookingModeIngredientsReset => 'Desmarcar';

  @override
  String get cookingModeDetectedTimers => 'Temporizadores detectados';

  @override
  String cookingModeStartTimer(String duration) {
    return 'Iniciar $duration';
  }

  @override
  String cookingModeTimerRunningForStep(int step) {
    return 'Temporizador · Paso $step';
  }

  @override
  String get cookingModeTimerPaused => 'En pausa';

  @override
  String get cookingModeTimerPause => 'Pausar';

  @override
  String get cookingModeTimerResume => 'Reanudar';

  @override
  String get cookingModeTimerReset => 'Reiniciar';

  @override
  String get cookingModeTimerDismiss => 'Cerrar';

  @override
  String get cookingModeTimerDoneTitle => '¡Tiempo terminado!';

  @override
  String cookingModeTimerDoneBody(int step, String duration) {
    return 'El temporizador del paso $step ($duration) ha finalizado.';
  }

  @override
  String get shoppingListTitle => 'Lista de Compras';

  @override
  String get shoppingListClearPurchased => 'Limpiar comprados';

  @override
  String get shoppingListClearAllTooltip => 'Vaciar lista';

  @override
  String get shoppingListClearedSnack => 'Se vació la Lista de Compras.';

  @override
  String get shoppingListAddHint => 'Agregar producto manualmente...';

  @override
  String get shoppingListAddBtn => 'Agregar';

  @override
  String get shoppingListEmptyTitle => 'Tu lista de compras está vacía';

  @override
  String get shoppingListEmptyBody =>
      'Abre cualquier receta y pulsa \"Agregar a lista de compras\" para añadir automáticamente los ingredientes que te faltan.';

  @override
  String get shoppingListToBuy => 'Por comprar';

  @override
  String get shoppingListPurchased => 'Comprados';

  @override
  String get shoppingListRemoveTooltip => 'Quitar de la lista';

  @override
  String shoppingListInPantryBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count artículos ya están en Mi despensa',
      one: '1 artículo ya está en Mi despensa',
    );
    return '$_temp0';
  }

  @override
  String get shoppingListHideInPantry => 'Ocultar en despensa';

  @override
  String get shoppingListInPantryTag => 'En tu despensa';

  @override
  String get shoppingListAllHiddenInPantry =>
      'Todos los artículos pendientes ya están en Mi despensa.';

  @override
  String get mealPlannerTitle => 'Planificador semanal';

  @override
  String get mealPlannerChip => 'Plan semanal';

  @override
  String mealPlannerChipCount(int count) {
    return 'Plan ($count)';
  }

  @override
  String get mealSlotBreakfast => 'Desayuno';

  @override
  String get mealSlotLunch => 'Almuerzo';

  @override
  String get mealSlotDinner => 'Cena';

  @override
  String get mealSlotSnack => 'Snack';

  @override
  String get weekdayMonShort => 'Lun';

  @override
  String get weekdayTueShort => 'Mar';

  @override
  String get weekdayWedShort => 'Mié';

  @override
  String get weekdayThuShort => 'Jue';

  @override
  String get weekdayFriShort => 'Vie';

  @override
  String get weekdaySatShort => 'Sáb';

  @override
  String get weekdaySunShort => 'Dom';

  @override
  String get weekdayMon => 'Lunes';

  @override
  String get weekdayTue => 'Martes';

  @override
  String get weekdayWed => 'Miércoles';

  @override
  String get weekdayThu => 'Jueves';

  @override
  String get weekdayFri => 'Viernes';

  @override
  String get weekdaySat => 'Sábado';

  @override
  String get weekdaySun => 'Domingo';

  @override
  String get mealPlannerAddRecipe => 'Agregar receta';

  @override
  String get mealPlannerEmptySlot => 'Sin receta asignada';

  @override
  String get mealPlannerEmptyWeekTitle => 'Tu semana está vacía';

  @override
  String get mealPlannerEmptyWeekBody =>
      'Asigna recetas a cada día para organizar tus comidas y generar una lista de compras consolidada.';

  @override
  String get mealPlannerGenerateShoppingBtn => 'Generar lista de compras';

  @override
  String mealPlannerGenerateShoppingCount(int count) {
    return 'Generar lista de compras ($count)';
  }

  @override
  String get mealPlannerGenerateSheetTitle => 'Generar lista consolidada';

  @override
  String get mealPlannerGenerateSheetSubtitle =>
      'Elige los días a incluir. Sumaremos ingredientes repetidos automáticamente.';

  @override
  String get mealPlannerSelectAllDays => 'Toda la semana';

  @override
  String get mealPlannerSkipPantryOption =>
      'Omitir ingredientes ya en Mi despensa';

  @override
  String mealPlannerSkipPantryHint(int count) {
    return '$count ya están en tu despensa';
  }

  @override
  String mealPlannerGeneratedSnack(int count) {
    return '$count ingredientes consolidados agregados a la Lista de Compras.';
  }

  @override
  String get mealPlannerPickRecipeTitle => 'Elegir receta';

  @override
  String get mealPlannerPickRecipeSearchHint =>
      'Buscar en Mis recetas o catálogo...';

  @override
  String get mealPlannerMyRecipesSection => 'Mis recetas guardadas';

  @override
  String get mealPlannerCatalogSection => 'Catálogo local';

  @override
  String get mealPlannerScaleLabel => 'Porciones / escala:';

  @override
  String get mealPlannerMoveAction => 'Mover';

  @override
  String get mealPlannerAdjustScaleAction => 'Cambiar escala';

  @override
  String get mealPlannerRemoveAction => 'Quitar';

  @override
  String get mealPlannerMoveDialogTitle => 'Mover comida';

  @override
  String get mealPlannerSavedPlansTooltip => 'Planes guardados';

  @override
  String get mealPlannerSavedPlansTitle => 'Planes semanales guardados';

  @override
  String get mealPlannerSaveCurrentPlanBtn => 'Guardar semana actual';

  @override
  String get mealPlannerSavePlanNameHint => 'Ej. Semana alta en proteína';

  @override
  String mealPlannerPlanSavedSnack(String name) {
    return 'Plan \"$name\" guardado localmente.';
  }

  @override
  String mealPlannerPlanLoadedSnack(String name) {
    return 'Plan \"$name\" cargado.';
  }

  @override
  String get mealPlannerNoSavedPlans =>
      'Aún no tienes planes guardados para reutilizar.';

  @override
  String mealPlannerPlanMealsCount(int count) {
    return '$count comidas';
  }

  @override
  String get mealPlannerLoadBtn => 'Cargar';

  @override
  String get mealPlannerClearWeekTooltip => 'Vaciar semana';

  @override
  String get mealPlannerClearedSnack => 'Se vació el plan semanal.';

  @override
  String get detailAddToMealPlanBtn => 'Agregar al plan';

  @override
  String get detailAddToMealPlanTitle => 'Agregar al plan semanal';

  @override
  String detailAddedToMealPlanSnack(String title, String day, String slot) {
    return '\"$title\" agregada a $day ($slot).';
  }

  @override
  String get detailViewMealPlanAction => 'Ver plan';

  @override
  String get importerIngredientNameLabel => 'Ingrediente';

  @override
  String get importerApplyBtn => 'Aplicar';

  @override
  String get importerPreviewBanner =>
      'Receta extraída · revisa o edita antes de guardar';

  @override
  String importerPreviewMeta(int steps, int calories) {
    return '$steps pasos · $calories kcal';
  }

  @override
  String get importerPreviewIngredientsHint =>
      'Toca un ingrediente para editarlo o agrega los que falten.';

  @override
  String get importerRemoveIngredientTooltip => 'Quitar ingrediente';

  @override
  String get importerTasteUnit => 'al gusto';

  @override
  String get importerScanTitle => 'Escanear foto o captura';

  @override
  String get importerScanSubtitle =>
      'Extrae recetas de libros, notas o capturas directamente con tu clave de Gemini Vision (sin subir la imagen a Render).';

  @override
  String get importerScanCameraBtn => 'Cámara';

  @override
  String get importerScanGalleryBtn => 'Galería';

  @override
  String get importerOcrAnalyzingTitle =>
      'Analizando imagen con Gemini Vision...';

  @override
  String get importerOcrAnalyzingSubtitle =>
      'Leyendo ingredientes, cantidades, pasos y estimación nutricional directamente desde tu dispositivo.';

  @override
  String get importerOcrPickError =>
      'No pudimos abrir la cámara o galería. Verifica los permisos e inténtalo de nuevo.';

  @override
  String get importerOcrNoRecipe =>
      'No detectamos una receta clara en esta imagen. Prueba con una foto más nítida.';

  @override
  String get importerOcrMalformed =>
      'La respuesta de Gemini llegó incompleta o con formato inválido. Inténtalo de nuevo.';

  @override
  String get importerOcrNetworkError =>
      'No pudimos conectar con Gemini Vision. Verifica tu conexión a internet e inténtalo de nuevo.';

  @override
  String get detailSaveShort => 'Guardar';

  @override
  String get detailSavedShort => 'Guardada';

  @override
  String detailTotalMinutes(int minutes) {
    return '$minutes min totales';
  }

  @override
  String detailPrepMinutes(int minutes) {
    return 'Prep $minutes min';
  }

  @override
  String detailCookMinutes(int minutes) {
    return 'Cocción $minutes min';
  }

  @override
  String detailServingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count porciones',
      one: '1 porción',
    );
    return '$_temp0';
  }

  @override
  String get detailAlreadyMatchesDiet => 'Esta receta ya cumple esta dieta';

  @override
  String detailInfeasibleFallback(String diet) {
    return 'Esta receta no se puede adaptar a $diet sin arruinar su resultado. Te recomendamos buscar una receta nativa.';
  }

  @override
  String get detailCopiedToShareSnack =>
      'Receta copiada al portapapeles para compartir.';

  @override
  String get detailShoppingAlreadyInListSnack =>
      'Esos ingredientes faltantes ya estaban en tu Lista de Compras.';

  @override
  String get detailRemovedFromSavedSnack => 'Receta quitada de Mis recetas.';

  @override
  String get detailSavedToMyRecipesSnack => 'Receta guardada en Mis recetas.';

  @override
  String detailIngredientsWithPantry(int total, int have) {
    return '$total ingredientes · tienes $have en tu despensa';
  }

  @override
  String detailIngredientsTapToCheck(int total) {
    return '$total ingredientes · toca para marcar';
  }

  @override
  String get detailCupsUnitShort => 'Tazas';

  @override
  String get detailImperialUnitShort => 'oz / °F';

  @override
  String detailServingsDecimalCount(String count) {
    return '$count porciones';
  }

  @override
  String detailAddToShoppingListMissing(int count) {
    return 'Agregar a lista de compras ($count faltantes)';
  }

  @override
  String detailStepsCompleted(int done, int total) {
    return '$done de $total pasos completados';
  }

  @override
  String get detailResetSteps => 'Reiniciar';

  @override
  String detailStepLabel(int number) {
    return 'Paso $number';
  }

  @override
  String detailNutritionStdEstimate(int grams) {
    return 'Estimación aproximada basada en peso estándar (~$grams g totales).';
  }

  @override
  String detailNutritionIngEstimate(int grams) {
    return 'Estimación calculada con el peso total de los ingredientes (~$grams g).';
  }

  @override
  String get detailDismissNoticeTooltip => 'Cerrar aviso';

  @override
  String detailServingsOriginalReset(int count) {
    return 'Original: $count · Restablecer';
  }

  @override
  String get detailServingsAdjustHint => 'Ajusta las cantidades al instante';

  @override
  String get detailDecreaseServingsTooltip => 'Reducir porciones';

  @override
  String get detailIncreaseServingsTooltip => 'Aumentar porciones';

  @override
  String get detailCarbsShort => 'Carbos';

  @override
  String get detailAdaptedSavedBadge => 'Guardada en Mis recetas';

  @override
  String get exploreAiSuggestionsTitle => 'Sugerencias con IA';

  @override
  String get exploreAiSuggestionsSubtitle =>
      '5 ideas distintas según tus filtros';

  @override
  String exploreAiSuggestionsForQuery(String query) {
    return '5 variaciones distintas para \"$query\"';
  }

  @override
  String get exploreAiGenerateFiveBtn => 'Generar 5';

  @override
  String get exploreAiRefreshFiveBtn => 'Nuevas 5';

  @override
  String get exploreAiLoadingFive => 'Generando 5 variaciones con IA...';

  @override
  String get exploreAiNoKeyTitle => 'Activa 5 sugerencias con IA';

  @override
  String get exploreAiNoKeyBody =>
      'Configura tu API key gratuita en Ajustes → API Key de Gemini para generar 5 variaciones de lo que busques.';

  @override
  String get exploreAiEmptyPrompt =>
      'Toca \"Generar 5\" o desliza hacia abajo para crear 5 variaciones con IA.';

  @override
  String exploreAiEmptyPromptForQuery(String query) {
    return 'Toca \"Generar 5\" o desliza hacia abajo para crear 5 variaciones de \"$query\".';
  }

  @override
  String get recipeEditAction => 'Editar';

  @override
  String get recipeDeleteAction => 'Eliminar';

  @override
  String get recipeEditTooltip => 'Editar receta';

  @override
  String get recipeDeleteTooltip => 'Eliminar receta';

  @override
  String get recipeEditorTitle => 'Editar receta';

  @override
  String get recipeEditorSaveBtn => 'Guardar cambios';

  @override
  String get recipeEditorDescriptionLabel => 'Descripción';

  @override
  String get recipeEditorCategoryLabel => 'Categoría';

  @override
  String get recipeEditorPrepMinLabel => 'Prep (min)';

  @override
  String get recipeEditorCookMinLabel => 'Cocción (min)';

  @override
  String recipeEditorStepsSection(int count) {
    return 'Pasos ($count)';
  }

  @override
  String get recipeEditorAddStepHint => 'Agregar un nuevo paso...';

  @override
  String get recipeEditorEditStepTitle => 'Editar paso';

  @override
  String get recipeEditorStepFieldLabel => 'Instrucción';

  @override
  String get recipeEditorRemoveStepTooltip => 'Quitar paso';

  @override
  String get recipeEditorTitleRequired => 'Escribe un título para la receta.';

  @override
  String get recipeUpdatedSnack => 'Receta actualizada correctamente.';

  @override
  String get recipeDeleteConfirmTitle => '¿Eliminar receta?';

  @override
  String recipeDeleteConfirmBody(String title) {
    return '¿Seguro que deseas eliminar \"$title\" de tus recetas guardadas?';
  }

  @override
  String recipeDeletedSnack(String title) {
    return '\"$title\" eliminada.';
  }

  @override
  String get cookingModeAddTimerBtn => '+ Temporizador';

  @override
  String get cookingModeAddTimerTitle => 'Nuevo temporizador';

  @override
  String get cookingModeTimerLabelField => 'Etiqueta (ej. Arroz, Salsa)';

  @override
  String get cookingModeTimerMinutesField => 'Minutos';

  @override
  String get cookingModeTimerSecondsField => 'Segundos';

  @override
  String get cookingModeTimerAddAction => 'Iniciar';

  @override
  String cookingModeActiveTimersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count temporizadores activos',
      one: '1 temporizador activo',
    );
    return '$_temp0';
  }

  @override
  String cookingModeTimerNotificationBody(String label) {
    return 'El temporizador \"$label\" ha terminado.';
  }

  @override
  String get detailICookedThisBtn => 'Ya la cociné';

  @override
  String detailCookedCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cocinada $count veces',
      one: 'Cocinada 1 vez',
    );
    return '$_temp0';
  }

  @override
  String detailLastCookedLabel(String date) {
    return 'Última vez: $date';
  }

  @override
  String get detailCookedLoggedSnack =>
      '¡Genial! Registramos que cocinaste esta receta hoy.';

  @override
  String get detailPersonalNotesTitle => 'Notas personales y valoración';

  @override
  String get detailPersonalNotesEmpty =>
      'Guarda tus ajustes locales (ej. \"usar menos sal\", \"hornear 5 min menos\") sin alterar la receta original.';

  @override
  String get detailEditNoteBtn => 'Editar nota';

  @override
  String get detailAddNoteBtn => 'Agregar nota';

  @override
  String get detailNoteDialogTitle => 'Notas personales';

  @override
  String get detailNoteDialogHint =>
      'Ej. usar menos sal, hornear 5 min menos...';

  @override
  String get detailNoteSavedSnack => 'Notas personales guardadas localmente.';

  @override
  String get detailRatingLabel => 'Tu valoración';

  @override
  String get detailRatingClearTooltip => 'Quitar valoración';

  @override
  String get collectionsTitle => 'Colecciones';

  @override
  String get collectionsAllFilter => 'Todas';

  @override
  String get collectionsNewBtn => 'Nueva colección';

  @override
  String get collectionsCreateTitle => 'Nueva colección';

  @override
  String get collectionsNameLabel => 'Nombre de la colección';

  @override
  String get collectionsNameHint =>
      'Ej. Favoritas, Almuerzos rápidos, Meal Prep';

  @override
  String get collectionsEmojiLabel => 'Ícono';

  @override
  String get collectionsCreateAction => 'Crear';

  @override
  String get collectionsAssignTitle => 'Guardar en colecciones';

  @override
  String get collectionsAssignEmpty =>
      'Aún no tienes colecciones. Crea la primera abajo.';

  @override
  String get collectionsDeleteConfirmTitle => '¿Eliminar colección?';

  @override
  String collectionsDeleteConfirmBody(String name) {
    return 'Se eliminará la colección \"$name\", pero tus recetas seguirán guardadas.';
  }

  @override
  String get collectionsEmptyFilterTitle =>
      'Esta colección no tiene recetas aún';

  @override
  String get collectionsEmptyFilterBody =>
      'Abre cualquier receta o toca \"Colecciones\" en una tarjeta para añadirla aquí.';

  @override
  String get collectionsShowAllBtn => 'Ver todas';

  @override
  String get detailNutritionAiEstimatedBadge => 'Estimación por IA';

  @override
  String get cookingModeAskAssistantTooltip => 'Preguntar al asistente';

  @override
  String get cookingModeAskAssistantTitle => 'Asistente de cocina';

  @override
  String cookingModeAskAssistantSubtitle(int step, int total, String title) {
    return 'Contexto: Paso $step de $total · $title';
  }

  @override
  String get cookingModeAssistantQuickSub => '¿Cómo sustituyo un ingrediente?';

  @override
  String get cookingModeAssistantQuickTechnique =>
      '¿Qué significa la técnica de este paso?';

  @override
  String get cookingModeAssistantQuickDone => '¿Cómo sé si ya está listo?';

  @override
  String get cookingModeAssistantQuickTexture =>
      '¿Por qué me quedó muy líquido/espeso?';

  @override
  String get cookingModeAssistantInputHint =>
      'Escribe tu duda sobre este paso...';

  @override
  String get cookingModeAssistantSendTooltip => 'Enviar pregunta';

  @override
  String get cookingModeAssistantThinking =>
      'Consultando con tu asistente culinario...';

  @override
  String get cookingModeAssistantNoKeyBody =>
      'Configura tu clave gratuita en Ajustes → API Key de Gemini para hacer preguntas contextuales directamente desde tu dispositivo.';

  @override
  String get pantryRescueBtn => '¿Qué puedo cocinar con esto?';

  @override
  String get pantryRescueTitle => 'Aprovechar mi despensa';

  @override
  String get pantryRescueSubtitle =>
      'Recetas ordenadas por mayor coincidencia con lo que ya tienes en casa.';

  @override
  String pantryRescueLocalSection(int count) {
    return 'En tu biblioteca y catálogo ($count)';
  }

  @override
  String get pantryRescueLocalEmpty =>
      'No encontramos coincidencias locales aún. Prueba pedir 5 ideas con IA usando tu despensa.';

  @override
  String get pantryRescueHaveAllBadge => '¡Tienes todo!';

  @override
  String pantryRescueMissingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Faltan $count',
      one: 'Falta 1',
    );
    return '$_temp0';
  }

  @override
  String get pantryRescueAiSectionTitle => '5 ideas con IA para tu despensa';

  @override
  String get pantryRescueAiBtn => 'Pedir 5 recetas con IA';

  @override
  String get pantryRescueAiLoading =>
      'Creando 5 recetas con tus ingredientes...';

  @override
  String get pantryRescueEmptyPantry =>
      'Agrega ingredientes en Mi despensa para descubrir qué puedes cocinar hoy.';

  @override
  String get smartPlanBtn => 'Generar semana con IA';

  @override
  String get smartPlanDialogTitle => 'Menú semanal con IA';

  @override
  String get smartPlanDialogSubtitle =>
      'Una sola llamada BYOK a Gemini para llenar tu semana según tus preferencias.';

  @override
  String get smartPlanDaysLabel => 'Días a llenar';

  @override
  String get smartPlanSlotsLabel => 'Comidas';

  @override
  String get smartPlanDietsLabel => 'Dietas (opcional)';

  @override
  String get smartPlanPrioritizePantry => 'Priorizar Mi despensa';

  @override
  String smartPlanPrioritizePantrySub(int count) {
    return 'Usa los $count ingredientes que ya tienes en casa';
  }

  @override
  String get smartPlanMixSaved => 'Mezclar con Mis recetas guardadas';

  @override
  String get smartPlanGenerateAction => 'Generar menú';

  @override
  String get smartPlanGenerating => 'Diseñando tu semana con IA...';

  @override
  String smartPlanPreviewTitle(int count) {
    return 'Vista previa del menú ($count comidas)';
  }

  @override
  String get smartPlanSavedBadge => 'Guardada';

  @override
  String get smartPlanNewAiBadge => 'Nueva IA';

  @override
  String get smartPlanReplaceBtn => 'Reemplazar semana';

  @override
  String get smartPlanMergeBtn => 'Combinar';

  @override
  String smartPlanAppliedSnack(int count) {
    return 'Se aplicaron $count comidas a tu plan semanal.';
  }

  @override
  String get adaptTabDiet => 'Dieta';

  @override
  String get adaptTabSwap => 'Sustituir ingredientes';

  @override
  String get swapSheetSubtitle =>
      'Selecciona uno o más ingredientes actuales y escribe por cuál deseas reemplazarlos. ChefLab ajustará pasos, tiempos y nutrición con IA.';

  @override
  String get swapReplacementHint =>
      'Reemplazar por (ej. cerdo, pollo, berenjena)';

  @override
  String get swapConfirmBtn => 'Adaptar con sustituciones';

  @override
  String swapSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sustituciones listas',
      one: '1 sustitución lista',
    );
    return '$_temp0';
  }

  @override
  String get swapAdaptedBannerTitle => 'Receta adaptada por sustitución';

  @override
  String get swapPreviewModalTitle => 'Revisar receta adaptada';

  @override
  String get swapPreviewEditHint =>
      'Puedes ajustar el título, tiempos, ingredientes o pasos antes de guardar.';

  @override
  String get swapSaveAsNewBtn => 'Guardar como nueva versión';

  @override
  String get swapReplaceCurrentBtn => 'Reemplazar receta actual';

  @override
  String get swapReviewAndSaveBtn => 'Revisar y guardar';

  @override
  String get swapSavedAsNewSnack =>
      'Nueva versión guardada en Mis recetas (original intacta).';

  @override
  String get swapReplacedCurrentSnack =>
      'Receta actual actualizada con las sustituciones.';

  @override
  String get swapNeedOnePairError =>
      'Selecciona al menos un ingrediente y escribe su reemplazo.';

  @override
  String get shoppingViewGrouped => 'Por pasillos';

  @override
  String get shoppingViewSimple => 'Lista simple';

  @override
  String get aisleProduce => 'Frutas y verduras';

  @override
  String get aisleMeatAndProtein => 'Carnes y proteínas';

  @override
  String get aisleDairyAndEggs => 'Lácteos y huevos';

  @override
  String get aislePantryAndGrains => 'Despensa y granos';

  @override
  String get aisleCondimentsAndOils => 'Condimentos y aceites';

  @override
  String get aisleOther => 'Otros';
}
