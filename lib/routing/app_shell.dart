import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// The tab shell: the current tab's page under the floating bottom navigation.
///
/// - Each tab keeps its own page stack and state ([StatefulShellRoute.indexedStack]).
/// - Tapping the current tab returns that tab to its first page.
/// - **Android back:** inside a tab, back pops that tab's pages first (go_router).
///   On the first page of Explore, Saved or Profile, back switches to Home. On
///   Home, back leaves the app.
class AppShell extends StatelessWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const int homeIndex = 0;

  void _selectTab(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onHome = navigationShell.currentIndex == homeIndex;

    return PopScope(
      canPop: onHome,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          navigationShell.goBranch(homeIndex);
        }
      },
      child: Scaffold(
        // The floating bar sits over the content (G0-11). The Scaffold adds the
        // bar's height to the pages' bottom padding, so their last item can
        // scroll fully above it.
        extendBody: true,
        body: navigationShell,
        bottomNavigationBar: AppBottomNavigation(
          selectedIndex: navigationShell.currentIndex,
          onSelected: _selectTab,
          semanticLabelBuilder: l10n.navTabA11y,
          items: [
            // Outlined icons in both states, as in the approved references
            // (G0-11); the selected tab is shown by the pill, color and weight.
            AppBottomNavigationItem(
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_outlined,
              label: l10n.navHome,
            ),
            AppBottomNavigationItem(
              icon: Icons.explore_outlined,
              selectedIcon: Icons.explore_outlined,
              label: l10n.navExplore,
            ),
            AppBottomNavigationItem(
              icon: Icons.bookmark_border,
              selectedIcon: Icons.bookmark_border,
              label: l10n.navSaved,
            ),
            AppBottomNavigationItem(
              icon: Icons.person_outline,
              selectedIcon: Icons.person_outline,
              label: l10n.navProfile,
            ),
          ],
        ),
      ),
    );
  }
}
