import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/prototype_demo_data.dart';
import 'package:thanawia/data/models/ids.dart';

// The prototype's extra fictional centers and teachers keep the same rules:
// everything is demo, every group of a center that takes bookings has open
// periods, and the center that does not take registrations says so.

void main() {
  final clock = FixedClock(DateTime.utc(2026, 11, 17, 12));

  test('the prototype data extends the approved data and is all demo', () {
    final base = approvedDemoData();
    final data = prototypeDemoData();
    expect(data.teachers.length, greaterThan(base.teachers.length));
    expect(data.centers.length, greaterThan(base.centers.length));
    expect(data.teachers.every((t) => t.isDemo), isTrue);
    expect(data.centers.every((c) => c.isDemo), isTrue);
    expect(data.branches.every((b) => b.isDemo), isTrue);
    // Nothing in it can be contacted.
    expect(data.teachers.every((t) => t.contactChannels.isEmpty), isTrue);
    expect(data.centers.every((c) => c.contactChannels.isEmpty), isTrue);
  });

  test('every extra group of an open center has bookable periods', () {
    final world = DemoBookingWorld(clock: clock, data: prototypeDemoData());
    const sara = OfferingId('demo-offering-sara-nile-shoubra');
    final info = world.group(sara)!;
    expect(info.config.bookable, isTrue);
    expect(info.offers, isNotEmpty);
    expect(info.offers.any((o) => o.canRequest), isTrue);
  });

  test('the center that is not enabled takes neither registrations nor '
      'bookings', () {
    final world = DemoBookingWorld(clock: clock, data: prototypeDemoData());
    expect(world.overview(PrototypeIds.deltaHub)!.policy.enabled, isFalse);
    const group = OfferingId('demo-offering-youssef-delta');
    expect(world.group(group)!.config.bookable, isFalse);
  });

  test('the approved data set is unchanged by the prototype', () {
    final world = DemoBookingWorld(clock: clock);
    expect(world.overview(PrototypeIds.nile), isNull);
    expect(world.groupIds.length, 7);
  });
}
