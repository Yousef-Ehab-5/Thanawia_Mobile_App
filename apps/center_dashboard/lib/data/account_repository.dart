import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;

import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart'
    show SignInOutcome, tooManyCodeAttemptsMessage;

export 'package:thanawia_dashboard_kit/load_failure.dart';
export 'package:thanawia_dashboard_kit/sign_in_screen.dart' show SignInOutcome;

/// What to call a record the account has a role for but may not read here. In
/// real-catalog mode that is a test record, which the database hides; the name
/// says so, so empty pages are not mistaken for lost data.
String unreadableName(String kind, {bool? realCatalog}) =>
    (realCatalog ?? BuildEnvironment.catalogHeaders.isNotEmpty)
    ? 'Test $kind (hidden in real-catalog mode)'
    : '${kind[0].toUpperCase()}${kind.substring(1)}';

/// One center the signed-in account may work for, from an active
/// `role_grants` row (the server's own authorization source: every center
/// function checks the same grants with `is_center_member`).
final class CenterAccess with ValueEquality {
  const CenterAccess({
    required this.centerId,
    required this.centerName,
    required this.role,
    this.hidden = false,
  });

  final String centerId;
  final String centerName;

  /// A test record the database hides in real-catalog mode: the account
  /// keeps its role, but the center's own row cannot be read.
  final bool hidden;

  /// `center_owner` or `center_staff`.
  final String role;

  String get roleLabel => role == 'center_owner' ? 'Owner' : 'Staff';

  @override
  List<Object?> get props => [centerId, centerName, role, hidden];
}

/// The answer to an invitation code (migration 14).
final class JoinOutcome with ValueEquality {
  const JoinOutcome.joined(
    String this.centerName, {
    this.alreadyMember = false,
    this.role = 'center_staff',
  }) : ok = true,
       message = null;
  const JoinOutcome.refused(String this.message)
    : ok = false,
      centerName = null,
      alreadyMember = false,
      role = null;

  final bool ok;
  final String? centerName;
  final bool alreadyMember;

  /// The role the code gave: `center_owner` (an owner invitation from
  /// Thanawia, migration 16) or `center_staff` (a center owner's invitation).
  final String? role;
  final String? message;

  @override
  List<Object?> get props => [ok, centerName, alreadyMember, role, message];
}

/// Accounts for the Center Dashboard: Supabase Auth for the session, the
/// account's own `role_grants` rows (readable only by their owner, RLS) for
/// what it may see. The dashboard trusts nothing it shows: every decision goes
/// through the server functions, which check the grant again.
abstract interface class DashboardAccountRepository {
  String? get accountId;
  String? get email;

  /// The signed-in account id now and after every change (sign-in, sign-out,
  /// a session that ended elsewhere).
  Stream<String?> accountChanges();

  Future<SignInOutcome> signIn(String email, String password);
  Future<void> signOut();

  /// The centers this account is an active owner or staff member of.
  Future<Result<List<CenterAccess>>> centerAccess();

  /// Accepts a staff invitation sent to this account's own, confirmed email.
  Future<JoinOutcome> acceptInvitation(String code);

  /// "Activate your account": creates the invited person's account (or opens
  /// their existing one) without school details, then redeems the code.
  Future<ActivationResult> activate(ActivationForm form);
}

final class SupabaseDashboardAccountRepository
    implements DashboardAccountRepository {
  SupabaseDashboardAccountRepository(this._client);

  final SupabaseClient _client;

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
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on Object {
      // The session is dropped in this browser either way.
    }
  }

  static CenterAccess _access(Map<String, dynamic> row) {
    final name = (row['centers'] as Map<String, dynamic>?)?['name'] as String?;
    return CenterAccess(
      centerId: row['center_id'] as String,
      centerName: name ?? unreadableName('center'),
      role: row['role'] as String,
      hidden: name == null && BuildEnvironment.catalogHeaders.isNotEmpty,
    );
  }

  @override
  Future<Result<List<CenterAccess>>> centerAccess() async {
    final me = accountId;
    if (me == null) return const Ok([]);
    try {
      final rows = await _client
          .from('role_grants')
          .select('role,center_id,centers(name)')
          .eq('account_id', me)
          .eq('status', 'active')
          .inFilter('role', ['center_owner', 'center_staff']);
      final access = [for (final r in rows) _access(r)]
        ..sort((a, b) => a.centerName.compareTo(b.centerName));
      return Ok(access);
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  @override
  Future<ActivationResult> activate(
    ActivationForm form,
  ) => activateWithInvitation(
    _client,
    form,
    kind: 'center',
    redeem: (code) async {
      final joined = await acceptInvitation(code);
      if (!joined.ok) {
        return ActivationResult.refused(
          'Your account is ready, but the invitation code could not be used. '
          '${joined.message}',
        );
      }
      return ActivationResult.done(
        joined.alreadyMember
            ? 'You already belong to ${joined.centerName}.'
            : 'Welcome. You are now ${joined.role == 'center_owner' ? 'an owner' : 'a staff member'} '
                  'of ${joined.centerName}.',
      );
    },
  );

  @override
  Future<JoinOutcome> acceptInvitation(String code) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        'accept_staff_invitation',
        params: {'p_code': code},
      );
      if (answer['reason'] == 'too_many_attempts') {
        return const JoinOutcome.refused(tooManyCodeAttemptsMessage);
      }
      final name = answer['center_name'] as String? ?? 'the center';
      final role = answer['role'] as String?;
      // The server accepted a teacher or administrator code here: say where
      // the account now has access.
      if (answer['outcome'] != null &&
          role != 'center_owner' &&
          role != 'center_staff') {
        return JoinOutcome.refused(
          role == 'teacher'
              ? 'This code was a teacher invitation. Your account can now '
                    'use the Teacher Dashboard.'
              : role == 'thanawia_admin'
              ? 'This code was an administrator invitation. Your account can '
                    'now use the Admin Dashboard.'
              : invalidInvitationMessage,
        );
      }
      return switch (answer['outcome']) {
        'joined' => JoinOutcome.joined(name, role: role!),
        'already_member' => JoinOutcome.joined(
          name,
          alreadyMember: true,
          role: role!,
        ),
        _ => const JoinOutcome.refused(invalidInvitationMessage),
      };
    } on Object catch (e) {
      return JoinOutcome.refused(
        catalogFailure(e) is OfflineFailure
            ? "You're offline. Try again when you're connected."
            : 'Something went wrong. Try again.',
      );
    }
  }
}

/// One answer for every code that cannot be used, as the server gives.
const invalidInvitationMessage =
    "This code can't be used. Check it, and sign in with the email the "
    'invitation was sent to. Codes end after 7 days or when the owner '
    'revokes them.';

/// Overridden in `main.dart` (and in tests).
final dashboardAccountRepositoryProvider = Provider<DashboardAccountRepository>(
  (ref) => throw UnimplementedError(
    'dashboardAccountRepositoryProvider must be overridden in main.dart or in '
    'the test.',
  ),
);

/// The signed-in account id; `null` when signed out.
final accountIdProvider = StreamProvider<String?>(
  (ref) => ref.watch(dashboardAccountRepositoryProvider).accountChanges(),
);

/// The centers the signed-in account works for (empty: no center access).
final centerAccessProvider = FutureProvider<List<CenterAccess>>((ref) async {
  final id = ref.watch(accountIdProvider).value;
  if (id == null) return const [];
  final result = await ref
      .watch(dashboardAccountRepositoryProvider)
      .centerAccess();
  return switch (result) {
    Ok(:final value) => value,
    Err(:final failure) => throw LoadFailure(failure),
  };
});
