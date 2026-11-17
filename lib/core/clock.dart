import 'package:thanawia/core/schedule_time.dart';

/// The source of the current time (CLAUDE.md: no `DateTime.now()` in logic).
///
/// Logic receives a [Clock] so tests can fix "now". The real [SystemClock] is
/// created once in `bootstrap.dart` and injected through Riverpod.
abstract interface class Clock {
  /// The current local date and time.
  DateTime now();
}

/// Extensions on [Clock].
extension ClockDates on Clock {
  /// Today's date in Cairo.
  ///
  /// The device's local time is treated as Cairo time: the pilot's students and
  /// parents are in Egypt, where devices use Africa/Cairo. Once the backend is
  /// connected (Phase 7) the server decides which schedule slots are current,
  /// using Africa/Cairo explicitly.
  CalendarDate today() => CalendarDate.fromDateTime(now());
}

/// The device clock. The only place in the app that calls `DateTime.now()`.
final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}

/// A clock that always returns the same moment. Used by tests.
final class FixedClock implements Clock {
  const FixedClock(this.fixedNow);

  final DateTime fixedNow;

  @override
  DateTime now() => fixedNow;
}
