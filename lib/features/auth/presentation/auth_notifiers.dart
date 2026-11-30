import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/auth/account_rules.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

// ---------------------------------------------------------------------------
// Words for the outcomes. They live here, with the ViewModels, so the screens
// only show them.
// ---------------------------------------------------------------------------

String _refusalText(AuthRefusal r) => switch (r) {
  AuthRefusal.invalidCredentials => 'Wrong email or password.',
  AuthRefusal.emailTaken =>
    'An account with this email already exists. Try signing in.',
  AuthRefusal.weakPassword =>
    'Use at least 8 characters with a letter and a number.',
  AuthRefusal.samePassword => 'Choose a password you have not used before.',
  AuthRefusal.captchaFailed =>
    'Please complete the security check and try again.',
  AuthRefusal.invalidEmail => 'Enter a valid email address.',
  AuthRefusal.emailNotConfirmed =>
    'Please confirm your email first: open the link we sent you, then sign '
        'in.',
  AuthRefusal.tooManyAttempts =>
    'Too many attempts. Please wait a minute and try again.',
  AuthRefusal.invalidData =>
    'Some details were not accepted. Please check them and try again.',
};

String _failureText(Failure f) => f is OfflineFailure
    ? 'You\'re offline. Check your connection and try again.'
    : 'Something went wrong on our side. Please try again.';

/// The text of one sign-up problem.
String signUpIssueText(SignUpIssue issue) => switch ((
  issue.field,
  issue.kind,
)) {
  (SignUpField.firstName, SignUpIssueKind.required) => 'Enter your first name.',
  (SignUpField.secondName, SignUpIssueKind.required) =>
    'Enter your second name.',
  (SignUpField.lastName, SignUpIssueKind.required) => 'Enter your last name.',
  (
    SignUpField.firstName || SignUpField.secondName || SignUpField.lastName,
    SignUpIssueKind.tooLong,
  ) =>
    'That name is too long (40 characters at most).',
  (
    SignUpField.firstName || SignUpField.secondName || SignUpField.lastName,
    _,
  ) =>
    'Enter at least 2 letters.',
  (SignUpField.dateOfBirth, SignUpIssueKind.required) =>
    'Choose your date of birth.',
  (SignUpField.dateOfBirth, _) =>
    'The student must be between $minStudentAge and $maxStudentAge years old.',
  (SignUpField.whatsapp, SignUpIssueKind.required) =>
    'Enter your WhatsApp number.',
  (SignUpField.whatsapp, _) =>
    'Enter a mobile number, for example 010 1234 5678.',
  (SignUpField.email, SignUpIssueKind.required) => 'Enter your email address.',
  (SignUpField.email, _) => 'Enter a valid email address.',
  (SignUpField.password, SignUpIssueKind.required) => 'Choose a password.',
  (SignUpField.password, _) =>
    'Use at least 8 characters with a letter and a number.',
  (SignUpField.area, _) => 'Choose the area where you live.',
  (SignUpField.system, _) => 'Choose your education system.',
  (SignUpField.grade, _) => 'Choose your grade.',
  (SignUpField.track, _) => 'Choose your branch.',
};

// ---------------------------------------------------------------------------
// Sign in
// ---------------------------------------------------------------------------

/// The sign-in screen's state.
final class SignInState {
  const SignInState({
    this.submitting = false,
    this.message,
    this.info,
    this.needsStudentProfile = false,
  });

  final bool submitting;

  /// The account signed in but has no student profile yet: the screen opens
  /// "Complete your student profile".
  final bool needsStudentProfile;

  /// An error to show above the button.
  final String? message;

  /// A neutral note (for example, after asking for a reset link).
  final String? info;
}

final signInProvider =
    NotifierProvider.autoDispose<SignInNotifier, SignInState>(
      SignInNotifier.new,
    );

class SignInNotifier extends Notifier<SignInState> {
  @override
  SignInState build() => const SignInState();

