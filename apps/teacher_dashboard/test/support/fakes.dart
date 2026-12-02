// Fakes live for one test each; their stream controllers end with it.
// ignore_for_file: close_sinks

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart' show SignInOutcome;
import 'package:thanawia_teacher_dashboard/data/teacher_account_repository.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_attendance.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_change_feed.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_repository.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_rows.dart';

/// The answers of the teacher server functions for a fixed scenario, exported
/// from a real PostgreSQL (supabase/local-postgres/export_teacher_fixtures.py).
Json fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as Json;

final class FakeAccounts implements TeacherAccountRepository {
  FakeAccounts({this.id, this.teachers = const [], this.password = 'right-1'});

  String? id;
  List<TeacherAccess> teachers;
  final String password;
  final _changes = StreamController<String?>.broadcast();
  final recoveries = StreamController<void>.broadcast();
  final resets = <String>[];
  final newPasswords = <String>[];

  @override
  Future<ActivationResult> activate(ActivationForm form) async =>
      const ActivationResult.refused('Not used in this test.');

  @override
  String? get accountId => id;

  @override
  String? get email => id == null ? null : 'teacher@example.test';

  @override
  Stream<String?> accountChanges() async* {
    yield id;
    yield* _changes.stream;
  }

  @override
  Stream<void> passwordRecoveries() => recoveries.stream;

  @override
  Future<SignInOutcome> signIn(String email, String password) async {
    if (password != this.password) return SignInOutcome.wrongCredentials;
    id = 'account-1';
    _changes.add(id);
    return SignInOutcome.signedIn;
  }

  @override
  Future<bool> requestPasswordReset(String email) async {
    resets.add(email);
    return true;
  }

  @override
  Future<ActionResult> updatePassword(String newPassword) async {
    newPasswords.add(newPassword);
    return const ActionResult(true, 'Your password was changed.');
  }

  @override
  Future<void> signOut() async {
    id = null;
    _changes.add(null);
  }

  @override
  Future<Result<List<TeacherAccess>>> teacherAccess() async => Ok(teachers);

  /// A code that links this account to [joinTeacher] (anything else is
  /// refused, as the server does).
  String? joinable;
  TeacherAccess? joinTeacher;
  final joinCodes = <String>[];

  @override
  Future<ActionResult> acceptInvitation(String code) async {
    joinCodes.add(code);
    if (code != joinable || joinTeacher == null) {
      return const ActionResult(false, invalidTeacherInvitationMessage);
    }
    teachers = [joinTeacher!];
    return ActionResult(
      true,
      'Your account is now linked to ${joinTeacher!.teacherName}.',
    );
  }
}

/// In memory, over the fixtures; decisions and profile saves change it the
/// way the server does for the cases tested.
final class FakeTeacherRepository implements TeacherRepository {
  final calls = <String>[];
  late List<CenterAffiliation> centersList = [
    for (final c in fixture('centers')['centers'] as List<dynamic>)
      affiliationFromJson(c as Json),
  ];
  var profileValue = const TeacherProfile(
    name: 'TD One',
    subject: 'Physics',
    about: 'Old biography',
    photoPath: null,
    photoUrl: null,
    listed: true,
    isDemo: true,
  );
  Failure? failWith;

  Result<T> _or<T>(T value) => failWith == null ? Ok(value) : Err<T>(failWith!);

  @override
  Future<Result<List<TeacherClass>>> classes(String teacherId) async {
    calls.add('classes:$teacherId');
    return _or([
      for (final c in fixture('classes')['classes'] as List<dynamic>)
        classFromJson(c as Json),
    ]);
  }

  @override
  Future<Result<List<Lecture>>> schedule(
    String teacherId,
    CalendarDate from,
    CalendarDate to,
  ) async {
    calls.add('schedule:$from');
    return _or([
      for (final l in fixture('schedule')['lectures'] as List<dynamic>)
        lectureFromJson(l as Json),
    ]);
  }

  @override
  Future<Result<List<RosterEntry>>> roster(String teacherId) async => _or([
    for (final r in fixture('roster')['students'] as List<dynamic>)
      rosterFromJson(r as Json),
  ]);

  @override
  Future<Result<List<CenterAffiliation>>> centers(String teacherId) async =>
      _or(List.of(centersList));

  /// The attendance fixtures: one lecture of the day shown, three students.
  late List<AttendanceSession> attendanceLectures = [
    for (final r in fixture('attendance')['sessions'] as List<dynamic>)
      attendanceSessionFromJson(r as Json),
  ];
  late List<AttendanceStudent> attendanceStudents = [
    for (final r in fixture('attendance')['roster'] as List<dynamic>)
      attendanceStudentFromJson(r as Json),
  ];
  String? attendanceRefusal;

