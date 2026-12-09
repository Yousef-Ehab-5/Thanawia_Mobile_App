import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/booking_rules.dart' as rules;
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';

import '../../helpers/booking_fixtures.dart';

// A package's price is the session price times the lectures it really includes:
// never a standard number of lectures (the "EGP 600 for three Mondays" fault).

List<PeriodSession> _mondays(int count) => [
  for (var i = 0; i < count; i++)
    PeriodSession(
      date: CalendarDate(2026, 12, 14).addDays(7 * i),
      start: ClockTime(16),
      end: ClockTime(18),
    ),
];

BookingPeriod _calculated(int lectures, {int sessionPounds = 150}) =>
    periodFixture(
      id: 'calc-$lectures',
      startsOn: CalendarDate(2026, 12, 14),
      endsOn: CalendarDate(2026, 12, 14).addDays(7 * (lectures - 1)),
      sessions: _mondays(lectures),
      price: Money.pounds(sessionPounds * lectures),
      pricingModel: PricingModel.calculated,
      sessionPrice: Money.pounds(sessionPounds),
    );

void main() {
  group('the list price follows the lectures that are really included', () {
    for (final (lectures, total) in [(1, 150), (3, 450), (4, 600), (5, 750)]) {
      test('$lectures lecture(s) at EGP 150 = EGP $total', () {
        final p = _calculated(lectures);
        expect(p.sessionCount, lectures);
        expect(p.listPrice, Money.pounds(total));
        expect(p.price, Money.pounds(total));
        expect(p.discount, Money.pounds(0));
      });
    }

    test('three Mondays are EGP 450, not a four-lecture month', () {
      final p = _calculated(3);
      expect(p.price, Money.pounds(450));
      expect(p.price == Money.pounds(600), isFalse);
    });
  });

  group('a fixed package keeps the organizer\'s number', () {
    test('cheaper than the lectures one by one: the saving is shown', () {
      final p = periodFixture(
        startsOn: CalendarDate(2026, 12, 14),
        endsOn: CalendarDate(2026, 12, 28),
        sessions: _mondays(3),
        price: Money.pounds(400),
        sessionPrice: Money.pounds(150),
      );
      expect(p.pricingModel, PricingModel.fixed);
      expect(p.listPrice, Money.pounds(450));
      expect(p.discount, Money.pounds(50));
    });

    test('dearer than the lectures: no negative saving', () {
      final p = periodFixture(
        startsOn: CalendarDate(2026, 12, 14),
        endsOn: CalendarDate(2026, 12, 28),
        sessions: _mondays(3),
        price: Money.pounds(600),
        sessionPrice: Money.pounds(150),
      );
      expect(p.discount, Money.pounds(0));
    });

    test('with no session price there is nothing to compare', () {
      final p = periodFixture(
        startsOn: CalendarDate(2026, 12, 14),
        endsOn: CalendarDate(2026, 12, 28),
        sessions: _mondays(3),
        price: Money.pounds(600),
      );
      expect(p.listPrice, isNull);
      expect(p.discount, Money.pounds(0));
    });
  });

  test('a new booking writes down the price and lectures agreed', () {
    final p = _calculated(3);
    final booking = rules.newBooking(
      id: const BookingId('b1'),
      studentId: fixtureStudent,
      period: p,
      idempotencyKey: 'agreed-terms-1',
      now: fixtureNow,
      holdHours: 48,
    );
    expect(booking.agreedPrice, Money.pounds(450));
    expect(booking.agreedSessionCount, 3);
    // Later changes to the package never reach the agreed terms.
    final repriced = _calculated(4);
    expect(repriced.price, Money.pounds(600));
    expect(booking.agreedPrice, Money.pounds(450));
  });
}
