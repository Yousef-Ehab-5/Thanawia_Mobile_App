import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_repositories.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_staff_repositories.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/registration.dart';

import 'package:thanawia_center_dashboard/features/activity/center_activity.dart';
import 'package:thanawia_center_dashboard/features/console/center_view.dart';

final class _MovableClock implements Clock {
  _MovableClock(this.at);

  DateTime at;

  @override
  DateTime now() => at;
}

Future<void> _registerAndRequest(DemoBookingWorld world) async {
  final registrations = DemoRegistrationRepository(world);
  await registrations.submit(
    RegistrationSubmission(
      centerId: DemoIds.horizon,
      form: const RegistrationForm(
        studentName: 'Mariam Adel Hassan',
        gradeId: DemoIds.secondary3,
        systemChoice: DecidedSystem(thanaweyaAmma),
        trackId: taScience,
        areaId: shoubraArea,
        guardianName: 'Adel Hassan',
        guardianPhone: '01012345678',
      ),
      consent: ConsentRecord(
        textVersion: 'test',
        givenAt: DateTime.utc(2026, 11, 24, 10),
      ),
      idempotencyKey: 'activity-test-registration',
    ),
  );
  final mine = await registrations.mine();
  final reg = (mine as Ok<List<Registration>>).value.single;
  await DemoStaffRepository(world).confirmRegistration(reg.id);
  await DemoBookingRepository(world).request(
    BookingRequest(
      groupId: DemoIds.omarShoubra,
      periodId: world.periodIds(DemoIds.omarShoubra)[1],
      idempotencyKey: 'activity-test-booking',
    ),
  );
}

Future<(CenterView, DateTime)> _view(DemoBookingWorld world) async {
  final console = await DemoStaffRepository(world).console();
  final c = (console as Ok<StaffConsole>).value;
  return (CenterView.of(c, DemoIds.horizon.value), c.now);
}

void main() {
  test('a request, then its hold ending soon, then expired', () async {
    final clock = _MovableClock(DateTime.utc(2026, 11, 24, 10));
    final world = DemoBookingWorld(clock: clock);
    await _registerAndRequest(world);
    final hold = world.bookings().single.booking.holdEndsAt;

    var (view, now) = await _view(world);
    var feed = centerActivity(view, now: now);
    // The registration was confirmed: only the request needs a decision.
    expect([for (final a in feed) a.kind], [ActivityKind.bookingRequested]);
    expect(feed.single.title, 'Mariam Adel Hassan asked for a place');
    expect(feed.single.needsAction, isTrue);

    clock.at = hold.subtract(const Duration(hours: 2, minutes: 30));
    (view, now) = await _view(world);
    feed = centerActivity(view, now: now);
    expect(feed.single.kind, ActivityKind.holdEndingSoon);
    expect(feed.single.title, "Mariam Adel Hassan's request ends in 2 h");

    clock.at = hold.add(const Duration(minutes: 1));
    (view, now) = await _view(world);
    feed = centerActivity(view, now: now);
    expect(feed.single.kind, ActivityKind.holdExpired);
    expect(feed.single.needsAction, isFalse);

    // Older than the window: gone.
    clock.at = hold.add(const Duration(days: 20));
    (view, now) = await _view(world);
    expect(centerActivity(view, now: now), isEmpty);
  });
}
