import 'package:thanawia/core/cairo_time.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/models/schedule_slot.dart';

// Plain-English formatting for the prototype screens: dates, times, statuses
// and seat wording, all in Africa/Cairo. (The approved screens use l10n; the
// prototype screens keep their words in one place so they can be moved there.)

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const _days = {
  Weekday.saturday: 'Sat',
  Weekday.sunday: 'Sun',
  Weekday.monday: 'Mon',
  Weekday.tuesday: 'Tue',
  Weekday.wednesday: 'Wed',
  Weekday.thursday: 'Thu',
  Weekday.friday: 'Fri',
};

/// "Sun 6 Dec".
String fmtDate(CalendarDate d) =>
    '${_days[d.weekday]} ${d.day} ${_months[d.month - 1]}';

/// "6 Dec 2026".
String fmtDateYear(CalendarDate d) =>
    '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "Sat", "Sun"...: the short weekday of [d].
String fmtWeekdayShort(CalendarDate d) => _days[d.weekday]!;

/// "4:00 PM".
String fmtTime(ClockTime t) =>
    '${t.hour12}:${t.minute.toString().padLeft(2, '0')} ${t.isPm ? 'PM' : 'AM'}';

/// "4:00–5:30 PM" (both PM) or "11:00 AM–12:30 PM".
String fmtRange(ClockTime start, ClockTime end) {
  if (start.isPm == end.isPm) {
    return '${start.hour12}:${start.minute.toString().padLeft(2, '0')}–'
        '${fmtTime(end)}';
  }
  return '${fmtTime(start)}–${fmtTime(end)}';
}

/// "Sun 6 Dec, 4:00 PM" for an instant, in Cairo.
String fmtInstant(DateTime instant) {
  final utc = instant.toUtc().add(cairoUtcOffset(instant));
  final date = CalendarDate(utc.year, utc.month, utc.day);
  final time = ClockTime(utc.hour, utc.minute);
  return '${fmtDate(date)}, ${fmtTime(time)}';
}

/// "Sun & Tue · 4:00–5:30 PM" for a group's slots.
String fmtSlots(List<ScheduleSlot> slots) {
  if (slots.isEmpty) return 'Schedule to be announced';
  final sorted = [...slots]..sort();
  return sorted
      .map((s) => '${_days[s.day]} ${fmtRange(s.start, s.end)}')
      .join(' · ');
}

/// One line per weekly slot, for a label-and-value row.
String fmtSlotLines(List<ScheduleSlot> slots) {
  if (slots.isEmpty) return 'Schedule to be announced';
  final sorted = [...slots]..sort();
  return sorted
      .map((s) => '${_days[s.day]} ${fmtRange(s.start, s.end)}')
      .join('\n');
}

/// "8 sessions".
String fmtSessions(int n) => n == 1 ? '1 session' : '$n sessions';

/// The wording of a seat count (quota model): only for a pool Thanawia can
/// account for.
String fmtSeats(SeatAvailability a) => switch (a) {
  SeatsAvailable(:final count) =>
    count == 1
        ? '1 seat available through Thanawia'
        : '$count seats available through Thanawia',
  NoSeatsLeft() => 'No seats left through Thanawia',
  AvailabilityNotConfirmed() => 'Seat availability not confirmed',
  NotOpenYet(:final opensOn) => 'Booking opens ${fmtDate(opensOn)}',
  BookingClosed(:final reason) => switch (reason) {
    ClosedReason.joiningClosed => 'Joining is closed',
    ClosedReason.ended => 'This period has ended',
    ClosedReason.closedByCenter => 'Closed by the center',
  },
  BookingNotEnabled() => 'Booking is not available for this class yet',
};

/// "per month" / "per course" / "per lecture".
String fmtUnit(PeriodKind kind) => switch (kind) {
  PeriodKind.month => 'month',
  PeriodKind.course => 'course',
  PeriodKind.lecture => 'lecture',
};

String registrationStatusLabel(Registration r) => switch (r.status) {
  RegistrationStatus.pending =>
    r.correctionRequested ? 'Correction requested' : 'Pending review',
  RegistrationStatus.confirmed => 'Confirmed',
  RegistrationStatus.rejected => 'Not approved',
  RegistrationStatus.canceled => 'Canceled',
};

String bookingViewLabel(BookingView v) => switch (v) {
  BookingView.awaiting => 'Awaiting confirmation',
  BookingView.confirmed => 'Confirmed',
  BookingView.rejected => 'Not approved',
  BookingView.canceled => 'Canceled',
  BookingView.expired => 'Expired',
  BookingView.completed => 'Completed',
};

/// "Mon 7 Dec" style heading for a [CalendarDate] relative to [today].
String fmtDayHeading(CalendarDate d, CalendarDate today) {
  final diff = today.daysUntil(d);
  if (diff == 0) return 'Today · ${fmtDate(d)}';
  if (diff == 1) return 'Tomorrow · ${fmtDate(d)}';
  return fmtDate(d);
}
