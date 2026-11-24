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
  }) : _catalog = catalog ?? bundledStudyCatalog,
       _current = signedIn {
    if (signedIn != null) {
      _passwords[normalizeEmail(signedIn.email)] = 'password1';
      _accounts[normalizeEmail(signedIn.email)] = signedIn;
    }
  }

  /// Gives "today" for the date-of-birth rule.
  final Clock clock;
  final StudyCatalog _catalog;
  final Map<String, StudentAccount> _accounts = {};
  final Map<String, String> _passwords = {};
  final StreamController<StudentAccount?> _changes =
      StreamController<StudentAccount?>.broadcast();
  StudentAccount? _current;
  int _serial = 0;

  /// Whether new accounts must "confirm their email" first (to show that flow).
  bool requireEmailConfirmation = false;
  final Set<String> _unconfirmed = {};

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
    if (_accounts.containsKey(email)) {
      return const Ok(AuthRefused(AuthRefusal.emailTaken));
    }
    final account = StudentAccount(
      id: 'demo-account-${++_serial}',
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
  Future<Result<bool>> signOut() async {
    _set(null);
    return const Ok(true);
  }

  @override
  Future<Result<bool>> sendPasswordReset(String email) async => const Ok(true);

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
