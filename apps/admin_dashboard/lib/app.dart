import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/settings/password_form.dart';
import 'package:thanawia_admin_dashboard/features/shell/admin_shell.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/brand_mark.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';
import 'package:thanawia_dashboard_kit/dashboard_router.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart';

class AdminDashboardApp extends StatelessWidget {
  const AdminDashboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return DashboardRouterApp(
      title: 'Admin Dashboard · Thanawia',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const AuthGate(),
    );
  }
}

/// Signed out: sign in. Signed in: the server says whether the account is an
/// administrator; an administrator sets up or passes two-step verification
/// before any administrator data is read (the server refuses it otherwise).
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountIdProvider);
    final accounts = ref.read(adminAccountRepositoryProvider);
    ref.listen(accountIdProvider, (before, now) {
      // Another account (or none) never inherits this one's place or search.
      if (before?.value != null && before?.value != now.value) {
        ref.read(dashboardLocationProvider.notifier).clear();
        ref.invalidate(listQueryProvider);
        ref.invalidate(secondFilterProvider);
      }
    });
    // A failed token refresh (offline) is an error on this stream while the
    // session still exists: stay where we are.
    final signedIn = account.value != null;
    return switch (account) {
      _ when signedIn => const _AccessGate(),
      AsyncData() || AsyncError() => DashboardSignInScreen(
        title: 'Admin Dashboard',
        intro:
            'For Thanawia administrators. Sign in, then confirm with your '
            'authenticator app.',
        onSignIn: accounts.signIn,
        onRequestReset: accounts.requestPasswordReset,
        activationPage: () => DashboardActivationScreen(
          dashboardName: 'Admin Dashboard',
          askPhone: false,
          intro:
              'Only with an administrator invitation from a Thanawia platform '
              'owner. After activating, you set up two-step verification '
              'before anything opens.',
          onActivate: accounts.activate,
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _AccessGate extends ConsumerWidget {
  const _AccessGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(adminAccessProvider);
    final recovering = ref.watch(passwordRecoveryProvider);
    // Once access is known, a re-check keeps the screen; its answer replaces
    // it only when it differs. The server checks every request anyway.
    final known = access.value;
    return switch (access) {
      _ when known != null && !known.identity.isAdmin =>
        recovering ? const _NewPassword() : const _NoAccess(),
      _ when known != null && known.mfa.verifiedFactorId == null =>
        const _SetUpTwoStep(),
      _ when known != null && !known.mfa.aal2 => _TwoStepCode(
        factorId: known.mfa.verifiedFactorId!,
      ),
      _ when known != null && recovering => const _NewPassword(),
      _ when known != null => AdminShell(identity: known.identity),
      AsyncError(:final error) => Scaffold(
        body: CenteredPanel(
          child: AppStateView(
            icon: Icons.cloud_off_outlined,
            title: error is LoadFailure && error.offline
                ? 'You\'re offline'
                : 'We couldn\'t check your access',
            message: 'Check your connection and try again.',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(adminAccessProvider),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

/// The frame of the screens before the dashboard opens.
class _Panel extends ConsumerWidget {
  const _Panel({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.appColors.canvas,
      body: CenteredPanel(
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BrandMark(subtitle: 'Admin Dashboard'),
              const SizedBox(height: AppSpacing.s24),
              Semantics(
                header: true,
                child: Text(title, style: context.appText.titleLarge),
              ),
              const SizedBox(height: AppSpacing.s12),
              ...children,
              const SizedBox(height: AppSpacing.s8),
              TextButton(
                onPressed: () => unawaited(
                  ref.read(adminAccountRepositoryProvider).signOut(),
                ),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Signed in without an administrator grant (or a revoked one): no
/// administrator data is shown. An invited person can enter the code here.
class _NoAccess extends ConsumerStatefulWidget {
  const _NoAccess();

  @override
  ConsumerState<_NoAccess> createState() => _NoAccessState();
}

class _NoAccessState extends ConsumerState<_NoAccess> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _showCode = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    if (_code.text.trim().isEmpty) {
      setState(() => _message = 'Enter the code from your invitation.');
      return;
    }
    setState(() => _busy = true);
    final r = await ref
        .read(adminAccountRepositoryProvider)
        .acceptInvitation(_code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = r.message;
    });
    if (r.ok) ref.invalidate(adminAccessProvider);
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.read(adminAccountRepositoryProvider).email;
    return _Panel(
      title: 'No administrator access',
      children: [
        Text(
          'This account${email == null ? '' : ' ($email)'} is not a Thanawia '
          'administrator. Administrator access is given only by a platform '
          'owner\'s invitation, never by signing up.',
          style: context.appText.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.s16),
        if (!_showCode)
          AppSecondaryButton(
            label: 'I have an administrator invitation code',
            onPressed: () => setState(() => _showCode = true),
          )
        else ...[
          TextField(
            controller: _code,
            autofocus: true,
            enabled: !_busy,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Invitation code',
              hintText: 'XXXXX-XXXXX-XXXXX-XXXXX',
            ),
            onSubmitted: (_) => unawaited(_join()),
          ),
          if (_message != null) ...[
            const SizedBox(height: AppSpacing.s12),
            AppMessageBanner(message: _message!, tone: AppBannerTone.info),
          ],
          const SizedBox(height: AppSpacing.s12),
          AppPrimaryButton(
            label: 'Join',
            loading: _busy,
            onPressed: () => unawaited(_join()),
          ),
        ],
      ],
    );
  }
}

/// First sign-in of an administrator: an authenticator app is required.
class _SetUpTwoStep extends ConsumerStatefulWidget {
  const _SetUpTwoStep();

  @override
  ConsumerState<_SetUpTwoStep> createState() => _SetUpTwoStepState();
}

class _SetUpTwoStepState extends ConsumerState<_SetUpTwoStep> {
  final _code = TextEditingController();
  TotpEnrollment? _enrollment;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final (r, enrollment) = await ref
        .read(adminAccountRepositoryProvider)
        .enrollTotp();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _enrollment = enrollment;
      _error = r.ok ? null : r.message;
    });
  }

  Future<void> _verify() async {
    final e = _enrollment;
    if (e == null) return;
    setState(() => _busy = true);
    final r = await ref
        .read(adminAccountRepositoryProvider)
        .verifyTotp(e.factorId, _code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = r.ok ? null : r.message;
    });
    if (r.ok) ref.invalidate(adminAccessProvider);
  }

  @override
  Widget build(BuildContext context) {
    final e = _enrollment;
    return _Panel(
      title: 'Set up two-step verification',
      children: [
        Text(
          'Administrators confirm every sign-in with a 6-digit code from an '
          'authenticator app (for example Google Authenticator, Microsoft '
          'Authenticator or 1Password). The administrator functions refuse '
          'any session without it.',
          style: context.appText.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.s16),
        if (e == null)
          AppPrimaryButton(
            label: 'Start',
            loading: _busy,
            onPressed: () => unawaited(_start()),
          )
        else ...[
          Text(
            '1. In the app, add an account with this key:',
            style: context.appText.labelLarge,
          ),
          const SizedBox(height: AppSpacing.s8),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  _grouped(e.secret),
                  style: context.appText.titleMedium.copyWith(
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Copy the key',
                icon: const Icon(Icons.copy),
                onPressed: () =>
                    unawaited(Clipboard.setData(ClipboardData(text: e.secret))),
              ),
            ],
          ),
          Text(
            'Account: Thanawia Admin. Time-based, 6 digits. Keep the key '
            'private: it is shown only now.',
            style: context.appText.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            '2. Enter the code the app shows:',
            style: context.appText.labelLarge,
          ),
          const SizedBox(height: AppSpacing.s8),
          _CodeField(controller: _code, onSubmit: () => unawaited(_verify())),
          const SizedBox(height: AppSpacing.s12),
          AppPrimaryButton(
            label: 'Turn on two-step verification',
            loading: _busy,
            onPressed: () => unawaited(_verify()),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.s12),
          AppMessageBanner(message: _error!, tone: AppBannerTone.error),
        ],
      ],
    );
  }
}

String _grouped(String secret) => [
  for (var i = 0; i < secret.length; i += 4)
    secret.substring(i, (i + 4).clamp(0, secret.length)),
].join(' ');

/// Every sign-in of an administrator: the code from the app.
class _TwoStepCode extends ConsumerStatefulWidget {
  const _TwoStepCode({required this.factorId});

  final String factorId;

  @override
  ConsumerState<_TwoStepCode> createState() => _TwoStepCodeState();
}

class _TwoStepCodeState extends ConsumerState<_TwoStepCode> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    setState(() => _busy = true);
    final r = await ref
        .read(adminAccountRepositoryProvider)
        .verifyTotp(widget.factorId, _code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = r.ok ? null : r.message;
    });
    if (r.ok) ref.invalidate(adminAccessProvider);
  }

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Enter your verification code',
      children: [
        Text(
          'Open your authenticator app and enter the 6-digit code for '
          'Thanawia Admin.',
          style: context.appText.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.s16),
        _CodeField(controller: _code, onSubmit: () => unawaited(_verify())),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.s12),
          AppMessageBanner(message: _error!, tone: AppBannerTone.error),
        ],
        const SizedBox(height: AppSpacing.s12),
        AppPrimaryButton(
          label: 'Verify',
          loading: _busy,
          onPressed: () => unawaited(_verify()),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Lost the app? Another platform owner must help: two-step '
          'verification cannot be turned off from this screen.',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _CodeField extends StatelessWidget {
  const _CodeField({required this.controller, required this.onSubmit});

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: true,
    keyboardType: TextInputType.number,
    autofillHints: const [AutofillHints.oneTimeCode],
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ],
    decoration: const InputDecoration(
      labelText: '6-digit code',
      prefixIcon: Icon(Icons.verified_user_outlined),
    ),
    onSubmitted: (_) => onSubmit(),
  );
}

/// After a reset link (and two-step verification, for an administrator):
/// the account may only choose a new password.
class _NewPassword extends ConsumerWidget {
  const _NewPassword();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Panel(
      title: 'Choose a new password',
      children: [
        PasswordForm(
          onDone: () => ref.read(passwordRecoveryProvider.notifier).done(),
        ),
      ],
    );
  }
}
