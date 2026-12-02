import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/ticket/ticket.dart';
import 'package:thanawia/data/ticket/ticket_repository.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/screen_size.dart';

// My ticket: what the screen shows for each state of the server's answer, how
// it renews the QR code, and what it does when the server cannot be reached.
// The signing and the checks are the server's (supabase/tests).

class _MovableClock implements Clock {
  _MovableClock(this.at);

  DateTime at;

  @override
  DateTime now() => at;
}

/// Answers from a queue (the last answer repeats) and counts the asks.
class _FakeTickets implements TicketRepository {
  _FakeTickets(this.answers);

  final List<Result<Ticket>> answers;
  int asks = 0;

  @override
  Future<Result<Ticket>> ticket({
    required BookingId bookingId,
    required CalendarDate date,
    required ClockTime start,
  }) async {
    final i = asks < answers.length ? asks : answers.length - 1;
    asks++;
    return answers[i];
  }
}

Ticket _t({
  TicketState state = TicketState.open,
  String? code = 'K7QM-4XPD',
  String? token = 'TQ1.token-one',
  AttendanceMark? attendance,
  int due = 40000,
  int paid = 0,
  bool demo = false,
}) => Ticket(
  bookingId: const BookingId('b1'),
  state: state,
  classTitle: 'Physics, Secondary 3',
  centerName: 'Nile Center',
  branchName: 'Maadi',
  address: '12 Demo Street',
  studentName: 'Sara Demo',
  date: CalendarDate(2026, 12, 5),
  start: ClockTime(16),
  end: ClockTime(17, 30),
  opensAt: DateTime.utc(2026, 12, 5, 13),
  startsAt: DateTime.utc(2026, 12, 5, 14),
  endsAt: DateTime.utc(2026, 12, 5, 15, 30),
  payment: TicketPayment(
    status: paid == 0 ? 'not_applicable' : 'partial',
    pricePiasters: 40000,
    paidPiasters: paid,
    duePiasters: due,
  ),
  token: state == TicketState.open ? token : null,
  code: state == TicketState.open ? code : null,
  attendance: attendance,
  isDemo: demo,
);

final _path = RoutePaths.ticket('b1', CalendarDate(2026, 12, 5), ClockTime(16));

Future<ProviderContainer> _open(
  WidgetTester tester,
  _FakeTickets fake, {
  _MovableClock? clock,
}) async {
  setPhoneScreen(tester, widthDp: 393, heightDp: 1400);
  final container = await startThanawia(
    tester,
    overrides: demoOverrides(tickets: fake, clock: clock),
  );
  container.read(appRouterProvider).go(_path);
  await tester.pumpAndSettle();
  return container;
}

/// Unmounts the app so the screen's timer is canceled before the test ends.
Future<void> _close(WidgetTester tester) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  await tester.pumpWidget(const SizedBox());
  container.dispose();
}

