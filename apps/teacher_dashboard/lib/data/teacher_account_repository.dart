import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;

import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart'
    show SignInOutcome, tooManyCodeAttemptsMessage;
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';

/// Accounts for the Teacher Dashboard: Supabase Auth for the session (kept in
/// the browser, so a reload signs back in), and the account's own active
/// `teacher` grants (readable only by the account, RLS) for which teacher
/// record it may act for. Grants are created by Thanawia, never here.
abstract interface class TeacherAccountRepository {
  String? get accountId;
  String? get email;

  /// The signed-in account id now and after every change.
  Stream<String?> accountChanges();

  /// Fires when the browser opened a password reset link (a short session in
  /// which only a new password may be chosen).
  Stream<void> passwordRecoveries();

  Future<SignInOutcome> signIn(String email, String password);

  /// Sends a reset link; `true` once Supabase accepted the request (the same
  /// whether or not the email has an account).
  Future<bool> requestPasswordReset(String email);

  Future<ActionResult> updatePassword(String newPassword);
  Future<void> signOut();

  /// The teacher records this account may act for.
  Future<Result<List<TeacherAccess>>> teacherAccess();

  /// Accepts a teacher invitation from Thanawia sent to this account's own,
  /// confirmed email (migration 16). Links the account to that teacher.
  Future<ActionResult> acceptInvitation(String code);

  /// "Activate your account" for an invited teacher (see the Center Dashboard).
  Future<ActivationResult> activate(ActivationForm form);
}

/// Where a code for another role gave access, or `null` for a teacher code.
String? otherDashboardMessage(String? role, String? centerName) =>
    switch (role) {
      'teacher' => null,
      'center_owner' || 'center_staff' =>
        'This code was a center invitation. Your account can now use the '
            'Center Dashboard for ${centerName ?? 'that center'}.',
      'thanawia_admin' =>
        'This code was an administrator invitation. Your account can now use '
            'the Admin Dashboard.',
      _ => invalidTeacherInvitationMessage,
    };

/// One answer for every code that cannot be used, as the server gives.
const invalidTeacherInvitationMessage =
    "This code can't be used. Check it, and sign in with the email the "
    'invitation was sent to. Codes end after 7 days or when Thanawia revokes '
    'them.';

final class SupabaseTeacherAccountRepository
    implements TeacherAccountRepository {
  SupabaseTeacherAccountRepository(this._client, {required this.resetRedirect});

  final SupabaseClient _client;

  /// Where a reset link sends the browser back (this dashboard's address).
  final String resetRedirect;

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
      // An unknown email is not an error to show (no account probing); a
      // rate limit or a mail failure is.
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
  Future<Result<List<TeacherAccess>>> teacherAccess() async {
    final me = accountId;
    if (me == null) return const Ok([]);
    try {
      final rows = await _client
          .from('role_grants')
          .select('teacher_id,teachers(name)')
          .eq('account_id', me)
          .eq('status', 'active')
          .eq('role', 'teacher');
      return Ok(
        [
          for (final r in rows)
            TeacherAccess(
              teacherId: r['teacher_id'] as String,
              teacherName:
                  (r['teachers'] as Map<String, dynamic>?)?['name']
                      as String? ??
                  // A test record, hidden in real-catalog mode.
                  (BuildEnvironment.catalogHeaders.isNotEmpty
                      ? 'Test teacher (hidden in real-catalog mode)'
                      : 'Teacher'),
            ),
        ]..sort((a, b) => a.teacherName.compareTo(b.teacherName)),
      );
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  @override
  Future<ActivationResult> activate(ActivationForm form) =>
      activateWithInvitation(
        _client,
        form,
        kind: 'teacher',
        redeem: (code) async {
          final r = await acceptInvitation(code);
          return r.ok
              ? ActivationResult.done(r.message)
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
      if (answer['reason'] == 'teacher_already_linked') {
        return const ActionResult(
          false,
          'This teacher is already linked to another account, or this '
          'account is linked to another teacher. Contact Thanawia.',
        );
      }
      if (answer['outcome'] != 'joined' &&
          answer['outcome'] != 'already_member') {
        return const ActionResult(false, invalidTeacherInvitationMessage);
      }
      // The server accepted a code meant for another dashboard: say where the
      // account now has access.
      final elsewhere = otherDashboardMessage(
        answer['role'] as String?,
        answer['center_name'] as String?,
      );
      if (elsewhere != null) return ActionResult(false, elsewhere);
      return ActionResult(
        true,
        'Your account is now linked to ${answer['teacher_name'] ?? 'your '
                'teacher profile'}.',
      );
    } on Object catch (e) {
      return ActionResult(
        false,
        catalogFailure(e) is OfflineFailure
            ? "You're offline. Try again when you're connected."
            : 'Something went wrong. Try again.',
      );
    }
  }
}

/// Overridden in `main.dart` (and in tests).
final teacherAccountRepositoryProvider = Provider<TeacherAccountRepository>(
  (ref) => throw UnimplementedError(
    'teacherAccountRepositoryProvider must be overridden in main.dart or in '
    'the test.',
  ),
);

/// The signed-in account id; `null` when signed out.
final accountIdProvider = StreamProvider<String?>(
  (ref) => ref.watch(teacherAccountRepositoryProvider).accountChanges(),
);

/// The teacher records the signed-in account may act for (empty: no access).
final teacherAccessProvider = FutureProvider<List<TeacherAccess>>((ref) async {
  final id = ref.watch(accountIdProvider).value;
  if (id == null) return const [];
  final result = await ref
      .watch(teacherAccountRepositoryProvider)
      .teacherAccess();
  return switch (result) {
    Ok(:final value) => value,
    Err(:final failure) => throw LoadFailure(failure),
  };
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
        .watch(teacherAccountRepositoryProvider)
        .passwordRecoveries()
        .listen((_) => state = true);
    ref.onDispose(sub.cancel);
    return false;
  }

  void done() => state = false;
}
