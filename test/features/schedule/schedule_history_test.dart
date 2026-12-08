import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_rules.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/booking_fixtures.dart';
import '../../helpers/screen_size.dart';

// The student's attendance history: finished lectures stay in the Schedule and
// each opens its ticket, which shows the recorded result (the demo records
// none, so it says the lecture ended; the server's real records are covered by
// supabase/tests/qr_verification_test.sql, section 1).

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('finished lectures open their ticket from the Schedule', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
    final world = DemoBookingWorld(
      clock: FixedClock(DateTime.utc(2026, 11, 24, 10)),
    );
    final registration =
        (world.submit(
                  RegistrationSubmission(
                    centerId: DemoIds.horizon,
                    form: formFixture(),
                    consent: fixtureConsent,
                    idempotencyKey: 'k-reg',
                  ),
                )
                as RegistrationAccepted)
            .registration;
    world.confirmRegistration(registration.id);
    final booking =
        (world.requestBooking(
                  BookingRequest(
                    groupId: DemoIds.omarShoubra,
                    periodId: world.periodIds(DemoIds.omarShoubra)[1],
                    idempotencyKey: 'k-book',
                  ),
                )
                as BookingRequested)
            .booking;
    world.confirmBookingByCenter(booking.id);
    // Move the demo clock past the first lecture.
    final first = world.bookingById(booking.id)!.sessions.first;
    world.advanceClock(
      first.endsAt.difference(world.clock.now()) + const Duration(hours: 1),
    );

    final container = await startThanawia(
      tester,
      overrides: demoOverrides(bookingWorld: world, clock: world.clock),
    );
    container.read(appRouterProvider).go('/schedule');
    await tester.pumpAndSettle();

    expect(
      find.textContaining('finished. Open one to see how'),
      findsOneWidget,
    );
    expect(find.text('See attendance'), findsWidgets);
    expect(find.text('Finished'), findsWidgets);
    await tester.tap(find.text('See attendance').first);
    await tester.pumpAndSettle();
    expect(find.text('My ticket'), findsOneWidget);
    expect(find.text('Lecture ended'), findsOneWidget);
    // No QR code for a lecture that is over.
    expect(find.textContaining('Backup code'), findsNothing);
  });
}
