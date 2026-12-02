import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/supabase/supabase_student_records.dart';
import 'package:thanawia/data/ticket/ticket.dart';
import 'package:thanawia/data/ticket/ticket_json.dart';
import 'package:thanawia/data/ticket/ticket_repository.dart';

/// [TicketRepository] over the database function `my_ticket` (migration 31).
/// The server checks that the booking is the signed-in student's and
/// confirmed, decides whether the ticket is open and signs the QR text; this
/// class only asks and maps the answer.
final class SupabaseTicketRepository implements TicketRepository {
  SupabaseTicketRepository(this._records);

  final StudentRecords _records;

  @override
  Future<Result<Ticket>> ticket({
    required BookingId bookingId,
    required CalendarDate date,
    required ClockTime start,
  }) async {
    try {
      _records.requireStudent();
      final answer = await _records.call('my_ticket', {
        'p_booking_id': bookingId.value,
        'p_date': date.toString(),
        'p_start': '${start.toString()}:00',
      });
      return ticketFromAnswer(answer, bookingId);
    } on Object catch (error) {
      return Err(catalogFailure(error));
    }
  }
}
