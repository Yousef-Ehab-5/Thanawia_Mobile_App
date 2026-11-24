import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// Why sign-up or sign-in was refused. Refusals are **normal outcomes** inside
/// `Ok`; `Err` is for infrastructure problems (offline, server error).
enum AuthRefusal {
  /// Wrong email or password (the same message for both, on purpose).
  invalidCredentials,

  /// An account with this email already exists.
  emailTaken,

  /// The password does not meet the server's rules.
  weakPassword,

  /// The email address is not valid.
  invalidEmail,

  /// The account exists but the email was not confirmed yet.
  emailNotConfirmed,

  /// Too many attempts: wait a little.
  tooManyAttempts,

  /// The server refused the details (for example an invalid study choice).
  invalidData,
}

/// The result of signing up or signing in.
sealed class AuthOutcome with ValueEquality {
  const AuthOutcome();
}

/// The student is signed in as [account].
final class SignedIn extends AuthOutcome {
  const SignedIn(this.account);

  final StudentAccount account;

  @override
  List<Object?> get props => [account];
}

/// The account was created, but the student must open the link sent to
/// [email] before signing in.
final class NeedsEmailConfirmation extends AuthOutcome {
  const NeedsEmailConfirmation(this.email);

  final String email;

  @override
  List<Object?> get props => [email];
}

/// The request was refused for [reason].
final class AuthRefused extends AuthOutcome {
  const AuthRefused(this.reason);

  final AuthRefusal reason;

  @override
  List<Object?> get props => [reason];
}

/// Accounts: create, sign in and out, read and change the student's profile.
///
/// An interface with a `Demo…` implementation (in memory, for tests and for
/// builds without a server configured) and a `Supabase…` implementation (the
/// real one). The password is only ever handed to the sign-in system: it is
/// never stored by the app or put in the profile row.
abstract interface class AuthRepository {
  /// The signed-in student, or `null`. Available right after start-up (the
  /// session saved on the device is restored before the first screen).
  StudentAccount? get current;

  /// Emits whenever the student signs in or out, or their profile changes.
  Stream<StudentAccount?> changes();

  /// Creates the account and the student's profile together.
  Future<Result<AuthOutcome>> signUp(SignUpData data);

  Future<Result<AuthOutcome>> signIn({
    required String email,
    required String password,
  });

  Future<Result<bool>> signOut();

  /// Sends a reset link to [email] (always reports success: it must not reveal
  /// whether an account exists).
  Future<Result<bool>> sendPasswordReset(String email);

  /// Saves new study details to the signed-in student's profile.
  Future<Result<StudentAccount>> updateStudy(StudentPreferences study);
}

/// The auth repository. Throws until `bootstrap.dart` (or a test) overrides it.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => throw UnimplementedError(
    'authRepositoryProvider must be overridden in bootstrap.dart or in the '
    'test.',
  ),
);

/// The signed-in student, kept current: it follows [AuthRepository.changes].
final currentAccountProvider =
    NotifierProvider<CurrentAccountNotifier, StudentAccount?>(
      CurrentAccountNotifier.new,
    );

class CurrentAccountNotifier extends Notifier<StudentAccount?> {
  @override
  StudentAccount? build() {
    final repository = ref.watch(authRepositoryProvider);
    final subscription = repository.changes().listen((account) {
      state = account;
    });
    ref.onDispose(() => unawaited(subscription.cancel()));
    return repository.current;
  }
}

/// Whether the app asks the student to sign in before anything else. The
/// composition root turns it on; tests of single screens leave it off.
final authRequiredProvider = Provider<bool>((ref) => false);

/// The signed-in student, or `null` when accounts are off or nobody is signed
/// in. Safe to read in tests that have no auth repository.
final signedInAccountProvider = Provider<StudentAccount?>(
  (ref) => ref.watch(authRequiredProvider)
      ? ref.watch(currentAccountProvider)
      : null,
);
