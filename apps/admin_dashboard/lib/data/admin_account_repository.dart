import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/data/admin_rows.dart';
import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart'
    show SignInOutcome, tooManyCodeAttemptsMessage;

/// The administrator's session: Supabase Auth (kept in the browser, so a
/// reload signs back in), two-step verification with an authenticator app
/// (Supabase Auth MFA, TOTP), and who the server says the account is
/// (admin_whoami). Administrator access is given only by a platform owner's
/// invitation; nothing here can grant it.
abstract interface class AdminAccountRepository {
  String? get accountId;
  String? get email;

  /// The signed-in account id now and after every change.
  Stream<String?> accountChanges();

  /// Fires when the browser opened a password reset link.
  Stream<void> passwordRecoveries();

  Future<SignInOutcome> signIn(String email, String password);
  Future<bool> requestPasswordReset(String email);
  Future<ActionResult> updatePassword(String newPassword);
  Future<void> signOut();

  /// Whether the server sees an active administrator grant.
  Future<Result<AdminIdentity>> whoami();

  /// The verified factor (if any) and whether this session passed it.
  Future<Result<MfaStatus>> mfaStatus();

  /// Starts setting up an authenticator app (drops an unfinished one first).
  Future<(ActionResult, TotpEnrollment?)> enrollTotp();

  /// Checks a 6-digit code: finishes a set-up, or raises this session to
  /// two-step verified.
  Future<ActionResult> verifyTotp(String factorId, String code);

  /// Accepts an administrator invitation sent to this account's own,
  /// confirmed email (migration 16). The account joins as staff.
  Future<ActionResult> acceptInvitation(String code);

  /// "Activate your account" for an invited administrator. Two-step
  /// verification is still set up before any administrator data opens.
  Future<ActivationResult> activate(ActivationForm form);
}

final class SupabaseAdminAccountRepository implements AdminAccountRepository {
  SupabaseAdminAccountRepository(this._client, {required this.resetRedirect});

  final SupabaseClient _client;

  /// Where a reset link sends the browser back (this dashboard's address).
  final String resetRedirect;

  static const _issuer = 'Thanawia Admin';

  @override
  String? get accountId => _client.auth.currentUser?.id;

  @override
  String? get email => _client.auth.currentUser?.email;

  @override
  Stream<String?> accountChanges() async* {
    yield accountId;
    yield* _client.auth.onAuthStateChange
        .map((state) => state.session?.user.id)
        .distinct();
  }

  @override
  Stream<void> passwordRecoveries() => _client.auth.onAuthStateChange
      .where((s) => s.event == AuthChangeEvent.passwordRecovery)
      .map((_) {});