  Future<void> signIn({required String email, required String password}) async {
    if (state.submitting) return;
    if (!isValidEmail(email) || password.isEmpty) {
      state = const SignInState(message: 'Enter your email and your password.');
      return;
    }
    state = const SignInState(submitting: true);
    final result = await ref
        .read(authRepositoryProvider)
        .signIn(email: email, password: password);
    if (!ref.mounted) return;
    switch (result) {
      case Err(:final failure):
        state = SignInState(message: _failureText(failure));
      case Ok(value: AuthRefused(:final reason)):
        state = SignInState(message: _refusalText(reason));
      case Ok(value: NeedsStudentProfile()):
        state = const SignInState(needsStudentProfile: true);
      case Ok():
        // Signed in: the router leads on to Home.
        state = const SignInState();
    }
  }

  Future<void> sendReset(String email) async {
    if (state.submitting) return;
    if (!isValidEmail(email)) {
      state = const SignInState(message: 'Enter a valid email address.');
      return;
    }
    state = const SignInState(submitting: true);
    final result = await ref
        .read(authRepositoryProvider)
        .sendPasswordReset(email);
    if (!ref.mounted) return;
    state = switch (result) {
      Ok() => SignInState(
        info:
            'If an account exists for ${normalizeEmail(email)}, we\'ve sent a '
            'link to choose a new password.',
      ),
      Err(:final failure) => SignInState(message: _failureText(failure)),
    };
  }

  void clear() => state = const SignInState();
}

// ---------------------------------------------------------------------------
// Create account
// ---------------------------------------------------------------------------

/// What the create-account form holds.
final class SignUpState {
  const SignUpState({
    this.firstName = '',
    this.secondName = '',
    this.lastName = '',
    this.dateOfBirth,
    this.whatsappNumber = '',
    this.email = '',
    this.password = '',
    this.study = const StudentPreferences(),
    this.issues = const {},
    this.submitting = false,
    this.message,
    this.confirmEmail,
    this.resending = false,
    this.canResend = true,
    this.resendMessage,
  });

  final String firstName;
  final String secondName;
  final String lastName;
  final CalendarDate? dateOfBirth;
  final String whatsappNumber;
  final String email;
  final String password;
  final StudentPreferences study;

  /// Problems by field, shown under the fields after a send.
  final Map<SignUpField, String> issues;
  final bool submitting;
  final String? message;

  /// Set when the email must be confirmed first. The screen then says, in the
  /// same neutral words for a new and for an existing address, that a message
  /// was sent **if** the address can be used (email-enumeration protection).
  final String? confirmEmail;

  /// A "send again" request is in progress.
  final bool resending;

  /// False for a minute after a message was sent again.
  final bool canResend;

  /// What the last "send again" did.
  final String? resendMessage;

  SignUpState copyWith({
    String? firstName,
    String? secondName,
    String? lastName,
    CalendarDate? dateOfBirth,
    String? whatsappNumber,
    String? email,
    String? password,
    StudentPreferences? study,
    Map<SignUpField, String>? issues,
    bool? submitting,
    String? message,
    bool clearMessage = false,
    String? confirmEmail,
    bool? resending,
    bool? canResend,
    String? resendMessage,
  }) => SignUpState(
    firstName: firstName ?? this.firstName,
    secondName: secondName ?? this.secondName,
    lastName: lastName ?? this.lastName,
    dateOfBirth: dateOfBirth ?? this.dateOfBirth,
    whatsappNumber: whatsappNumber ?? this.whatsappNumber,
    email: email ?? this.email,
    password: password ?? this.password,
    study: study ?? this.study,
    issues: issues ?? this.issues,
    submitting: submitting ?? this.submitting,
    message: clearMessage ? null : (message ?? this.message),
    confirmEmail: confirmEmail ?? this.confirmEmail,
    resending: resending ?? this.resending,
    canResend: canResend ?? this.canResend,
    resendMessage: resendMessage ?? this.resendMessage,
  );

