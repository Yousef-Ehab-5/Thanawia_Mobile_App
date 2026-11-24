import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/display/tab_reselect.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';
import 'package:thanawia/routing/app_keyboard_traversal.dart';

/// The tab shell: the current tab's page under the floating bottom navigation.
///
/// - Each tab keeps its own page stack and state ([StatefulShellRoute.indexedStack]).
/// - Tapping the current tab returns that tab to its first page, and tells the
///   page ([tabReselectProvider]) so Home and Explore can scroll to the top.
/// - **Android back:** inside a tab, back pops that tab's pages first (go_router).
///   On the first page of Explore, Schedule or Profile, back switches to Home. On
///   Home, back leaves the app.
/// - **Keyboard:** Tab / Shift+Tab move through the page's content and the
///   bottom navigation, which the shell registers with [AppKeyboardTraversal]
///   so it stays reachable even from a page with nothing focusable. Enter and
///   Space activate the focused tab.
class AppShell extends StatefulWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const int homeIndex = 0;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  /// Groups the navigation's tabs so the shell can send focus to them.
  final FocusNode _navigationFocus = FocusNode(
    debugLabel: 'bottom navigation',
    skipTraversal: true,
    canRequestFocus: false,
  );

  StatefulNavigationShell get _shell => widget.navigationShell;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppKeyboardTraversal.registerNavigation(context, _navigationFocus);
  }

  @override
  void deactivate() {
    AppKeyboardTraversal.unregisterNavigation(context, _navigationFocus);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    AppKeyboardTraversal.registerNavigation(context, _navigationFocus);
  }

  @override
  void dispose() {
    _navigationFocus.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    final reselected = index == _shell.currentIndex;
    _shell.goBranch(index, initialLocation: reselected);
    if (reselected) {
      // Home and Explore scroll to the top when their tab is tapped again.
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(tabReselectProvider.notifier).reselected(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onHome = _shell.currentIndex == AppShell.homeIndex;

    return PopScope(
      canPop: onHome,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _shell.goBranch(AppShell.homeIndex);
        }
      },
      child: Scaffold(
        // The floating bar sits over the content (G0-11). The Scaffold adds
        // the bar's height to the pages' bottom padding, so their last item
        // can scroll fully above it.
        extendBody: true,
        body: _shell,
        bottomNavigationBar: Focus(
          focusNode: _navigationFocus,
          child: AppBottomNavigation(
            selectedIndex: _shell.currentIndex,
            onSelected: _selectTab,
            semanticLabelBuilder: l10n.navTabA11y,
            items: [
              // Outlined icons in both states, as in the approved references
              // (G0-11); the selected tab is shown by the pill, color and
              // weight.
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
                icon: Icons.calendar_today_outlined,
                selectedIcon: Icons.calendar_today_outlined,
                label: l10n.navSchedule,
              ),
              AppBottomNavigationItem(
                icon: Icons.person_outline,
                selectedIcon: Icons.person_outline,
                label: l10n.navProfile,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
