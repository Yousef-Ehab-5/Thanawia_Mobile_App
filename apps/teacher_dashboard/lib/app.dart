import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/brand_mark.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';
import 'package:thanawia_dashboard_kit/dashboard_router.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_account_repository.dart';
import 'package:thanawia_teacher_dashboard/features/join/join_teacher.dart';
import 'package:thanawia_teacher_dashboard/features/settings/password_form.dart';
import 'package:thanawia_teacher_dashboard/features/shell/teacher_shell.dart';

class TeacherDashboardApp extends StatelessWidget {
  const TeacherDashboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return DashboardRouterApp(
      title: 'Teacher Dashboard · Thanawia',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const AuthGate(),
    );
  }
}

/// Signed out: sign in. A reset link: choose a new password. Signed in
/// without a teacher grant: no access. With one: the dashboard.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountIdProvider);
    final recovering = ref.watch(passwordRecoveryProvider);
    final accounts = ref.read(teacherAccountRepositoryProvider);
    ref.listen(accountIdProvider, (before, now) {
      // Another account (or none) never inherits this one's place.
      if (before?.value != null && before?.value != now.value) {
        ref.read(dashboardLocationProvider.notifier).clear();
      }
    });
    // A failed token refresh (offline) is an error on this stream while the
    // session still exists: stay where we are.
    final id = account.value;
    return switch (account) {
      _ when id != null && recovering => _NewPassword(id: id),
      _ when id != null => const _TeacherGate(),
      AsyncData() || AsyncError() => DashboardSignInScreen(
        title: 'Teacher Dashboard',
        intro:
            'Sign in with your teacher account to see your classes, schedule '
            'and students at every center.',
        onSignIn: accounts.signIn,
        onRequestReset: accounts.requestPasswordReset,
        activationPage: () => DashboardActivationScreen(
          dashboardName: 'Teacher Dashboard',
          intro:
              'For teachers invited by Thanawia. Your account is linked to the '
              'teacher profile Thanawia prepared for you. Use the email the '
              'invitation was sent to.',
          onActivate: accounts.activate,
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _TeacherGate extends ConsumerWidget {
  const _TeacherGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(teacherAccessProvider);
    Future<void> signOut() =>
        ref.read(teacherAccountRepositoryProvider).signOut();
    // A re-check that fails keeps the screen; the server checks every read.
    final known = access.value;
    return switch (access) {
      _ when known != null && known.isEmpty => Scaffold(
        body: CenteredPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppStateView(
                icon: Icons.lock_outline,
                title: 'No teacher access',
                message:
                    'This account is not linked to a teacher on Thanawia. '
                    'Teacher access is given by Thanawia, never by signing '
                    'up. If Thanawia invited you, enter the invitation code.',
              ),
              const SizedBox(height: AppSpacing.s16),
              Builder(
                builder: (context) => AppPrimaryButton(
                  label: 'Join with an invitation code',
                  icon: Icons.vpn_key_outlined,
                  onPressed: () => joinTeacherWithCode(context),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              TextButton(onPressed: signOut, child: const Text('Sign out')),
            ],
          ),
        ),
      ),
      _ when known != null => TeacherShell(teachers: known),
      AsyncError(:final error) => Scaffold(
        body: CenteredPanel(
          child: AppStateView(
            icon: Icons.cloud_off_outlined,
            title: error is LoadFailure && error.offline
                ? 'You\'re offline'
                : 'We couldn\'t check your access',
            message: 'Check your connection and try again.',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(teacherAccessProvider),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

/// After a reset link: the account may only choose a new password.
class _NewPassword extends ConsumerWidget {
  const _NewPassword({required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.appColors.canvas,
      body: CenteredPanel(
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BrandMark(subtitle: 'Teacher Dashboard'),
              const SizedBox(height: AppSpacing.s24),
              Semantics(
                header: true,
                child: Text(
                  'Choose a new password',
                  style: context.appText.titleLarge,
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              PasswordForm(
                onDone: () =>
                    ref.read(passwordRecoveryProvider.notifier).done(),
              ),
              const SizedBox(height: AppSpacing.s8),
              TextButton(
                onPressed: () => unawaited(() async {
                  ref.read(passwordRecoveryProvider.notifier).done();
                  await ref.read(teacherAccountRepositoryProvider).signOut();
                }()),
                child: const Text('Cancel and sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
