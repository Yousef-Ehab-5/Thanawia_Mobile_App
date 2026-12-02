import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/ticket/ticket.dart';

/// The server's answer of `my_ticket` as a [Result]: a [Ticket], or a failure
/// (`not_found`, `not_confirmed` and `session_not_found` all mean there is no
/// ticket the student may see). Pure, so it is tested without a database.
Result<Ticket> ticketFromAnswer(Map<String, Object?> answer, BookingId id) {
  if (answer['outcome'] != 'ticket') return const Err(NotFoundFailure());
  try {
    final detail = (answer['detail']! as Map).cast<String, Object?>();
    final session = (detail['session']! as Map).cast<String, Object?>();
    final attendance = detail['attendance'] == null
        ? null
        : (detail['attendance']! as Map).cast<String, Object?>();
    final payment = (detail['payment']! as Map).cast<String, Object?>();
    return Ok(
      Ticket(
        bookingId: id,
        state: switch (answer['state']) {
          'open' => TicketState.open,
          'checked_in' => TicketState.checkedIn,
          'ended' => TicketState.ended,
          _ => TicketState.notOpen,
        },
        classTitle: detail['class_title'] as String? ?? 'Class',
        centerName: detail['center_name'] as String? ?? 'Center',
        studentName: _clean(detail['student_name']),
        grade: _clean(detail['grade']),
        branchName: _clean(detail['branch_name']),
        address: _clean(detail['address']),
        date: _date(session['date']! as String),
        start: _time(session['start']! as String),
        end: _time(session['end']! as String),
        opensAt: _instant(answer['opens_at']),
        startsAt: _instant(answer['starts_at']),
        endsAt: _instant(answer['ends_at']),
        payment: TicketPayment(
          status: payment['status'] as String? ?? 'not_applicable',
          pricePiasters: (payment['price_piasters'] as num?)?.toInt() ?? 0,
          paidPiasters: (payment['paid_piasters'] as num?)?.toInt() ?? 0,
          duePiasters: (payment['due_piasters'] as num?)?.toInt() ?? 0,
        ),
        token: answer['token'] as String?,
        code: answer['code'] as String?,
        attendance: AttendanceMark.fromCode(attendance?['status'] as String?),
        attendanceAt: attendance?['at'] == null
            ? null
            : _instant(attendance!['at']),
        refreshSeconds: (answer['refresh_seconds'] as num?)?.toInt() ?? 20,
      ),
    );
  } on Object catch (error) {
    return Err(UnexpectedFailure('ticket format: $error'));
  }
}

String? _clean(Object? value) {
  final text = (value as String?)?.trim();
  return text == null || text.isEmpty ? null : text;
}

DateTime _instant(Object? value) => DateTime.parse(value! as String).toUtc();

CalendarDate _date(String value) {
  final p = value.substring(0, 10).split('-');
  return CalendarDate(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

ClockTime _time(String value) {
  final p = value.split(':');
  return ClockTime(int.parse(p[0]), int.parse(p[1]));
}
