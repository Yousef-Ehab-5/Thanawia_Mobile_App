import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/ids.dart';

/// Where a lecture's ticket stands (decided by the server, from its own
/// clock).
enum TicketState {
  /// The lecture is more than an hour away: no QR code is shown yet.
  notOpen,

  /// The QR code and the typed code are shown.
  open,

  /// The center or the teacher recorded the student as present or late.
  checkedIn,

  /// The lecture is over.
  ended,
}

/// What the center or teacher recorded for the lecture.
enum AttendanceMark {
  present,
  late,
  absent,
  excused;

  static AttendanceMark? fromCode(String? code) => switch (code) {
    'present' => present,
    'late' => late,
    'absent' => absent,
    'excused' => excused,
    _ => null,
  };
}

/// Money received in cash at the center. Separate from attendance: a student
/// can attend with a balance due and pay without having attended. No online
/// payment exists.
final class TicketPayment with ValueEquality {
  const TicketPayment({
    required this.status,
    required this.pricePiasters,
    required this.paidPiasters,
    required this.duePiasters,
  });

  /// `not_applicable`, `partial` or `received` as the server reports it.
  final String status;
  final int pricePiasters;
  final int paidPiasters;
  final int duePiasters;

  bool get isSettled => duePiasters == 0 && pricePiasters > 0;

  @override
  List<Object?> get props => [status, pricePiasters, paidPiasters, duePiasters];
}

/// A confirmed booking's ticket for one lecture. [token] (the QR text) and
/// [code] (typed at the desk) exist only while the ticket is [TicketState.open]
/// and change every few seconds, so a screenshot is worthless a few minutes
/// later. The student app never builds, signs or checks them.
final class Ticket with ValueEquality {
  const Ticket({
    required this.bookingId,
    required this.state,
    required this.classTitle,
    required this.centerName,
    required this.date,
    required this.start,
    required this.end,
    required this.opensAt,
    required this.startsAt,
    required this.endsAt,
    required this.payment,
    this.studentName,
    this.grade,
    this.branchName,
    this.address,
    this.token,
    this.code,
    this.attendance,
    this.attendanceAt,
    this.refreshSeconds = 20,
    this.isDemo = false,
  });

  final BookingId bookingId;
  final TicketState state;
  final String classTitle;
  final String centerName;
  final String? studentName;
  final String? grade;
  final String? branchName;
  final String? address;
  final CalendarDate date;
  final ClockTime start;
  final ClockTime end;

  /// When the QR code appears (an hour before the lecture), the lecture's
  /// start and its end (UTC instants).
  final DateTime opensAt;
  final DateTime startsAt;
  final DateTime endsAt;
  final TicketPayment payment;

  /// The QR text. `null` unless the ticket is open.
  final String? token;

  /// The code typed at the desk, e.g. `K7QM-4XPD`. `null` unless open.
  final String? code;
  final AttendanceMark? attendance;
  final DateTime? attendanceAt;

  /// How often the app asks for a fresh QR code while it is shown.
  final int refreshSeconds;

  /// Part of the labelled local simulation: the QR is not a real ticket.
  final bool isDemo;

  @override
  List<Object?> get props => [
    bookingId,
    state,
    classTitle,
    centerName,
    studentName,
    grade,
    branchName,
    address,
    date,
    start,
    end,
    opensAt,
    startsAt,
    endsAt,
    payment,
    token,
    code,
    attendance,
    attendanceAt,
    refreshSeconds,
    isDemo,
  ];
}
