import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/features/account/presentation/profile_screen.dart';
import 'package:thanawia/features/explore/presentation/explore_screen.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';
import 'package:thanawia/features/saved/presentation/saved_screen.dart';
import 'package:thanawia/routing/app_routes.dart';
import 'package:thanawia/routing/app_shell.dart';
import 'package:thanawia/routing/route_not_found_page.dart';

/// The app's single router, provided through Riverpod (ADR-001) so it can later read
/// app state (for example sign-in for the Saved tab) and be replaced in tests.
///
/// Structure:
/// ```text
/// root navigator
/// ├── tab shell (StatefulShellRoute.indexedStack): one navigator + state per tab
/// │   ├── /home      ├── /explore      ├── /saved      └── /profile
/// │   (pages pushed inside a tab keep the bottom navigation visible)
/// └── detail pages (Phase 4): top-level routes on the root navigator, e.g.
///     /teachers/:teacherId and /centers/:centerId, open ABOVE the tab bar
///     (the specs say profiles hide the bottom navigation).
/// ```
final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.explore,
                builder: (context, state) => const ExploreScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.saved,
                builder: (context, state) => const SavedScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      // Phase 4 adds detail pages here, e.g.:
      // GoRoute(
      //   path: '/teachers/:teacherId',
      //   parentNavigatorKey: rootNavigatorKey,
      //   builder: (context, state) => TeacherProfileScreen(...),
      // ),
    ],
    errorBuilder: (context, state) => const RouteNotFoundPage(),
  );

  ref.onDispose(router.dispose);
  return router;
});
