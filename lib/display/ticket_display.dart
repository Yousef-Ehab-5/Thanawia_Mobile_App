import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/names.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/ticket/ticket.dart';
import 'package:thanawia/display/proto_format.dart';

/// How strongly a status line is stressed. The screen maps it to a badge tone.
enum TicketTone { neutral, info, success, warning, error }

/// A ticket as the My Ticket screen shows it: every string is built here, so
/// the screen only lays it out.
final class TicketDisplay with ValueEquality {
  const TicketDisplay({
    required this.title,
    required this.where,
    required this.when,
    required this.statusLabel,
    required this.tone,
    required this.explanation,
    required this.paymentLine,
    required this.paymentSemantic,
    this.studentLine,
    this.address,
    this.qrText,
    this.code,
    this.isDemo = false,
  });

  /// The class, e.g. "Physics, Secondary 3".
  final String title;

  /// "Nile Learning Center · Maadi branch".
  final String where;

  /// "Sat 5 Dec · 4:00–5:30 PM".
  final String when;
  final String statusLabel;
  final TicketTone tone;

  /// What to do now, in one or two sentences.
  final String explanation;
  final String paymentLine;
  final String paymentSemantic;
  final String? studentLine;
  final String? address;

  /// The text to draw as a QR code; `null` unless the ticket is open.
  final String? qrText;

  /// The code to read out at the desk; `null` unless the ticket is open.
  final String? code;
  final bool isDemo;

  @override
  List<Object?> get props => [
    title,
    where,
    when,
    statusLabel,
    tone,
    explanation,
    paymentLine,
    paymentSemantic,
    studentLine,
    address,
    qrText,
    code,
    isDemo,
  ];
}

/// Builds the display values of [ticket].
TicketDisplay ticketDisplay(Ticket ticket) {
  final (label, tone, text) = switch (ticket.state) {
    TicketState.notOpen => (
      'Not open yet',
      TicketTone.neutral,
      'Your QR code appears an hour before the lecture, at '
          '${fmtInstant(ticket.opensAt)}.',
    ),
    TicketState.open => (
      'Ready to scan',
      TicketTone.info,
      'Show this QR code at the center. If it cannot be scanned, read the '
          'code below to the staff. The QR code changes every few seconds, so '
          'a screenshot will not work.',
    ),
    TicketState.checkedIn => _checkedIn(ticket),
    TicketState.ended => _ended(ticket),
  };
  final branch = ticket.branchName;
  return TicketDisplay(
    title: ticket.classTitle,
    where: branch == null || sameName(branch, ticket.centerName)
        ? ticket.centerName
        : '${ticket.centerName} · $branch',
    when: '${fmtDate(ticket.date)} · ${fmtRange(ticket.start, ticket.end)}',
    statusLabel: label,
    tone: tone,
    explanation: text,
    paymentLine: _paymentLine(ticket.payment),
    paymentSemantic: 'Payment: ${_paymentLine(ticket.payment)}',
    studentLine: _studentLine(ticket),
    address: ticket.address,
    qrText: ticket.state == TicketState.open ? ticket.token : null,
    code: ticket.state == TicketState.open ? ticket.code : null,
    isDemo: ticket.isDemo,
  );
}

(String, TicketTone, String) _checkedIn(Ticket t) {
  final at = t.attendanceAt == null ? '' : ' at ${fmtInstant(t.attendanceAt!)}';
  return switch (t.attendance) {
    AttendanceMark.late => (
      'Checked in late',
      TicketTone.warning,
      'You were marked late$at. Nothing more to do.',
    ),
    _ => (
      'Checked in',
      TicketTone.success,
      'You were marked present$at. Nothing more to do.',
    ),
  };
}

(String, TicketTone, String) _ended(Ticket t) => switch (t.attendance) {
  AttendanceMark.absent => (
    'Marked absent',
    TicketTone.error,
    'The center recorded that you were absent. Ask the center if this is a '
        'mistake.',
  ),
  AttendanceMark.excused => (
    'Excused',
    TicketTone.neutral,
    'The center recorded your absence as excused.',
  ),
  _ => (
    'Lecture ended',
    TicketTone.neutral,
    'This lecture is over. Attendance can no longer be scanned. Ask the '
        'center if you were there and are not marked.',
  ),
};

String _paymentLine(TicketPayment p) {
  if (p.pricePiasters == 0) return 'No fee recorded for this class.';
  final price = Money.piasters(p.pricePiasters);
  final paid = Money.piasters(p.paidPiasters);
  final due = Money.piasters(p.duePiasters);
  if (p.isSettled) return 'Paid in cash at the center: $paid.';
  if (p.paidPiasters == 0) {
    return 'Not paid yet: $price to pay in cash at the center.';
  }
  return 'Paid $paid of $price in cash. $due still to pay at the center.';
}

String? _studentLine(Ticket t) {
  final parts = [
    if (t.studentName != null) t.studentName!,
    if (t.grade != null) t.grade!,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
