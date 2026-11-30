import 'dart:async';

import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/auth/account_rules.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// [AuthRepository] in memory: accounts live only while the app runs, and the
/// "password" is kept in memory only. Used by tests and by builds with no
/// server configured. It enforces the same rules as the real one so screens
/// behave the same. It sends nothing anywhere.
final class DemoAuthRepository implements AuthRepository {
  DemoAuthRepository({
    required this.clock,
    StudyCatalog? catalog,
    StudentAccount? signedIn,

    /// Another repository whose accounts this one shares, like a second phone
    /// talking to the same server: the accounts and passwords are the same,
    /// who is signed in is not.
    DemoAuthRepository? sharing,
  }) : _catalog = catalog ?? bundledStudyCatalog,
       _current = signedIn,
       _accounts = sharing?._accounts ?? {},
       _passwords = sharing?._passwords ?? {},
       _unconfirmed = sharing?._unconfirmed ?? {},
       _withoutProfile = sharing?._withoutProfile ?? {},
       _serialBox = sharing?._serialBox ?? [0] {
    if (signedIn != null) {
      _passwords[normalizeEmail(signedIn.email)] = 'password1';
      _accounts[normalizeEmail(signedIn.email)] = signedIn;
    }
  }

  /// Gives "today" for the date-of-birth rule.
  final Clock clock;
  final StudyCatalog _catalog;
  final Map<String, StudentAccount> _accounts;
  final Map<String, String> _passwords;
  final StreamController<StudentAccount?> _changes =
      StreamController<StudentAccount?>.broadcast();
  StudentAccount? _current;
  final List<int> _serialBox;

  /// Whether new accounts must "confirm their email" first (to show that flow).
  bool requireEmailConfirmation = false;
  final Set<String> _unconfirmed;

  /// Accounts with no student profile (made for a dashboard), by email, with
  /// their passwords. Signing in gives [NeedsStudentProfile].
  final Map<String, String> _withoutProfile;

  /// The account that signed in without a student profile and may complete
  /// one now.
  String? _pendingOnboarding;

  /// Adds an account that has no student profile, like a center owner's
  /// account made through a dashboard invitation (for tests and the demo).
  void addAccountWithoutStudentProfile(String email, String password) =>
      _withoutProfile[normalizeEmail(email)] = password;

  final StreamController<AuthLinkEvent> _links =
      StreamController<AuthLinkEvent>.broadcast();
  final StreamController<bool> _recoveryChanges =
      StreamController<bool>.broadcast();
  bool _recovery = false;

  /// How many times the confirmation email was asked for again (for tests).
  int resendCount = 0;

  /// Emails for which a reset link was requested (for tests).
  final List<String> resetRequests = [];

  @override
  StudentAccount? get current => _current;

  @override
  Stream<StudentAccount?> changes() => _changes.stream;

  void _set(StudentAccount? account) {
    _current = account;
    _changes.add(account);
  }

  /// Confirms [email] (the demo's stand-in for opening the emailed link).
  void confirmEmail(String email) => _unconfirmed.remove(normalizeEmail(email));

  /// The demo's stand-in for opening the **confirmation link** on the phone that
  /// signed up: the email is confirmed and the student is signed in.
  void simulateConfirmationLink(String email) {
    final key = normalizeEmail(email);
    final account = _accounts[key];
    if (account == null) {
      _links.add(AuthLinkEvent.linkFailed);
      return;
    }
    _unconfirmed.remove(key);
    _set(account);
    _links.add(AuthLinkEvent.emailConfirmed);
  }

  /// The demo's stand-in for opening the **password-reset link**: the student
  /// gets a session but is held in the reset state until a new password is set.
  void simulateRecoveryLink(String email) {
    final key = normalizeEmail(email);
    final account = _accounts[key];
    if (account == null) {
      _links.add(AuthLinkEvent.linkFailed);
      return;
    }
    _setRecovery(true);
    _set(account);
  }

  /// A link that cannot be used (expired, used twice, wrong phone).
  void simulateFailedLink() => _links.add(AuthLinkEvent.linkFailed);

  void _setRecovery(bool value) {
    if (_recovery == value) return;
    _recovery = value;
    _recoveryChanges.add(value);
  }

  @override
  Stream<AuthLinkEvent> linkEvents() => _links.stream;

  @override
  bool get inPasswordRecovery => _recovery;

  @override
  Stream<bool> passwordRecoveryChanges() => _recoveryChanges.stream;

