import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';

void main() {
  group('Money', () {
    test('stores whole piasters', () {
      expect(Money.pounds(200).piasters, 20000);
      expect(Money.piasters(20050).wholePounds, 200);
      expect(Money.piasters(20050).isWholePounds, isFalse);
      expect(Money.pounds(1250).isWholePounds, isTrue);
    });

    test('is never negative (FR-2)', () {
      expect(() => Money.piasters(-1), throwsArgumentError);
      expect(() => Money.pounds(-5), throwsArgumentError);
      expect(Money.piasters(0).piasters, 0);
    });

    test('compares and equals by amount', () {
      expect(Money.pounds(200), Money.piasters(20000));
      expect(Money.pounds(200) < Money.pounds(250), isTrue);
      expect(Money.pounds(250) >= Money.pounds(250), isTrue);
      expect([Money.pounds(900), Money.pounds(200)]..sort(), [
        Money.pounds(200),
        Money.pounds(900),
      ]);
    });
  });

  group('Weekday', () {
    test('starts on Saturday (P2-d)', () {
      expect(Weekday.values.first, Weekday.saturday);
      expect(Weekday.values.last, Weekday.friday);
    });
  });

  group('ClockTime', () {
    test('rejects impossible times', () {
      expect(() => ClockTime(24), throwsArgumentError);
      expect(() => ClockTime(-1), throwsArgumentError);
      expect(() => ClockTime(10, 60), throwsArgumentError);
    });

    test('orders by time of day', () {
      expect(ClockTime(17).isBefore(ClockTime(18)), isTrue);
      expect(ClockTime(21, 30).isAfter(ClockTime(21)), isTrue);
      expect(ClockTime(18), ClockTime(18, 0));
      expect(ClockTime(9, 5).toString(), '09:05');
    });
  });

  group('CalendarDate', () {
    test('rejects dates that do not exist', () {
      expect(() => CalendarDate(2026, 2, 30), throwsArgumentError);
      expect(() => CalendarDate(2026, 13, 1), throwsArgumentError);
      expect(CalendarDate(2028, 2, 29).day, 29);
    });

    test('orders and equals by date', () {
      final nov5 = CalendarDate(2026, 11, 5);
      final nov10 = CalendarDate(2026, 11, 10);
      expect(nov5.isBefore(nov10), isTrue);
      expect(nov10.isAfter(nov5), isTrue);
      expect(CalendarDate(2026, 11, 5), nov5);
      expect(nov5.toString(), '2026-11-05');
    });
  });

  group('Clock', () {
    test('today is the Cairo date of the instant, not the UTC date', () {
      expect(
        FixedClock(DateTime.utc(2026, 11, 17, 21, 59)).today(),
        CalendarDate(2026, 11, 17),
      );
      expect(
        FixedClock(DateTime.utc(2026, 11, 17, 23, 59)).today(),
        CalendarDate(2026, 11, 18),
        reason: '23:59 UTC is 01:59 the next day in Cairo',
      );
    });

    test('the system clock returns UTC', () {
      expect(const SystemClock().now().isUtc, isTrue);
    });
  });

  group('Result', () {
    test('is matched exhaustively', () {
      String describe(Result<int> result) => switch (result) {
        Ok(:final value) => 'ok $value',
        Err(:final failure) => 'err $failure',
      };
      expect(describe(const Ok(3)), 'ok 3');
      expect(describe(const Err(NotFoundFailure())), 'err NotFoundFailure()');
    });

    test('compares by value', () {
      expect(const Ok(3), const Ok(3));
      expect(
        const Err<int>(NotFoundFailure()),
        const Err<int>(NotFoundFailure()),
      );
      expect(const OfflineFailure(), isNot(const NotFoundFailure()));
    });
  });
}