void main() {
  setUpAll(loadInterFont);

  testWidgets('an open ticket shows the QR code, the backup code and the fee', (
    tester,
  ) async {
    await _open(tester, _FakeTickets([Ok(_t())]));
    expect(find.text('Physics, Secondary 3'), findsOneWidget);
    expect(find.text('Ready to scan'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.byKey(const Key('ticket-code')), findsOneWidget);
    expect(find.text('K7QM-4XPD'), findsOneWidget);
    expect(
      find.text('Not paid yet: EGP 400 to pay in cash at the center.'),
      findsOneWidget,
    );
    expect(find.textContaining('Demo ticket'), findsNothing);
    await _close(tester);
  });

  testWidgets('the QR code is renewed on the server\'s schedule', (
    tester,
  ) async {
    final fake = _FakeTickets([
      Ok(_t()),
      Ok(_t(code: 'ZZZZ-1111', token: 'TQ1.token-two')),
    ]);
    await _open(tester, fake);
    expect(fake.asks, 1);
    expect(find.text('K7QM-4XPD'), findsOneWidget);
    await tester.pump(const Duration(seconds: 21));
    await tester.pump();
    expect(fake.asks, 2);
    expect(find.text('ZZZZ-1111'), findsOneWidget);
    expect(find.text('K7QM-4XPD'), findsNothing);
    await _close(tester);
  });

  testWidgets('a ticket that is not open yet shows no QR code', (tester) async {
    final fake = _FakeTickets([Ok(_t(state: TicketState.notOpen))]);
    await _open(tester, fake);
    expect(find.text('Not open yet'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
    expect(find.byKey(const Key('ticket-code')), findsNothing);
    await _close(tester);
  });

  testWidgets('the QR code appears by itself when the ticket opens', (
    tester,
  ) async {
    final fake = _FakeTickets([Ok(_t(state: TicketState.notOpen)), Ok(_t())]);
    await _open(tester, fake);
    expect(find.byType(QrImageView), findsNothing);
    await tester.pump(const Duration(seconds: 31));
    await tester.pump();
    expect(find.byType(QrImageView), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a live signal asks again at once and shows the attendance', (
    tester,
  ) async {
    final fake = _FakeTickets([
      Ok(_t()),
      Ok(_t(state: TicketState.checkedIn, attendance: AttendanceMark.present)),
    ]);
    final container = await _open(tester, fake);
    expect(find.byType(QrImageView), findsOneWidget);
    container.read(dataRevisionProvider.notifier).changed();
    await tester.pumpAndSettle();
    expect(fake.asks, 2);
    expect(find.text('Checked in'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
    // A finished state schedules nothing more.
    await tester.pump(const Duration(minutes: 5));
    expect(fake.asks, 2);
    await _close(tester);
  });

  testWidgets('an absent mark is shown plainly, with no QR code', (
    tester,
  ) async {
    await _open(
      tester,
      _FakeTickets([
        Ok(_t(state: TicketState.ended, attendance: AttendanceMark.absent)),
      ]),
    );
    expect(find.text('Marked absent'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
    await _close(tester);
  });

  testWidgets('cash received is shown separately from attendance', (
    tester,
  ) async {
    await _open(tester, _FakeTickets([Ok(_t(paid: 15000, due: 25000))]));
    expect(
      find.text(
        'Paid EGP 150 of EGP 400 in cash. EGP 250 still to pay at the center.',
      ),
      findsOneWidget,
    );
    expect(find.text('Ready to scan'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a demo ticket says it is a placeholder', (tester) async {
    await _open(tester, _FakeTickets([Ok(_t(demo: true))]));
    expect(find.textContaining('Demo ticket'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('no ticket for a lecture the student cannot see', (tester) async {
    await _open(tester, _FakeTickets([const Err(NotFoundFailure())]));
    expect(find.text('No ticket for this lecture'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
    await _close(tester);
  });

  testWidgets('offline: a clear message and Try again, which recovers', (
    tester,
  ) async {
    final fake = _FakeTickets([const Err(OfflineFailure()), Ok(_t())]);
    await _open(tester, fake);
    expect(find.text('You are offline'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a QR code is kept through a short outage, never past its life', (
    tester,
  ) async {
    final clock = _MovableClock(DateTime.utc(2026, 12, 5, 13, 30));
    final fake = _FakeTickets([
      Ok(_t()),
      const Err(OfflineFailure()),
      const Err(OfflineFailure()),
    ]);
    await _open(tester, fake, clock: clock);
    expect(find.byType(QrImageView), findsOneWidget);

    // A failed refresh within the code's life keeps it on screen.
    clock.at = clock.at.add(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 21));
    await tester.pump();
    expect(fake.asks, 2);
    expect(find.byType(QrImageView), findsOneWidget);

    // Past its life the stale code is dropped for a Retry state.
    clock.at = clock.at.add(const Duration(seconds: 200));
    await tester.pump(const Duration(seconds: 11));
    await tester.pump();
    expect(fake.asks, 3);
    expect(find.byType(QrImageView), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a malformed link goes back to the Schedule', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1400);
    final container = await startThanawia(tester);
    container.read(appRouterProvider).go('/tickets/abc/not-a-date/1600');
    await tester.pumpAndSettle();
    expect(find.text('My ticket'), findsNothing);
    expect(find.text('Schedule'), findsWidgets);
    await _close(tester);
  });
}
