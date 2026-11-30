import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';

import 'package:thanawia_dashboard_kit/brand_mark.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';

/// What a person invited to a dashboard enters to activate their account
/// (pre-launch refinement): the invitation code and their own details, never
/// school details.
final class ActivationForm {
  const ActivationForm({
    required this.code,
    required this.fullName,
    required this.email,
    required this.password,
    this.phone,
  });

  final String code;
  final String fullName;
  final String email;
  final String password;

  /// Mobile number, where the dashboard asks for one.
  final String? phone;
}

/// What happened, in words for the person.
final class ActivationResult {
  const ActivationResult.done(this.message) : ok = true, info = false;
  const ActivationResult.refused(this.message) : ok = false, info = false;

  /// Nothing went wrong, but something must happen first (confirm the email).
  const ActivationResult.pending(this.message) : ok = false, info = true;

  final bool ok;
  final bool info;
  final String message;
}

/// The usual mapping: create or open the account, then redeem the code with
/// the dashboard's own [redeem] (which knows its roles and words).
Future<ActivationResult> activateWithInvitation(
  SupabaseClient client,
  ActivationForm form, {
  required String kind,
  required Future<ActivationResult> Function(String code) redeem,
}) async {
  final step = await createOrOpenAccount(client, form, kind: kind);
  return switch (step) {
    AccountNeedsConfirmation() => const ActivationResult.pending(
      confirmEmailFirstMessage,
    ),
    AccountRefused(:final message) => ActivationResult.refused(message),
    AccountReady() => await redeem(form.code),
  };
}

/// How creating (or opening) the account went, before the code is used.
sealed class AccountStep {
  const AccountStep();
}

/// Signed in to the new account, or to the person's existing account with the
/// same email and password: the code can be redeemed now.
final class AccountReady extends AccountStep {
  const AccountReady();
}

/// The email must be confirmed first (production): nothing else happened and
/// the invitation is still unused.
final class AccountNeedsConfirmation extends AccountStep {
  const AccountNeedsConfirmation();
}

final class AccountRefused extends AccountStep {
  const AccountRefused(this.message);

  final String message;
}

/// The message when the email must be confirmed before the code is used.
const confirmEmailFirstMessage =
    'Check your email and open the confirmation link. Then sign in here and '
    'enter your invitation code: it stays valid until it expires.';

/// Creates an account with only the person's own details, or signs in to the
/// existing account with the same email and password. Roles are never given
/// here: they come only from the invitation the dashboard redeems afterwards.
///
/// [kind] is a label kept with nothing (the server clears the metadata after
/// writing the account profile); it is not used for authorization.
Future<AccountStep> createOrOpenAccount(
  SupabaseClient client,
  ActivationForm form, {
  required String kind,
  String? emailRedirectTo,
}) async {
  final email = form.email.trim().toLowerCase();
  try {
    final response = await client.auth.signUp(
      email: email,
      password: form.password,
      emailRedirectTo: emailRedirectTo,
      data: {
        'account_kind': kind,
        'full_name': form.fullName.trim(),
        if (form.phone != null && form.phone!.trim().isNotEmpty)
          'phone': form.phone!.trim(),
      },
    );
    // With email confirmation on, a new or an existing email both answer
    // without a session: the same message, so nothing tells them apart.
    if (response.session == null) return const AccountNeedsConfirmation();
    return const AccountReady();
  } on AuthRetryableFetchException {
    return const AccountRefused(_offline);
  } on AuthWeakPasswordException {
    return const AccountRefused(
      'Choose a stronger password: at least 8 characters, with letters and '
      'numbers.',
    );
  } on AuthException catch (e) {
    if (e.code == 'user_already_exists' || e.code == 'email_exists') {
      // Development (no email confirmation): the email has an account. With
      // the same password it is the person's own account; anything else
      // gets the same words as a wrong sign-in.
      try {
        await client.auth.signInWithPassword(
          email: email,
          password: form.password,
        );
        return const AccountReady();
      } on AuthRetryableFetchException {
        return const AccountRefused(_offline);
      } on Object {
        return const AccountRefused(
          'We couldn\'t activate an account with this email and password. If '
          'you already have a Thanawia account, use its password (or reset '
          'it), or sign in and enter the code there.',
        );
      }
    }
    if (e.code == 'signup_disabled') {
      return const AccountRefused('New accounts are not open right now.');
    }
    return const AccountRefused('We couldn\'t create the account. Try again.');
  } on Object {
    return const AccountRefused('We couldn\'t create the account. Try again.');
  }
}

const _offline = 'You\'re offline. Check your connection and try again.';

