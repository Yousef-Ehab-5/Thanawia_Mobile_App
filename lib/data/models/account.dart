import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// The signed-in student's account: who they are and their study details. The
/// email and password belong to the sign-in system; the rest is the student's
/// profile row in the database.
final class StudentAccount with ValueEquality {
  const StudentAccount({
    required this.id,
    required this.email,
    required this.firstName,
    required this.secondName,
    required this.lastName,
    required this.dateOfBirth,
    required this.study,
  });

  /// The account's permanent ID (a UUID on the server).
  final String id;
  final String email;
  final String firstName;
  final String secondName;
  final String lastName;
  final CalendarDate dateOfBirth;

  /// Area, system, grade and track.
  final StudentPreferences study;

  /// "First Second Last".
  String get fullName => '$firstName $secondName $lastName';

  StudentAccount withStudy(StudentPreferences study) => StudentAccount(
    id: id,
    email: email,
    firstName: firstName,
    secondName: secondName,
    lastName: lastName,
    dateOfBirth: dateOfBirth,
    study: study,
  );

  @override
  List<Object?> get props => [
    id,
    email,
    firstName,
    secondName,
    lastName,
    dateOfBirth,
    study.areaId,
    study.gradeId,
    study.systemChoice,
    study.trackId,
  ];
}

/// What the student types to create an account.
final class SignUpData with ValueEquality {
  const SignUpData({
    required this.firstName,
    required this.secondName,
    required this.lastName,
    required this.dateOfBirth,
    required this.email,
    required this.password,
    required this.study,
    this.whatsappNumber = '',
  });

  final String firstName;
  final String secondName;
  final String lastName;
  final CalendarDate? dateOfBirth;

  /// The student's WhatsApp number as typed (normalized when sent).
  final String whatsappNumber;
  final String email;
  final String password;
  final StudentPreferences study;

  @override
  List<Object?> get props => [
    firstName,
    secondName,
    lastName,
    dateOfBirth,
    whatsappNumber,
    email,
    password,
    study.areaId,
    study.gradeId,
    study.systemChoice,
    study.trackId,
  ];
}
