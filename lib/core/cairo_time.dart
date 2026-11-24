import 'package:thanawia/core/schedule_time.dart';

// Cairo (Africa/Cairo) civil time, computed from an instant without relying on
// the device's time zone (owner decision, Step 6 review; strategy:
// docs/decisions/ADR-002-time-zone.md).
//
// Egypt's rules, as in the IANA time zone database since 2023:
// - standard time UTC+2;
// - summer time UTC+3 from the last Friday of April at 00:00 (local) to the
//   last Thursday of October at 24:00 (local).
// Egypt observed no summer time from 2015 to 2022; the app has no data from
// before 2026, so earlier years use UTC+2.
//
// If Egypt changes its rules, update this file and its tests: it is the only
// place in the app that knows them. From Phase 7 the server decides which
// schedule slots are current, using PostgreSQL's own Africa/Cairo rules.

/// Cairo's offset from UTC at [instant].
Duration cairoUtcOffset(DateTime instant) => _isCairoSummerTime(instant.toUtc())
    ? const Duration(hours: 3)
    : const Duration(hours: 2);

/// The instant (UTC) at which the Cairo wall clock reads [time] on [date].
///
/// Used for session starts and booking deadlines, which are Cairo times. At the
/// two yearly changes of summer time a wall-clock time can be skipped or
/// repeated; the offset in force an hour and a half earlier is used, which is
/// correct for every ordinary class time.
DateTime cairoInstant(CalendarDate date, ClockTime time) {
  final wall = DateTime.utc(
    date.year,
    date.month,
    date.day,
    time.hour,
    time.minute,
  );
  return wall.subtract(cairoUtcOffset(wall.subtract(const Duration(hours: 2))));
}

/// The calendar date in Cairo at [instant], whatever the device's time zone.
CalendarDate cairoDateOf(DateTime instant) {
  final cairoWallClock = instant.toUtc().add(cairoUtcOffset(instant));
  return CalendarDate(
    cairoWallClock.year,
    cairoWallClock.month,
    cairoWallClock.day,
  );
}

bool _isCairoSummerTime(DateTime utc) {
  final year = utc.year;
  if (year < 2023) return false;
  // Last Friday of April, 00:00 Cairo standard time (UTC+2) = 22:00 UTC the
  // day before.
  final start = DateTime.utc(
    year,
    4,
    _lastWeekdayOfMonth(year, 4, DateTime.friday),
  ).subtract(const Duration(hours: 2));
  // Last Thursday of October, 24:00 Cairo summer time (UTC+3) = 21:00 UTC.
  final end = DateTime.utc(
    year,
    10,
    _lastWeekdayOfMonth(year, 10, DateTime.thursday),
  ).add(const Duration(hours: 21));
  return !utc.isBefore(start) && utc.isBefore(end);
}

/// Day of the month of the last [weekday] (DateTime.monday … DateTime.sunday).
int _lastWeekdayOfMonth(int year, int month, int weekday) {
  final lastDay = DateTime.utc(year, month + 1, 0);
  return lastDay.day - (lastDay.weekday - weekday) % 7;
}
