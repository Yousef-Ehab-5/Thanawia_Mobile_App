import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;

import 'package:thanawia_center_dashboard/data/center_management_repository.dart'
    show ManageResult;

// Check-in, attendance and cash receipts at the center (migrations 31 and 32).
// Every answer comes from the server's functions; the dashboard never decides
// whether a ticket is valid.

/// How a student's cash payment stands (the booking's summary).
final class PaymentSummary with ValueEquality {
  const PaymentSummary({
    required this.status,
    required this.pricePiasters,
    required this.paidPiasters,
    required this.duePiasters,
  });

  /// `not_applicable` (nothing recorded), `partial` or `received`.
  final String status;
  final int pricePiasters;
  final int paidPiasters;
  final int duePiasters;

  bool get settled => status == 'received';

  @override
  List<Object?> get props => [status, pricePiasters, paidPiasters, duePiasters];
}

PaymentSummary paymentFromJson(Object? v) {
  final j = (v as Map<String, dynamic>?) ?? const {};
  return PaymentSummary(
    status: j['status'] as String? ?? 'not_applicable',
    pricePiasters: (j['price_piasters'] as num?)?.toInt() ?? 0,
    paidPiasters: (j['paid_piasters'] as num?)?.toInt() ?? 0,
    duePiasters: (j['due_piasters'] as num?)?.toInt() ?? 0,
  );
}

