import 'package:thanawia/core/cairo_time.dart';
import 'package:thanawia/core/schedule_time.dart';

/// The source of the current time (CLAUDE.md: no `DateTime.now()` in logic).
///
/// Logic receives a [Clock] so tests can fix "now". The real [SystemClock] is
/// created once in `bootstrap.dart` and injected through Riverpod.
abstract interface class Clock {
  /// The current instant, in UTC.
  ///
  /// It is an instant, not a wall-clock time: dates and times for the student
  /// are always derived in Cairo time (see [ClockDates.today]), never in the
  /// device's time zone.
  DateTime now();
}

/// Extensions on [Clock].
extension ClockDates on Clock {
  /// Today's date in Cairo (Africa/Cairo), whatever the device's time zone.
  /// Used, for example, to decide which schedule slots are current.
  CalendarDate today() => cairoDateOf(now());
}

/// The device clock. The only place in the app that calls `DateTime.now()`.
final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now().toUtc();
}

/// A clock that always returns the same instant. Used by tests; pass a
/// `DateTime.utc(…)` so results don't depend on the test machine's time zone.
final class FixedClock implements Clock {
  const FixedClock(this.fixedNow);

  final DateTime fixedNow;

  @override
  DateTime now() => fixedNow;
}
