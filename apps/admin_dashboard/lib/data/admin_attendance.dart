import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';

/// Platform attendance figures counted by the server
/// (`admin_attendance_overview`, migration 33). Administrators monitor: the
/// answer carries counts and center names, never a student's name, and there
/// is no function for an administrator to record or change attendance.
final class AttendanceTotals with ValueEquality {
  const AttendanceTotals({
    required this.lectures,
    required this.expected,
    required this.present,
    required this.late,
    required this.absent,
    required this.excused,
    required this.byQr,
    required this.byCode,
    required this.byManual,
  });

  /// Lectures with at least one confirmed student, up to today.
  final int lectures;

  /// Confirmed places in those lectures.
  final int expected;
  final int present;
  final int late;
  final int absent;
  final int excused;
  final int byQr;
  final int byCode;
  final int byManual;

  int get recorded => present + late + absent + excused;

  /// Present or late, over the places recorded; `null` with nothing recorded.
  double? get attendedRate =>
      recorded == 0 ? null : (present + late) / recorded;

  @override
  List<Object?> get props => [
    lectures,
    expected,
    present,
    late,
    absent,
    excused,
    byQr,
    byCode,
    byManual,
  ];
}

final class ScanTotals with ValueEquality {
  const ScanTotals({
    required this.total,
    required this.accepted,
    required this.duplicate,
    required this.refused,
    required this.byResult,
  });

  final int total;
  final int accepted;
  final int duplicate;
  final int refused;

  /// Every result the server recorded and how often (refusals by reason).
  final Map<String, int> byResult;

  @override
  List<Object?> get props => [total, accepted, duplicate, refused, byResult];
}

final class CashTotals with ValueEquality {
  const CashTotals({
    required this.receipts,
    required this.recordedPiasters,
    required this.voided,
    required this.voidedPiasters,
  });

  final int receipts;
  final int recordedPiasters;
  final int voided;
  final int voidedPiasters;

  @override
  List<Object?> get props => [
    receipts,
    recordedPiasters,
    voided,
    voidedPiasters,
  ];
}

final class CenterAttendance with ValueEquality {
  const CenterAttendance({
    required this.centerId,
    required this.centerName,
    required this.isDemo,
    required this.present,
    required this.late,
    required this.absent,
    required this.excused,
    required this.scans,
    required this.refusedScans,
    required this.cashPiasters,
  });

  final String centerId;
  final String centerName;
  final bool isDemo;
  final int present;
  final int late;
  final int absent;
  final int excused;
  final int scans;
  final int refusedScans;
  final int cashPiasters;

  int get recorded => present + late + absent + excused;

  @override
  List<Object?> get props => [
    centerId,
    centerName,
    present,
    late,
    absent,
    excused,
    scans,
    refusedScans,
    cashPiasters,
  ];
}

final class AttendanceDay with ValueEquality {
  const AttendanceDay({
    required this.date,
    required this.present,
    required this.late,
    required this.absent,
    required this.excused,
  });

  final CalendarDate date;
  final int present;
  final int late;
  final int absent;
  final int excused;

  int get total => present + late + absent + excused;

  @override
  List<Object?> get props => [date, present, late, absent, excused];
}

final class AttendanceOverview with ValueEquality {
  const AttendanceOverview({
    required this.from,
    required this.to,
    required this.totals,
    required this.scans,
    required this.corrections,
    required this.cash,
    required this.byCenter,
    required this.daily,
  });

  final CalendarDate from;
  final CalendarDate to;
  final AttendanceTotals totals;
  final ScanTotals scans;

  /// Attendance records changed after they were first recorded.
  final int corrections;
  final CashTotals cash;
  final List<CenterAttendance> byCenter;
  final List<AttendanceDay> daily;

  @override
  List<Object?> get props => [
    from,
    to,
    totals,
    scans,
    corrections,
    cash,
    byCenter,
    daily,
  ];
}

/// One entry of the scan log: who scanned what at which center, and the
/// server's verdict. A refused scan names no student.
final class ScanLogEntry with ValueEquality {
  const ScanLogEntry({
    required this.id,
    required this.at,
    required this.centerName,
    required this.staff,
    required this.method,
    required this.result,
    required this.classTitle,
    required this.sessionDate,
  });

  final int id;
  final DateTime at;
  final String centerName;

  /// The email of the center member who scanned.
  final String? staff;

  /// `qr` or `code`.
  final String method;
  final String result;
  final String? classTitle;
  final CalendarDate? sessionDate;

