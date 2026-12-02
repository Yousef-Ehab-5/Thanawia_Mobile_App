import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/ticket/ticket.dart';
import 'package:thanawia/data/ticket/ticket_json.dart';
import 'package:thanawia/display/ticket_display.dart';
import 'package:thanawia/features/ticket/presentation/ticket_notifier.dart';

// The ticket's pure parts: the server's answer as a model, the strings the
// screen shows, and what a link may name. The signing itself is the server's
// and is covered by supabase/tests/tickets_attendance_test.sql.

Map<String, Object?> _answer({
  String state = 'open',
  Map<String, Object?>? attendance,
  Map<String, Object?>? payment,
  bool withToken = true,
}) => {
  'outcome': 'ticket',
  'state': state,
  'opens_at': '2026-12-05T13:00:00+00:00',
  'starts_at': '2026-12-05T14:00:00+00:00',
  'ends_at': '2026-12-05T15:30:00+00:00',
  'token': withToken ? 'TQ1.abc' : null,
  'code': withToken ? 'K7QM-4XPD' : null,
  'refresh_seconds': 20,
  'valid_seconds': 150,
  'detail': {
    'booking_id': 'b1',
    'student_name': 'Sara Demo',
    'grade': 'Secondary 3',
    'class_title': 'Physics, Secondary 3',
    'center_name': 'Nile Center',
    'branch_name': 'Maadi',
    'address': '12 Demo Street',
    'session': {'date': '2026-12-05', 'start': '16:00', 'end': '17:30'},
    'attendance': attendance,
    'payment':
        payment ??
        {
          'status': 'not_applicable',
          'price_piasters': 40000,
          'paid_piasters': 0,
          'due_piasters': 40000,
        },
  },
};

Ticket _ticket(Map<String, Object?> answer) =>
    (ticketFromAnswer(answer, const BookingId('b1')) as Ok<Ticket>).value;

