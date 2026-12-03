import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/core/explore_link.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/book.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/display/selection.dart';
import 'package:thanawia/features/account/presentation/delete_account_screen.dart';
import 'package:thanawia/features/account/presentation/profile_screen.dart';
import 'package:thanawia/features/auth/presentation/reset_password_screen.dart';
import 'package:thanawia/features/auth/presentation/sign_in_screen.dart';
import 'package:thanawia/features/auth/presentation/sign_up_screen.dart';
import 'package:thanawia/features/booking/presentation/booking_detail_screen.dart';
import 'package:thanawia/features/booking/presentation/booking_review_screen.dart';
import 'package:thanawia/features/booking/presentation/booking_widgets.dart';
import 'package:thanawia/features/booking/presentation/center_classes_section.dart';
import 'package:thanawia/features/books/presentation/books_screen.dart';
import 'package:thanawia/features/center_profile/presentation/center_profile_screen.dart';
import 'package:thanawia/features/explore/presentation/explore_screen.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';
import 'package:thanawia/features/notifications/presentation/notifications_screen.dart';
import 'package:thanawia/features/onboarding/presentation/study_form_notifier.dart';
import 'package:thanawia/features/onboarding/presentation/study_form_screen.dart';
import 'package:thanawia/features/registration/presentation/center_registration_card.dart';
import 'package:thanawia/features/registration/presentation/registration_screen.dart';
import 'package:thanawia/features/registration/presentation/registration_status_screen.dart';
import 'package:thanawia/features/schedule/presentation/schedule_screen.dart';
import 'package:thanawia/features/staff/presentation/staff_screen.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_screen.dart';
import 'package:thanawia/features/ticket/presentation/ticket_notifier.dart';
import 'package:thanawia/features/ticket/presentation/ticket_screen.dart';
import 'package:thanawia/routing/app_routes.dart';
import 'package:thanawia/routing/app_shell.dart';
import 'package:thanawia/routing/prototype_sections.dart';
import 'package:thanawia/routing/route_not_found_page.dart';
import 'package:thanawia/routing/study_gate.dart';

