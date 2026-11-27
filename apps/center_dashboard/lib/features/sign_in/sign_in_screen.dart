import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/ui/brand_mark.dart';
import 'package:thanawia_center_dashboard/ui/centered_panel.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy) return;
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _message = 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final outcome = await ref
        .read(dashboardAccountRepositoryProvider)
        .signIn(_email.text, _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = switch (outcome) {
        SignInOutcome.signedIn => null,
        SignInOutcome.wrongCredentials => 'Wrong email or password.',
        SignInOutcome.offline =>
          'You\'re offline. Check your connection and try again.',
        SignInOutcome.failed => 'We couldn\'t sign you in. Try again.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appColors.surfaceMuted,
      body: CenteredPanel(
        child: AppCard(
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const BrandMark(),
                const SizedBox(height: AppSpacing.s24),
                Semantics(
                  header: true,
                  child: Text(
                    'Center Dashboard',
                    style: context.appText.display,
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  'Sign in with your center staff account to review '
                  'registrations and booking requests.',
                  style: context.appText.bodyMedium.copyWith(
                    color: context.appColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.s24),
                AppTextField(
                  label: 'Email',
                  controller: _email,
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: AppSpacing.s16),
                AppTextField(
                  label: 'Password',
                  controller: _password,
                  icon: Icons.lock_outline,
                  obscurable: true,
                  showPasswordLabel: 'Show password',
                  hidePasswordLabel: 'Hide password',
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => unawaited(_signIn()),
                ),
                if (_message != null) ...[
                  const SizedBox(height: AppSpacing.s16),
                  AppMessageBanner(
                    message: _message!,
                    tone: AppBannerTone.error,
                  ),
                ],
                const SizedBox(height: AppSpacing.s24),
                AppPrimaryButton(
                  label: 'Sign in',
                  expand: true,
                  loading: _busy,
                  onPressed: () => unawaited(_signIn()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
