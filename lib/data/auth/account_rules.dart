import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';

// Pure rules for creating an account. The server checks the same things again
// (database constraints): the app checks first only to give quick, clear
// messages.

/// A field of the sign-up form.
enum SignUpField {
  firstName,
  secondName,
  lastName,
  dateOfBirth,
  whatsapp,
  email,
  password,
  area,
  system,
  grade,
  track,
}

/// What is wrong with a field.
enum SignUpIssueKind { required, invalid, tooLong, weak, outOfRange }

/// One problem with the form.
final class SignUpIssue {
  const SignUpIssue(this.field, this.kind);

  final SignUpField field;
  final SignUpIssueKind kind;

  @override
  bool operator ==(Object other) =>
      other is SignUpIssue && other.field == field && other.kind == kind;

  @override
  int get hashCode => Object.hash(field, kind);

  @override
  String toString() => 'SignUpIssue($field, $kind)';
}

/// The youngest and oldest age a student can be to sign up.
const int minStudentAge = 10;
const int maxStudentAge = 30;
const int maxNameLength = 40;
const int minPasswordLength = 8;

final RegExp _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

/// An email in the form the server stores: trimmed and lower case.
String normalizeEmail(String raw) => raw.trim().toLowerCase();

/// Whether [raw] looks like an email address.
bool isValidEmail(String raw) {
  final email = normalizeEmail(raw);
  return email.length <= 254 && _email.hasMatch(email);
}

/// [raw] as an international number (`+201012345678`), the form the server
/// stores, or `null` when it is not a phone number. Egyptian numbers may be
/// typed the local way (`010 1234 5678`); spaces, dashes, dots and brackets are
/// ignored. The server applies the same rule (`normalize_phone`).
String? normalizePhone(String raw) {
  final v = raw.replaceAll(RegExp(r'[\s().-]'), '');
  final String e164;
  if (RegExp(r'^01[0-9]{9}$').hasMatch(v)) {
    e164 = '+20${v.substring(1)}';
  } else if (RegExp(r'^00[1-9]').hasMatch(v)) {
    e164 = '+${v.substring(2)}';
  } else if (RegExp(r'^20[0-9]{10}$').hasMatch(v)) {
    e164 = '+$v';
  } else {
    e164 = v;
  }
  return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(e164) ? e164 : null;
}

/// Whether [password] is at least 8 characters with a letter and a digit.
bool isStrongPassword(String password) =>
    password.length >= minPasswordLength &&
    RegExp(r'\p{L}', unicode: true).hasMatch(password) &&
    RegExp(r'\d').hasMatch(password);

/// The whole years between [born] and [today].
int ageOn(CalendarDate born, CalendarDate today) {
  var age = today.year - born.year;
  final hadBirthday =
      today.month > born.month ||
      (today.month == born.month && today.day >= born.day);
  if (!hadBirthday) age--;
  return age;
}

/// What is wrong with [data]; empty when the account can be created. Study
/// details follow the same catalog as onboarding: a track is required exactly
/// when the system and grade have tracks.
///
/// With [includeAccount] false (completing the student profile of an account
/// that already exists) the email and password are not checked.
List<SignUpIssue> validateSignUp(
  SignUpData data, {
  required StudyCatalog catalog,
  required CalendarDate today,
  bool includeAccount = true,
}) {
  final issues = <SignUpIssue>[];

  void name(String value, SignUpField field) {
    final text = value.trim();
    if (text.isEmpty) {
      issues.add(SignUpIssue(field, SignUpIssueKind.required));
    } else if (text.length < 2) {
      issues.add(SignUpIssue(field, SignUpIssueKind.invalid));
    } else if (text.length > maxNameLength) {
      issues.add(SignUpIssue(field, SignUpIssueKind.tooLong));
    }
  }

  name(data.firstName, SignUpField.firstName);
  name(data.secondName, SignUpField.secondName);
  name(data.lastName, SignUpField.lastName);

  final born = data.dateOfBirth;
  if (born == null) {
    issues.add(
      const SignUpIssue(SignUpField.dateOfBirth, SignUpIssueKind.required),
    );
  } else {
    final age = ageOn(born, today);
    if (born.isAfter(today) || age < minStudentAge || age > maxStudentAge) {
      issues.add(
        const SignUpIssue(SignUpField.dateOfBirth, SignUpIssueKind.outOfRange),
      );
    }
  }

  if (data.whatsappNumber.trim().isEmpty) {
    issues.add(
      const SignUpIssue(SignUpField.whatsapp, SignUpIssueKind.required),
    );
  } else if (normalizePhone(data.whatsappNumber) == null) {
    issues.add(
      const SignUpIssue(SignUpField.whatsapp, SignUpIssueKind.invalid),
    );
  }

  if (!includeAccount) {
    // The account exists already: only the student's own details follow.
  } else if (data.email.trim().isEmpty) {
    issues.add(const SignUpIssue(SignUpField.email, SignUpIssueKind.required));
  } else if (!isValidEmail(data.email)) {
    issues.add(const SignUpIssue(SignUpField.email, SignUpIssueKind.invalid));
  }

  if (!includeAccount) {
    // As above.
  } else if (data.password.isEmpty) {
    issues.add(
      const SignUpIssue(SignUpField.password, SignUpIssueKind.required),
    );
  } else if (!isStrongPassword(data.password)) {
    issues.add(const SignUpIssue(SignUpField.password, SignUpIssueKind.weak));
  }

  final study = data.study;
  final areaId = study.areaId;
  if (areaId == null) {
    issues.add(const SignUpIssue(SignUpField.area, SignUpIssueKind.required));
  } else if (catalog.area(areaId) == null) {
    issues.add(const SignUpIssue(SignUpField.area, SignUpIssueKind.invalid));
  }

  final choice = study.systemChoice;
  EducationSystemId? systemId;
  if (choice == null) {
    issues.add(const SignUpIssue(SignUpField.system, SignUpIssueKind.required));
  } else if (choice is DecidedSystem && catalog.system(choice.id) != null) {
    systemId = choice.id;
  } else {
    issues.add(const SignUpIssue(SignUpField.system, SignUpIssueKind.invalid));
  }

  final gradeId = study.gradeId;
  if (gradeId == null) {
    issues.add(const SignUpIssue(SignUpField.grade, SignUpIssueKind.required));
  } else if (catalog.grade(gradeId) == null) {
    issues.add(const SignUpIssue(SignUpField.grade, SignUpIssueKind.invalid));
  }

  if (systemId != null && gradeId != null && catalog.grade(gradeId) != null) {
    final options = catalog.tracksFor(systemId, gradeId);
    final track = study.trackId;
    if (options.isEmpty) {
      if (track != null) {
        issues.add(
          const SignUpIssue(SignUpField.track, SignUpIssueKind.invalid),
        );
      }
    } else if (track == null) {
      issues.add(
        const SignUpIssue(SignUpField.track, SignUpIssueKind.required),
      );
    } else if (!options.any((t) => t.id == track)) {
      issues.add(const SignUpIssue(SignUpField.track, SignUpIssueKind.invalid));
    }
  }
  return issues;
}