  @override
  Future<SignInOutcome> signIn(String email, String password) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      return SignInOutcome.signedIn;
    } on AuthRetryableFetchException {
      return SignInOutcome.offline;
    } on AuthException catch (e) {
      return e.code == 'invalid_credentials'
          ? SignInOutcome.wrongCredentials
          : SignInOutcome.failed;
    } on Object {
      return SignInOutcome.failed;
    }
  }

  @override
  Future<bool> requestPasswordReset(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
        redirectTo: resetRedirect,
      );
      return true;
    } on AuthException catch (e) {
      // An unknown email is not shown as an error (no account probing).
      return e.statusCode == '400' || e.statusCode == '404';
    } on Object {
      return false;
    }
  }

  @override
  Future<ActionResult> updatePassword(String newPassword) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
      return const ActionResult(true, 'Your password was changed.');
    } on AuthException catch (e) {
      return ActionResult(
        false,
        e.code == 'weak_password'
            ? 'Choose a stronger password (at least 8 characters, letters '
                  'and numbers).'
            : e.code == 'same_password'
            ? 'Choose a password you have not used for this account.'
            : e.code == 'insufficient_aal'
            ? 'Verify with your authenticator app first.'
            : 'We couldn\'t change the password. Try again.',
      );
    } on Object {
      return const ActionResult(
        false,
        'We couldn\'t change the password. Check your connection.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on Object {
      // The session is dropped in this browser either way.
    }
  }

  @override
  Future<Result<AdminIdentity>> whoami() async {
    if (accountId == null) return const Ok(AdminIdentity.none());
    try {
      final answer = await _client.rpc<Map<String, dynamic>>('admin_whoami');
      return Ok(identityFromJson(answer));
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  @override
  Future<Result<MfaStatus>> mfaStatus() async {
    try {
      final factors = await _client.auth.mfa.listFactors();
      final level = _client.auth.mfa.getAuthenticatorAssuranceLevel();
      return Ok(
        MfaStatus(
          verifiedFactorId: factors.totp.isEmpty ? null : factors.totp.first.id,
          aal2: level.currentLevel == AuthenticatorAssuranceLevels.aal2,
        ),
      );
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  @override
  Future<(ActionResult, TotpEnrollment?)> enrollTotp() async {
    try {
      final factors = await _client.auth.mfa.listFactors();
      for (final f in factors.all) {
        if (f.factorType == FactorType.totp &&
            f.status != FactorStatus.verified) {
          await _client.auth.mfa.unenroll(f.id);
        }
      }
      final r = await _client.auth.mfa.enroll(
        issuer: _issuer,
        friendlyName: 'Authenticator app',
      );
      final totp = r.totp;
      if (totp == null) {
        return (
          const ActionResult(false, 'Two-step set-up is not available.'),
          null,
        );
      }
      return (
        const ActionResult(true, 'Add the key to your authenticator app.'),
        TotpEnrollment(factorId: r.id, secret: totp.secret, uri: totp.uri),
      );
    } on AuthException catch (e) {
      return (
        ActionResult(
          false,
          e.code == 'mfa_totp_enroll_not_enabled'
              ? 'Two-step verification is turned off for this project.'
              : 'We couldn\'t start the set-up. Try again.',
        ),
        null,
      );
    } on Object catch (e) {
      return (_offlineOr(e, 'We couldn\'t start the set-up. Try again.'), null);
    }
  }

  @override
  Future<ActionResult> verifyTotp(String factorId, String code) async {
    final digits = code.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^\d{6}$').hasMatch(digits)) {
      return const ActionResult(false, 'Enter the 6 digits from the app.');
    }
    try {
      await _client.auth.mfa.challengeAndVerify(
        factorId: factorId,
        code: digits,
      );
      return const ActionResult(true, 'Verified.');
    } on AuthException catch (e) {
      return ActionResult(
        false,
        e.code == 'mfa_verification_failed' || e.code == 'mfa_challenge_expired'
            ? 'That code is not right or has expired. Use the current code.'
            : e.statusCode == '429'
            ? 'Too many tries. Wait a minute, then try again.'
            : 'We couldn\'t check the code. Try again.',
      );
    } on Object catch (e) {
      return _offlineOr(e, 'We couldn\'t check the code. Try again.');
    }
  }

  @override
  Future<ActivationResult> activate(ActivationForm form) =>
      activateWithInvitation(
        _client,
        form,
        kind: 'admin',
        redeem: (code) async {
          final r = await acceptInvitation(code);
          return r.ok
              ? ActivationResult.done(
                  '${r.message} Next, set up two-step verification with an '
                  'authenticator app.',
                )
              : ActivationResult.refused(
                  'Your account is ready, but the invitation code could not be '
                  'used. ${r.message}',
                );
        },
      );

  @override
  Future<ActionResult> acceptInvitation(String code) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        'accept_invitation',
        params: {'p_code': code.trim()},
      );
      if (answer['reason'] == 'too_many_attempts') {
        return const ActionResult(false, tooManyCodeAttemptsMessage);
      }
      final outcome = answer['outcome'];
      if (outcome != 'joined' && outcome != 'already_member') {
        return const ActionResult(false, invalidAdminInvitationMessage);
      }
      return switch (answer['role']) {
        'thanawia_admin' => const ActionResult(
          true,
          'You are now a Thanawia administrator (staff).',
        ),
        'teacher' => const ActionResult(
          false,
          'This code was a teacher invitation. Your account can now use the '
          'Teacher Dashboard.',
        ),
        _ => ActionResult(
          false,
          'This code was a center invitation. Your account can now use the '
          'Center Dashboard for ${answer['center_name'] ?? 'that center'}.',
        ),
      };
    } on Object catch (e) {
      return _offlineOr(e, 'Something went wrong. Try again.');
    }
  }

  ActionResult _offlineOr(Object e, String message) => ActionResult(
    false,
    catalogFailure(e) is OfflineFailure
        ? "You're offline. Try again when you're connected."
        : message,
  );
}

/// One answer for every code that cannot be used, as the server gives.
const invalidAdminInvitationMessage =
    "This code can't be used. Check it, and sign in with the email the "
    'invitation was sent to. Codes end after 7 days or when a platform owner '
    'revokes them.';

/// Overridden in `main.dart` (and in tests).
final adminAccountRepositoryProvider = Provider<AdminAccountRepository>(
  (ref) => throw UnimplementedError(
    'adminAccountRepositoryProvider must be overridden in main.dart or in the '
    'test.',
  ),
);

/// The signed-in account id; `null` when signed out.
final accountIdProvider = StreamProvider<String?>(
  (ref) => ref.watch(adminAccountRepositoryProvider).accountChanges(),
);

/// The access of the signed-in account: who the server says it is, and its
/// two-step verification state. Read again after sign-in, verification, an
/// accepted invitation, or a refused request.
final class AdminAccess {
  const AdminAccess(this.identity, this.mfa);

  final AdminIdentity identity;
  final MfaStatus mfa;
}

final adminAccessProvider = FutureProvider<AdminAccess>((ref) async {
  final id = ref.watch(accountIdProvider).value;
  final accounts = ref.watch(adminAccountRepositoryProvider);
  if (id == null) {
    return const AdminAccess(
      AdminIdentity.none(),
      MfaStatus(verifiedFactorId: null, aal2: false),
    );
  }
  final who = await accounts.whoami();
  final identity = switch (who) {
    Ok(:final value) => value,
    Err(:final failure) => throw LoadFailure(failure),
  };
  if (!identity.isAdmin) {
    return AdminAccess(
      identity,
      const MfaStatus(verifiedFactorId: null, aal2: false),
    );
  }
  final mfa = switch (await accounts.mfaStatus()) {
    Ok(:final value) => value,
    Err(:final failure) => throw LoadFailure(failure),
  };
  return AdminAccess(identity, mfa);
});

/// True after a reset link opened the dashboard, until a new password is set
/// or the person signs out.
final passwordRecoveryProvider =
    NotifierProvider<PasswordRecoveryNotifier, bool>(
      PasswordRecoveryNotifier.new,
    );

class PasswordRecoveryNotifier extends Notifier<bool> {
  @override
  bool build() {
    final sub = ref
        .watch(adminAccountRepositoryProvider)
        .passwordRecoveries()
        .listen((_) => state = true);
    ref.onDispose(sub.cancel);
    return false;
  }

  void done() => state = false;
}