/// The app's single router, provided through Riverpod (ADR-001) so it can later read
/// app state (for example sign-in for the Schedule tab) and be replaced in tests.
///
/// Structure:
/// ```text
/// root navigator
/// ├── tab shell (StatefulShellRoute.indexedStack): one navigator + state per tab
/// │   ├── /home      ├── /explore      ├── /schedule      └── /profile
/// │   (pages pushed inside a tab keep the bottom navigation visible)
/// └── detail pages: top-level routes on the root navigator,
///     /teachers/:teacherId and /centers/:centerId, open ABOVE the tab bar
///     (the specs say profiles hide the bottom navigation).
/// ```
///
/// **First-run gate (S03 §3):** until the student's study details are complete and
/// valid, every location leads to `/welcome?from=<where the student was going>`
/// (onboarding, no back button); once they are, `/welcome` leads on to `from`
/// (or Home). Deep links therefore survive onboarding. `/study-preferences`
/// (S03b) opens above the tabs from the Profile tab.
final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  // go_router re-runs `redirect` when this notifies: the gate changed, or the
  // student signed in or out.
  final gateChanged = ValueNotifier<Object?>(ref.read(studyGateProvider));
  ref.listen(studyGateProvider, (_, next) => gateChanged.value = next);
  ref.listen(signedInAccountProvider, (_, next) => gateChanged.value = next);
  // A password-reset link was opened (or the reset ended): re-run `redirect`.
  ref.listen(passwordRecoveryProvider, (_, _) => gateChanged.value = Object());

  String? redirect(BuildContext context, GoRouterState state) {
    final location = state.uri;
    // A reset link gave a session, but the student has not chosen a new
    // password yet: the app shows only the new-password screen.
    if (ref.read(passwordRecoveryProvider)) {
      return location.path == RoutePaths.resetPasswordPath
          ? null
          : RoutePaths.resetPasswordPath;
    }
    if (location.path == RoutePaths.resetPasswordPath) {
      // Nothing to reset: the screen is only reachable from a reset link.
      return RoutePaths.homePath;
    }
    // Accounts: nobody gets past the sign-in and create-account screens until
    // they are signed in; once signed in, those screens lead to Home.
    if (ref.read(authRequiredProvider)) {
      final atAuth =
          location.path == RoutePaths.signInPath ||
          location.path == RoutePaths.signUpPath ||
          location.path == RoutePaths.completeProfilePath;
      final signedIn = ref.read(signedInAccountProvider) != null;
      if (!signedIn) return atAuth ? null : RoutePaths.signInPath;
      if (atAuth) return RoutePaths.homePath;
    }
    final gate = ref.read(studyGateProvider);
    final atWelcome = location.path == RoutePaths.welcomePath;
    if (gate == StudyGate.ready) {
      return atWelcome
          ? RoutePaths.safeReturnPath(
              location.queryParameters[RoutePaths.welcomeFromQuery],
            )
          : null;
    }
    if (atWelcome) return null;
    return RoutePaths.welcome(from: location.toString());
  }

  final sections = ref.read(prototypeSectionsProvider);
  // The study books and the simulated center-staff console exist only where
  // the build says so (never in a production build: bootstrap turns them off).
  final books = ref.read(booksEnabledProvider);
  final staffConsole = ref.read(demoDataActiveProvider);

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.home,
    redirect: redirect,
    refreshListenable: gateChanged,
    routes: [
      GoRoute(
        path: RoutePaths.welcomePath,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const StudyFormScreen(mode: StudyFormMode.onboarding),
      ),
      GoRoute(
        path: RoutePaths.studyPreferencesPath,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const StudyFormScreen(mode: StudyFormMode.edit),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => HomeScreen(
                  extraSection: prototypeFeaturesCompiledIn && sections && books
                      ? const BooksHomeCard()
                      : null,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.explore,
                builder: (context, state) => ExploreScreen(
                  link: ExploreLink.fromQuery(state.uri.queryParameters),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.schedule,
                builder: (context, state) => const ScheduleScreen(),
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
      // Detail pages open above the tab bar on the root navigator. Features
      // build their paths with `RoutePaths` (core), never by importing each
      // other. Deep links: /teachers/{id}?location={branchId|online} and
      // /centers/{id}?branch={branchId}.
      GoRoute(
        path: RoutePaths.teacherPattern,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final teacherId = TeacherId(
            state.pathParameters[RoutePaths.teacherIdParam]!,
          );
          final group = state.uri.queryParameters[RoutePaths.groupQuery];
          return TeacherProfileScreen(
            teacherId: teacherId,
            location: parseLocationQuery(
              state.uri.queryParameters[RoutePaths.locationQuery],
            ),
            bookingSection: sections
                ? TeacherBookingSection(
                    teacherId: teacherId,
                    groupId: group == null || group.isEmpty
                        ? null
                        : OfferingId(group),
                  )
                : null,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.centerPattern,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final branch = state.uri.queryParameters[RoutePaths.branchQuery];
          final centerId = CenterId(
            state.pathParameters[RoutePaths.centerIdParam]!,
          );
          return CenterProfileScreen(
            centerId: centerId,
            registrationCard: sections
                ? CenterRegistrationCard(centerId: centerId)
                : null,
            bookableClasses: sections
                ? (branch) =>
                      CenterClassesSection(centerId: centerId, branchId: branch)
                : null,
            branchId: branch == null || branch.isEmpty
                ? null
                : BranchId(branch),
          );
        },
      ),
      // Prototype pages above the tabs: registration, booking, notifications,
      // staff console and books.
      GoRoute(
        path: RoutePaths.registerPattern,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final edit = state.uri.queryParameters['edit'];
          return RegistrationScreen(
            centerId: CenterId(state.pathParameters[RoutePaths.centerIdParam]!),
            registrationId: edit == null || edit.isEmpty
                ? null
                : RegistrationId(edit),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.registrationsPath,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const RegistrationsScreen(),
      ),
      GoRoute(
        path: RoutePaths.registrationPattern,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => RegistrationStatusScreen(
          registrationId: RegistrationId(
            state.pathParameters[RoutePaths.registrationIdParam]!,
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.bookPattern,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => BookingReviewScreen(
          groupId: OfferingId(state.pathParameters[RoutePaths.groupIdParam]!),
          periodId: PeriodId(state.pathParameters[RoutePaths.periodIdParam]!),
        ),
      ),
      GoRoute(
        path: RoutePaths.bookingPattern,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => BookingDetailScreen(
          bookingId: BookingId(
            state.pathParameters[RoutePaths.bookingIdParam]!,
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.ticketPattern,
        parentNavigatorKey: rootNavigatorKey,
        redirect: (context, state) =>
            parseTicketKey(state.pathParameters) == null
            ? AppRoutes.schedule
            : null,
        builder: (context, state) =>
            TicketScreen(ticketKey: parseTicketKey(state.pathParameters)!),
      ),
      GoRoute(
        path: RoutePaths.notificationsPath,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: RoutePaths.signInPath,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: RoutePaths.signUpPath,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: RoutePaths.completeProfilePath,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SignUpScreen(completeProfile: true),
      ),
      GoRoute(
        path: RoutePaths.resetPasswordPath,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: RoutePaths.deleteAccountPath,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const DeleteAccountScreen(),
      ),
      if (prototypeFeaturesCompiledIn && staffConsole)
        GoRoute(
          path: RoutePaths.staffPath,
          parentNavigatorKey: rootNavigatorKey,
          builder: (context, state) => const StaffScreen(),
        ),
      if (prototypeFeaturesCompiledIn && books) ...[
        GoRoute(
          path: RoutePaths.booksPath,
          parentNavigatorKey: rootNavigatorKey,
          builder: (context, state) => const BooksScreen(),
        ),
        GoRoute(
          path: RoutePaths.bookPagePattern,
          parentNavigatorKey: rootNavigatorKey,
          builder: (context, state) => BookScreen(
            bookId: BookId(state.pathParameters[RoutePaths.bookIdParam]!),
          ),
        ),
      ],
    ],
    errorBuilder: (context, state) => const RouteNotFoundPage(),
  );

  ref.onDispose(() {
    router.dispose();
    gateChanged.dispose();
  });
  return router;
});
