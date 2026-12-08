import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';

// Immutable values of the Teacher Dashboard, mapped from the teacher server
// functions of migration 15 (teacher_repository.dart). Dates are Cairo
// calendar dates; times are Cairo clock times.

/// A teacher record this account may act for (an active `teacher` grant).
final class TeacherAccess with ValueEquality {
  const TeacherAccess({
    required this.teacherId,
    required this.teacherName,
    this.hidden = false,
  });

  final String teacherId;
  final String teacherName;

  /// A test record the database hides in real-catalog mode: the account keeps
  /// its role, but the teacher's own row cannot be read.
  final bool hidden;

  @override
  List<Object?> get props => [teacherId, teacherName, hidden];
}

final class ClassTime with ValueEquality {
  const ClassTime(this.day, this.start, this.end);

  /// `saturday` … `friday`.
  final String day;
  final ClockTime start;
  final ClockTime end;

  @override
  List<Object?> get props => [day, start, end];
}

final class ClassPeriod with ValueEquality {
  const ClassPeriod({
    required this.id,
    required this.label,
    required this.kind,
    required this.startsOn,
    required this.endsOn,
    required this.quota,
    required this.bookingsOpen,
    required this.lectures,
    required this.confirmed,
    required this.held,
    required this.seatsLeft,
    required this.availability,
  });

  final String id;
  final String label;
  final String kind;
  final CalendarDate startsOn;
  final CalendarDate endsOn;

  /// The seats the center gives Thanawia for this period.
  final int quota;
  final bool bookingsOpen;
  final int lectures;

  /// Confirmed bookings (one per student).
  final int confirmed;

  /// Requests waiting for the center, holding a seat until their hold ends.
  final int held;

  /// From the same availability check students see; null when not offered.
  final int? seatsLeft;
  final String? availability;

  @override
  List<Object?> get props => [
    id,
    label,
    kind,
    startsOn,
    endsOn,
    quota,
    bookingsOpen,
    lectures,
    confirmed,
    held,
    seatsLeft,
    availability,
  ];
}

final class TeacherClass with ValueEquality {
  const TeacherClass({
    required this.id,
    required this.title,
    required this.subject,
    required this.groupLabel,
    required this.status,
    required this.online,
    required this.centerId,
    required this.centerName,
    required this.branchName,
    required this.area,
    required this.isDemo,
    required this.pricePiasters,
    required this.priceUnit,
    required this.bookingsEnabled,
    required this.grades,
    required this.times,
    required this.periods,
    this.classification,
    this.independent = false,
    this.hybrid = false,
    this.bookingState,
  });

  final String id;

  /// "Thanaweya Amma · Science, Mathematics · 2026–2027", or null while the
  /// center has not classified the class (migration 21).
  final String? classification;

  /// "Physics · Revision group".
  final String title;
  final String subject;
  final String? groupLabel;

  /// `draft`, `published` (listed) or `unlisted` (archived): set by the center.
  final String status;
  final bool online;

  /// Taught both in person and online.
  final bool hybrid;

  /// The teacher's own class (private group or online), not a center's.
  final bool independent;

  /// `open`, `paused` or `closed` as the server would answer a student now;
  /// null before migration 49.
  final String? bookingState;
  final String? centerId;
  final String? centerName;
  final String? branchName;
  final String? area;
  final bool isDemo;
  final int? pricePiasters;
  final String? priceUnit;
  final bool bookingsEnabled;
  final List<String> grades;
  final List<ClassTime> times;
  final List<ClassPeriod> periods;

  @override
  List<Object?> get props => [
    id,
    title,
    status,
    centerId,
    branchName,
    pricePiasters,
    priceUnit,
    bookingsEnabled,
    bookingState,
    independent,
    hybrid,
    online,
    grades,
    times,
    periods,
    classification,
  ];
}

enum LectureState { scheduled, moved, canceled }

final class Lecture with ValueEquality {
  const Lecture({
    required this.date,
    required this.start,
    required this.end,
    required this.state,
    required this.oldDate,
    required this.oldStart,
    required this.reason,
    required this.offeringId,
    required this.title,
    required this.online,
    required this.centerId,
    required this.centerName,
    required this.branchName,
    required this.area,
    required this.periodLabel,
  });

  /// For a canceled lecture: the day it was planned for.
  final CalendarDate date;
  final ClockTime start;
  final ClockTime? end;
  final LectureState state;
  final CalendarDate? oldDate;
  final ClockTime? oldStart;
  final String? reason;
  final String offeringId;
  final String title;
  final bool online;
  final String? centerId;
  final String? centerName;
  final String? branchName;
  final String? area;
  final String periodLabel;

  @override
  List<Object?> get props => [
    date,
    start,
    end,
    state,
    oldDate,
    oldStart,
    reason,
    offeringId,
    periodLabel,
  ];
}

/// A student with a confirmed booking in one of the teacher's groups: only
/// what the teacher needs (no contact details, birth date or guardian).
final class RosterEntry with ValueEquality {
  const RosterEntry({
    required this.studentName,
    required this.grade,
    required this.offeringId,
    required this.classTitle,
    required this.centerName,
    required this.periodId,
    required this.periodLabel,
    required this.confirmedAt,
  });

  final String studentName;
  final String grade;
  final String offeringId;
  final String classTitle;
  final String? centerName;
  final String periodId;
  final String periodLabel;
  final DateTime? confirmedAt;

  @override
  List<Object?> get props => [
    studentName,
    grade,
    offeringId,
    periodId,
    confirmedAt,
  ];
}

