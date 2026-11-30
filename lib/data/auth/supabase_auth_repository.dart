import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/auth/account_rules.dart';
import 'package:thanawia/data/auth/auth_links.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/auth/captcha.dart';
import 'package:thanawia/data/auth/secure_auth_storage.dart' show SecretStore;
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// The real [AuthRepository], on Supabase: the sign-in system keeps the email
/// and the (hashed) password, and the student's profile is a row in the
/// `student_profiles` table, protected by Row Level Security so a student can
/// reach only their own row (see `supabase/migrations`).
///
/// The profile row is created **by the database** when the account is created,
/// from the details sent with the sign-up, so there is never an account without a
/// valid profile. Every refusal the server can give is mapped to an
/// [AuthRefusal]; offline and unexpected problems come back as [Err].
final class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(
    this._client, {
    this._captcha = const NoCaptcha(),
    SecretStore? profileStore,
    // A named parameter cannot be private, so it cannot initialize the field.
    // ignore: prefer_initializing_formals
  }) : _profileStore = profileStore {
    _stateSubscription = _client.auth.onAuthStateChange.listen(
      (state) {
        switch (state.event) {
          case AuthChangeEvent.signedOut:
            // A session that ended (expired, revoked, signed out elsewhere)
            // signs the student out here too.
            _setRecovery(false);
            _set(null);
          case AuthChangeEvent.passwordRecovery:
            // The student opened the reset link: hold the app on the
            // new-password screen until they choose one.
            _setRecovery(true);
          case AuthChangeEvent.signedIn:
            // A session that began outside sign-in or sign-up here (for example
            // by opening the email confirmation link): load its profile.
            final user = state.session?.user;
            if (user != null && _current == null && _busy == 0) {
              unawaited(_adopt(user));
            }
          case _:
            break;
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        // Errors of links that could not be exchanged arrive on this stream.
        if (isLinkFailure(error) && !_links.isClosed) {
          _links.add(AuthLinkEvent.linkFailed);
        }
      },
    );
  }

  final SupabaseClient _client;
  final CaptchaProvider _captcha;

  /// Where the last profile read is kept (the platform's secure store), so a
  /// student with a saved session opens the app signed in even offline, and
  /// without waiting for the network. `null` keeps nothing (tests).
  final SecretStore? _profileStore;
  static const String _profileKey = 'thanawia.profile.v1';

  /// The underlying client, for the integration tests that hand it an email's
  /// app link the way the operating system would.
  @visibleForTesting
  SupabaseClient get debugClient => _client;
  late final StreamSubscription<AuthState> _stateSubscription;
  final StreamController<StudentAccount?> _changes =
      StreamController<StudentAccount?>.broadcast();
  StudentAccount? _current;

  /// How many sign-ins or sign-ups of this repository are in progress, so the
  /// session event they cause is not handled twice.
  int _busy = 0;

  final StreamController<AuthLinkEvent> _links =
      StreamController<AuthLinkEvent>.broadcast();
  final StreamController<bool> _recoveryChanges =
      StreamController<bool>.broadcast();
  bool _recovery = false;

  void _setRecovery(bool value) {
    if (_recovery == value) return;
    _recovery = value;
    if (!_recoveryChanges.isClosed) _recoveryChanges.add(value);
  }

  @override
  Stream<AuthLinkEvent> linkEvents() => _links.stream;

  @override
  bool get inPasswordRecovery => _recovery;

  @override
  Stream<bool> passwordRecoveryChanges() => _recoveryChanges.stream;

  /// Restores the session saved on the device, if any, before the first screen
  /// is shown. A session whose profile cannot be read leaves the student signed
  /// out of the app (the saved session is not deleted).
  Future<void> restore() async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    // The profile saved on this phone for this account opens the app at once,
    // online or not (found on the emulator: an offline start showed the
    // sign-in screen although the session was valid); the server's copy
    // replaces it in the background.
    final saved = await _savedProfile(user.id, user.email ?? '');
    if (saved != null) {
      _current = saved;
      unawaited(_refreshProfile(user));
      return;
    }
    try {
      _current = await _loadProfile(user.id, user.email ?? '');
    } on Object {
      _current = null;
    }
  }

  /// Reads the server's profile after an offline-capable start. A profile that
  /// no longer exists (the account was deleted elsewhere) signs the student
  /// out here; a network problem keeps the saved copy.
  Future<void> _refreshProfile(User user) async {
    try {
      final fresh = await _loadProfile(user.id, user.email ?? '');
      if (_current?.id == user.id) _set(fresh);
    } on _NoStudentProfile {
      // The profile is gone with its account, or is no longer an active
      // student profile: the app no longer opens as signed in.
      if (_current?.id == user.id) {
        await _forgetProfile();
        _set(null);
      }
    } on Object {
      // Offline or unexpected: keep the saved profile until the next start.
    }
  }

  Future<StudentAccount?> _savedProfile(String id, String email) async {
    final store = _profileStore;
    if (store == null) return null;
    try {
      final raw = await store.read(_profileKey);
      if (raw == null) return null;
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      if (saved['id'] != id) return null;
      return _accountFromRow(saved['row'] as Map<String, dynamic>, id, email);
    } on Object {
      return null;
    }
  }

  Future<void> _rememberProfile(String id, Map<String, dynamic> row) async {
    try {
      await _profileStore?.write(
        _profileKey,
        jsonEncode({'id': id, 'row': row}),
      );
    } on Object {
      // Keeping a copy is a convenience; the server stays the source of truth.
    }
  }

  Future<void> _forgetProfile() async {
    try {
      await _profileStore?.delete(_profileKey);
    } on Object {
      // Nothing more to do.
    }
  }

  Future<void> _adopt(User user) async {
    try {
      _set(await _loadProfile(user.id, user.email ?? ''));
      // Opening the confirmation link signs the student in; a reset link does
      // not count as a confirmation.
      if (!_recovery && !_links.isClosed) {
        _links.add(AuthLinkEvent.emailConfirmed);
      }
    } on Object {
      // The profile could not be read: the student stays signed out of the app.
    }
  }

  /// Loads the profile of a student who just got a session. An account with no
  /// active student profile keeps its session but is not signed in to the app:
  /// it is offered "Complete your student profile" ([NeedsStudentProfile]).
  /// Any other problem drops the session again, so the app never holds a
  /// session it cannot explain (the student simply signs in again).
  Future<Result<AuthOutcome>> _finish(String id, String email) async {
    try {
      final account = await _loadProfile(id, email);
      _set(account);
      return Ok(SignedIn(account));
    } on _NoStudentProfile {
      return Ok(NeedsStudentProfile(email));
    } on Object catch (e) {
      try {
        await _client.auth.signOut();
      } on Object {
        // Nothing more can be done offline.
      }
      return Err(_infrastructure(e));
    }
  }

  /// Stops listening (tests and hot restarts).
  Future<void> dispose() async {
    await _stateSubscription.cancel();
    await _changes.close();
    await _links.close();
    await _recoveryChanges.close();
  }

  @override
  StudentAccount? get current => _current;

  @override
  Stream<StudentAccount?> changes() => _changes.stream;

  void _set(StudentAccount? account) {
    _current = account;
    // Signed out, deleted or expired: the saved profile goes with the session.
    if (account == null) unawaited(_forgetProfile());
    if (!_changes.isClosed) _changes.add(account);
  }

  @override
  Future<Result<AuthOutcome>> signUp(SignUpData data) async {
    final study = data.study;
    final system = study.systemChoice;
    final born = data.dateOfBirth;
    if (system is! DecidedSystem ||
        born == null ||
        study.areaId == null ||
        study.gradeId == null) {
      return const Ok(AuthRefused(AuthRefusal.invalidData));
    }
    final whatsapp = normalizePhone(data.whatsappNumber);
    if (whatsapp == null) return const Ok(AuthRefused(AuthRefusal.invalidData));
    final email = normalizeEmail(data.email);
    final captchaToken = await _captcha.solve(CaptchaAction.signUp);
    if (_captcha.enabled && captchaToken == null) {
      return const Ok(AuthRefused(AuthRefusal.captchaFailed));
    }
    _busy++;
    try {
      final response = await _client.auth.signUp(
        email: email,
        password: data.password,
        emailRedirectTo: authRedirectUrl,
        captchaToken: captchaToken,
        // Only the person's own details: the server writes the account and
        // student profiles from them, then clears this metadata. It is never
        // used to decide what the account may do (roles come only from
        // invitations).
        data: {
          'account_kind': 'student',
          'whatsapp_number': whatsapp,
          'first_name': data.firstName.trim(),
          'second_name': data.secondName.trim(),
          'last_name': data.lastName.trim(),
          'date_of_birth': _dateText(born),
          'area_id': study.areaId!.value,
          'system_id': system.id.value,
          'grade_id': study.gradeId!.value,
          'track_id': study.trackId?.value ?? '',
        },
      );
      final user = response.user;
      if (response.session == null || user == null) {
        // With "Confirm email" on, the server answers an existing address with
        // a user that has no identities, which looks like a new sign-up. The app
        // gives both the same neutral screen ("if this email can be used, we
        // sent it a message"), so the answer never tells whether an account
        // exists (email-enumeration protection).
        return Ok(NeedsEmailConfirmation(email));
      }
      return await _finish(user.id, email);
    } on AuthException catch (e) {
      return _fromAuthException(e);
    } on Object catch (e) {
      return Err(_infrastructure(e));
    } finally {
      _busy--;
    }
  }

  @override
  Future<Result<AuthOutcome>> signIn({
    required String email,
    required String password,
  }) async {
    final key = normalizeEmail(email);
    final captchaToken = await _captcha.solve(CaptchaAction.signIn);
    if (_captcha.enabled && captchaToken == null) {
      return const Ok(AuthRefused(AuthRefusal.captchaFailed));
    }
    _busy++;
    try {
      final response = await _client.auth.signInWithPassword(
        email: key,
        password: password,
        captchaToken: captchaToken,
      );
      final user = response.user;
      if (user == null) {
        return const Ok(AuthRefused(AuthRefusal.invalidCredentials));
      }
      return await _finish(user.id, key);
    } on AuthException catch (e) {
      return _fromAuthException(e);
    } on Object catch (e) {
      return Err(_infrastructure(e));
    } finally {
      _busy--;
    }
  }

  @override
  Future<Result<AuthOutcome>> completeStudentProfile(SignUpData data) async {
    final user = _client.auth.currentUser;
    if (user == null) return const Err(UnexpectedFailure('not signed in'));
    final study = data.study;
    final system = study.systemChoice;
    final born = data.dateOfBirth;
    final whatsapp = normalizePhone(data.whatsappNumber);
    if (system is! DecidedSystem ||
        born == null ||
        whatsapp == null ||
        study.areaId == null ||
        study.gradeId == null) {
      return const Ok(AuthRefused(AuthRefusal.invalidData));
    }
    _busy++;
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        'complete_student_onboarding',
        params: {
          'p_first_name': data.firstName.trim(),
          'p_second_name': data.secondName.trim(),
          'p_last_name': data.lastName.trim(),
          'p_date_of_birth': _dateText(born),
          'p_whatsapp_number': whatsapp,
          'p_area_id': study.areaId!.value,
          'p_system_id': system.id.value,
          'p_grade_id': study.gradeId!.value,
          'p_track_id': study.trackId?.value,
        },
      );
      final outcome = answer['outcome'];
      // "already_student": another phone finished first; just load it.
      if (outcome != 'student' && answer['reason'] != 'already_student') {
        return const Ok(AuthRefused(AuthRefusal.invalidData));
      }
      return await _finish(user.id, normalizeEmail(user.email ?? ''));
    } on Object catch (e) {
      return Err(_infrastructure(e));
    } finally {
      _busy--;
    }
  }

  @override
  Future<Result<bool>> signOut() async {
    try {
      await _client.auth.signOut();
    } on Object catch (e) {
      // The client drops the session on this phone before it tells the
      // server; offline only the server call fails (found by a test: the app
      // would have said "couldn't sign out" while already signed out). Signed
      // out here is what the student asked for; the server forgets the
      // session when it expires.
      if (_client.auth.currentSession != null) return Err(_infrastructure(e));
    }
    _setRecovery(false);
    _set(null);
    return const Ok(true);
  }

  @override
  Future<Result<bool>> sendPasswordReset(String email) async {
    final captchaToken = await _captcha.solve(CaptchaAction.passwordReset);
    if (_captcha.enabled && captchaToken == null) {
      return const Err(UnexpectedFailure('captcha'));
    }
    try {
      await _client.auth.resetPasswordForEmail(
        normalizeEmail(email),
        redirectTo: authRedirectUrl,
        captchaToken: captchaToken,
      );
    } on AuthException catch (e) {
      // Rate limits are the only error worth telling; anything else would
      // reveal whether the address has an account.
      if (e.code == 'over_email_send_rate_limit' ||
          e.code == 'over_request_rate_limit') {
        return const Err(UnexpectedFailure('rate'));
      }
    } on Object catch (e) {
      return Err(_infrastructure(e));
    }
    return const Ok(true);
  }

  @override
  Future<Result<AuthRefusal?>> updatePassword(String newPassword) async {
    if (!isStrongPassword(newPassword)) {
      return const Ok(AuthRefusal.weakPassword);
    }
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
      _setRecovery(false);
      return const Ok(null);
    } on AuthException catch (e) {
      if (e is AuthRetryableFetchException) return const Err(OfflineFailure());
      return switch (e.code) {
        'weak_password' => const Ok(AuthRefusal.weakPassword),
        'same_password' => const Ok(AuthRefusal.samePassword),
        'over_request_rate_limit' => const Ok(AuthRefusal.tooManyAttempts),
        _ => Err(UnexpectedFailure(e.code ?? 'update_password')),
      };
    } on Object catch (e) {
      return Err(_infrastructure(e));
    }
  }

  @override
  Future<Result<AuthRefusal?>> resendConfirmation(String email) async {
    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: normalizeEmail(email),
        emailRedirectTo: authRedirectUrl,
      );
      return const Ok(null);
    } on AuthException catch (e) {
      if (e is AuthRetryableFetchException) return const Err(OfflineFailure());
      // Only a rate limit is worth telling; anything else would reveal whether
      // the address has an account.
      if (e.code == 'over_email_send_rate_limit' ||
          e.code == 'over_request_rate_limit') {
        return const Ok(AuthRefusal.tooManyAttempts);
      }
      return const Ok(null);
    } on Object catch (e) {
      return Err(_infrastructure(e));
    }
  }

  @override
  Future<Result<AuthRefusal?>> deleteAccount({required String password}) async {
    final account = _current;
    if (account == null) return const Err(UnexpectedFailure('not signed in'));
    _busy++;
    try {
      // Re-check the password: this also creates a fresh session, which the
      // server function requires (it refuses a session older than 5 minutes).
      await _client.auth.signInWithPassword(
        email: normalizeEmail(account.email),
        password: password,
      );
      await _client.rpc<void>('delete_my_account');
    } on AuthException catch (e) {
      if (e is AuthRetryableFetchException) return const Err(OfflineFailure());
      if (e.code == 'invalid_credentials' ||
          e.message.toLowerCase().contains('invalid login credentials')) {
        return const Ok(AuthRefusal.invalidCredentials);
      }
      if (e.code == 'over_request_rate_limit') {
        return const Ok(AuthRefusal.tooManyAttempts);
      }
      return Err(UnexpectedFailure(e.code ?? 'delete_account'));
    } on Object catch (e) {
      return Err(_infrastructure(e));
    } finally {
      _busy--;
    }
    // The account is gone on the server. End the session on this phone only (a
    // global sign-out would call the server about a user that no longer exists).
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } on Object {
      // Nothing more to do: the stored session is dropped below either way.
    }
    _setRecovery(false);
    _set(null);
    return const Ok(null);
  }

  @override
  Future<Result<StudentAccount>> updateStudy(StudentPreferences study) async {
    final account = _current;
    final system = study.systemChoice;
    if (account == null ||
        system is! DecidedSystem ||
        study.areaId == null ||
        study.gradeId == null) {
      return const Err(UnexpectedFailure('not signed in or incomplete'));
    }
    try {
      await _client
          .from('student_profiles')
          .update({
            'area_id': study.areaId!.value,
            'system_id': system.id.value,
            'grade_id': study.gradeId!.value,
            'track_id': study.trackId?.value,
          })
          .eq('id', account.id);
      final updated = await _loadProfile(account.id, account.email);
      _set(updated);
      return Ok(updated);
    } on Object catch (e) {
      return Err(_infrastructure(e));
    }
  }

  Future<StudentAccount> _loadProfile(String id, String email) async {
    final row = await _client
        .from('student_profiles')
        .select()
        .eq('id', id)
        .maybeSingle();
    // No profile, or one that is not an active student profile (kept for an
    // administrator's review, or retired): not a student in the app.
    if (row == null || (row['status'] ?? 'active') != 'active') {
      throw const _NoStudentProfile();
    }
    final account = _accountFromRow(row, id, email);
    await _rememberProfile(id, row);
    return account;
  }

  StudentAccount _accountFromRow(
    Map<String, dynamic> row,
    String id,
    String email,
  ) {
    final trackId = row['track_id'] as String?;
    return StudentAccount(
      id: id,
      email: email,
      firstName: row['first_name'] as String,
      secondName: row['second_name'] as String,
      lastName: row['last_name'] as String,
      dateOfBirth: CalendarDate.fromDateTime(
        DateTime.parse(row['date_of_birth'] as String),
      ),
      study: StudentPreferences(
        areaId: AreaId(row['area_id'] as String),
        gradeId: GradeId(row['grade_id'] as String),
        systemChoice: DecidedSystem(
          EducationSystemId(row['system_id'] as String),
        ),
        trackId: trackId == null ? null : AcademicTrackId(trackId),
      ),
    );
  }

  String _dateText(CalendarDate d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Result<AuthOutcome> _fromAuthException(AuthException e) {
    final code = e.code ?? '';
    final message = e.message.toLowerCase();
    if (e is AuthRetryableFetchException) return const Err(OfflineFailure());
    if (code == 'user_already_exists' || code == 'email_exists') {
      return const Ok(AuthRefused(AuthRefusal.emailTaken));
    }
    if (code == 'weak_password') {
      return const Ok(AuthRefused(AuthRefusal.weakPassword));
    }
    if (code == 'captcha_failed') {
      return const Ok(AuthRefused(AuthRefusal.captchaFailed));
    }
    if (code == 'invalid_credentials' ||
        message.contains('invalid login credentials')) {
      return const Ok(AuthRefused(AuthRefusal.invalidCredentials));
    }
    if (code == 'email_not_confirmed') {
      return const Ok(AuthRefused(AuthRefusal.emailNotConfirmed));
    }
    if (code == 'over_request_rate_limit' ||
        code == 'over_email_send_rate_limit') {
      return const Ok(AuthRefused(AuthRefusal.tooManyAttempts));
    }
    if (code == 'email_address_invalid' || code == 'validation_failed') {
      return const Ok(AuthRefused(AuthRefusal.invalidEmail));
    }
    // The database refused the profile details (a trigger or constraint).
    if (message.contains('database error')) {
      return const Ok(AuthRefused(AuthRefusal.invalidData));
    }
    return Err(UnexpectedFailure(code));
  }

  Failure _infrastructure(Object error) {
    final text = error.toString();
    if (text.contains('SocketException') ||
        text.contains('Failed host lookup') ||
        text.contains('ClientException')) {
      return const OfflineFailure();
    }
    return UnexpectedFailure(error.runtimeType.toString());
  }
}

/// Whether [error] (from the sign-in service's event stream) means an email
/// link could not be used: an exchange that failed (wrong phone, no verifier,
/// used or expired code) or a link that carried an error. Network and refresh
/// problems are not link failures.
bool isLinkFailure(Object error) {
  if (error is AuthPKCEGrantCodeExchangeError) return true;
  if (error is AuthRetryableFetchException) return false;
  if (error is AuthException) {
    const codes = {
      'access_denied',
      'otp_expired',
      'flow_state_not_found',
      'flow_state_expired',
      'bad_code_verifier',
      'validation_failed',
    };
    if (codes.contains(error.code) || codes.contains(error.statusCode)) {
      return true;
    }
    // Some failures carry no code, only text (seen on a real device: opening a
    // link on a phone that did not ask for it gives "Code verifier could not
    // be found in local storage.").
    final message = error.message.toLowerCase();
    return message.contains('code verifier') ||
        message.contains('invalid flow state') ||
        message.contains('flow state') ||
        message.contains('link is invalid') ||
        message.contains('has expired') ||
        message.contains('error in url');
  }
  return false;
}

/// The account has no active student profile.
final class _NoStudentProfile implements Exception {
  const _NoStudentProfile();
}