  @override
  Future<Result<AuthOutcome>> signUp(SignUpData data) async {
    final issues = validateSignUp(
      data,
      catalog: _catalog,
      today: clock.today(),
    );
    if (issues.any((i) => i.field == SignUpField.email)) {
      return const Ok(AuthRefused(AuthRefusal.invalidEmail));
    }
    if (issues.any((i) => i.field == SignUpField.password)) {
      return const Ok(AuthRefused(AuthRefusal.weakPassword));
    }
    if (issues.isNotEmpty) {
      return const Ok(AuthRefused(AuthRefusal.invalidData));
    }
    final email = normalizeEmail(data.email);
    if (_accounts.containsKey(email) || _withoutProfile.containsKey(email)) {
      // Like the real server: with "confirm email" on, an existing address gets
      // the same answer as a new one (nothing reveals the account); with it off
      // (development), the clear message.
      return requireEmailConfirmation
          ? Ok(NeedsEmailConfirmation(email))
          : const Ok(AuthRefused(AuthRefusal.emailTaken));
    }
    final account = StudentAccount(
      id: 'demo-account-${++_serialBox[0]}',
      email: email,
      firstName: data.firstName.trim(),
      secondName: data.secondName.trim(),
      lastName: data.lastName.trim(),
      dateOfBirth: data.dateOfBirth!,
      study: data.study,
    );
    _accounts[email] = account;
    _passwords[email] = data.password;
    if (requireEmailConfirmation) {
      _unconfirmed.add(email);
      return Ok(NeedsEmailConfirmation(email));
    }
    _set(account);
    return Ok(SignedIn(account));
  }

  @override
  Future<Result<AuthOutcome>> signIn({
    required String email,
    required String password,
  }) async {
    final key = normalizeEmail(email);
    final bare = _withoutProfile[key];
    if (bare != null && bare == password) {
      _pendingOnboarding = key;
      return Ok(NeedsStudentProfile(key));
    }
    final account = _accounts[key];
    if (account == null || _passwords[key] != password) {
      return const Ok(AuthRefused(AuthRefusal.invalidCredentials));
    }
    if (_unconfirmed.contains(key)) {
      return const Ok(AuthRefused(AuthRefusal.emailNotConfirmed));
    }
    _set(account);
    return Ok(SignedIn(account));
  }

  @override
  Future<Result<AuthOutcome>> completeStudentProfile(SignUpData data) async {
    final key = _pendingOnboarding;
    if (key == null) return const Err(UnexpectedFailure('not signed in'));
    final issues = validateSignUp(
      data,
      catalog: _catalog,
      today: clock.today(),
      includeAccount: false,
    );
    if (issues.isNotEmpty) {
      return const Ok(AuthRefused(AuthRefusal.invalidData));
    }
    final account = StudentAccount(
      id: 'demo-account-${++_serialBox[0]}',
      email: key,
      firstName: data.firstName.trim(),
      secondName: data.secondName.trim(),
      lastName: data.lastName.trim(),
      dateOfBirth: data.dateOfBirth!,
      study: data.study,
    );
    _passwords[key] = _withoutProfile.remove(key)!;
    _accounts[key] = account;
    _pendingOnboarding = null;
    _set(account);
    return Ok(SignedIn(account));
  }

  @override
  Future<Result<bool>> signOut() async {
    _pendingOnboarding = null;
    _setRecovery(false);
    _set(null);
    return const Ok(true);
  }

  @override
  Future<Result<bool>> sendPasswordReset(String email) async {
    resetRequests.add(normalizeEmail(email));
    return const Ok(true);
  }

  @override
  Future<Result<AuthRefusal?>> updatePassword(String newPassword) async {
    final account = _current;
    if (account == null) return const Err(UnexpectedFailure('not signed in'));
    if (!isStrongPassword(newPassword)) {
      return const Ok(AuthRefusal.weakPassword);
    }
    _passwords[normalizeEmail(account.email)] = newPassword;
    _setRecovery(false);
    return const Ok(null);
  }

  @override
  Future<Result<AuthRefusal?>> resendConfirmation(String email) async {
    resendCount++;
    return const Ok(null);
  }

  @override
  Future<Result<AuthRefusal?>> deleteAccount({required String password}) async {
    final account = _current;
    if (account == null) return const Err(UnexpectedFailure('not signed in'));
    final key = normalizeEmail(account.email);
    if (_passwords[key] != password) {
      return const Ok(AuthRefusal.invalidCredentials);
    }
    _accounts.remove(key);
    _passwords.remove(key);
    _unconfirmed.remove(key);
    _setRecovery(false);
    _set(null);
    return const Ok(null);
  }

  @override
  Future<Result<StudentAccount>> updateStudy(StudentPreferences study) async {
    final account = _current;
    if (account == null) return const Err(UnexpectedFailure());
    final updated = account.withStudy(study);
    _accounts[normalizeEmail(account.email)] = updated;
    _set(updated);
    return Ok(updated);
  }
}
