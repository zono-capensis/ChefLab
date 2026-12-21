import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/l10n/l10n_extension.dart';
import 'core/providers/settings_provider.dart';
import 'core/router/app_router.dart';
import 'core/services/deep_link_handler.dart';
import 'core/services/share_intent_service.dart';
import 'core/theme/app_theme.dart';
import 'features/explore/explore_providers.dart';
import 'features/importer/importer_providers.dart';
import 'features/splash/app_bootstrap.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChefIaBootstrapApp());
}

class ChefIaApp extends ConsumerStatefulWidget {
  const ChefIaApp({super.key});

  @override
  ConsumerState<ChefIaApp> createState() => _ChefIaAppState();
}

class _ChefIaAppState extends ConsumerState<ChefIaApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(shareIntentServiceProvider).initialize(
        onSharedUrl: _handleIncomingSharedUrl,
      );
      ref.read(deepLinkHandlerProvider).initialize(
        onRecipesLink: _handleIncomingRecipesDeepLink,
      );
    });
  }

  void _handleIncomingSharedUrl(String url) {
    if (!mounted) return;
    ref.read(appRouterProvider).go('/import');
    ref.read(importerProvider.notifier).receiveSharedUrl(url, autoImport: true);
  }

  void _handleIncomingRecipesDeepLink(FormLabRecipesDeepLink link) {
    if (!mounted) return;
    ref.read(exploreFilterProvider.notifier).applyFormLabDeepLink(link);
    ref.read(exploreRemoteProvider.notifier).fetchNow();
    ref.read(appRouterProvider).go('/explore');
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(
      settingsProvider.select((settings) => settings.themeMode),
    );
    final appLanguage = ref.watch(
      settingsProvider.select((settings) => settings.language),
    );

    return MaterialApp.router(
      title: 'ChefLab',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      locale: appLanguage.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveChefIaLocaleList,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: router,
    );
  }
}
