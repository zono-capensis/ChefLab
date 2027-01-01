// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ChefLab';

  @override
  String get splashTagline => 'Your smart kitchen assistant';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonGoToSettings => 'Go to Settings';

  @override
  String get navExplore => 'Explore';

  @override
  String get navImport => 'Import';

  @override
  String get navSaved => 'My Recipes';

  @override
  String get navPantry => 'My Pantry';

  @override
  String get navSettings => 'Settings';

  @override
  String get categoryAll => 'All';

  @override
  String get categoryBreakfast => 'Breakfast';

  @override
  String get categoryLunch => 'Lunch';

  @override
  String get categoryDinner => 'Dinner';

  @override
  String get categorySweet => 'Sweet';

  @override
  String get dietKeto => 'Keto';

  @override
  String get dietSugarFree => 'Sugar-free';

  @override
  String get dietVegetarian => 'Vegetarian';

  @override
  String get dietVegan => 'Vegan';

  @override
  String get dietHighProtein => 'High protein';

  @override
  String get exploreSubtitle => 'What are we cooking today?';

  @override
  String get explorePantryChip => 'My Pantry';

  @override
  String explorePantryChipCount(int count) {
    return 'My Pantry ($count)';
  }

  @override
  String get exploreSearchHint => 'Search recipes or ingredients...';

  @override
  String get exploreClearSearchTooltip => 'Clear search';

  @override
  String get exploreSearchingOnline => 'Searching recipes online...';

  @override
  String get exploreEmptyTitle => 'No recipes found for that filter';

  @override
  String exploreEmptyWithQuery(String query) {
    return 'No online results found for \"$query\". You can generate 5 recipes instantly with AI.';
  }

  @override
  String get exploreEmptyDefault =>
      'Try another ingredient or explore all categories.';

  @override
  String get exploreGeneratingWithAi => 'Generating 5 AI recipes...';

  @override
  String exploreGenerateForQuery(String query) {
    return 'Generate 5 AI recipes for \"$query\"';
  }

  @override
  String exploreNotWhatLookingFor(String query) {
    return 'Not what you\'re looking for? Generate 5 AI recipes for \"$query\"';
  }

  @override
  String get exploreMinCharsToGenerate =>
      'Enter at least 2 characters to generate a recipe with ChefLab.';

  @override
  String get exploreClearFilters => 'Clear filters';

  @override
  String get exploreWithYourIngredients => 'With your ingredients';

  @override
  String get exploreWithYourIngredientsSub =>
      'Sorted by most matches with your pantry';

  @override
  String get exploreWithYourIngredientsEmpty =>
      'No recipes in this view match your pantry yet';

  @override
  String get exploreMoreInspiration => 'More inspiration';

  @override
  String get exploreOtherRecipes => 'More recipes to discover';

  @override
  String get exploreOtherRecipesSub => 'No direct matches with your pantry';

  @override
  String get exploreDiscoverRecipes => 'Discover recipes';

  @override
  String get exploreShuffle => 'Shuffle';

  @override
  String get exploreRecipeCountOne => '1 recipe';

  @override
  String exploreRecipeCountMany(int count) {
    return '$count recipes';
  }

  @override
  String get exploreRetry => 'Retry';

  @override
  String explorePostWorkoutKcal(int kcal) {
    return 'Post-workout: ~$kcal kcal burned';
  }

  @override
  String get explorePostWorkoutDefault =>
      'Post-workout: recommended recovery recipes';

  @override
  String get explorePostWorkoutSubtitle => 'Recovery suggestions from FormLab';

  @override
  String get explorePostWorkoutDismissTooltip => 'Dismiss post-workout banner';

  @override
  String get recipeCardRemoveTooltip => 'Remove from My Recipes';

  @override
  String get recipeCardSaveTooltip => 'Save to My Recipes';

  @override
  String get recipeCardPantryMatchOne => 'You have 1 ingredient';

  @override
  String recipeCardPantryMatchMany(int count) {
    return 'You have $count ingredients';
  }

  @override
  String get recipeCardServingsOne => '1 serving';

  @override
  String recipeCardServingsMany(int count) {
    return '$count servings';
  }

  @override
  String snackRemovedFromSaved(String title) {
    return 'Removed \"$title\" from My Recipes.';
  }

  @override
  String snackSavedToSaved(String title) {
    return 'Saved \"$title\" to My Recipes.';
  }

  @override
  String get savedTitle => 'My Recipes';

  @override
  String get savedShoppingChip => 'Shopping';

  @override
  String savedShoppingChipCount(int count) {
    return 'Shopping ($count)';
  }

  @override
  String get savedEmptyTitle => 'No saved recipes yet';

  @override
  String get savedEmptyBody =>
      'Save your favorite dishes from Explore or import a video link to keep them handy.';

  @override
  String get savedExploreButton => 'Explore recipes';

  @override
  String get pantryTitle => 'My Pantry';

  @override
  String get pantryViewRecipes => 'View recipes';

  @override
  String get pantryClearTooltip => 'Clear My Pantry';

  @override
  String get pantryClearedSnack => 'My Pantry was cleared.';

  @override
  String get pantryBannerEmpty =>
      'Select the ingredients you have at home and Explore will prioritize recipes you can cook today.';

  @override
  String get pantryBannerCountOne =>
      'You have 1 ingredient at home. Explore already prioritizes recipes matching your pantry.';

  @override
  String pantryBannerCountMany(int count) {
    return 'You have $count ingredients at home. Explore already prioritizes recipes matching your pantry.';
  }

  @override
  String get pantrySearchHint => 'Search or add ingredient...';

  @override
  String get pantryAddButton => 'Add';

  @override
  String pantryQuickAdd(String name) {
    return 'Add \"$name\" to My Pantry';
  }

  @override
  String pantryAddedSnack(String emoji, String name) {
    return '$emoji $name added to My Pantry.';
  }

  @override
  String pantryAlreadyAddedSnack(String emoji, String name) {
    return '$emoji $name is already in My Pantry.';
  }

  @override
  String get pantryInYourPantry => 'In your pantry';

  @override
  String pantryNoSelectedMatch(String query) {
    return 'No selected ingredients match \"$query\".';
  }

  @override
  String get pantryRemoveChipTooltip => 'Remove from My Pantry';

  @override
  String pantryNotFoundTitle(String query) {
    return 'We couldn\'t find \"$query\" in the catalog';
  }

  @override
  String get pantryNotFoundBody =>
      'You can add it as a custom ingredient using the button above.';

  @override
  String get pantrySelectAll => 'Select all';

  @override
  String get pantryDeselectAll => 'Deselect all';

  @override
  String get pantryCatProteins => 'Proteins';

  @override
  String get pantryCatComplexCarbs => 'Complex carbs';

  @override
  String get pantryCatVegetables => 'Vegetables';

  @override
  String get pantryCatFruits => 'Fruits';

  @override
  String get pantryCatDairyEggs => 'Dairy & eggs';

  @override
  String get pantryCatFatsSauces => 'Fats, oils & sauces';

  @override
  String get pantryCatBasicsSpices => 'Pantry staples & spices';

  @override
  String get importerTitle => 'Import recipe';

  @override
  String get importerHeroTitle => 'Turn any video or blog into a clear recipe';

  @override
  String get importerHeroBody =>
      'Paste a link from YouTube, Instagram, TikTok, Facebook, or any recipe blog/website (zero-quota JSON-LD + BYOK AI fallback).';

  @override
  String get importerReceivedFromShare => 'Link received from another app.';

  @override
  String get importerLinkLabel => 'Video or website link';

  @override
  String get importerClearLinkTooltip => 'Clear link';

  @override
  String get importerPasteTooltip => 'Paste from clipboard';

  @override
  String get importerClipboardEmpty => 'Clipboard is empty.';

  @override
  String get importerDetectedPlatform => 'Detected platform:';

  @override
  String get importerButtonImporting => 'Importing...';

  @override
  String get importerButtonImport => 'Import recipe';

  @override
  String get importerButtonPaste => 'Paste';

  @override
  String importerServerLabel(String url) {
    return 'Server: $url';
  }

  @override
  String get importerChangeServer => 'Change';

  @override
  String importerSavedSnack(String title) {
    return '\"$title\" saved to My Recipes';
  }

  @override
  String get importerViewAction => 'View';

  @override
  String importerProcessingVideo(String platform) {
    return 'Processing video from $platform';
  }

  @override
  String get importerSocialNetwork => 'social media';

  @override
  String get importerStepAnalyzing => 'Analyzing link...';

  @override
  String get importerStepExtracting => 'Extracting video information...';

  @override
  String get importerStepParsing =>
      'Interpreting ingredients and nutrition with AI...';

  @override
  String get importerGoToSettings => 'Go to Settings';

  @override
  String get importerConfigureServer => 'Configure server';

  @override
  String get importerPreviewHeader => 'Editable preview';

  @override
  String get importerPreviewReady => 'Review and adjust before saving';

  @override
  String get importerPreviewTitleLabel => 'Recipe title';

  @override
  String get importerPreviewServings => 'Servings';

  @override
  String importerPreviewIngredients(int count) {
    return 'Ingredients ($count)';
  }

  @override
  String get importerEditIngredientTitle => 'Edit ingredient';

  @override
  String get importerIngredientLabel => 'Ingredient';

  @override
  String get importerAmountLabel => 'Amount';

  @override
  String get importerUnitLabel => 'Unit';

  @override
  String get importerAddIngredientHint => 'Add quick ingredient...';

  @override
  String get importerSaveToLibrary => 'Save to My Recipes';

  @override
  String get importerSavedInLibrary => 'Saved to My Recipes';

  @override
  String get importerOpenDetail => 'View details';

  @override
  String get importerImportAnother => 'Import another';

  @override
  String get importerCancel => 'Cancel';

  @override
  String get importerSave => 'Save';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsThemeTitle => 'App theme';

  @override
  String get settingsThemeSubtitle =>
      'Choose light, dark, or follow your device theme.';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsSectionLanguage => 'Language';

  @override
  String get settingsLanguageTitle => 'App language';

  @override
  String get settingsLanguageSubtitle =>
      'Switch the interface and AI-generated recipes language in real time.';

  @override
  String get settingsLanguageSystem => 'System';

  @override
  String get settingsLanguageSpanish => 'Español';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsSectionKitchen => 'Kitchen & units';

  @override
  String get settingsUnitTitle => 'Default measurement unit';

  @override
  String get settingsUnitSubtitle =>
      'Applied automatically when opening any recipe.';

  @override
  String get settingsUnitCups => 'Cups & tbsp';

  @override
  String get settingsUnitMetric => 'g / ml';

  @override
  String get settingsUnitImperial => 'oz / °F';

  @override
  String get settingsSectionServer => 'Import server';

  @override
  String get settingsServerTitle => 'FastAPI backend URL';

  @override
  String get settingsServerSubtitle =>
      'Defaults to the production backend. For local debugging use http://10.0.2.2:8000 or your PC\'s Wi-Fi IP.';

  @override
  String get settingsServerFieldLabel => 'Server URL';

  @override
  String get settingsServerInvalidUrl =>
      'URL must start with http:// or https:// (e.g. https://chefia-iodb.onrender.com).';

  @override
  String settingsServerSavedSnack(String url) {
    return 'Server URL saved: $url';
  }

  @override
  String settingsServerResetSnack(String url) {
    return 'URL reset to $url';
  }

  @override
  String get settingsServerSaveBtn => 'Save URL';

  @override
  String get settingsServerTestingBtn => 'Testing...';

  @override
  String get settingsServerTestBtn => 'Test';

  @override
  String get settingsServerResetBtn => 'Reset';

  @override
  String settingsServerTestOk(String url) {
    return 'Successfully connected to $url';
  }

  @override
  String settingsServerTestFail(String url) {
    return 'The AI service at $url is unavailable or waking up, please try again in a few seconds.';
  }

  @override
  String get settingsSectionGeminiKey => 'Gemini API Key';

  @override
  String get settingsGeminiKeyTitle => 'Your personal Gemini key';

  @override
  String get settingsGeminiKeyActive => 'Active: ready to use AI features.';

  @override
  String get settingsGeminiKeyRequired =>
      'Required to generate, adapt, translate, and import recipes with AI.';

  @override
  String get settingsGeminiKeyHelp =>
      'You can create a free API key at Google AI Studio (aistudio.google.com). Your key is stored securely on this device only and is never stored on the server.';

  @override
  String get settingsGeminiOpenAiStudio => 'Open aistudio.google.com';

  @override
  String get settingsGeminiOpenBrowserFallback =>
      'Open aistudio.google.com in your browser.';

  @override
  String get settingsGeminiFieldLabel => 'Google AI Studio key (AIza...)';

  @override
  String get settingsGeminiShowTooltip => 'Show API key';

  @override
  String get settingsGeminiHideTooltip => 'Hide API key';

  @override
  String get settingsGeminiSaveBtn => 'Save';

  @override
  String get settingsGeminiDeleteBtn => 'Delete';

  @override
  String get settingsGeminiSavedSnack =>
      'Gemini API key saved securely on this device.';

  @override
  String get settingsGeminiDeletedSnack =>
      'Gemini API key removed from this device.';

  @override
  String get settingsGeminiEmptyTestSnack =>
      'Enter your Gemini API key before testing.';

  @override
  String get settingsSectionAbout => 'About ChefLab';

  @override
  String get settingsSectionDataBackup => 'Data & Backup';

  @override
  String get settingsDataBackupTitle => 'Local JSON backup';

  @override
  String settingsDataBackupSummary(int recipes, int meals, int pantry) {
    return '$recipes saved recipes · $meals planned meals · $pantry in pantry';
  }

  @override
  String get settingsDataBackupHelp =>
      'Export or restore your saved recipes, weekly meal plan, and My Pantry as a versioned JSON file. Your Gemini API key is never exported.';

  @override
  String get settingsExportBackupBtn => 'Export library (JSON)';

  @override
  String get settingsImportBackupBtn => 'Import backup (JSON)';

  @override
  String get settingsExportBackupSuccessSnack =>
      'JSON backup ready to save or share.';

  @override
  String get settingsExportBackupCopiedSnack =>
      'JSON backup copied to clipboard.';

  @override
  String get settingsImportDialogTitle => 'Restore ChefLab backup';

  @override
  String settingsImportDialogSummary(int recipes, int meals, int pantry) {
    return 'This file contains $recipes recipes, $meals planned meals, and $pantry pantry items. How would you like to restore it?';
  }

  @override
  String get settingsImportMergeBtn => 'Merge';

  @override
  String get settingsImportReplaceBtn => 'Replace';

  @override
  String settingsImportSuccessSnack(int recipes, int meals, int pantry) {
    return 'Backup restored ($recipes recipes, $meals meals, $pantry pantry items).';
  }

  @override
  String get settingsImportErrorInvalidJson =>
      'The selected file is not valid JSON.';

  @override
  String get settingsImportErrorWrongApp =>
      'This file is not a ChefLab backup.';

  @override
  String get settingsImportErrorUnsupportedSchema =>
      'Unsupported backup schema version.';

  @override
  String get settingsImportErrorEmpty =>
      'This backup is empty and has nothing to restore.';

  @override
  String get settingsImportErrorGeneric => 'Could not read the backup file.';

  @override
  String get settingsAboutSubtitle => 'Your smart cooking assistant';

  @override
  String get settingsOfflineTitle => 'Local offline storage active';

  @override
  String get settingsOfflineSubtitle =>
      'Your saved recipes, My Pantry, and settings stay on your device.';

  @override
  String get byokMissingKeyMessage =>
      'Configure your own Gemini API key in Settings to use this feature.';

  @override
  String get byokDialogTitle => 'Gemini API Key required';

  @override
  String get byokOnboardingTitle => 'Set up your free Gemini key';

  @override
  String get byokOnboardingUpdateTitle => 'Update your Gemini key';

  @override
  String get byokOnboardingSubtitle =>
      'AI features (video import, recipe generation, diet adaptation, and translation) use your personal Google AI Studio key.';

  @override
  String get byokOnboardingInvalidNotice =>
      'Your saved key was rejected or expired. Paste a valid key to continue.';

  @override
  String get byokBenefitPrivacyTitle => 'Full privacy';

  @override
  String get byokBenefitPrivacyBody =>
      'Your key is stored encrypted on this device only and is never stored on the server.';

  @override
  String get byokBenefitFreeTitle => 'Zero cost';

  @override
  String get byokBenefitFreeBody =>
      'Create a free key in Google AI Studio in under a minute, with no cost or shared rate limits.';

  @override
  String get byokOfflineReassurance =>
      'Without a key, you can still browse local recipes, My Pantry, and FormLab links.';

  @override
  String get byokOpenAiStudioBtn => 'Open Google AI Studio';

  @override
  String get byokPasteKeyTooltip => 'Paste key from clipboard';

  @override
  String get byokSaveAndContinueBtn => 'Save & continue';

  @override
  String get byokNotNowBtn => 'Not now';

  @override
  String get byokEmptyKeyError => 'Paste your Gemini key before saving.';

  @override
  String get byokConfigureKeyBtn => 'Set up API key';

  @override
  String get byokInvalidKeyMessage =>
      'Your Gemini API key is invalid or expired. Update it to keep using AI features.';

  @override
  String get importerNoKeyBannerTitle => 'Gemini key not configured';

  @override
  String get importerNoKeyBannerBody =>
      'Video import requires your free Google AI Studio key. Your local and saved recipes work without a key.';

  @override
  String get backendWakingOrUnavailable =>
      'The AI service is unavailable or waking up, please try again in a few seconds.';

  @override
  String get backendWakingHint =>
      'The AI service is waking up (the first request can take up to 45 s). Your local recipes remain available.';

  @override
  String get backendOfflineLocalFallbackNote =>
      'Meanwhile, your local recipes, saved recipes, and FormLab links remain available.';

  @override
  String get backendRateLimited =>
      'AI request limit temporarily reached. Please try again in a few seconds.';

  @override
  String get detailNotFoundTitle => 'Recipe not found';

  @override
  String get detailNotFoundBody => 'This recipe is no longer available.';

  @override
  String get detailBack => 'Back';

  @override
  String get detailShareTooltip => 'Share recipe';

  @override
  String get detailShareBtn => 'Share';

  @override
  String get detailSaveTooltip => 'Save to My Recipes';

  @override
  String get detailRemoveTooltip => 'Remove from My Recipes';

  @override
  String get detailTranslateBtn => 'Translate to Spanish';

  @override
  String get detailTranslating => 'Translating...';

  @override
  String get detailTranslatedSnack =>
      'Recipe translated to Spanish. You can save it to My Recipes.';

  @override
  String get detailTranslateError =>
      'Could not translate the recipe right now. Please try again.';

  @override
  String get detailAdaptBtn => 'Adapt recipe';

  @override
  String get detailAdapting => 'Adapting...';

  @override
  String get detailAdaptSheetTitle => 'Adapt recipe with ChefLab';

  @override
  String get detailAdaptSheetSubtitle =>
      'Choose a target diet. ChefLab will check if the adaptation makes culinary sense before changing it.';

  @override
  String detailAdaptedBannerTitle(String diet) {
    return 'Adapted version ($diet)';
  }

  @override
  String get detailViewOriginal => 'View original';

  @override
  String get detailSaveAdapted => 'Save adapted version';

  @override
  String get detailAdaptedSavedSnack => 'Adapted version saved to My Recipes.';

  @override
  String get detailAdaptError =>
      'Could not adapt the recipe right now. Please try again.';

  @override
  String detailInfeasibleTitle(String diet) {
    return 'Adaptation not recommended for $diet';
  }

  @override
  String detailExploreNativeDiet(String diet) {
    return 'Browse native $diet recipes';
  }

  @override
  String get detailCookingMode => 'Cook Mode';

  @override
  String get detailAddToShoppingList => 'Add to shopping list';

  @override
  String detailShoppingAddedSnack(int count) {
    return '$count ingredients added to Shopping List.';
  }

  @override
  String get detailShoppingAllInPantrySnack =>
      'You already have all ingredients in My Pantry!';

  @override
  String get detailViewListAction => 'View list';

  @override
  String get detailServingsLabel => 'Servings';

  @override
  String get detailIngredientsTitle => 'Ingredients';

  @override
  String get detailInPantryBadge => 'In pantry';

  @override
  String get detailOptionalBadge => 'Optional';

  @override
  String get detailStepsTitle => 'Instructions';

  @override
  String detailStepsProgress(int done, int total) {
    return '$done of $total steps';
  }

  @override
  String get detailNutritionTitle => 'Nutrition information';

  @override
  String get detailPerServing => 'Per serving';

  @override
  String get detailPer100g => 'Per 100 g';

  @override
  String get detailNutritionSubServing => 'Estimated values per serving';

  @override
  String detailNutritionSubScaled(String multiplier) {
    return 'Estimated scaled values ($multiplier)';
  }

  @override
  String get detailNutritionSub100g => 'Estimated values per 100 g';

  @override
  String get detailNutritionLowConfidence =>
      'Approximate estimate based on calculated ingredient weight.';

  @override
  String get detailLogInMacroLab => 'Log in MacroLab';

  @override
  String get detailMacroLabNotInstalled =>
      'MacroLab is not installed on this device';

  @override
  String get detailPhotoByPrefix => 'Photo by ';

  @override
  String get detailPhotoByMiddle => ' on ';

  @override
  String get detailCalories => 'Calories';

  @override
  String get detailProtein => 'Protein';

  @override
  String get detailCarbs => 'Carbs';

  @override
  String get detailFat => 'Fat';

  @override
  String get detailFiber => 'Fiber';

  @override
  String get detailSugar => 'Sugar';

  @override
  String get detailSodium => 'Sodium';

  @override
  String get detailPrepTime => 'Prep';

  @override
  String get detailCookTime => 'Cook';

  @override
  String get detailTotalTime => 'Total';

  @override
  String get cookingModeTitle => 'Cook Mode';

  @override
  String get cookingModeExitTooltip => 'Exit Cook Mode';

  @override
  String get cookingModeViewIngredients => 'View ingredients';

  @override
  String get cookingModeScreenOnTooltip => 'Keep screen on: enabled';

  @override
  String get cookingModeScreenOffTooltip => 'Keep screen on: disabled';

  @override
  String get cookingModeScreenOnSnack =>
      'Keep screen on enabled while cooking.';

  @override
  String get cookingModeScreenOffSnack => 'Normal screen mode restored.';

  @override
  String cookingModeStepOf(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get cookingModeScreenOnLabel => 'Screen on';

  @override
  String get cookingModeScreenNormalLabel => 'Normal screen';

  @override
  String cookingModeStepBadge(int number) {
    return 'STEP $number';
  }

  @override
  String get cookingModeStepDone => 'Step completed';

  @override
  String get cookingModeMarkLastDone => 'Mark final step completed';

  @override
  String get cookingModeCompleteAndNext => 'Complete step & next';

  @override
  String get cookingModePrevious => 'Previous';

  @override
  String get cookingModeNext => 'Next';

  @override
  String get cookingModeFinish => 'Finish';

  @override
  String cookingModeIngredientsChip(int done, int total) {
    return 'Ingredients ($done/$total)';
  }

  @override
  String cookingModeIngredientsProgress(int done, int total) {
    return '$done of $total ready';
  }

  @override
  String get cookingModeIngredientsReset => 'Clear';

  @override
  String get cookingModeDetectedTimers => 'Detected timers';

  @override
  String cookingModeStartTimer(String duration) {
    return 'Start $duration';
  }

  @override
  String cookingModeTimerRunningForStep(int step) {
    return 'Timer · Step $step';
  }

  @override
  String get cookingModeTimerPaused => 'Paused';

  @override
  String get cookingModeTimerPause => 'Pause';

  @override
  String get cookingModeTimerResume => 'Resume';

  @override
  String get cookingModeTimerReset => 'Reset';

  @override
  String get cookingModeTimerDismiss => 'Dismiss';

  @override
  String get cookingModeTimerDoneTitle => 'Time\'s up!';

  @override
  String cookingModeTimerDoneBody(int step, String duration) {
    return 'The timer for step $step ($duration) has finished.';
  }

  @override
  String get shoppingListTitle => 'Shopping List';

  @override
  String get shoppingListClearPurchased => 'Clear purchased';

  @override
  String get shoppingListClearAllTooltip => 'Clear list';

  @override
  String get shoppingListClearedSnack => 'Shopping List cleared.';

  @override
  String get shoppingListAddHint => 'Add item manually...';

  @override
  String get shoppingListAddBtn => 'Add';

  @override
  String get shoppingListEmptyTitle => 'Your shopping list is empty';

  @override
  String get shoppingListEmptyBody =>
      'Open any recipe and tap \"Add to shopping list\" to automatically add the ingredients you\'re missing.';

  @override
  String get shoppingListToBuy => 'To buy';

  @override
  String get shoppingListPurchased => 'Purchased';

  @override
  String get shoppingListRemoveTooltip => 'Remove from list';

  @override
  String shoppingListInPantryBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items are already in My Pantry',
      one: '1 item is already in My Pantry',
    );
    return '$_temp0';
  }

  @override
  String get shoppingListHideInPantry => 'Hide in pantry';

  @override
  String get shoppingListInPantryTag => 'In pantry';

  @override
  String get shoppingListAllHiddenInPantry =>
      'All pending items are already in My Pantry.';

  @override
  String get mealPlannerTitle => 'Meal Planner';

  @override
  String get mealPlannerChip => 'Meal Plan';

  @override
  String mealPlannerChipCount(int count) {
    return 'Plan ($count)';
  }

  @override
  String get mealSlotBreakfast => 'Breakfast';

  @override
  String get mealSlotLunch => 'Lunch';

  @override
  String get mealSlotDinner => 'Dinner';

  @override
  String get mealSlotSnack => 'Snack';

  @override
  String get weekdayMonShort => 'Mon';

  @override
  String get weekdayTueShort => 'Tue';

  @override
  String get weekdayWedShort => 'Wed';

  @override
  String get weekdayThuShort => 'Thu';

  @override
  String get weekdayFriShort => 'Fri';

  @override
  String get weekdaySatShort => 'Sat';

  @override
  String get weekdaySunShort => 'Sun';

  @override
  String get weekdayMon => 'Monday';

  @override
  String get weekdayTue => 'Tuesday';

  @override
  String get weekdayWed => 'Wednesday';

  @override
  String get weekdayThu => 'Thursday';

  @override
  String get weekdayFri => 'Friday';

  @override
  String get weekdaySat => 'Saturday';

  @override
  String get weekdaySun => 'Sunday';

  @override
  String get mealPlannerAddRecipe => 'Add recipe';

  @override
  String get mealPlannerEmptySlot => 'No recipe assigned';

  @override
  String get mealPlannerEmptyWeekTitle => 'Your week is empty';

  @override
  String get mealPlannerEmptyWeekBody =>
      'Assign recipes to each day to organize your meals and generate a consolidated shopping list.';

  @override
  String get mealPlannerGenerateShoppingBtn => 'Generate shopping list';

  @override
  String mealPlannerGenerateShoppingCount(int count) {
    return 'Generate shopping list ($count)';
  }

  @override
  String get mealPlannerGenerateSheetTitle => 'Generate consolidated list';

  @override
  String get mealPlannerGenerateSheetSubtitle =>
      'Choose which days to include. Duplicate ingredients will be summed automatically.';

  @override
  String get mealPlannerSelectAllDays => 'Full week';

  @override
  String get mealPlannerSkipPantryOption =>
      'Skip ingredients already in My Pantry';

  @override
  String mealPlannerSkipPantryHint(int count) {
    return '$count already in your pantry';
  }

  @override
  String mealPlannerGeneratedSnack(int count) {
    return '$count consolidated ingredients added to Shopping List.';
  }

  @override
  String get mealPlannerPickRecipeTitle => 'Choose recipe';

  @override
  String get mealPlannerPickRecipeSearchHint =>
      'Search My Recipes or local catalog...';

  @override
  String get mealPlannerMyRecipesSection => 'My saved recipes';

  @override
  String get mealPlannerCatalogSection => 'Local catalog';

  @override
  String get mealPlannerScaleLabel => 'Servings / scale:';

  @override
  String get mealPlannerMoveAction => 'Move';

  @override
  String get mealPlannerAdjustScaleAction => 'Change scale';

  @override
  String get mealPlannerRemoveAction => 'Remove';

  @override
  String get mealPlannerMoveDialogTitle => 'Move meal';

  @override
  String get mealPlannerSavedPlansTooltip => 'Saved plans';

  @override
  String get mealPlannerSavedPlansTitle => 'Saved weekly plans';

  @override
  String get mealPlannerSaveCurrentPlanBtn => 'Save current week';

  @override
  String get mealPlannerSavePlanNameHint => 'e.g. High-protein week';

  @override
  String mealPlannerPlanSavedSnack(String name) {
    return 'Plan \"$name\" saved locally.';
  }

  @override
  String mealPlannerPlanLoadedSnack(String name) {
    return 'Plan \"$name\" loaded.';
  }

  @override
  String get mealPlannerNoSavedPlans => 'No saved weekly plans to reuse yet.';

  @override
  String mealPlannerPlanMealsCount(int count) {
    return '$count meals';
  }

  @override
  String get mealPlannerLoadBtn => 'Load';

  @override
  String get mealPlannerClearWeekTooltip => 'Clear week';

  @override
  String get mealPlannerClearedSnack => 'Weekly meal plan cleared.';

  @override
  String get detailAddToMealPlanBtn => 'Add to meal plan';

  @override
  String get detailAddToMealPlanTitle => 'Add to weekly meal plan';

  @override
  String detailAddedToMealPlanSnack(String title, String day, String slot) {
    return '\"$title\" added to $day ($slot).';
  }

  @override
  String get detailViewMealPlanAction => 'View plan';

  @override
  String get importerIngredientNameLabel => 'Ingredient';

  @override
  String get importerApplyBtn => 'Apply';

  @override
  String get importerPreviewBanner =>
      'Recipe extracted · review or edit before saving';

  @override
  String importerPreviewMeta(int steps, int calories) {
    return '$steps steps · $calories kcal';
  }

  @override
  String get importerPreviewIngredientsHint =>
      'Tap an ingredient to edit it or add missing ones.';

  @override
  String get importerRemoveIngredientTooltip => 'Remove ingredient';

  @override
  String get importerTasteUnit => 'to taste';

  @override
  String get importerScanTitle => 'Scan photo or screenshot';

  @override
  String get importerScanSubtitle =>
      'Extract recipes from cookbooks, notes, or screenshots directly with your Gemini Vision key (never uploaded to Render).';

  @override
  String get importerScanCameraBtn => 'Camera';

  @override
  String get importerScanGalleryBtn => 'Gallery';

  @override
  String get importerOcrAnalyzingTitle =>
      'Analyzing image with Gemini Vision...';

  @override
  String get importerOcrAnalyzingSubtitle =>
      'Reading ingredients, quantities, steps, and estimated nutrition directly from your device.';

  @override
  String get importerOcrPickError =>
      'Could not open camera or gallery. Check permissions and try again.';

  @override
  String get importerOcrNoRecipe =>
      'We couldn\'t detect a clear recipe in this image. Try a sharper photo.';

  @override
  String get importerOcrMalformed =>
      'Gemini returned an incomplete or malformed response. Please try again.';

  @override
  String get importerOcrNetworkError =>
      'Could not reach Gemini Vision. Check your internet connection and try again.';

  @override
  String get detailSaveShort => 'Save';

  @override
  String get detailSavedShort => 'Saved';

  @override
  String detailTotalMinutes(int minutes) {
    return '$minutes min total';
  }

  @override
  String detailPrepMinutes(int minutes) {
    return 'Prep $minutes min';
  }

  @override
  String detailCookMinutes(int minutes) {
    return 'Cook $minutes min';
  }

  @override
  String detailServingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servings',
      one: '1 serving',
    );
    return '$_temp0';
  }

  @override
  String get detailAlreadyMatchesDiet =>
      'This recipe already matches this diet';

  @override
  String detailInfeasibleFallback(String diet) {
    return 'This recipe can\'t be adapted to $diet without compromising the result. We recommend browsing a native recipe.';
  }

  @override
  String get detailCopiedToShareSnack =>
      'Recipe copied to clipboard for sharing.';

  @override
  String get detailShoppingAlreadyInListSnack =>
      'Those missing ingredients were already in your Shopping List.';

  @override
  String get detailRemovedFromSavedSnack => 'Recipe removed from My Recipes.';

  @override
  String get detailSavedToMyRecipesSnack => 'Recipe saved to My Recipes.';

  @override
  String detailIngredientsWithPantry(int total, int have) {
    return '$total ingredients · you have $have in your pantry';
  }

  @override
  String detailIngredientsTapToCheck(int total) {
    return '$total ingredients · tap to check off';
  }

  @override
  String get detailCupsUnitShort => 'Cups';

  @override
  String get detailImperialUnitShort => 'oz / °F';

  @override
  String detailServingsDecimalCount(String count) {
    return '$count servings';
  }

  @override
  String detailAddToShoppingListMissing(int count) {
    return 'Add to shopping list ($count missing)';
  }

  @override
  String detailStepsCompleted(int done, int total) {
    return '$done of $total steps completed';
  }

  @override
  String get detailResetSteps => 'Reset';

  @override
  String detailStepLabel(int number) {
    return 'Step $number';
  }

  @override
  String detailNutritionStdEstimate(int grams) {
    return 'Approximate estimate based on standard weight (~$grams g total).';
  }

  @override
  String detailNutritionIngEstimate(int grams) {
    return 'Estimate calculated from total ingredient weight (~$grams g).';
  }

  @override
  String get detailDismissNoticeTooltip => 'Dismiss notice';

  @override
  String detailServingsOriginalReset(int count) {
    return 'Original: $count · Reset';
  }

  @override
  String get detailServingsAdjustHint => 'Adjust quantities instantly';

  @override
  String get detailDecreaseServingsTooltip => 'Decrease servings';

  @override
  String get detailIncreaseServingsTooltip => 'Increase servings';

  @override
  String get detailCarbsShort => 'Carbs';

  @override
  String get detailAdaptedSavedBadge => 'Saved in My Recipes';

  @override
  String get exploreAiSuggestionsTitle => 'AI Suggestions';

  @override
  String get exploreAiSuggestionsSubtitle =>
      '5 distinct ideas for your active filters';

  @override
  String exploreAiSuggestionsForQuery(String query) {
    return '5 distinct variations for \"$query\"';
  }

  @override
  String get exploreAiGenerateFiveBtn => 'Generate 5';

  @override
  String get exploreAiRefreshFiveBtn => 'Refresh 5';

  @override
  String get exploreAiLoadingFive => 'Generating 5 AI variations...';

  @override
  String get exploreAiNoKeyTitle => 'Unlock 5 AI suggestions';

  @override
  String get exploreAiNoKeyBody =>
      'Configure your free API key in Settings → Gemini API Key to generate 5 variations of whatever you search.';

  @override
  String get exploreAiEmptyPrompt =>
      'Tap \"Generate 5\" or pull down to create 5 AI variations.';

  @override
  String exploreAiEmptyPromptForQuery(String query) {
    return 'Tap \"Generate 5\" or pull down to create 5 variations of \"$query\".';
  }

  @override
  String get recipeEditAction => 'Edit';

  @override
  String get recipeDeleteAction => 'Delete';

  @override
  String get recipeEditTooltip => 'Edit recipe';

  @override
  String get recipeDeleteTooltip => 'Delete recipe';

  @override
  String get recipeEditorTitle => 'Edit recipe';

  @override
  String get recipeEditorSaveBtn => 'Save changes';

  @override
  String get recipeEditorDescriptionLabel => 'Description';

  @override
  String get recipeEditorCategoryLabel => 'Category';

  @override
  String get recipeEditorPrepMinLabel => 'Prep (min)';

  @override
  String get recipeEditorCookMinLabel => 'Cook (min)';

  @override
  String recipeEditorStepsSection(int count) {
    return 'Steps ($count)';
  }

  @override
  String get recipeEditorAddStepHint => 'Add a new step...';

  @override
  String get recipeEditorEditStepTitle => 'Edit step';

  @override
  String get recipeEditorStepFieldLabel => 'Instruction';

  @override
  String get recipeEditorRemoveStepTooltip => 'Remove step';

  @override
  String get recipeEditorTitleRequired => 'Enter a title for the recipe.';

  @override
  String get recipeUpdatedSnack => 'Recipe updated successfully.';

  @override
  String get recipeDeleteConfirmTitle => 'Delete recipe?';

  @override
  String recipeDeleteConfirmBody(String title) {
    return 'Are you sure you want to delete \"$title\" from your saved recipes?';
  }

  @override
  String recipeDeletedSnack(String title) {
    return '\"$title\" deleted.';
  }

  @override
  String get cookingModeAddTimerBtn => '+ Timer';

  @override
  String get cookingModeAddTimerTitle => 'New timer';

  @override
  String get cookingModeTimerLabelField => 'Label (e.g. Rice, Sauce)';

  @override
  String get cookingModeTimerMinutesField => 'Minutes';

  @override
  String get cookingModeTimerSecondsField => 'Seconds';

  @override
  String get cookingModeTimerAddAction => 'Start';

  @override
  String cookingModeActiveTimersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active timers',
      one: '1 active timer',
    );
    return '$_temp0';
  }

  @override
  String cookingModeTimerNotificationBody(String label) {
    return 'Timer \"$label\" is done.';
  }

  @override
  String get detailICookedThisBtn => 'I cooked this';

  @override
  String detailCookedCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cooked $count times',
      one: 'Cooked 1 time',
    );
    return '$_temp0';
  }

  @override
  String detailLastCookedLabel(String date) {
    return 'Last cooked: $date';
  }

  @override
  String get detailCookedLoggedSnack =>
      'Nice! Logged that you cooked this recipe today.';

  @override
  String get detailPersonalNotesTitle => 'Personal notes & rating';

  @override
  String get detailPersonalNotesEmpty =>
      'Save your own local tweaks (e.g. \"use less salt\", \"bake 5 min less\") without altering the original recipe.';

  @override
  String get detailEditNoteBtn => 'Edit note';

  @override
  String get detailAddNoteBtn => 'Add note';

  @override
  String get detailNoteDialogTitle => 'Personal notes';

  @override
  String get detailNoteDialogHint => 'E.g. use less salt, bake 5 min less...';

  @override
  String get detailNoteSavedSnack => 'Personal notes saved locally.';

  @override
  String get detailRatingLabel => 'Your rating';

  @override
  String get detailRatingClearTooltip => 'Clear rating';

  @override
  String get collectionsTitle => 'Collections';

  @override
  String get collectionsAllFilter => 'All';

  @override
  String get collectionsNewBtn => 'New collection';

  @override
  String get collectionsCreateTitle => 'New collection';

  @override
  String get collectionsNameLabel => 'Collection name';

  @override
  String get collectionsNameHint => 'E.g. Favorites, Quick Lunches, Meal Prep';

  @override
  String get collectionsEmojiLabel => 'Icon';

  @override
  String get collectionsCreateAction => 'Create';

  @override
  String get collectionsAssignTitle => 'Save to collections';

  @override
  String get collectionsAssignEmpty =>
      'No collections yet. Create your first one below.';

  @override
  String get collectionsDeleteConfirmTitle => 'Delete collection?';

  @override
  String collectionsDeleteConfirmBody(String name) {
    return 'The collection \"$name\" will be deleted, while your recipes remain saved.';
  }

  @override
  String get collectionsEmptyFilterTitle => 'No recipes in this collection yet';

  @override
  String get collectionsEmptyFilterBody =>
      'Open any recipe or tap \"Collections\" on a card to add it here.';

  @override
  String get collectionsShowAllBtn => 'Show all';

  @override
  String get detailNutritionAiEstimatedBadge => 'AI estimate';

  @override
  String get cookingModeAskAssistantTooltip => 'Ask assistant';

  @override
  String get cookingModeAskAssistantTitle => 'Cooking assistant';

  @override
  String cookingModeAskAssistantSubtitle(int step, int total, String title) {
    return 'Context: Step $step of $total · $title';
  }

  @override
  String get cookingModeAssistantQuickSub =>
      'How can I substitute an ingredient?';

  @override
  String get cookingModeAssistantQuickTechnique =>
      'What does the technique in this step mean?';

  @override
  String get cookingModeAssistantQuickDone => 'How do I know when it\'s done?';

  @override
  String get cookingModeAssistantQuickTexture =>
      'Why did it turn out too runny or thick?';

  @override
  String get cookingModeAssistantInputHint =>
      'Ask a question about this step...';

  @override
  String get cookingModeAssistantSendTooltip => 'Send question';

  @override
  String get cookingModeAssistantThinking => 'Asking your cooking assistant...';

  @override
  String get cookingModeAssistantNoKeyBody =>
      'Configure your free key in Settings → Gemini API Key to ask contextual cooking questions directly from your device.';

  @override
  String get pantryRescueBtn => 'Cook with my pantry';

  @override
  String get pantryRescueTitle => 'Pantry Rescue';

  @override
  String get pantryRescueSubtitle =>
      'Recipes ranked by highest match with ingredients you already have at home.';

  @override
  String pantryRescueLocalSection(int count) {
    return 'In your library & catalog ($count)';
  }

  @override
  String get pantryRescueLocalEmpty =>
      'No local matches yet. Try asking AI for 5 recipes built around your pantry.';

  @override
  String get pantryRescueHaveAllBadge => 'You have it all!';

  @override
  String pantryRescueMissingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missing',
      one: '1 missing',
    );
    return '$_temp0';
  }

  @override
  String get pantryRescueAiSectionTitle => '5 AI recipes for your pantry';

  @override
  String get pantryRescueAiBtn => 'Get 5 AI recipes';

  @override
  String get pantryRescueAiLoading => 'Creating 5 recipes with your pantry...';

  @override
  String get pantryRescueEmptyPantry =>
      'Add ingredients in My Pantry to discover what you can cook today.';

  @override
  String get smartPlanBtn => 'AI Weekly Plan';

  @override
  String get smartPlanDialogTitle => 'AI Weekly Meal Plan';

  @override
  String get smartPlanDialogSubtitle =>
      'A single BYOK Gemini call to fill your week based on your preferences.';

  @override
  String get smartPlanDaysLabel => 'Days to fill';

  @override
  String get smartPlanSlotsLabel => 'Meals';

  @override
  String get smartPlanDietsLabel => 'Diets (optional)';

  @override
  String get smartPlanPrioritizePantry => 'Prioritize My Pantry';

  @override
  String smartPlanPrioritizePantrySub(int count) {
    return 'Uses the $count ingredients you already have at home';
  }

  @override
  String get smartPlanMixSaved => 'Mix with My Saved Recipes';

  @override
  String get smartPlanGenerateAction => 'Generate plan';

  @override
  String get smartPlanGenerating => 'Designing your week with AI...';

  @override
  String smartPlanPreviewTitle(int count) {
    return 'Meal plan preview ($count meals)';
  }

  @override
  String get smartPlanSavedBadge => 'Saved';

  @override
  String get smartPlanNewAiBadge => 'New AI';

  @override
  String get smartPlanReplaceBtn => 'Replace week';

  @override
  String get smartPlanMergeBtn => 'Merge';

  @override
  String smartPlanAppliedSnack(int count) {
    return 'Applied $count meals to your weekly plan.';
  }

  @override
  String get adaptTabDiet => 'Diet';

  @override
  String get adaptTabSwap => 'Swap ingredients';

  @override
  String get swapSheetSubtitle =>
      'Select one or more current ingredients and enter your desired replacements. ChefLab will adjust steps, cooking times, and AI-estimated nutrition.';

  @override
  String get swapReplacementHint =>
      'Replace with (e.g. pork, chicken, eggplant)';

  @override
  String get swapConfirmBtn => 'Adapt with swaps';

  @override
  String swapSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count swaps ready',
      one: '1 swap ready',
    );
    return '$_temp0';
  }

  @override
  String get swapAdaptedBannerTitle => 'Adapted with ingredient swaps';

  @override
  String get swapPreviewModalTitle => 'Review adapted recipe';

  @override
  String get swapPreviewEditHint =>
      'You can adjust the title, times, ingredients, or steps before saving.';

  @override
  String get swapSaveAsNewBtn => 'Save as new version';

  @override
  String get swapReplaceCurrentBtn => 'Replace current recipe';

  @override
  String get swapReviewAndSaveBtn => 'Review & save';

  @override
  String get swapSavedAsNewSnack =>
      'New version saved to My Recipes (original kept intact).';

  @override
  String get swapReplacedCurrentSnack =>
      'Current recipe updated with your ingredient swaps.';

  @override
  String get swapNeedOnePairError =>
      'Select at least one ingredient and enter a replacement.';

  @override
  String get shoppingViewGrouped => 'By aisle';

  @override
  String get shoppingViewSimple => 'Simple list';

  @override
  String get aisleProduce => 'Produce';

  @override
  String get aisleMeatAndProtein => 'Meat & Protein';

  @override
  String get aisleDairyAndEggs => 'Dairy & Eggs';

  @override
  String get aislePantryAndGrains => 'Pantry & Grains';

  @override
  String get aisleCondimentsAndOils => 'Condiments & Oils';

  @override
  String get aisleOther => 'Other';
}
