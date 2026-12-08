import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/routing/app_router.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/screen_size.dart';

// What a student sees on a brand-new production project: reference data (areas,
// grades, subjects) and nothing else. No teacher, center, class, booking or
// registration exists. Every screen must say so plainly: no fictional content,
// no spinner that never ends, no error.

const _fictional = [
  'Horizon Learning Center',
  'Nile Academy',
  'Delta Study Hub',
  'Omar Nabil',
];

/// The server's answer for a student with nothing yet.
final class _EmptySchedule implements ScheduleRepository {
  @override
  Future<Result<ScheduleSnapshot>> schedule() async => const Ok(
    ScheduleSnapshot(
      upcoming: [],
      past: [],
      awaiting: [],
      awaitingRegistrations: [],
      needsAttention: [],
      pastAndCanceled: [],
    ),
  );
}

Future<ProviderContainer> _emptyApp(WidgetTester tester) async {
  setPhoneScreen(tester, widthDp: 393);
  final clock = FixedClock(DateTime.utc(2026, 11, 17, 12));
  final data = approvedDemoData().copyWith(
    centers: [],
    branches: [],
    teachers: [],
    offerings: [],
  );
  return startThanawia(
    tester,
    overrides: demoOverrides(
      demoContent: false,
      clock: clock,
      listings: DemoListingsRepository(clock: clock, data: data),
      // A new student has no registrations, bookings or notifications.
      bookingWorld: DemoBookingWorld(clock: clock),
      schedule: _EmptySchedule(),
    ),
  );
}

void expectNoFictionalContent() {
  for (final name in _fictional) {
    expect(find.textContaining(name), findsNothing, reason: name);
  }
  expect(find.text('Something went wrong'), findsNothing);
  expect(find.byType(CircularProgressIndicator), findsNothing);
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('Home says nothing is listed yet', (tester) async {
    await _emptyApp(tester);
    expectNoFictionalContent();
    expect(find.textContaining('No teachers listed'), findsWidgets);
    expect(find.textContaining('No centers listed'), findsWidgets);
  });

  testWidgets('Explore says nothing is listed yet', (tester) async {
    final container = await _emptyApp(tester);
    container.read(appRouterProvider).go('/explore');
    await tester.pumpAndSettle();
    expectNoFictionalContent();
    expect(find.textContaining('No teachers listed'), findsWidgets);
  });

  testWidgets('Schedule says there is nothing booked yet', (tester) async {
    final container = await _emptyApp(tester);
    container.read(appRouterProvider).go('/schedule');
    await tester.pumpAndSettle();
    expectNoFictionalContent();
    expect(find.text('Nothing scheduled yet'), findsOneWidget);
    expect(find.text('Explore teachers'), findsOneWidget);
  });

  testWidgets('Notifications and registrations are empty, not fake', (
    tester,
  ) async {
    final container = await _emptyApp(tester);
    final router = container.read(appRouterProvider);
    router.go('/notifications');
    await tester.pumpAndSettle();
    expectNoFictionalContent();
    expect(find.text('No notifications yet'), findsOneWidget);

    router.go('/registrations');
    await tester.pumpAndSettle();
    expectNoFictionalContent();
    expect(find.text('No registrations yet'), findsOneWidget);
  });
}
