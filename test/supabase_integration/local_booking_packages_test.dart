@Tags(['local_postgrest'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';

import 'local_registration_booking_contract_test.dart'
    show SupabaseContractHarness;
import 'local_rest.dart';

// Booking packages (migration 55) through the real Supabase repositories on the
// LOCAL test database: the server's price is the lectures it really includes,
// the booking keeps the terms it was agreed on, and a price the student
// reviewed that no longer holds is refused with "terms changed". The class
// used needs no annual registration (an online group of the scenario), so
// these tests are about packages only.

Future<void> _package(
  SupabaseContractHarness h,
  String id, {
  required String model,
  required int lectures,
  required int sessionPrice,
  int? price,
}) => LocalRest.asService()
    .schema('test_support')
    .rpc<void>(
      'add_package',
      params: {
        'p_id': id,
        'p_offering': h.scenario.noRegistrationGroup.value,
        'p_kind': 'month',
        'p_offset': 30,
        'p_lectures': lectures,
        'p_model': model,
        'p_session_price': sessionPrice,
        'p_price': price,
      },
    );

void main() {
  final skip = LocalRest.problem;

  test(
    'three lectures at EGP 150 are EGP 450, and the booking keeps that',
    () async {
      final h = await SupabaseContractHarness.create();
      final id = '${h.scenario.noRegistrationGroup.value}-pk3';
      await _package(
        h,
        id,
        model: 'calculated',
        lectures: 3,
        sessionPrice: 15000,
      );

      final answer = await h.bookings.request(
        BookingRequest(
          groupId: h.scenario.noRegistrationGroup,
          periodId: PeriodId(id),
          idempotencyKey: 'pkg-three-lectures-1',
          expectedPrice: Money.piasters(45000),
          expectedSessions: 3,
        ),
      );
      final outcome = (answer as Ok<BookingOutcome>).value;
      expect(outcome, isA<BookingRequested>());
      final booking = (outcome as BookingRequested).booking;
      expect(booking.agreedPrice, Money.piasters(45000));
      expect(booking.agreedSessionCount, 3);
    },
    skip: skip,
  );

  test(
    'a fixed package price is the organizer\'s number, never multiplied',
    () async {
      final h = await SupabaseContractHarness.create();
      final id = '${h.scenario.noRegistrationGroup.value}-pk5fixed';
      await _package(
        h,
        id,
        model: 'fixed',
        lectures: 5,
        sessionPrice: 15000,
        price: 60000,
      );

      final answer = await h.bookings.request(
        BookingRequest(
          groupId: h.scenario.noRegistrationGroup,
          periodId: PeriodId(id),
          idempotencyKey: 'pkg-fixed-five-1',
          expectedPrice: Money.piasters(60000),
          expectedSessions: 5,
        ),
      );
      final booking =
          ((answer as Ok<BookingOutcome>).value as BookingRequested).booking;
      expect(booking.agreedPrice, Money.piasters(60000));
      expect(booking.agreedSessionCount, 5);
    },
    skip: skip,
  );

  test(
    'terms the student did not review are refused, and nothing is booked',
    () async {
      final h = await SupabaseContractHarness.create();
      final id = '${h.scenario.noRegistrationGroup.value}-pk4';
      await _package(
        h,
        id,
        model: 'calculated',
        lectures: 4,
        sessionPrice: 15000,
      );

      // The student saw "EGP 450 for 3 lectures"; the package really has 4.
      final stale = await h.bookings.request(
        BookingRequest(
          groupId: h.scenario.noRegistrationGroup,
          periodId: PeriodId(id),
          idempotencyKey: 'pkg-stale-terms-1',
          expectedPrice: Money.piasters(45000),
          expectedSessions: 3,
        ),
      );
      final refused = (stale as Ok<BookingOutcome>).value;
      expect(refused, isA<BookingRefused>());
      expect((refused as BookingRefused).reason, BookingRefusal.termsChanged);
      expect(
        (await h.bookings.mine() as Ok<List<BookingDetails>>).value,
        isEmpty,
      );

      // After reviewing the real terms (EGP 600 for 4) the request goes through.
      final fresh = await h.bookings.request(
        BookingRequest(
          groupId: h.scenario.noRegistrationGroup,
          periodId: PeriodId(id),
          idempotencyKey: 'pkg-fresh-terms-1',
          expectedPrice: Money.piasters(60000),
          expectedSessions: 4,
        ),
      );
      expect((fresh as Ok<BookingOutcome>).value, isA<BookingRequested>());
    },
    skip: skip,
  );
}
