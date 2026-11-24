import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/cairo_time.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/schedule_time.dart';

void main() {
  group('CalendarDate arithmetic', () {
    test('weekday follows Thanawia order (Saturday first)', () {
      expect(CalendarDate(2026, 11, 21).weekday, Weekday.saturday);
      expect(CalendarDate(2026, 11, 22).weekday, Weekday.sunday);
      expect(CalendarDate(2026, 11, 27).weekday, Weekday.friday);
    });

    test('addDays crosses months, years and leap days', () {
      expect(CalendarDate(2026, 11, 29).addDays(2), CalendarDate(2026, 12, 1));
      expect(CalendarDate(2026, 12, 31).addDays(1), CalendarDate(2027, 1, 1));
      expect(CalendarDate(2028, 2, 28).addDays(1), CalendarDate(2028, 2, 29));
      expect(CalendarDate(2026, 3, 1).addDays(-1), CalendarDate(2026, 2, 28));
    });

    test('daysUntil is signed', () {
      expect(
        CalendarDate(2026, 11, 20).daysUntil(CalendarDate(2026, 12, 4)),
        14,
      );
      expect(
        CalendarDate(2026, 12, 4).daysUntil(CalendarDate(2026, 11, 20)),
        -14,
      );
    });

    test('month bounds', () {
      final d = CalendarDate(2026, 12, 15);
      expect(d.firstOfMonth, CalendarDate(2026, 12, 1));
      expect(d.lastOfMonth, CalendarDate(2026, 12, 31));
      expect(d.firstOfNextMonth, CalendarDate(2027, 1, 1));
      expect(CalendarDate(2028, 2, 3).lastOfMonth, CalendarDate(2028, 2, 29));
    });

    test('datesFromTo includes both ends and may be empty', () {
      expect(
        datesFromTo(
          CalendarDate(2026, 11, 29),
          CalendarDate(2026, 12, 2),
        ).toList(),
        [
          CalendarDate(2026, 11, 29),
          CalendarDate(2026, 11, 30),
          CalendarDate(2026, 12, 1),
          CalendarDate(2026, 12, 2),
        ],
      );
      expect(
        datesFromTo(CalendarDate(2026, 12, 2), CalendarDate(2026, 12, 1)),
        isEmpty,
      );
    });
  });

  group('cairoInstant', () {
    test('winter: Cairo is UTC+2', () {
      expect(
        cairoInstant(CalendarDate(2026, 12, 6), ClockTime(18)),
        DateTime.utc(2026, 12, 6, 16),
      );
    });

    test('summer: Cairo is UTC+3', () {
      expect(
        cairoInstant(CalendarDate(2026, 7, 5), ClockTime(18, 30)),
        DateTime.utc(2026, 7, 5, 15, 30),
      );
    });

    test('round trip with cairoDateOf for evening class times all year', () {
      var date = CalendarDate(2026, 1, 1);
      for (var i = 0; i < 365; i++) {
        final instant = cairoInstant(date, ClockTime(19));
        expect(cairoDateOf(instant), date, reason: '$date');
        expect(cairoUtcOffset(instant).inHours, anyOf(2, 3));
        date = date.addDays(1);
      }
    });
  });
}