final class CenterAffiliation with ValueEquality {
  const CenterAffiliation({
    required this.centerId,
    required this.centerName,
    required this.listed,
    required this.isDemo,
    required this.about,
    required this.areas,
    required this.status,
    required this.requestedAt,
    required this.decidedAt,
    required this.decidedByMe,
    required this.classes,
    required this.listedClasses,
  });

  final String centerId;
  final String centerName;
  final bool listed;
  final bool isDemo;
  final String? about;
  final List<String> areas;

  /// `pending` (the center asked), `active` or `ended`.
  final String status;
  final DateTime requestedAt;
  final DateTime? decidedAt;
  final bool decidedByMe;
  final int classes;
  final int listedClasses;

  bool get isPending => status == 'pending';
  bool get isActive => status == 'active';

  @override
  List<Object?> get props => [
    centerId,
    status,
    requestedAt,
    decidedAt,
    classes,
    listedClasses,
  ];
}

final class TeacherEvent with ValueEquality {
  const TeacherEvent({
    required this.id,
    required this.kind,
    required this.at,
    required this.centerName,
    required this.classTitle,
    required this.periodLabel,
    required this.oldDate,
    required this.oldStart,
    required this.newDate,
    required this.newStart,
    required this.reason,
    required this.endedBy,
    required this.statusTo,
  });

  final int id;
  final String kind;
  final DateTime at;
  final String? centerName;
  final String? classTitle;
  final String? periodLabel;
  final CalendarDate? oldDate;
  final ClockTime? oldStart;
  final CalendarDate? newDate;
  final ClockTime? newStart;
  final String? reason;

  /// For a canceled enrollment: `student` or `center`.
  final String? endedBy;

  /// For a class status change: the new status.
  final String? statusTo;

  @override
  List<Object?> get props => [id, kind, at];
}

final class PeriodFill with ValueEquality {
  const PeriodFill({
    required this.periodId,
    required this.label,
    required this.title,
    required this.centerName,
    required this.startsOn,
    required this.endsOn,
    required this.quota,
    required this.confirmed,
    required this.held,
  });

  final String periodId;
  final String label;
  final String title;
  final String? centerName;
  final CalendarDate startsOn;
  final CalendarDate endsOn;
  final int quota;
  final int confirmed;
  final int held;

  @override
  List<Object?> get props => [periodId, quota, confirmed, held];
}

final class TrendPoint with ValueEquality {
  const TrendPoint(this.weekStart, this.enrollments);

  final CalendarDate weekStart;
  final int enrollments;

  @override
  List<Object?> get props => [weekStart, enrollments];
}

final class CenterCount with ValueEquality {
  const CenterCount(this.name, this.enrollments, this.students);

  final String name;
  final int enrollments;
  final int students;

  @override
  List<Object?> get props => [name, enrollments, students];
}

final class ClassCount with ValueEquality {
  const ClassCount(this.title, this.centerName, this.enrollments);

  final String title;
  final String? centerName;
  final int enrollments;

  @override
  List<Object?> get props => [title, centerName, enrollments];
}

/// Definitions (the server's): an enrollment is a confirmed booking (one
/// student, one booking period); students are unique accounts; "active"
/// means confirmed in a period that has not ended.
final class TeacherOverview with ValueEquality {
  const TeacherOverview({
    required this.activeEnrollments,
    required this.activeStudents,
    required this.groupsListed,
    required this.centersActive,
    required this.invitationsPending,
    required this.lecturesNext7Days,
    required this.periods,
    required this.trend,
    required this.nextLectures,
    required this.recent,
  });

  final int activeEnrollments;
  final int activeStudents;
  final int groupsListed;
  final int centersActive;
  final int invitationsPending;
  final int lecturesNext7Days;
  final List<PeriodFill> periods;
  final List<TrendPoint> trend;
  final List<Lecture> nextLectures;
  final List<TeacherEvent> recent;

  @override
  List<Object?> get props => [
    activeEnrollments,
    activeStudents,
    groupsListed,
    centersActive,
    invitationsPending,
    lecturesNext7Days,
    periods,
    trend,
    nextLectures,
    recent,
  ];
}

final class TeacherReport with ValueEquality {
  const TeacherReport({
    required this.newEnrollments,
    required this.newStudents,
    required this.canceledAfterConfirming,
    required this.activeEnrollments,
    required this.activeStudents,
    required this.byCenter,
    required this.byClass,
    required this.periods,
    required this.trend,
    required this.lecturesNext7Days,
  });

  final int newEnrollments;
  final int newStudents;
  final int canceledAfterConfirming;
  final int activeEnrollments;
  final int activeStudents;
  final List<CenterCount> byCenter;
  final List<ClassCount> byClass;
  final List<PeriodFill> periods;
  final List<TrendPoint> trend;
  final int lecturesNext7Days;

  @override
  List<Object?> get props => [
    newEnrollments,
    newStudents,
    canceledAfterConfirming,
    activeEnrollments,
    activeStudents,
    byCenter,
    byClass,
    periods,
    trend,
    lecturesNext7Days,
  ];
}

final class TeacherProfile with ValueEquality {
  const TeacherProfile({
    required this.name,
    required this.subject,
    required this.about,
    required this.photoPath,
    required this.photoUrl,
    required this.listed,
    required this.isDemo,
  });

  final String name;
  final String? subject;
  final String? about;
  final String? photoPath;
  final String? photoUrl;
  final bool listed;
  final bool isDemo;

  @override
  List<Object?> get props => [name, subject, about, photoPath, listed, isDemo];
}

/// The answer to a change: saved, or the reason in plain words.
final class ActionResult with ValueEquality {
  const ActionResult(this.ok, this.message, {this.id});

  final bool ok;
  final String message;
  final String? id;

  @override
  List<Object?> get props => [ok, message, id];
}