  /// The branches the chosen system and grade offer (empty: no branch yet).
  List<AcademicTrack> tracks(StudyCatalog catalog) {
    final choice = study.systemChoice;
    final grade = study.gradeId;
    if (choice is! DecidedSystem || grade == null) return const [];
    return catalog.tracksFor(choice.id, grade);
  }
}

final signUpProvider =
    NotifierProvider.autoDispose<SignUpNotifier, SignUpState>(
      SignUpNotifier.new,
    );

/// The create-account form's ViewModel. It owns what the student chose, keeps
/// the branch consistent with the system and grade (a branch that no longer
/// fits is cleared), and sends the form through [AuthRepository].
class SignUpNotifier extends Notifier<SignUpState> {
  Timer? _cooldown;

  @override
  SignUpState build() {
    ref.onDispose(() => _cooldown?.cancel());
    return const SignUpState();
  }

  /// How long "send again" stays disabled after it was used.
  static const Duration resendCooldown = Duration(seconds: 60);

  /// Asks for the confirmation email again (once a minute at most).
  Future<void> resend() async {
    final email = state.confirmEmail;
    if (email == null || state.resending || !state.canResend) return;
    state = state.copyWith(resending: true);
    final result = await ref
        .read(authRepositoryProvider)
        .resendConfirmation(email);
    if (!ref.mounted) return;
    switch (result) {
      case Err(:final failure):
        state = state.copyWith(
          resending: false,
          resendMessage: _failureText(failure),
        );
      case Ok(value: final AuthRefusal refusal):
        state = state.copyWith(
          resending: false,
          resendMessage: _refusalText(refusal),
        );
      case Ok():
        state = state.copyWith(
          resending: false,
          canResend: false,
          resendMessage:
              'If this email can be used, we sent it another message.',
        );
        _cooldown?.cancel();
        _cooldown = Timer(resendCooldown, () {
          if (ref.mounted) state = state.copyWith(canResend: true);
        });
    }
  }

  StudyCatalog get _catalog => ref.read(studyCatalogProvider);

  void setText({
    String? firstName,
    String? secondName,
    String? lastName,
    String? whatsappNumber,
    String? email,
    String? password,
  }) {
    state = state.copyWith(
      firstName: firstName,
      secondName: secondName,
      lastName: lastName,
      whatsappNumber: whatsappNumber,
      email: email,
      password: password,
      clearMessage: true,
    );
  }

  void setDateOfBirth(CalendarDate date) =>
      state = state.copyWith(dateOfBirth: date, clearMessage: true);

  void setArea(AreaId id) => _study(
    StudentPreferences(
      areaId: id,
      gradeId: state.study.gradeId,
      systemChoice: state.study.systemChoice,
      trackId: state.study.trackId,
    ),
  );

  void setSystem(EducationSystemId id) => _study(
    StudentPreferences(
      areaId: state.study.areaId,
      gradeId: state.study.gradeId,
      systemChoice: DecidedSystem(id),
      // The branch depends on the system, so it is asked again.
      trackId: null,
    ),
  );

  void setGrade(GradeId id) => _study(
    StudentPreferences(
      areaId: state.study.areaId,
      gradeId: id,
      systemChoice: state.study.systemChoice,
      trackId: null,
    ),
  );

  void setTrack(AcademicTrackId id) => _study(
    StudentPreferences(
      areaId: state.study.areaId,
      gradeId: state.study.gradeId,
      systemChoice: state.study.systemChoice,
      trackId: id,
    ),
  );

  void _study(StudentPreferences study) {
    state = state.copyWith(study: study, clearMessage: true);
    // A branch that does not belong to the new choice is dropped.
    final options = state.tracks(_catalog);
    final track = state.study.trackId;
    if (track != null && !options.any((t) => t.id == track)) {
      state = state.copyWith(
        study: StudentPreferences(
          areaId: study.areaId,
          gradeId: study.gradeId,
          systemChoice: study.systemChoice,
        ),
      );
    }
  }

