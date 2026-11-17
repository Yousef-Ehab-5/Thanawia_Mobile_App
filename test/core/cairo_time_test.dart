import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/cairo_time.dart';
import 'package:thanawia/core/schedule_time.dart';

// Cairo time from UTC instants (ADR-002). Every instant here is UTC, so the
// results are the same on any machine, whatever its time zone.

void main() {
  group('offset', () {
    test('UTC+2 in winter, UTC+3 in summer', () {
      expect(
        cairoUtcOffset(DateTime.utc(2026, 1, 15, 12)),
        const Duration(hours: 2),
      );
      expect(
        cairoUtcOffset(DateTime.utc(2026, 7, 15, 12)),
        const Duration(hours: 3),
      );
      expect(
        cairoUtcOffset(DateTime.utc(2026, 11, 17, 12)),
        const Duration(hours: 2),
      );
    });

    test(
      'summer time starts on the last Friday of April at 00:00 Cairo time',
      () {
        // 24 Apr 2026 is the last Friday of April: 00:00 Cairo = 22:00 UTC on
        // the 23rd.
        expect(
          cairoUtcOffset(DateTime.utc(2026, 4, 23, 21, 59)),
          const Duration(hours: 2),
        );
        expect(
          cairoUtcOffset(DateTime.utc(2026, 4, 23, 22)),
          const Duration(hours: 3),
        );
      },
    );

    test('summer time ends on the last Thursday of October at 24:00 Cairo '
        'time', () {
      // 29 Oct 2026 is the last Thursday of October: 24:00 Cairo summer time =
      // 21:00 UTC.
      expect(
        cairoUtcOffset(DateTime.utc(2026, 10, 29, 20, 59)),
        const Duration(hours: 3),
      );
      expect(
        cairoUtcOffset(DateTime.utc(2026, 10, 29, 21)),
        const Duration(hours: 2),
      );
    });

    test('follows the rule in other years', () {
      // 2027: last Friday of April = 30 Apr; last Thursday of October = 28 Oct.
      expect(
        cairoUtcOffset(DateTime.utc(2027, 4, 29, 22)),
        const Duration(hours: 3),
      );
      expect(
        cairoUtcOffset(DateTime.utc(2027, 4, 29, 21, 59)),
        const Duration(hours: 2),
      );
      expect(
        cairoUtcOffset(DateTime.utc(2027, 10, 28, 21)),
        const Duration(hours: 2),
      );
    });
  });

  group('Cairo date', () {
    test('changes at midnight Cairo time, not UTC', () {
      expect(
        cairoDateOf(DateTime.utc(2026, 11, 17, 21, 59)),
        CalendarDate(2026, 11, 17),
      );
      expect(
        cairoDateOf(DateTime.utc(2026, 11, 17, 22)),
        CalendarDate(2026, 11, 18),
      );
      // Summer: midnight Cairo is 21:00 UTC.
      expect(
        cairoDateOf(DateTime.utc(2026, 7, 1, 20, 59)),
        CalendarDate(2026, 7, 1),
      );
      expect(
        cairoDateOf(DateTime.utc(2026, 7, 1, 21)),
        CalendarDate(2026, 7, 2),
      );
    });

    test('around the end of summer time', () {
      // 29 Oct 2026, 23:30 Cairo summer time = 20:30 UTC; after the change at
      // 21:00 UTC the clock reads 23:00 on the same day again.
      expect(
        cairoDateOf(DateTime.utc(2026, 10, 29, 20, 30)),
        CalendarDate(2026, 10, 29),
      );
      expect(
        cairoDateOf(DateTime.utc(2026, 10, 29, 21, 30)),
        CalendarDate(2026, 10, 29),
      );
      expect(
        cairoDateOf(DateTime.utc(2026, 10, 29, 22)),
        CalendarDate(2026, 10, 30),
      );
    });

    test('across the new year', () {
      expect(
        cairoDateOf(DateTime.utc(2026, 12, 31, 22, 30)),
        CalendarDate(2027, 1, 1),
      );
    });

    test('a local DateTime is treated as the instant it represents', () {
      final instant = DateTime.utc(2026, 11, 17, 22, 30);
      expect(cairoDateOf(instant.toLocal()), cairoDateOf(instant));
    });
  });
}
