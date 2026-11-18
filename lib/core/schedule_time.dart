/// Days of the week in Thanawia's display order: **Saturday first** (decision
/// P2-d, the Egyptian school week). Sorting by [index] gives that order.
enum Weekday { saturday, sunday, monday, tuesday, wednesday, thursday, friday }

/// A wall-clock time of day in Cairo (Africa/Cairo), to the minute, e.g. 18:00.
///
/// Weekly class times are local times, so no time-zone conversion is involved.
final class ClockTime implements Comparable<ClockTime> {
  /// Throws [ArgumentError] unless 0 ≤ [hour] ≤ 23 and 0 ≤ [minute] ≤ 59.
  ClockTime(this.hour, [this.minute = 0]) {
    if (hour < 0 || hour > 23) {
      throw ArgumentError.value(hour, 'hour', 'must be 0-23');
    }
    if (minute < 0 || minute > 59) {
      throw ArgumentError.value(minute, 'minute', 'must be 0-59');
    }
  }

  final int hour;
  final int minute;

  int get minutesSinceMidnight => hour * 60 + minute;

  /// The hour on a 12-hour clock: 1–12 (midnight and noon are 12).
  int get hour12 => hour % 12 == 0 ? 12 : hour % 12;

  /// True from noon to 23:59 ("PM").
  bool get isPm => hour >= 12;

  bool isBefore(ClockTime other) => compareTo(other) < 0;
  bool isAfter(ClockTime other) => compareTo(other) > 0;

  @override
  int compareTo(ClockTime other) =>
      minutesSinceMidnight.compareTo(other.minutesSinceMidnight);

  @override
  bool operator ==(Object other) =>
      other is ClockTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// A calendar date without a time, e.g. a verification date or the last day a
/// schedule slot is valid.
final class CalendarDate implements Comparable<CalendarDate> {
  /// Throws [ArgumentError] if the date does not exist (e.g. 30 February).
  CalendarDate(this.year, this.month, this.day) {
    final check = DateTime.utc(year, month, day);
    if (check.year != year || check.month != month || check.day != day) {
      throw ArgumentError('Invalid date: $year-$month-$day');
    }
  }

  /// The calendar date of [dateTime] in its own time zone (local or UTC).
  /// For "today" in Cairo use `Clock.today()`, never this on a device time.
  factory CalendarDate.fromDateTime(DateTime dateTime) =>
      CalendarDate(dateTime.year, dateTime.month, dateTime.day);

  final int year;
  final int month;
  final int day;

  bool isBefore(CalendarDate other) => compareTo(other) < 0;
  bool isAfter(CalendarDate other) => compareTo(other) > 0;

  @override
  int compareTo(CalendarDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      other is CalendarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}
