import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';

/// Which lecture: a booking period's session (its date and start, Cairo).
final class LectureKey with ValueEquality {
  const LectureKey(this.periodId, this.date, this.start);

  final String periodId;
  final CalendarDate date;

  /// `HH:MM`.
  final String start;

  @override
  List<Object?> get props => [periodId, date, start];
}

/// One lecture of one of the teacher's classes with its attendance counts
/// (`teacher_attendance_sessions`, migration 33). The counts are the server's;
/// a teacher sees only their own classes.
final class AttendanceSession with ValueEquality {
  const AttendanceSession({
    required this.periodId,
    required this.offeringId,
    required this.classTitle,
    required this.center,
    required this.branch,
    required this.date,
    required this.start,
    required this.end,
    required this.expected,
    required this.present,
    required this.late,
    required this.absent,
    required this.excused,
  });

  final String periodId;
  final String offeringId;
  final String classTitle;
  final String center;
  final String? branch;
  final CalendarDate date;

  /// `HH:MM` (Cairo).
  final String start;
  final String end;
  final int expected;
  final int present;
  final int late;
  final int absent;
  final int excused;

  LectureKey get key => LectureKey(periodId, date, start);

  int get recorded => present + late + absent + excused;
  int get notRecorded => (expected - recorded).clamp(0, expected);

  @override
  List<Object?> get props => [
    periodId,
    offeringId,
    date,
    start,
    expected,
    present,
    late,
    absent,
    excused,
  ];
}

/// How a student was recorded for a lecture, and by whom.
final class AttendanceRecord with ValueEquality {
  const AttendanceRecord({
    required this.status,
    required this.method,
    required this.at,
    required this.role,
  });

  /// `present`, `late`, `absent` or `excused`.
  final String status;

  /// `qr`, `code` or `manual`.
  final String method;
  final DateTime at;

  /// `center_staff`, `center_owner`, `teacher` ... as the server records it.
  final String? role;

  @override
  List<Object?> get props => [status, method, at, role];
}

/// A confirmed student of the lecture and their record (none yet = not
/// recorded). The roster carries a name and a grade only.
final class AttendanceStudent with ValueEquality {
  const AttendanceStudent({
    required this.bookingId,
    required this.name,
    required this.grade,
    required this.record,
  });

  final String bookingId;
  final String name;
  final String? grade;
  final AttendanceRecord? record;

  @override
  List<Object?> get props => [bookingId, name, grade, record];
}

AttendanceSession attendanceSessionFromJson(Map<String, dynamic> r) {
  final date = DateTime.parse(r['date'] as String);
  return AttendanceSession(
    periodId: r['period_id'] as String,
    offeringId: r['offering_id'] as String,
    classTitle: r['class_title'] as String? ?? 'Class',
    center: r['center'] as String? ?? '',
    branch: r['branch'] as String?,
    date: CalendarDate(date.year, date.month, date.day),
    start: r['start'] as String,
    end: r['end'] as String,
    expected: (r['expected'] as num).toInt(),
    present: (r['present'] as num).toInt(),
    late: (r['late'] as num).toInt(),
    absent: (r['absent'] as num).toInt(),
    excused: (r['excused'] as num).toInt(),
  );
}

AttendanceStudent attendanceStudentFromJson(Map<String, dynamic> r) {
  final a = r['attendance'] as Map<String, dynamic>?;
  return AttendanceStudent(
    bookingId: r['booking_id'] as String,
    name: (r['student_name'] as String?)?.trim().isNotEmpty ?? false
        ? (r['student_name'] as String).trim()
        : 'Student',
    grade: r['grade'] as String?,
    record: a == null
        ? null
        : AttendanceRecord(
            status: a['status'] as String,
            method: a['method'] as String,
            at: DateTime.parse(a['at'] as String),
            role: a['role'] as String?,
          ),
  );
}

/// The English sentence for each refusal of a manual attendance change.
String attendanceMessage(Object? reason) => switch (reason) {
  'not_found' => 'This lecture or student is not available to you.',
  'invalid_status' => 'Choose present, late, absent or excused.',
  'reason_required' => 'Write a reason (at least 3 characters).',
  'too_early' =>
    'Attendance can be recorded from one hour before the lecture starts.',
  'not_confirmed' => 'This booking is no longer confirmed.',
  'session_not_found' => 'This lecture is no longer in the schedule.',
  'not_valid' => 'This student\'s account cannot be marked.',
  'wrong_center' => 'This booking belongs to another center.',
  'invalid_range' => 'Choose a shorter date range.',
  final other => 'The server refused this change ($other).',
};

String attendanceStatusLabel(String status) => switch (status) {
  'present' => 'Present',
  'late' => 'Late',
  'absent' => 'Absent',
  'excused' => 'Excused',
  _ => status,
};

String attendanceMethodLabel(String method) => switch (method) {
  'qr' => 'QR ticket',
  'code' => 'Typed code',
  _ => 'Marked by hand',
};

/// Who recorded it, in words a teacher understands.
String attendanceRoleLabel(String? role) => switch (role) {
  'teacher' => 'by you',
  'center_owner' || 'center_staff' => 'by the center',
  _ => '',
};
