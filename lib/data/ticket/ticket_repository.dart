import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/ticket/ticket.dart';

/// The student's ticket for one lecture of a confirmed booking.
///
/// An interface with a labelled `Demo…` implementation and a `Supabase…` one
/// that asks the database function `my_ticket`. The server decides whether
/// the ticket exists, whether it is open and what the QR text is; the app only
/// shows it. A booking that is not the student's, not confirmed, or a lecture
/// that is not in it all answer [NotFoundFailure].
abstract interface class TicketRepository {
  Future<Result<Ticket>> ticket({
    required BookingId bookingId,
    required CalendarDate date,
    required ClockTime start,
  });
}

/// The ticket repository. Throws until overridden (ADR-001).
final ticketRepositoryProvider = Provider<TicketRepository>(
  (ref) => throw UnimplementedError(
    'ticketRepositoryProvider must be overridden in bootstrap.dart or in the '
    'test.',
  ),
);
