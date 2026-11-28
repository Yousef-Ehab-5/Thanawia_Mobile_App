import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/features/join/join_center.dart';
import 'package:thanawia_center_dashboard/features/shell/dashboard_shell.dart';
import 'package:thanawia_center_dashboard/features/sign_in/sign_in_screen.dart';
import 'package:thanawia_center_dashboard/ui/centered_panel.dart';

class CenterDashboardApp extends StatelessWidget {
  const CenterDashboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Thanawia Center Dashboard',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AuthGate(),
    );
  }
}

/// Signed out: sign in. Signed in without a center grant: no access. Signed in
/// with one or more centers: the dashboard.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountIdProvider);
    return switch (account) {
      AsyncData(value: null) => const SignInScreen(),
      AsyncData() => const _CenterGate(),
      AsyncError() => const SignInScreen(),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _CenterGate extends ConsumerWidget {
  const _CenterGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(centerAccessProvider);
    Future<void> signOut() =>
        ref.read(dashboardAccountRepositoryProvider).signOut();
    return switch (access) {
      AsyncData(value: final centers) when centers.isEmpty => Scaffold(
        body: CenteredPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppStateView(
                icon: Icons.lock_outline,
                title: 'No center access',
                message:
                    'This account is not a member of any center. If a center '
                    'owner invited you, enter the invitation code.',
              ),
              const SizedBox(height: AppSpacing.s16),
              Builder(
                builder: (context) => AppPrimaryButton(
                  label: 'Join with an invitation code',
                  icon: Icons.vpn_key_outlined,
                  onPressed: () => joinCenterWithCode(context),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              TextButton(onPressed: signOut, child: const Text('Sign out')),
            ],
          ),
        ),
      ),
      AsyncData(value: final centers) => DashboardShell(centers: centers),
      AsyncError(:final error) => Scaffold(
        body: CenteredPanel(
          child: AppStateView(
            icon: Icons.cloud_off_outlined,
            title: error is LoadFailure && error.offline
                ? 'You\'re offline'
                : 'We couldn\'t check your access',
            message: 'Check your connection and try again.',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(centerAccessProvider),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

/// Shown when the build was made without the Supabase settings.
class MissingConfigurationApp extends StatelessWidget {
  const MissingConfigurationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light(),
      home: const Scaffold(
        body: CenteredPanel(
          child: AppStateView(
            icon: Icons.settings_outlined,
            title: 'Not configured',
            message:
                'Build with --dart-define-from-file=../../env/supabase.json.',
          ),
        ),
      ),
    );
  }
}