  @override
  Future<Result<List<AttendanceSession>>> attendanceSessions(
    String teacherId,
    CalendarDate from,
    CalendarDate to,
  ) async {
    calls.add('attendance-sessions:$from');
    return _or([
      for (final s in attendanceLectures)
        if (!s.date.isBefore(from) && !s.date.isAfter(to)) s,
    ]);
  }

  @override
  Future<Result<List<AttendanceStudent>>> attendanceRoster(
    String teacherId,
    LectureKey lecture,
  ) async {
    calls.add('attendance-roster:${lecture.periodId}');
    return _or(List.of(attendanceStudents));
  }

  @override
  Future<ActionResult> setAttendance(
    String teacherId, {
    required String bookingId,
    required LectureKey lecture,
    required String status,
    required String reason,
  }) async {
    calls.add('set-attendance:$bookingId:$status:$reason');
    if (attendanceRefusal != null) {
      return ActionResult(false, attendanceMessage(attendanceRefusal));
    }
    attendanceStudents = [
      for (final s in attendanceStudents)
        if (s.bookingId == bookingId)
          AttendanceStudent(
            bookingId: s.bookingId,
            name: s.name,
            grade: s.grade,
            record: AttendanceRecord(
              status: status,
              method: 'manual',
              at: DateTime.utc(2026, 12, 2, 14),
              role: 'teacher',
            ),
          )
        else
          s,
    ];
    return const ActionResult(true, 'Attendance saved.');
  }

  @override
  Future<ActionResult> decide(
    String teacherId,
    String centerId, {
    required bool accept,
  }) async {
    calls.add('decide:$centerId:$accept');
    final i = centersList.indexWhere((c) => c.centerId == centerId);
    final c = centersList[i];
    if (!c.isPending) return ActionResult(false, teacherMessage('not_pending'));
    centersList[i] = CenterAffiliation(
      centerId: c.centerId,
      centerName: c.centerName,
      listed: c.listed,
      isDemo: c.isDemo,
      about: c.about,
      areas: c.areas,
      status: accept ? 'active' : 'ended',
      requestedAt: c.requestedAt,
      decidedAt: DateTime.utc(2026, 11, 28, 12),
      decidedByMe: true,
      classes: c.classes,
      listedClasses: c.listedClasses,
    );
    return ActionResult(true, accept ? 'Accepted.' : 'Declined.');
  }

  @override
  Future<Result<TeacherOverview>> overview(String teacherId) async =>
      _or(overviewFromJson(fixture('overview')));

  @override
  Future<Result<TeacherReport>> report(
    String teacherId,
    CalendarDate from,
    CalendarDate to, {
    String? centerId,
  }) async {
    calls.add('report:$from:$to:$centerId');
    return _or(reportFromJson(fixture('report')));
  }

  @override
  Future<Result<List<TeacherEvent>>> notifications(String teacherId) async =>
      _or([
        for (final e in fixture('notifications')['events'] as List<dynamic>)
          eventFromJson(e as Json),
      ]);

  @override
  Future<Result<TeacherProfile>> profile(String teacherId) async =>
      _or(profileValue);

  @override
  Future<ActionResult> uploadPhoto(
    String teacherId,
    String fileName,
    PickedImage image,
  ) async {
    calls.add('upload:$teacherId/$fileName');
    return ActionResult(true, 'Uploaded.', id: '$teacherId/$fileName');
  }

  @override
  Future<ActionResult> saveProfile(
    String teacherId, {
    required String? about,
    required String? photoPath,
  }) async {
    calls.add('save:$about:$photoPath');
    profileValue = TeacherProfile(
      name: profileValue.name,
      subject: profileValue.subject,
      about: about?.trim(),
      photoPath: photoPath,
      photoUrl: null,
      listed: true,
      isDemo: true,
    );
    return const ActionResult(true, 'Saved.');
  }
}

final class FakeFeed implements TeacherChangeFeed {
  final events = StreamController<LiveEvent>.broadcast();
  final watched = <String>[];

  @override
  Stream<LiveEvent> watch(String teacherId) {
    watched.add(teacherId);
    return events.stream;
  }
}

final class FakePicker implements ImageFilePicker {
  FakePicker(this.image);

  PickedImage? image;

  @override
  Future<PickedImage?> pick() async => image;
}
