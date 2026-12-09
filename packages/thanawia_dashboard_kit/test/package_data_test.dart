import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia_dashboard_kit/package_data.dart';

void main() {
  test('prices are typed in pounds and kept in piasters', () {
    expect(parsePounds('150'), 15000);
    expect(parsePounds(' 150.5 '), 15050);
    expect(parsePounds('1,250'), 125000);
    expect(parsePounds(''), isNull);
    expect(parsePounds('abc'), isNull);
    expect(parsePounds('-1'), isNull);
    expect(egp(45000), 'EGP 450');
    expect(egp(15050), 'EGP 150.50');
  });

  group('how the price is described', () {
    test('calculated: session price x the lectures actually included', () {
      expect(
        describePricing(
          model: PricingModel.calculated,
          sessionPricePiasters: 15000,
          totalPiasters: 45000,
          sessionCount: 3,
        ),
        'Calculated: EGP 150 × 3 lectures = EGP 450',
      );
      expect(
        describePricing(
          model: PricingModel.calculated,
          sessionPricePiasters: 15000,
          totalPiasters: 15000,
          sessionCount: 1,
        ),
        'Calculated: EGP 150 × 1 lecture = EGP 150',
      );
    });

    test(
      'fixed: the organizer\'s total, with the saving when there is one',
      () {
        expect(
          describePricing(
            model: PricingModel.fixed,
            sessionPricePiasters: 15000,
            totalPiasters: 40000,
            sessionCount: 3,
          ),
          'Fixed price: EGP 400 for 3 lectures (EGP 50 less than EGP 150 each)',
        );
        expect(
          describePricing(
            model: PricingModel.fixed,
            sessionPricePiasters: null,
            totalPiasters: 60000,
            sessionCount: 3,
          ),
          'Fixed price: EGP 600 for 3 lectures',
        );
      },
    );

    test('a fixed price that is not the class rate times the lectures is '
        'flagged, a calculated one never is', () {
      expect(
        rateDifferenceNotice(
          model: PricingModel.fixed,
          totalPiasters: 60000,
          classRateTotalPiasters: 45000,
          sessionCount: 3,
        ),
        contains('EGP 450'),
      );
      expect(
        rateDifferenceNotice(
          model: PricingModel.fixed,
          totalPiasters: 45000,
          classRateTotalPiasters: 45000,
          sessionCount: 3,
        ),
        isNull,
      );
      expect(
        rateDifferenceNotice(
          model: PricingModel.calculated,
          totalPiasters: 45000,
          classRateTotalPiasters: 45000,
          sessionCount: 3,
        ),
        isNull,
      );
    });
  });

  test('a class setup is read from the server\'s answer', () {
    final setup = PackageSetup.fromJson({
      'outcome': 'packages',
      'capacity': 8,
      'capacity_floor': 3,
      'capacity_fixed_by_class': false,
      'class_rate_piasters': 15000,
      'weekly_times': 1,
      'academic_years': [
        {
          'id': 'ay-2026-2027',
          'label': '2026/2027',
          'starts_on': '2026-09-01',
          'ends_on': '2027-06-30',
        },
      ],
      'packages': [
        {
          'id': 'p1',
          'kind': 'month',
          'label': 'December 2026',
          'starts_on': '2026-12-14',
          'ends_on': '2026-12-28',
          'opens_on': '2026-12-01',
          'closes_on': null,
          'pricing_model': 'fixed',
          'session_price_piasters': null,
          'price_piasters': 60000,
          'session_count': 3,
          'quota': 8,
          'used': 0,
          'seats_free': 8,
          'bookings_open': true,
          'availability': 'available',
          'problems': <Object?>[],
          'price_locked': false,
          'dates_locked': false,
          'class_rate_total_piasters': 45000,
          'academic_year_id': null,
          'sessions': [
            {'date': '2026-12-14', 'start': '16:00', 'end': '18:00'},
            {'date': '2026-12-21', 'start': '16:00', 'end': '18:00'},
            {'date': '2026-12-28', 'start': '16:00', 'end': '18:00'},
          ],
        },
      ],
    });
    expect(setup.capacity, 8);
    expect(setup.capacityFloor, 3);
    expect(setup.years.single.label, '2026/2027');
    final p = setup.packages.single;
    expect(p.kind, PackageKind.month);
    expect(p.lectures, hasLength(3));
    expect(p.pricingLine, 'Fixed price: EGP 600 for 3 lectures');
    // The kind of fault found in manual testing: EGP 600 for three Mondays at
    // EGP 150 is shown as a difference to check, not accepted silently.
    expect(p.rateNotice, contains('EGP 450'));
    expect(p.title, 'December 2026 · Monthly package');
  });

  test('every refusal of the package functions has a sentence', () {
    for (final reason in [
      'invalid_kind',
      'invalid_dates',
      'month_too_long',
      'academic_year_required',
      'academic_year_not_found',
      'outside_academic_year',
      'invalid_pricing',
      'invalid_price',
      'times_missing',
      'no_sessions',
      'invalid_quota',
      'capacity_below_used',
      'already_offered',
      'dates_committed',
      'price_committed',
      'last_lecture',
      'session_exists',
      'terms_changed',
    ]) {
      expect(
        packageMessage(reason),
        isNot('This did not work. Try again.'),
        reason: reason,
      );
    }
    expect(packageMessage('capacity_below_used', {'used': 3}), contains('(3)'));
  });
}
