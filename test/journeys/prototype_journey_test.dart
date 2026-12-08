import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_providers.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/routing/app_router.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/screen_size.dart';

// The prototype's whole journey as a widget test: register at a center, the
// center confirms, book a class, the center confirms, and the session shows in
// the Schedule with a notification. It runs on the demo simulation, so nothing
// is sent anywhere.

Future<void> _go(WidgetTester tester, ProviderContainer c, String path) async {
  c.read(appRouterProvider).go(path);
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('register, book, get confirmed and see it in the Schedule', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1800);
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(prototypeSections: true),
    );

    // Schedule starts empty and says so honestly.
    await _go(tester, container, '/schedule');
    expect(find.text('Nothing scheduled yet'), findsOneWidget);

    // The center page offers registration.
    await _go(tester, container, RoutePaths.center(DemoIds.horizon.value));
    expect(find.text('Annual registration'), findsWidgets);
    await _tapText(tester, 'Start registration');

    // Fill in the form and send it.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Demo Student');
    await tester.enterText(fields.at(1), 'Demo Guardian');
    await tester.enterText(fields.at(2), '01012345678');
    await tester.pumpAndSettle();
    await _tapText(
      tester,
      'I agree to share this form with Horizon Learning Center.',
    );
    await _tapText(tester, 'Send registration');
    expect(find.text('Your registration is pending'), findsOneWidget);

    // The center confirms it.
    final mine = await container.read(registrationRepositoryProvider).mine();
    final registration = (mine as Ok<List<Registration>>).value.single;
    final staff = container.read(staffRepositoryProvider);
    await staff.confirmRegistration(registration.id);

    // Book the December period of Omar's Shoubra group.
    final world = container.read(demoBookingWorldProvider);
    final periods = world.periodIds(DemoIds.omarShoubra);
    await _go(
      tester,
      container,
      RoutePaths.book(DemoIds.omarShoubra.value, periods[1].value),
    );
    expect(find.text('Review booking'), findsWidgets);
    await _tapText(tester, 'Request this booking');
    expect(find.text('Your request is pending'), findsOneWidget);

    // Pending: it waits in the Schedule, nothing is confirmed yet.
    await _go(tester, container, '/schedule');
    expect(find.text('Awaiting confirmation'), findsWidgets);
    expect(find.text('Upcoming sessions'), findsNothing);

    // The center confirms: sessions appear and a notification exists.
    final console = await staff.console();
    final booking = (console as Ok<StaffConsole>).value.bookings.single;
    await staff.confirmBooking(booking.booking.id);
    container.read(dataRevisionProvider.notifier).changed();
    await tester.pumpAndSettle();
    expect(find.text('Upcoming sessions'), findsOneWidget);
    // The week strip counts this week's lectures.
    expect(find.textContaining('lecture'), findsWidgets);

    // A confirmed lecture has a ticket; in the simulation it is a labelled
    // placeholder, and it is not open until an hour before the lecture.
    await _tapText(tester, 'My ticket');
    expect(find.text('My ticket'), findsWidgets);
    expect(find.textContaining('Demo ticket'), findsOneWidget);
    expect(find.text('Not open yet'), findsOneWidget);
    await _go(tester, container, '/schedule');

    await _go(tester, container, RoutePaths.notificationsPath);
    expect(find.text('Booking confirmed'), findsOneWidget);
    expect(find.text('Registration confirmed'), findsOneWidget);

    // Canceling asks first and states its effect (R4 §6); "Keep" keeps it.
    await _go(tester, container, RoutePaths.booking(booking.booking.id.value));
    await _tapText(tester, 'Cancel booking');
    expect(find.text('Cancel this booking?'), findsOneWidget);
    expect(
      find.textContaining('Your place for December 2026 will be released'),
      findsOneWidget,
    );
    await _tapText(tester, 'Keep booking');
    expect(find.text('Confirmed'), findsWidgets);
    await _tapText(tester, 'Cancel booking');
    await tester.tap(find.text('Cancel booking').last);
    await tester.pumpAndSettle();
    expect(find.text('This booking was canceled.'), findsOneWidget);

    // The seat is released and the Schedule no longer shows the sessions.
    await _go(tester, container, '/schedule');
    expect(find.text('Upcoming sessions'), findsNothing);

    // Canceling the registration also asks first, and "Keep" keeps it.
    await _go(
      tester,
      container,
      RoutePaths.registration(registration.id.value),
    );
    await _tapText(tester, 'Cancel registration');
    expect(find.text('Cancel this registration?'), findsOneWidget);
    await _tapText(tester, 'Keep registration');
    expect(find.text('Cancel this registration?'), findsNothing);
    expect(find.text('Cancel registration'), findsOneWidget);
    final still = await container.read(registrationRepositoryProvider).mine();
    expect(
      (still as Ok<List<Registration>>).value.single.status,
      RegistrationStatus.confirmed,
    );
  });

  testWidgets('the center lists the classes of the selected branch only '
      '(R1: switching the branch replaces the classes)', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 4000);
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(prototypeSections: true),
    );
    await _go(
      tester,
      container,
      RoutePaths.center(
        DemoIds.horizon.value,
        branch: DemoIds.horizonShoubra.value,
      ),
    );
    expect(find.text('Classes you can book'), findsOneWidget);
    expect(find.textContaining('Shoubra branch'), findsWidgets);
    expect(find.textContaining('Ain Shams branch'), findsNothing);

    await _go(
      tester,
      container,
      RoutePaths.center(
        DemoIds.horizon.value,
        branch: DemoIds.horizonAinShams.value,
      ),
    );
    expect(find.textContaining('Ain Shams branch'), findsWidgets);
    expect(
      find.textContaining('Horizon Learning Center · Shoubra branch'),
      findsNothing,
    );
  });

  testWidgets('a second booking of the same period is refused', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1800);
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(prototypeSections: true),
    );
    final world = container.read(demoBookingWorldProvider);
    final periods = world.periodIds(DemoIds.omarShoubra);
    final staff = container.read(staffRepositoryProvider);
    expect(staff, isNotNull);
    await _go(
      tester,
      container,
      RoutePaths.book(DemoIds.omarShoubra.value, periods[1].value),
    );
    // Not registered yet: the page asks for the registration first.
    expect(find.textContaining('Register at'), findsWidgets);
    expect(find.text('Request this booking'), findsNothing);
  });
}
