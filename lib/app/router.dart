import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/centers/presentation/branch_detail_screen.dart';
import '../features/favorites/presentation/favorites_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/teachers/presentation/teacher_profile_screen.dart';
import '../features/teachers/presentation/teacher_search_screen.dart';
import 'shell_scaffold.dart';

/// Route paths. Keep every path in one place.
abstract final class AppRoutes {
  static const home = '/';
  static const search = '/search';
  static const favorites = '/favorites';

  static String teacher(String id) => '/teachers/$id';

  static String branch(String id) => '/branches/$id';
}

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellScaffold(shell: shell),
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
                path: AppRoutes.search,
                builder: (context, state) => const TeacherSearchScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.favorites,
                builder: (context, state) => const FavoritesScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/teachers/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            TeacherProfileScreen(teacherId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/branches/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            BranchDetailScreen(branchId: state.pathParameters['id']!),
      ),
    ],
  );
});
