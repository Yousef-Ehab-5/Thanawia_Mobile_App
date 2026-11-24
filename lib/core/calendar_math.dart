import 'package:thanawia/core/schedule_time.dart';

/// Calendar arithmetic on [CalendarDate] (pure Dart). All of it is on civil
/// dates, so it is the same in every time zone.
extension CalendarDateMath on CalendarDate {
  DateTime get _utc => DateTime.utc(year, month, day);

  /// The day of the week, in Thanawia's order (Saturday first).
  Weekday get weekday => switch (_utc.weekday) {
    DateTime.saturday => Weekday.saturday,
    DateTime.sunday => Weekday.sunday,
    DateTime.monday => Weekday.monday,
    DateTime.tuesday => Weekday.tuesday,
    DateTime.wednesday => Weekday.wednesday,
    DateTime.thursday => Weekday.thursday,
    _ => Weekday.friday,
  };

  /// This date moved by [days] (negative moves back).
  CalendarDate addDays(int days) =>
      CalendarDate.fromDateTime(_utc.add(Duration(days: days)));

  /// Whole days from this date to [other] (negative when [other] is earlier).
  int daysUntil(CalendarDate other) => other._utc.difference(_utc).inDays;

  /// The first day of this date's month.
  CalendarDate get firstOfMonth => CalendarDate(year, month, 1);

  /// The last day of this date's month.
  CalendarDate get lastOfMonth =>
      CalendarDate.fromDateTime(DateTime.utc(year, month + 1, 0));

  /// The first day of the following month.
  CalendarDate get firstOfNextMonth => lastOfMonth.addDays(1);

  bool isOnOrBefore(CalendarDate other) => !isAfter(other);
  bool isOnOrAfter(CalendarDate other) => !isBefore(other);
}

/// Every date from [first] to [last], both included; empty when [last] is
/// before [first].
Iterable<CalendarDate> datesFromTo(
  CalendarDate first,
  CalendarDate last,
) sync* {
  var date = first;
  while (date.isOnOrBefore(last)) {
    yield date;
    date = date.addDays(1);
  }
}