  /// Leaves "Complete your student profile" without completing it: the
  /// account's session ends, so nothing stays signed in half-way.
  Future<void> leave() async {
    await ref.read(authRepositoryProvider).signOut();
  }

  /// Sends the form: creates the account and the student profile, or, with
  /// [completeProfile], adds the student profile to the account that signed
  /// in without one (its email and password are not asked again).
  Future<void> submit({bool completeProfile = false}) async {
    if (state.submitting) return;
    final data = SignUpData(
      firstName: state.firstName,
      secondName: state.secondName,
      lastName: state.lastName,
      dateOfBirth: state.dateOfBirth,
      whatsappNumber: state.whatsappNumber,
      email: state.email,
      password: state.password,
      study: state.study,
    );
    final issues = validateSignUp(
      data,
      catalog: _catalog,
      today: ref.read(clockProvider).today(),
      includeAccount: !completeProfile,
    );
    if (issues.isNotEmpty) {
      state = state.copyWith(
        issues: {for (final i in issues) i.field: signUpIssueText(i)},
        message: 'Please fix the fields marked below.',
      );
      return;
    }
    state = state.copyWith(
      submitting: true,
      issues: const {},
      clearMessage: true,
    );
    final repository = ref.read(authRepositoryProvider);
    final result = completeProfile
        ? await repository.completeStudentProfile(data)
        : await repository.signUp(data);
    if (!ref.mounted) return;
    switch (result) {
      case Err(:final failure):
        state = state.copyWith(
          submitting: false,
          message: _failureText(failure),
        );
      case Ok(value: AuthRefused(:final reason)):
        state = state.copyWith(
          submitting: false,
          issues: switch (reason) {
            AuthRefusal.emailTaken || AuthRefusal.invalidEmail => {
              SignUpField.email: _refusalText(reason),
            },
            AuthRefusal.weakPassword => {
              SignUpField.password: _refusalText(reason),
            },
            _ => const {},
          },
          message: _refusalText(reason),
        );
      case Ok(value: NeedsEmailConfirmation(:final email)):
        state = state.copyWith(submitting: false, confirmEmail: email);
      case Ok():
        // Signed in: the router leads on to Home.
        state = state.copyWith(submitting: false);
    }
  }
}

// ---------------------------------------------------------------------------
// New password (after a reset link)
// ---------------------------------------------------------------------------

/// The new-password screen's state.
final class ResetPasswordState {
  const ResetPasswordState({this.submitting = false, this.message});

  final bool submitting;
  final String? message;
}

final resetPasswordProvider =
    NotifierProvider.autoDispose<ResetPasswordNotifier, ResetPasswordState>(
      ResetPasswordNotifier.new,
    );

/// Sets the new password after the student opened the reset link. While the
/// reset is pending the router shows only this screen; success ends the reset
/// and the router then leads on to Home.
class ResetPasswordNotifier extends Notifier<ResetPasswordState> {
  @override
  ResetPasswordState build() => const ResetPasswordState();

  Future<void> submit({
    required String password,
    required String confirmation,
  }) async {
    if (state.submitting) return;
    if (!isStrongPassword(password)) {
      state = ResetPasswordState(
        message: _refusalText(AuthRefusal.weakPassword),
      );
      return;
    }
    if (password != confirmation) {
      state = const ResetPasswordState(
        message: 'The two passwords are not the same.',
      );
      return;
    }
    state = const ResetPasswordState(submitting: true);
    final result = await ref
        .read(authRepositoryProvider)
        .updatePassword(password);
    if (!ref.mounted) return;
    switch (result) {
      case Err(:final failure):
        state = ResetPasswordState(message: _failureText(failure));
      case Ok(value: final AuthRefusal refusal):
        state = ResetPasswordState(message: _refusalText(refusal));
      case Ok():
        // Done: the reset ends and the router leads on.
        state = const ResetPasswordState();
    }
  }

  /// Leaves the reset without choosing a password: the session the link gave is
  /// ended, so the student is signed out.
  Future<void> cancel() async {
    await ref.read(authRepositoryProvider).signOut();
  }
}