  @override
  List<Object?> get props => [
    id,
    at,
    centerName,
    staff,
    method,
    result,
    classTitle,
    sessionDate,
  ];
}

final class ScanLog with ValueEquality {
  const ScanLog({required this.total, required this.rows});

  final int total;
  final List<ScanLogEntry> rows;

  @override
  List<Object?> get props => [total, rows];
}

int _n(Object? v) => (v as num?)?.toInt() ?? 0;

CalendarDate _date(Object? v) {
  final d = DateTime.parse(v! as String);
  return CalendarDate(d.year, d.month, d.day);
}

AttendanceOverview attendanceOverviewFromJson(Map<String, dynamic> j) {
  final t = j['totals'] as Map<String, dynamic>;
  final s = j['scans'] as Map<String, dynamic>;
  final c = j['cash'] as Map<String, dynamic>;
  return AttendanceOverview(
    from: _date(j['from']),
    to: _date(j['to']),
    totals: AttendanceTotals(
      lectures: _n(t['lectures']),
      expected: _n(t['expected']),
      present: _n(t['present']),
      late: _n(t['late']),
      absent: _n(t['absent']),
      excused: _n(t['excused']),
      byQr: _n(t['by_qr']),
      byCode: _n(t['by_code']),
      byManual: _n(t['by_manual']),
    ),
    scans: ScanTotals(
      total: _n(s['total']),
      accepted: _n(s['accepted']),
      duplicate: _n(s['duplicate']),
      refused: _n(s['refused']),
      byResult: {
        for (final e in (s['by_result'] as Map<String, dynamic>? ?? {}).entries)
          e.key: _n(e.value),
      },
    ),
    corrections: _n(j['corrections']),
    cash: CashTotals(
      receipts: _n(c['receipts']),
      recordedPiasters: _n(c['recorded_piasters']),
      voided: _n(c['voided']),
      voidedPiasters: _n(c['voided_piasters']),
    ),
    byCenter: [
      for (final r in (j['by_center'] as List<dynamic>? ?? const []))
        CenterAttendance(
          centerId: (r as Map<String, dynamic>)['center_id'] as String,
          centerName: r['center_name'] as String,
          isDemo: r['is_demo'] as bool? ?? false,
          present: _n(r['present']),
          late: _n(r['late']),
          absent: _n(r['absent']),
          excused: _n(r['excused']),
          scans: _n(r['scans']),
          refusedScans: _n(r['refused_scans']),
          cashPiasters: _n(r['cash_piasters']),
        ),
    ],
    daily: [
      for (final r in (j['daily'] as List<dynamic>? ?? const []))
        AttendanceDay(
          date: _date((r as Map<String, dynamic>)['date']),
          present: _n(r['present']),
          late: _n(r['late']),
          absent: _n(r['absent']),
          excused: _n(r['excused']),
        ),
    ],
  );
}

ScanLog scanLogFromJson(Map<String, dynamic> j) => ScanLog(
  total: _n(j['total']),
  rows: [
    for (final r in (j['rows'] as List<dynamic>? ?? const []))
      ScanLogEntry(
        id: _n((r as Map<String, dynamic>)['id']),
        at: DateTime.parse(r['at'] as String),
        centerName: r['center_name'] as String? ?? '',
        staff: r['staff'] as String?,
        method: r['method'] as String? ?? 'qr',
        result: r['result'] as String,
        classTitle: r['class_title'] as String?,
        sessionDate: r['session_date'] == null
            ? null
            : _date(r['session_date']),
      ),
  ],
);

/// What the server recorded for a scan, in words an administrator reads.
String scanResultLabel(String result) => switch (result) {
  'checked_in' => 'Checked in',
  'already_checked_in' => 'Repeated scan (already checked in)',
  'expired' => 'Refused: code expired',
  'invalid' => 'Refused: not a valid ticket',
  'code_wrong' => 'Refused: wrong typed code',
  'too_early' => 'Refused: lecture not open yet',
  'session_ended' => 'Refused: lecture ended',
  'not_confirmed' => 'Refused: booking not confirmed',
  'wrong_center' => 'Refused: ticket of another center',
  'session_not_found' => 'Refused: lecture not found',
  'not_valid' => 'Refused: account cannot attend',
  'not_found' => 'Refused: ticket not found',
  'too_many_attempts' => 'Refused: too many attempts',
  final other => 'Refused: ${other.replaceAll('_', ' ')}',
};

/// Scan results that are not a refusal.
bool scanAccepted(String result) =>
    result == 'checked_in' || result == 'already_checked_in';
