import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart';

class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => DashboardSignInScreen(
    title: 'Center Dashboard',
    intro:
        'Sign in with your center staff account to review registrations and '
        'booking requests.',
    onSignIn: (email, password) =>
        ref.read(dashboardAccountRepositoryProvider).signIn(email, password),
  );
}
