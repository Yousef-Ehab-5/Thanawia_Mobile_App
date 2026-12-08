import 'dart:async';

import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

import 'package:thanawia_dashboard_kit/brand_mark.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';

enum SignInOutcome { signedIn, wrongCredentials, offline, failed }

/// The sign-in card of a dashboard. The app passes what signing in (and, where
/// it is offered, asking for a password reset link) does.
class DashboardSignInScreen extends StatefulWidget {
  const DashboardSignInScreen({
    required this.title,
    required this.intro,
    required this.onSignIn,
    this.onRequestReset,
    this.activationPage,
    super.key,
  });

  final String title;
  final String intro;
  final Future<SignInOutcome> Function(String email, String password) onSignIn;

  /// Sends a reset link to the email; `false` when it could not be sent.
  final Future<bool> Function(String email)? onRequestReset;

  /// The "Activate your account" page for invited people (null: not offered).
  final Widget Function()? activationPage;

  @override
  State<DashboardSignInScreen> createState() => _DashboardSignInScreenState();
}

class _DashboardSignInScreenState extends State<DashboardSignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _info = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy) return;
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() {
        _message = 'Enter your email and password.';
        _info = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final outcome = await widget.onSignIn(_email.text, _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _info = false;
      _message = switch (outcome) {
        SignInOutcome.signedIn => null,
        SignInOutcome.wrongCredentials => 'Wrong email or password.',
        SignInOutcome.offline =>
          'You\'re offline. Check your connection and try again.',
        SignInOutcome.failed => 'We couldn\'t sign you in. Try again.',
      };
    });
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() {
        _message = 'Enter your email above, then choose "Forgot password?".';
        _info = false;
      });
      return;
    }
    setState(() => _busy = true);
    final sent = await widget.onRequestReset!(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _info = sent;
      // The same words whether or not the email has an account.
      _message = sent
          ? 'If an account uses this email, a link to choose a new password '
                'is on its way.'
          : 'We couldn\'t send the link. Try again later.';
    });
  }

  /// From this width the brand panel sits beside the form.
  static const double splitWidth = 900;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appColors.canvas,
      body: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < splitWidth) {
            return CenteredPanel(
              child: AppCard(child: _form(context, split: false)),
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: box.maxWidth * 0.42,
                child: _BrandPanel(title: widget.title, intro: widget.intro),
              ),
              Expanded(
                child: CenteredPanel(child: _form(context, split: true)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _form(BuildContext context, {required bool split}) {
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (split) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: ThanawiaLogo.symbol(width: 56),
            ),
            const SizedBox(height: AppSpacing.s16),
            Semantics(
              header: true,
              child: Text(
                'Sign in to the ${widget.title}',
                style: context.appText.display,
              ),
            ),
          ] else ...[
            const Align(alignment: Alignment.centerLeft, child: BrandMark()),
            const SizedBox(height: AppSpacing.s24),
            Semantics(
              header: true,
              child: Text(widget.title, style: context.appText.display),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              widget.intro,
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          ],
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
              tone: _info ? AppBannerTone.info : AppBannerTone.error,
            ),
          ],
          const SizedBox(height: AppSpacing.s24),
          AppPrimaryButton(
            label: 'Sign in',
            expand: true,
            loading: _busy,
            onPressed: () => unawaited(_signIn()),
          ),
          if (widget.activationPage != null) ...[
            const SizedBox(height: AppSpacing.s16),
            AppSecondaryButton(
              label: 'Activate your account',
              expand: true,
              onPressed: _busy
                  ? null
                  : () => unawaited(
                      Navigator.of(context).push(
                        MaterialPageRoute<String>(
                          builder: (_) => widget.activationPage!(),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              'Invited by Thanawia or your center? Create your account '
              'with your invitation code.',
              textAlign: TextAlign.center,
              style: context.appText.caption,
            ),
          ],
          if (widget.onRequestReset != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Center(
              child: TextButton(
                onPressed: _busy ? null : () => unawaited(_reset()),
                child: const Text('Forgot password?'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Deep, with the dark logo, the role and one line about it.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.title, required this.intro});

  final String title;
  final String intro;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.dark(),
      child: Builder(
        builder: (context) => ColoredBox(
          color: context.appColors.surface,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.s48),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ThanawiaLogo(width: 220),
                    const SizedBox(height: AppSpacing.s32),
                    Semantics(
                      header: true,
                      child: Text(title, style: context.appText.hero),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      intro,
                      style: context.appText.bodyLarge.copyWith(
                        color: context.appColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when the build was made without the Supabase settings.
class MissingConfigurationApp extends StatelessWidget {
  const MissingConfigurationApp({required this.theme, super.key});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: theme,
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

/// The answer when an account sent 10 wrong invitation codes within an hour
/// (migration 24).
const tooManyCodeAttemptsMessage =
    'Too many wrong codes from this account. Wait an hour, then try again.';