/// Checks the form like the server will; null when it can be sent.
String? activationProblem({
  required String code,
  required String fullName,
  required String email,
  required String password,
  required String confirm,
  String? phone,
  bool askPhone = false,
}) {
  if (code.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length < 16) {
    return 'Enter the invitation code you received (20 letters and numbers).';
  }
  if (fullName.trim().length < 3 || !fullName.trim().contains(' ')) {
    return 'Enter your full name (first and last name).';
  }
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
    return 'Enter the email address the invitation was sent to.';
  }
  if (askPhone) {
    final digits = (phone ?? '').replaceAll(RegExp(r'[\s().-]'), '');
    if (!RegExp(r'^(\+?[1-9][0-9]{7,14}|01[0125][0-9]{8})$').hasMatch(digits)) {
      return 'Enter your mobile number, for example 010 1234 5678.';
    }
  }
  if (password.length < 8 ||
      !RegExp('[A-Za-z]').hasMatch(password) ||
      !RegExp('[0-9]').hasMatch(password)) {
    return 'Choose a password of at least 8 characters, with letters and numbers.';
  }
  if (password != confirm) return 'The two passwords are not the same.';
  return null;
}

/// "Activate your account": the invited person creates their account and
/// redeems the invitation in one step. Opened from the sign-in screen.
class DashboardActivationScreen extends StatefulWidget {
  const DashboardActivationScreen({
    required this.dashboardName,
    required this.intro,
    required this.onActivate,
    this.askPhone = true,
    super.key,
  });

  /// "Center Dashboard", "Teacher Dashboard", "Admin Dashboard".
  final String dashboardName;
  final String intro;
  final bool askPhone;
  final Future<ActivationResult> Function(ActivationForm form) onActivate;

  @override
  State<DashboardActivationScreen> createState() =>
      _DashboardActivationScreenState();
}

class _DashboardActivationScreenState extends State<DashboardActivationScreen> {
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _ok = false;
  bool _info = false;

  @override
  void dispose() {
    for (final c in [_code, _name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _activate() async {
    if (_busy) return;
    final problem = activationProblem(
      code: _code.text,
      fullName: _name.text,
      email: _email.text,
      password: _password.text,
      confirm: _confirm.text,
      phone: _phone.text,
      askPhone: widget.askPhone,
    );
    if (problem != null) {
      setState(() {
        _message = problem;
        _ok = false;
        _info = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await widget.onActivate(
      ActivationForm(
        code: _code.text.trim(),
        fullName: _name.text,
        email: _email.text,
        password: _password.text,
        phone: widget.askPhone ? _phone.text : null,
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _ok = result.ok;
      _info = result.info;
      _message = result.message;
    });
    // Signed in with the new role: the dashboard opens behind this page.
    if (result.ok && Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(
      String label,
      TextEditingController c,
      IconData icon, {
      bool secret = false,
      TextInputType? type,
      Iterable<String>? hints,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: AppTextField(
        label: label,
        controller: c,
        icon: icon,
        obscurable: secret,
        showPasswordLabel: secret ? 'Show password' : null,
        hidePasswordLabel: secret ? 'Hide password' : null,
        keyboardType: type,
        autofillHints: hints,
        textInputAction: TextInputAction.next,
      ),
    );
    return Scaffold(
      backgroundColor: context.appColors.surfaceMuted,
      body: CenteredPanel(
        child: AppCard(
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BrandMark(subtitle: widget.dashboardName),
                const SizedBox(height: AppSpacing.s24),
                Semantics(
                  header: true,
                  child: Text(
                    'Activate your account',
                    style: context.appText.display,
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  widget.intro,
                  style: context.appText.bodyMedium.copyWith(
                    color: context.appColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.s24),
                field('Invitation code', _code, Icons.key_outlined),
                field(
                  'Full name',
                  _name,
                  Icons.person_outline,
                  hints: const [AutofillHints.name],
                ),
                field(
                  'Email (the address the invitation was sent to)',
                  _email,
                  Icons.mail_outline,
                  type: TextInputType.emailAddress,
                  hints: const [AutofillHints.email],
                ),
                if (widget.askPhone)
                  field(
                    'Mobile number',
                    _phone,
                    Icons.phone_outlined,
                    type: TextInputType.phone,
                    hints: const [AutofillHints.telephoneNumber],
                  ),
                field(
                  'Password',
                  _password,
                  Icons.lock_outline,
                  secret: true,
                  hints: const [AutofillHints.newPassword],
                ),
                field(
                  'Confirm password',
                  _confirm,
                  Icons.lock_outline,
                  secret: true,
                  hints: const [AutofillHints.newPassword],
                ),
                if (_message != null) ...[
                  const SizedBox(height: AppSpacing.s4),
                  AppMessageBanner(
                    message: _message!,
                    tone: _ok
                        ? AppBannerTone.success
                        : _info
                        ? AppBannerTone.info
                        : AppBannerTone.error,
                  ),
                ],
                const SizedBox(height: AppSpacing.s16),
                AppPrimaryButton(
                  label: 'Activate account',
                  expand: true,
                  loading: _busy,
                  onPressed: () => unawaited(_activate()),
                ),
                const SizedBox(height: AppSpacing.s8),
                Center(
                  child: TextButton(
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                    child: const Text('I already have an account: sign in'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