void main() {
  group('ticketFromAnswer', () {
    test('maps an open ticket with its code and lecture', () {
      final t = _ticket(_answer());
      expect(t.state, TicketState.open);
      expect(t.token, 'TQ1.abc');
      expect(t.code, 'K7QM-4XPD');
      expect(t.date, CalendarDate(2026, 12, 5));
      expect(t.start, ClockTime(16));
      expect(t.end, ClockTime(17, 30));
      expect(t.opensAt, DateTime.utc(2026, 12, 5, 13));
      expect(t.studentName, 'Sara Demo');
      expect(t.payment.duePiasters, 40000);
      expect(t.isDemo, isFalse);
    });

    test('a ticket that is not open carries no QR text', () {
      final t = _ticket(_answer(state: 'not_open', withToken: false));
      expect(t.state, TicketState.notOpen);
      expect(t.token, isNull);
      expect(t.code, isNull);
    });

    test('reads the attendance the center recorded', () {
      final t = _ticket(
        _answer(
          state: 'checked_in',
          withToken: false,
          attendance: {
            'status': 'late',
            'method': 'qr',
            'at': '2026-12-05T14:20:00+00:00',
          },
        ),
      );
      expect(t.state, TicketState.checkedIn);
      expect(t.attendance, AttendanceMark.late);
      expect(t.attendanceAt, DateTime.utc(2026, 12, 5, 14, 20));
    });

    for (final reason in ['not_found', 'not_confirmed', 'session_not_found']) {
      test('"$reason" is no ticket for the student', () {
        final r = ticketFromAnswer({'reason': reason}, const BookingId('b1'));
        expect(r, isA<Err<Ticket>>());
        expect((r as Err<Ticket>).failure, isA<NotFoundFailure>());
      });
    }

    test('a malformed answer is an unexpected failure, not a crash', () {
      final r = ticketFromAnswer({'outcome': 'ticket'}, const BookingId('b1'));
      expect((r as Err<Ticket>).failure, isA<UnexpectedFailure>());
    });
  });

  group('ticketDisplay', () {
    test('an open ticket shows the QR text and the backup code', () {
      final d = ticketDisplay(_ticket(_answer()));
      expect(d.qrText, 'TQ1.abc');
      expect(d.code, 'K7QM-4XPD');
      expect(d.statusLabel, 'Ready to scan');
      expect(d.when, 'Sat 5 Dec · 4:00–5:30 PM');
      expect(d.where, 'Nile Center · Maadi');
      expect(d.studentLine, 'Sara Demo · Secondary 3');
    });

    test('a ticket that is not open says when it opens and shows no code', () {
      final d = ticketDisplay(
        _ticket(_answer(state: 'not_open', withToken: false)),
      );
      expect(d.qrText, isNull);
      expect(d.code, isNull);
      expect(d.statusLabel, 'Not open yet');
      expect(d.explanation, contains('3:00 PM'));
    });

    test('never shows a QR text for a ticket that is not open', () {
      // Even if a token were present, only the open state may draw it.
      final t = _ticket(_answer(state: 'ended'));
      final d = ticketDisplay(t);
      expect(d.qrText, isNull);
      expect(d.code, isNull);
    });

    test('checked in, late, absent and excused read differently', () {
      TicketDisplay show(String state, String status) => ticketDisplay(
        _ticket(
          _answer(
            state: state,
            withToken: false,
            attendance: {'status': status, 'method': 'manual', 'at': null},
          ),
        ),
      );
      expect(show('checked_in', 'present').statusLabel, 'Checked in');
      expect(show('checked_in', 'late').statusLabel, 'Checked in late');
      expect(show('ended', 'absent').statusLabel, 'Marked absent');
      expect(show('ended', 'excused').statusLabel, 'Excused');
      expect(show('ended', 'absent').tone, TicketTone.error);
    });

    test('an ended lecture with no record is not called absent', () {
      final d = ticketDisplay(_ticket(_answer(state: 'ended')));
      expect(d.statusLabel, 'Lecture ended');
    });

    test('payment is in cash at the center and separate from attendance', () {
      TicketDisplay pay(int paid) => ticketDisplay(
        _ticket(
          _answer(
            payment: {
              'status': paid == 0
                  ? 'not_applicable'
                  : paid == 40000
                  ? 'received'
                  : 'partial',
              'price_piasters': 40000,
              'paid_piasters': paid,
              'due_piasters': 40000 - paid,
            },
          ),
        ),
      );
      expect(
        pay(0).paymentLine,
        'Not paid yet: EGP 400 to pay in cash at the center.',
      );
      expect(
        pay(15000).paymentLine,
        'Paid EGP 150 of EGP 400 in cash. EGP 250 still to pay at the center.',
      );
      expect(pay(40000).paymentLine, 'Paid in cash at the center: EGP 400.');
    });
  });

  group('parseTicketKey', () {
    Map<String, String> params(String id, String date, String start) => {
      'bookingId': id,
      'date': date,
      'start': start,
    };

    test('reads a well-formed link', () {
      final k = parseTicketKey(params('abc-123', '2026-12-05', '1600'))!;
      expect(k.bookingId, const BookingId('abc-123'));
      expect(k.date, CalendarDate(2026, 12, 5));
      expect(k.start, ClockTime(16));
    });

    test('refuses anything that is not a booking, a date and a time', () {
      expect(parseTicketKey(params('a b', '2026-12-05', '1600')), isNull);
      expect(parseTicketKey(params('x', '2026-13-05', '1600')), isNull);
      expect(parseTicketKey(params('x', '2026-02-30', '1600')), isNull);
      expect(parseTicketKey(params('x', '2026-12-05', '2460')), isNull);
      expect(parseTicketKey(params('x', '2026-12-05', '16:00')), isNull);
      expect(parseTicketKey(params('x/../y', '2026-12-05', '1600')), isNull);
      expect(parseTicketKey({'bookingId': 'x'}), isNull);
    });
  });
}
