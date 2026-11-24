import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/prototype_demo_data.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_rules.dart';

import '../../helpers/booking_fixtures.dart';

// A student cannot hold two classes of different teachers at the same hours.
// Sara (Nile Academy, chemistry) and Mariam (Horizon, English) both meet on
// Mondays 5 to 7 PM in the prototype data.

const _sara = OfferingId('demo-offering-sara-nile-shoubra');

DemoBookingWorld _world() => DemoBookingWorld(
  clock: FixedClock(DateTime.utc(2026, 11, 24, 10)),
  data: prototypeDemoData(),
);

void _register(DemoBookingWorld world, CenterId center, String key) {
  final outcome = world.submit(
    RegistrationSubmission(
      centerId: center,
      form: formFixture(),
      consent: fixtureConsent,
      idempotencyKey: key,
    ),
  );
  final accepted = outcome as RegistrationAccepted;
  world.confirmRegistration(accepted.registration.id);
}

BookingOutcome _book(DemoBookingWorld world, OfferingId group, int month) {
  final period = world.periodIds(group)[month];
  return world.requestBooking(
    BookingRequest(
      groupId: group,
      periodId: period,
      idempotencyKey: 'book-${group.value}-$month',
    ),
  );
}

void main() {
  test('the same hours with another teacher is refused', () {
    final world = _world();
    _register(world, DemoIds.horizon, 'r1');
    _register(world, PrototypeIds.nile, 'r2');

    // Both groups have a December period; the first booking is accepted.
    expect(
      _book(world, DemoIds.mariamShoubraRegular, 0),
      isA<BookingRequested>(),
    );
    // Sara's December class meets Mondays 5 to 7 PM too.
    final refused = _book(world, _sara, 0);
    expect(refused, isA<BookingRefused>());
    expect((refused as BookingRefused).reason, BookingRefusal.timeConflict);
  });

  test('classes at other hours are accepted', () {
    final world = _world();
    _register(world, DemoIds.horizon, 'r1');
    _register(world, PrototypeIds.nile, 'r2');
    // Omar meets Sundays and Tuesdays, Sara Mondays and Thursdays.
    expect(_book(world, DemoIds.omarShoubra, 1), isA<BookingRequested>());
    expect(_book(world, _sara, 0), isA<BookingRequested>());
  });

  test('canceling the first booking frees the hours', () {
    final world = _world();
    _register(world, DemoIds.horizon, 'r1');
    _register(world, PrototypeIds.nile, 'r2');
    final first =
        _book(world, DemoIds.mariamShoubraRegular, 0) as BookingRequested;
    expect(_book(world, _sara, 0), isA<BookingRefused>());
    world.cancelBooking(first.booking.id);
    expect(_book(world, _sara, 0), isA<BookingRequested>());
  });
}