/// One lecture (a booking period's session) with its attendance counts.
final class LectureRow with ValueEquality {
  const LectureRow({
    required this.periodId,
    required this.classTitle,
    required this.teacher,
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
  final String classTitle;
  final String teacher;
  final String? branch;
  final CalendarDate date;

  /// `HH:MM`.
  final String start;
  final String end;
  final int expected;
  final int present;
  final int late;
  final int absent;
  final int excused;

  int get recorded => present + late + absent + excused;
  int get notRecorded => (expected - recorded).clamp(0, expected);

  @override
  List<Object?> get props => [
    periodId,
    date,
    start,
    expected,
    present,
    late,
    absent,
    excused,
  ];
}

/// Who is recorded how: a status, how it was recorded and when.
final class AttendanceMark with ValueEquality {
  const AttendanceMark({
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
  final String? role;

  @override
  List<Object?> get props => [status, method, at, role];
}

AttendanceMark? markFromJson(Object? v) {
  final j = v as Map<String, dynamic>?;
  if (j == null) return null;
  return AttendanceMark(
    status: j['status'] as String,
    method: j['method'] as String,
    at: DateTime.parse(j['at'] as String),
    role: j['role'] as String?,
  );
}

final class RosterStudent with ValueEquality {
  const RosterStudent({
    required this.bookingId,
    required this.name,
    required this.grade,
    required this.attendance,
    required this.payment,
  });

  final String bookingId;
  final String name;
  final String? grade;
  final AttendanceMark? attendance;
  final PaymentSummary payment;

  @override
  List<Object?> get props => [bookingId, name, attendance, payment];
}

/// What a scan or a typed code did.
enum ScanKind {
  /// Every check passed and **nothing was recorded yet**: the staff member
  /// confirms (or not). Only a confirmed call writes attendance.
  ready,
  checkedIn,
  alreadyCheckedIn,
  refused,
}

final class ScanOutcome with ValueEquality {
  const ScanOutcome({
    required this.kind,
    required this.message,
    this.reason,
    this.studentName,
    this.classTitle,
    this.status,
    this.checkedInAt,
    this.payment,
    this.bookingId,
    this.periodId,
    this.date,
    this.start,
    this.method,
    this.wasMarked,
    this.confirm,
  });

  final ScanKind kind;

  /// The sentence for the person at the door.
  final String message;
  final String? reason;
  final String? studentName;
  final String? classTitle;

  /// `present` or `late` after a check-in.
  final String? status;
  final DateTime? checkedInAt;
  final PaymentSummary? payment;
  final String? bookingId;
  final String? periodId;
  final String? date;
  final String? start;
  final String? method;

  /// For [ScanKind.ready]: the status already recorded for this lecture
  /// (checking in would correct it), or `null`.
  final String? wasMarked;

  /// For [ScanKind.ready]: the server's confirmation, to send back to record
  /// this check-in. Made for this staff member and this ticket, it lasts two
  /// minutes.
  final String? confirm;

  bool get ok => kind != ScanKind.refused;

  @override
  List<Object?> get props => [
    kind,
    reason,
    studentName,
    bookingId,
    status,
    wasMarked,
  ];
}

/// The sentence for a refusal of the check-in or recording functions.
String attendanceMessage(String? reason) => switch (reason) {
  'invalid' =>
    'This is not a valid Thanawia ticket. Ask the student to open their '
        'ticket again.',
  'expired' =>
    'This QR code has expired. Ask the student to refresh their ticket (it '
        'changes every 30 seconds) and scan again.',
  'wrong_center' => 'This ticket is for another center.',
  'wrong_lecture' =>
    'This ticket is for a different lecture, so it was not accepted here. '
        'Nothing was recorded.',
  'not_confirmed' =>
    'This booking is not confirmed (it may have been canceled).',
  'session_not_found' =>
    'This lecture is no longer scheduled (it may have been moved or '
        'canceled).',
  'not_valid' => 'This student cannot attend right now.',
  'too_early' => 'Check-in has not opened for this lecture yet.',
  'session_ended' => 'This lecture has already ended.',
  'code_wrong' =>
    'That code does not match a ticket for this lecture. Check it with the '
        'student and try again.',
  'confirmation_expired' =>
    'The confirmation ran out (it lasts two minutes). Scan or look the ticket '
        'up again. Nothing was recorded.',
  'confirmation_invalid' =>
    'The confirmation was not accepted, so nothing was recorded. Scan or look '
        'the ticket up again.',
  'too_many_attempts' =>
    'Too many wrong attempts. Wait a few minutes and try again.',
  'not_found' => 'This is not available to your account at this center.',
  'reason_required' => 'Write a reason (at least 3 characters).',
  'invalid_status' => 'Choose a status.',
  'invalid_amount' => 'Enter an amount greater than zero.',
  'invalid_key' => 'The request could not be identified. Try again.',
  'invalid_note' => 'The note is too long (200 characters at most).',
  'exceeds_due' => 'The amount is more than what is still due.',
  'owner_only' => 'Only the center\'s owner can cancel a receipt.',
  'already_voided' => 'This receipt was already canceled.',
  'invalid_range' => 'Choose a shorter range of dates.',
  final other => 'The server refused this ($other).',
};

abstract interface class AttendanceRepository {
  Future<Result<List<LectureRow>>> lectures(
    String centerId,
    CalendarDate from,
    CalendarDate to,
  );

  Future<Result<List<RosterStudent>>> roster(
    String centerId,
    LectureRow lecture,
  );

  /// Checks a ticket's QR text **for [lecture]**. Without [confirm] nothing is
  /// written: the answer is [ScanKind.ready] with the server's confirmation
  /// (or a refusal). Attendance is recorded only by sending that confirmation
  /// back. A ticket of another lecture or branch is refused by the server.
  Future<Result<ScanOutcome>> scan(
    String centerId,
    String token, {
    required LectureRow lecture,
    String? confirm,
  });

  Future<Result<ScanOutcome>> verifyCode(
    String centerId,
    LectureRow lecture,
    String code, {
    String? confirm,
  });

  Future<ManageResult> setAttendance(
    String centerId, {
    required String bookingId,
    required LectureRow lecture,
    required String status,
    required String reason,
  });

  Future<ManageResult> recordCash(
    String centerId, {
    required String bookingId,
    required int amountPiasters,
    required String? note,
    required String key,
  });

  Future<ManageResult> voidCash(
    String centerId, {
    required String paymentId,
    required String reason,
  });

  Future<Result<List<ReceiptRow>>> receipts(String centerId, String bookingId);
}

/// One cash receipt of a booking (including canceled ones).
final class ReceiptRow with ValueEquality {
  const ReceiptRow({
    required this.id,
    required this.amountPiasters,
    required this.note,
    required this.at,
    required this.recordedBy,
    required this.voided,
    required this.voidReason,
  });

  final String id;
  final int amountPiasters;
  final String? note;
  final DateTime at;
  final String? recordedBy;
  final bool voided;
  final String? voidReason;

  @override
  List<Object?> get props => [id, amountPiasters, voided];
}

String _dateText(CalendarDate d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}'
    '-${d.day.toString().padLeft(2, '0')}';

CalendarDate _dateOf(String s) {
  final d = DateTime.parse(s);
  return CalendarDate(d.year, d.month, d.day);
}

final class SupabaseAttendanceRepository implements AttendanceRepository {
  SupabaseAttendanceRepository(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>> _rpc(String fn, Map<String, dynamic> params) =>
      _client.rpc<Map<String, dynamic>>(fn, params: params);

  Failure _failure(Object e) => catalogFailure(e);

  @override
  Future<Result<List<LectureRow>>> lectures(
    String centerId,
    CalendarDate from,
    CalendarDate to,
  ) async {
    try {
      final a = await _rpc('center_sessions', {
        'p_center_id': centerId,
        'p_from': _dateText(from),
        'p_to': _dateText(to),
      });
      if (a['outcome'] == null) return const Err(NotFoundFailure());
      return Ok([
        for (final r
            in (a['rows'] as List<dynamic>).cast<Map<String, dynamic>>())
          LectureRow(
            periodId: r['period_id'] as String,
            classTitle: r['class_title'] as String,
            teacher: r['teacher'] as String? ?? '',
            branch: r['branch'] as String?,
            date: _dateOf(r['date'] as String),
            start: r['start'] as String,
            end: r['end'] as String,
            expected: (r['expected'] as num).toInt(),
            present: (r['present'] as num).toInt(),
            late: (r['late'] as num).toInt(),
            absent: (r['absent'] as num).toInt(),
            excused: (r['excused'] as num).toInt(),
          ),
      ]);
    } on Object catch (e) {
      return Err(_failure(e));
    }
  }

  @override
  Future<Result<List<RosterStudent>>> roster(
    String centerId,
    LectureRow lecture,
  ) async {
    try {
      final a = await _rpc('center_attendance_roster', {
        'p_center_id': centerId,
        'p_period_id': lecture.periodId,
        'p_date': _dateText(lecture.date),
        'p_start': lecture.start,
      });
      if (a['outcome'] == null) return const Err(NotFoundFailure());
      return Ok([
        for (final r
            in (a['rows'] as List<dynamic>).cast<Map<String, dynamic>>())
          RosterStudent(
            bookingId: r['booking_id'] as String,
            name: (r['student_name'] as String?)?.trim() ?? 'Student',
            grade: r['grade'] as String?,
            attendance: markFromJson(r['attendance']),
            payment: paymentFromJson(r['payment']),
          ),
      ]);
    } on Object catch (e) {
      return Err(_failure(e));
    }
  }

  ScanOutcome _outcome(Map<String, dynamic> a) {
    final detail = a['detail'] as Map<String, dynamic>?;
    final session = detail?['session'] as Map<String, dynamic>?;
    final reason = a['reason'] as String?;
    final kind = switch (a['outcome']) {
      'ready' => ScanKind.ready,
      'checked_in' => ScanKind.checkedIn,
      'already_checked_in' => ScanKind.alreadyCheckedIn,
      _ => ScanKind.refused,
    };
    var message = kind == ScanKind.refused
        ? attendanceMessage(reason ?? 'not_found')
        : '';
    if (kind == ScanKind.refused &&
        reason == 'wrong_lecture' &&
        detail != null) {
      // Say which lecture the ticket is for, so the staff member can send the
      // student to the right place.
      final where = [
        detail['class_title'],
        if (detail['branch_name'] != null) detail['branch_name'],
      ].join(' · ');
      message =
          'This ticket is for $where'
          '${session == null ? '' : ', ${session['date']} at ${session['start']}'}'
          ', not this lecture. Nothing was recorded.';
    }
    return ScanOutcome(
      kind: kind,
      reason: reason,
      message: message,
      studentName: detail?['student_name'] as String?,
      classTitle: detail?['class_title'] as String?,
      status: a['status'] as String?,
      checkedInAt: a['checked_in_at'] == null
          ? null
          : DateTime.parse(a['checked_in_at'] as String),
      payment: detail == null ? null : paymentFromJson(detail['payment']),
      bookingId: detail?['booking_id'] as String?,
      periodId: detail?['period_id'] as String?,
      date: session?['date'] as String?,
      start: session?['start'] as String?,
      method: a['method'] as String?,
      wasMarked: a['was_marked'] as String?,
      confirm: a['confirm'] as String?,
    );
  }

  @override
  Future<Result<ScanOutcome>> scan(
    String centerId,
    String token, {
    required LectureRow lecture,
    String? confirm,
  }) async {
    try {
      final a = await _rpc('center_scan_ticket', {
        'p_center_id': centerId,
        'p_token': token,
        'p_confirm': confirm,
        'p_period_id': lecture.periodId,
        'p_date': _dateText(lecture.date),
        'p_start': lecture.start,
      });
      if (a['outcome'] == null) {
        return Ok(
          ScanOutcome(
            kind: ScanKind.refused,
            reason: a['reason'] as String?,
            message: attendanceMessage(a['reason'] as String?),
          ),
        );
      }
      return Ok(_outcome(a));
    } on Object catch (e) {
      return Err(_failure(e));
    }
  }

  @override
  Future<Result<ScanOutcome>> verifyCode(
    String centerId,
    LectureRow lecture,
    String code, {
    String? confirm,
  }) async {
    try {
      final a = await _rpc('center_verify_ticket_code', {
        'p_center_id': centerId,
        'p_period_id': lecture.periodId,
        'p_date': _dateText(lecture.date),
        'p_start': lecture.start,
        'p_code': code,
        'p_confirm': confirm,
      });
      if (a['outcome'] == null) {
        return Ok(
          ScanOutcome(
            kind: ScanKind.refused,
            reason: a['reason'] as String?,
            message: attendanceMessage(a['reason'] as String?),
          ),
        );
      }
      return Ok(_outcome(a));
    } on Object catch (e) {
      return Err(_failure(e));
    }
  }

  Future<ManageResult> _change(
    String fn,
    Map<String, dynamic> params,
    String done,
  ) async {
    try {
      final a = await _rpc(fn, params);
      if (a['outcome'] == null) {
        return ManageResult(false, attendanceMessage(a['reason'] as String?));
      }
      return ManageResult(true, done);
    } on Object catch (e) {
      return ManageResult(
        false,
        _failure(e) is OfflineFailure
            ? 'You\'re offline. Nothing was changed.'
            : 'Something went wrong. Nothing was changed.',
      );
    }
  }

  @override
  Future<ManageResult> setAttendance(
    String centerId, {
    required String bookingId,
    required LectureRow lecture,
    required String status,
    required String reason,
  }) => _change('center_set_attendance', {
    'p_center_id': centerId,
    'p_booking_id': bookingId,
    'p_date': _dateText(lecture.date),
    'p_start': lecture.start,
    'p_status': status,
    'p_reason': reason.trim(),
  }, 'Attendance saved.');

  @override
  Future<ManageResult> recordCash(
    String centerId, {
    required String bookingId,
    required int amountPiasters,
    required String? note,
    required String key,
  }) => _change('center_record_cash_payment', {
    'p_center_id': centerId,
    'p_booking_id': bookingId,
    'p_amount_piasters': amountPiasters,
    'p_note': note == null || note.trim().isEmpty ? null : note.trim(),
    'p_key': key,
  }, 'Cash payment recorded.');

  @override
  Future<ManageResult> voidCash(
    String centerId, {
    required String paymentId,
    required String reason,
  }) => _change('center_void_cash_payment', {
    'p_center_id': centerId,
    'p_payment_id': paymentId,
    'p_reason': reason.trim(),
  }, 'The receipt is canceled.');

  @override
  Future<Result<List<ReceiptRow>>> receipts(
    String centerId,
    String bookingId,
  ) async {
    try {
      final a = await _rpc('center_booking_payments', {
        'p_center_id': centerId,
        'p_booking_id': bookingId,
      });
      if (a['outcome'] == null) return const Err(NotFoundFailure());
      return Ok([
        for (final r
            in (a['rows'] as List<dynamic>).cast<Map<String, dynamic>>())
          ReceiptRow(
            id: r['id'] as String,
            amountPiasters: (r['amount_piasters'] as num).toInt(),
            note: r['note'] as String?,
            at: DateTime.parse(r['received_at'] as String),
            recordedBy: r['recorded_by'] as String?,
            voided: r['status'] == 'voided',
            voidReason: r['void_reason'] as String?,
          ),
      ]);
    } on Object catch (e) {
      return Err(_failure(e));
    }
  }
}

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => throw UnimplementedError(
    'attendanceRepositoryProvider must be overridden in main.dart or in the '
    'test.',
  ),
);
