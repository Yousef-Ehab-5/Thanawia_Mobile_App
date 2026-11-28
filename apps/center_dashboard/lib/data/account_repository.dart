import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;

/// One center the signed-in account may work for, from an active
/// `role_grants` row (the server's own authorization source: every center
/// function checks the same grants with `is_center_member`).
final class CenterAccess with ValueEquality {
  const CenterAccess({
    required this.centerId,
    required this.centerName,
    required this.role,
  });

  final String centerId;
  final String centerName;

  /// `center_owner` or `center_staff`.
  final String role;

  String get roleLabel => role == 'center_owner' ? 'Owner' : 'Staff';

  @override
  List<Object?> get props => [centerId, centerName, role];
}

enum SignInOutcome { signedIn, wrongCredentials, offline, failed }

/// The answer to an invitation code (migration 14).
final class JoinOutcome with ValueEquality {
  const JoinOutcome.joined(String this.centerName, {this.alreadyMember = false})
    : ok = true,
      message = null;
  const JoinOutcome.refused(String this.message)
    : ok = false,
      centerName = null,
      alreadyMember = false;

  final bool ok;
  final String? centerName;
  final bool alreadyMember;
  final String? message;

  @override
  List<Object?> get props => [ok, centerName, alreadyMember, message];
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
      final access = [
        for (final r in rows)
          CenterAccess(
            centerId: r['center_id'] as String,
            centerName:
                (r['centers'] as Map<String, dynamic>?)?['name'] as String? ??
                'Center',
            role: r['role'] as String,
          ),
      ]..sort((a, b) => a.centerName.compareTo(b.centerName));
      return Ok(access);
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  @override
  Future<JoinOutcome> acceptInvitation(String code) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        'accept_staff_invitation',
        params: {'p_code': code},
      );
      final name = answer['center_name'] as String? ?? 'the center';
      return switch (answer['outcome']) {
        'joined' => JoinOutcome.joined(name),
        'already_member' => JoinOutcome.joined(name, alreadyMember: true),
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

/// A read that failed, carried through an AsyncValue (offline is told apart
/// so the screen can say "You're offline" with Try again).
final class LoadFailure implements Exception {
  const LoadFailure(this.failure);

  final Failure failure;

  bool get offline => failure is OfflineFailure;

  @override
  String toString() => 'LoadFailure($failure)';
}
