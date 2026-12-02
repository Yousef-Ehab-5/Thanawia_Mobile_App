import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/ticket/ticket.dart';
import 'package:thanawia/data/ticket/ticket_repository.dart';

/// Demo [TicketRepository] over the simulated world: a clearly labelled local
/// simulation. Its "QR" text is a fixed placeholder that **no center accepts**
/// (nothing is signed, nothing is checked, nothing is recorded), so the screen
/// can be reviewed without a server. The timing rules (an hour before the
/// lecture until its end) follow the same clock as the rest of the demo.
final class DemoTicketRepository implements TicketRepository {
  const DemoTicketRepository(this._world);

  final DemoBookingWorld _world;

  /// The text the demo draws as its QR: obviously not a ticket.
  static const String placeholderToken = 'THANAWIA-DEMO-TICKET-NOT-VALID';
  static const String placeholderCode = 'DEMO-0000';

  @override
  Future<Result<Ticket>> ticket({
    required BookingId bookingId,
    required CalendarDate date,
    required ClockTime start,
  }) async {
    final details = _world.bookingById(bookingId);
    if (details == null || details.booking.status != BookingStatus.confirmed) {
      return const Err(NotFoundFailure());
    }
    PeriodSession? session;
    for (final s in details.sessions) {
      if (s.date == date && s.start == start) session = s;
    }
    if (session == null) return const Err(NotFoundFailure());

    final now = _world.clock.now();
    final opensAt = session.startsAt.subtract(const Duration(minutes: 60));
    final state = now.isBefore(opensAt)
        ? TicketState.notOpen
        : !now.isBefore(session.endsAt)
        ? TicketState.ended
        : TicketState.open;
    final group = _world.groupSummary(details.booking.groupId);
    final price = details.period.price.piasters;
    return Ok(
      Ticket(
        bookingId: bookingId,
        state: state,
        classTitle: group?.title ?? 'Class',
        centerName: group?.centerName ?? 'Center',
        branchName: group?.branchName,
        date: date,
        start: start,
        end: session.end,
        opensAt: opensAt,
        startsAt: session.startsAt,
        endsAt: session.endsAt,
        payment: TicketPayment(
          status: 'not_applicable',
          pricePiasters: price,
          paidPiasters: 0,
          duePiasters: price,
        ),
        token: state == TicketState.open ? placeholderToken : null,
        code: state == TicketState.open ? placeholderCode : null,
        isDemo: true,
      ),
    );
  }
}
