import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/display/package_format.dart';

import '../helpers/booking_fixtures.dart';

List<PeriodSession> _mondays(int count) => [
  for (var i = 0; i < count; i++)
    PeriodSession(
      date: CalendarDate(2026, 12, 14).addDays(7 * i),
      start: ClockTime(16),
      end: ClockTime(18),
    ),
];

BookingPeriod _package({
  required int lectures,
  required Money price,
  PeriodKind kind = PeriodKind.month,
  PricingModel model = PricingModel.fixed,
  Money? sessionPrice,
}) => periodFixture(
  kind: kind,
  startsOn: CalendarDate(2026, 12, 14),
  endsOn: CalendarDate(2026, 12, 14).addDays(7 * (lectures - 1)),
  sessions: _mondays(lectures),
  price: price,
  pricingModel: model,
  sessionPrice: sessionPrice,
);

void main() {
  test('the four booking types have plain names', () {
    expect(packageTypeName(PeriodKind.lecture), 'Single session');
    expect(packageTypeName(PeriodKind.month), 'Monthly package');
    expect(packageTypeName(PeriodKind.term), 'Full term');
    expect(packageTypeName(PeriodKind.year), 'Full year');
    expect(packageTypeName(PeriodKind.course), 'Full course');
  });

  test('types are offered from the smallest to the largest', () {
    final kinds = [...PeriodKind.values]
      ..sort((a, b) => packageTypeOrder(a).compareTo(packageTypeOrder(b)));
    expect(kinds.first, PeriodKind.lecture);
    expect(kinds.last, PeriodKind.year);
  });

  test('a price is never "per month": it names the lectures', () {
    final p = _package(lectures: 3, price: Money.pounds(450));
    expect(packagePriceLabel(p), 'EGP 450 for 3 sessions');
    expect(packagePriceLabel(p).contains('month'), isFalse);
    final one = _package(
      lectures: 1,
      price: Money.pounds(150),
      kind: PeriodKind.lecture,
    );
    expect(packagePriceLabel(one), 'EGP 150');
  });

  test('titles', () {
    expect(
      packageTitle(_package(lectures: 3, price: Money.pounds(450))),
      'Monthly package: December 2026',
    );
    expect(
      packageTitle(
        _package(
          lectures: 1,
          price: Money.pounds(150),
          kind: PeriodKind.lecture,
        ),
      ),
      'Single session: Mon 14 Dec',
    );
  });

  group('the breakdown', () {
    test('calculated: session price x lectures = total', () {
      final lines = priceBreakdown(
        _package(
          lectures: 3,
          price: Money.pounds(450),
          model: PricingModel.calculated,
          sessionPrice: Money.pounds(150),
        ),
      );
      expect(lines, const [
        PriceLine('Session price', 'EGP 150'),
        PriceLine('Included sessions', '3'),
        PriceLine('Total', 'EGP 150 × 3 = EGP 450', emphasis: true),
      ]);
    });

    test(
      'fixed with a saving: shows the lectures one by one and the saving',
      () {
        final lines = priceBreakdown(
          _package(
            lectures: 3,
            price: Money.pounds(400),
            sessionPrice: Money.pounds(150),
          ),
        );
        expect(lines.map((l) => l.label), [
          'Package price',
          'Included sessions',
          'Sessions one by one',
          'You save',
          'Total',
        ]);
        expect(lines.first.value, 'EGP 400 (set by the organizer)');
        expect(lines[2].value, 'EGP 150 × 3 = EGP 450');
        expect(lines[3].value, 'EGP 50');
        expect(lines.last, const PriceLine('Total', 'EGP 400', emphasis: true));
      },
    );

    test('fixed without a session price: only what is known', () {
      final lines = priceBreakdown(
        _package(lectures: 5, price: Money.pounds(700)),
      );
      expect(lines.map((l) => l.label), [
        'Package price',
        'Included sessions',
        'Total',
      ]);
      expect(lines[1].value, '5 sessions');
    });

    test('a single session is just its price', () {
      final lines = priceBreakdown(
        _package(
          lectures: 1,
          price: Money.pounds(150),
          kind: PeriodKind.lecture,
        ),
      );
      expect(lines, const [PriceLine('Price', 'EGP 150', emphasis: true)]);
    });
  });
}
