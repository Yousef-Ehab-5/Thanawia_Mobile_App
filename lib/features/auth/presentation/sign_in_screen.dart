import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';
import 'package:thanawia/features/auth/presentation/auth_notifiers.dart';

/// Sign in: the first screen a student who is not signed in sees. Email and
/// password, a way to reset the password, and the way to create an account.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _reset = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final notifier = ref.read(signInProvider.notifier);
    if (_reset) {
      unawaited(notifier.sendReset(_email.text));
    } else {
      unawaited(notifier.signIn(email: _email.text, password: _password.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    // An account without a student profile (made for a dashboard) is offered
    // "Complete your student profile" instead of being turned away.
    ref.listen(signInProvider, (previous, next) {
      if (next.needsStudentProfile &&
          !(previous?.needsStudentProfile ?? false)) {
        context.go(RoutePaths.completeProfilePath);
      }
    });
    final state = ref.watch(signInProvider);
    final text = context.appText;
    final colors = context.appColors;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.authPageMargin),
              children: [
                const SizedBox(height: AppSpacing.s24),
                Row(
                  children: [
                    Icon(
                      Icons.menu_book,
                      size: 36,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Text('Thanawia', style: text.brand),
                  ],
                ),
                const SizedBox(height: AppSpacing.s32),
                Semantics(
                  header: true,
                  child: Text(
                    _reset ? 'Reset your password' : 'Welcome back',
                    style: text.display,
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  _reset
                      ? 'Enter your email and we\'ll send you a link to choose '
                            'a new password.'
                      : 'Sign in to find teachers, book classes and follow '
                            'your schedule.',
                  style: text.bodyMedium.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.s24),
                AppTextField(
                  label: 'Email',
                  controller: _email,
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: _reset
                      ? TextInputAction.done
                      : TextInputAction.next,
                  onSubmitted: _reset ? (_) => _submit() : null,
                ),
                if (!_reset) ...[
                  const SizedBox(height: AppSpacing.s12),
                  AppTextField(
                    label: 'Password',
                    controller: _password,
                    icon: Icons.lock_outline,
                    obscurable: true,
                    showPasswordLabel: 'Show password',
                    hidePasswordLabel: 'Hide password',
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                  ),
                ],
                if (state.message != null) ...[
                  const SizedBox(height: AppSpacing.s12),
                  AppMessageBanner(
                    message: state.message!,
                    tone: AppBannerTone.error,
                  ),
                ],
                if (state.info != null) ...[
                  const SizedBox(height: AppSpacing.s12),
                  AppMessageBanner(
                    message: state.info!,
                    tone: AppBannerTone.success,
                  ),
                ],
                const SizedBox(height: AppSpacing.s16),
                AppPrimaryButton(
                  label: _reset ? 'Send reset link' : 'Sign in',
                  expand: true,
                  loading: state.submitting,
                  onPressed: _submit,
                ),
                const SizedBox(height: AppSpacing.s8),
                Align(
                  child: AppTextLink(
                    label: _reset ? 'Back to sign in' : 'Forgot your password?',
                    onPressed: () {
                      ref.read(signInProvider.notifier).clear();
                      setState(() => _reset = !_reset);
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.s24),
                Row(
                  children: [
                    Expanded(child: Divider(color: colors.border)),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s12,
                      ),
                      child: Text(
                        'New to Thanawia?',
                        style: text.bodyMedium.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: colors.border)),
                  ],
                ),
                const SizedBox(height: AppSpacing.s16),
                AppSecondaryButton(
                  label: 'Create an account',
                  expand: true,
                  onPressed: () =>
                      unawaited(context.push(RoutePaths.signUpPath)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
