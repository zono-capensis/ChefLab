import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/pantry/pantry_provider.dart';
import '../l10n/l10n_extension.dart';

/// Root shell displaying the 5-tab Material 3 NavigationBar for ChefIA.
class MainShell extends ConsumerWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pantryCount = ref.watch(pantryProvider.select((list) => list.length));

    Widget pantryIcon(IconData icon) {
      if (pantryCount <= 0) return Icon(icon);
      return Badge(
        label: Text('$pantryCount'),
        child: Icon(icon),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.explore_outlined),
            selectedIcon: const Icon(Icons.explore_rounded),
            label: l10n.navExplore,
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_link_outlined),
            selectedIcon: const Icon(Icons.add_link_rounded),
            label: l10n.navImport,
          ),
          NavigationDestination(
            icon: const Icon(Icons.bookmark_border_rounded),
            selectedIcon: const Icon(Icons.bookmark_rounded),
            label: l10n.navSaved,
          ),
          NavigationDestination(
            icon: pantryIcon(Icons.kitchen_outlined),
            selectedIcon: pantryIcon(Icons.kitchen_rounded),
            label: l10n.navPantry,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings_rounded),
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }
}
