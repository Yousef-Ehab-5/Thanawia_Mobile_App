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
  const SignInState({this.submitting = false, this.message, this.info});

  final bool submitting;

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
    this.email = '',
    this.password = '',
    this.study = const StudentPreferences(),
    this.issues = const {},
    this.submitting = false,
    this.message,
    this.confirmEmail,
  });

  final String firstName;
  final String secondName;
  final String lastName;
  final CalendarDate? dateOfBirth;
  final String email;
  final String password;
  final StudentPreferences study;

  /// Problems by field, shown under the fields after a send.
  final Map<SignUpField, String> issues;
  final bool submitting;
  final String? message;

  /// Set when the account was created but the email must be confirmed first.
  final String? confirmEmail;

  SignUpState copyWith({
    String? firstName,
    String? secondName,
    String? lastName,
    CalendarDate? dateOfBirth,
    String? email,
    String? password,
    StudentPreferences? study,
    Map<SignUpField, String>? issues,
    bool? submitting,
    String? message,
    bool clearMessage = false,
    String? confirmEmail,
  }) => SignUpState(
    firstName: firstName ?? this.firstName,
    secondName: secondName ?? this.secondName,
    lastName: lastName ?? this.lastName,
    dateOfBirth: dateOfBirth ?? this.dateOfBirth,
    email: email ?? this.email,
    password: password ?? this.password,
    study: study ?? this.study,
    issues: issues ?? this.issues,
    submitting: submitting ?? this.submitting,
    message: clearMessage ? null : (message ?? this.message),
    confirmEmail: confirmEmail ?? this.confirmEmail,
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
  @override
  SignUpState build() => const SignUpState();

  StudyCatalog get _catalog => ref.read(studyCatalogProvider);

  void setText({
    String? firstName,
    String? secondName,
    String? lastName,
    String? email,
    String? password,
  }) {
    state = state.copyWith(
      firstName: firstName,
      secondName: secondName,
      lastName: lastName,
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

  Future<void> submit() async {
    if (state.submitting) return;
    final data = SignUpData(
      firstName: state.firstName,
      secondName: state.secondName,
      lastName: state.lastName,
      dateOfBirth: state.dateOfBirth,
      email: state.email,
      password: state.password,
      study: state.study,
    );
    final issues = validateSignUp(
      data,
      catalog: _catalog,
      today: ref.read(clockProvider).today(),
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
    final result = await ref.read(authRepositoryProvider).signUp(data);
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
