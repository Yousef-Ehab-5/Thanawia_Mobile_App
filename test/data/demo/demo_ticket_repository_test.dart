import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_ticket_repository.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_rules.dart';
import 'package:thanawia/data/ticket/ticket.dart';

import '../../helpers/booking_fixtures.dart';

// The labelled demo ticket: it follows the same timing rule as the server (an
// hour before the lecture until its end) on the demo clock, and its QR text is
// a placeholder no center accepts.

(DemoBookingWorld, Booking) _confirmedBooking({bool confirm = true}) {
  final world = DemoBookingWorld(
    clock: FixedClock(DateTime.utc(2026, 11, 24, 10)),
  );
  final registration =
      (world.submit(
                RegistrationSubmission(
                  centerId: DemoIds.horizon,
                  form: formFixture(),
                  consent: fixtureConsent,
                  idempotencyKey: 'k-reg',
                ),
              )
              as RegistrationAccepted)
          .registration;
  world.confirmRegistration(registration.id);
  final outcome = world.requestBooking(
    BookingRequest(
      groupId: DemoIds.omarShoubra,
      periodId: world.periodIds(DemoIds.omarShoubra)[1],
      idempotencyKey: 'k-book',
    ),
  );
  final booking = (outcome as BookingRequested).booking;
  if (confirm) world.confirmBookingByCenter(booking.id);
  return (world, booking);
}

void main() {
  test(
    'the ticket opens an hour before the lecture and closes at its end',
    () async {
      final (world, booking) = _confirmedBooking();
      final repo = DemoTicketRepository(world);
      final session = world.bookingById(booking.id)!.sessions.first;

      Future<Ticket> ask() async =>
          (await repo.ticket(
                    bookingId: booking.id,
                    date: session.date,
                    start: session.start,
                  )
                  as Ok<Ticket>)
              .value;

      var t = await ask();
      expect(t.state, TicketState.notOpen);
      expect(t.token, isNull);
      expect(t.code, isNull);
      expect(t.isDemo, isTrue);

      // 59 minutes before: still closed; 61 minutes: open.
      world.advanceClock(
        session.startsAt.difference(world.clock.now()) -
            const Duration(minutes: 61),
      );
      expect((await ask()).state, TicketState.notOpen);
      world.advanceClock(const Duration(minutes: 2));
      t = await ask();
      expect(t.state, TicketState.open);
      expect(t.token, DemoTicketRepository.placeholderToken);
      expect(t.code, DemoTicketRepository.placeholderCode);

      world.advanceClock(session.endsAt.difference(world.clock.now()));
      t = await ask();
      expect(t.state, TicketState.ended);
      expect(t.token, isNull);
    },
  );

  test('a pending booking has no ticket', () async {
    final (world, booking) = _confirmedBooking(confirm: false);
    final repo = DemoTicketRepository(world);
    final session = world.bookingById(booking.id)!.sessions.first;
    final r = await repo.ticket(
      bookingId: booking.id,
      date: session.date,
      start: session.start,
    );
    expect((r as Err<Ticket>).failure, isA<NotFoundFailure>());
  });

  test('a lecture that is not in the booking has no ticket', () async {
    final (world, booking) = _confirmedBooking();
    final repo = DemoTicketRepository(world);
    final session = world.bookingById(booking.id)!.sessions.first;
    final r = await repo.ticket(
      bookingId: booking.id,
      date: session.date.addDays(1),
      start: session.start,
    );
    expect((r as Err<Ticket>).failure, isA<NotFoundFailure>());
  });
}
