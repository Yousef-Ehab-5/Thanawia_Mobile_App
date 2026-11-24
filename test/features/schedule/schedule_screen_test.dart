import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_rules.dart';
import 'package:thanawia/features/schedule/presentation/schedule_notifier.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/booking_fixtures.dart';
import '../../helpers/screen_size.dart';

// The Schedule tab (R5), interim screen of step B2: it replaced Saved, reads the
// schedule through the repository interface, and never implies live booking,
// reminders or notifications.

final DateTime _now = DateTime.utc(2026, 11, 17, 12);

/// A schedule repository the test controls.
class _ScriptedSchedule implements ScheduleRepository {
  _ScriptedSchedule(this.next);

  Future<Result<ScheduleSnapshot>> Function() next;
  int calls = 0;

  @override
  Future<Result<ScheduleSnapshot>> schedule() {
    calls++;
    return next();
  }
}

Finder _tab(String label, int position) =>
    find.bySemanticsLabel('$label, tab, $position of 4');

Future<ProviderContainer> _openSchedule(
  WidgetTester tester, {
  bool demo = true,
  ScheduleRepository? schedule,
  DemoBookingWorld? world,
  bool settle = true,
}) async {
  setPhoneScreen(tester, widthDp: 393);
  final container = await startThanawia(
    tester,
    overrides: demoOverrides(
      demoContent: demo,
      bookingWorld: world,
      schedule: schedule,
    ),
    settle: schedule == null,
  );
  await tester.tap(_tab('Schedule', 3));
  // Skeletons animate forever, so a held load is only pumped a frame.
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return container;
}

ScheduleSnapshot _emptySnapshot() => const ScheduleSnapshot(
  upcoming: [],
  past: [],
  awaiting: [],
  awaitingRegistrations: [],
  needsAttention: [],
  pastAndCanceled: [],
);

void main() {
  setUpAll(loadInterFont);

  group('navigation', () {
    testWidgets('the tabs are Home, Explore, Schedule, Profile', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await startThanawia(tester);
      for (final (label, position) in const [
        ('Home', 1),
        ('Explore', 2),
        ('Schedule', 3),
        ('Profile', 4),
      ]) {
        expect(_tab(label, position), findsOneWidget);
      }
      expect(find.bySemanticsLabel(RegExp('^Saved')), findsNothing);
    });

    testWidgets('the Schedule tab opens /schedule and Saved is gone', (
      tester,
    ) async {
      final container = await _openSchedule(tester);
      final router = container.read(appRouterProvider);
      expect(router.state.matchedLocation, '/schedule');
      expect(find.text('Saved'), findsNothing);
      expect(find.byIcon(Icons.bookmark_border), findsNothing);
      expect(find.byIcon(Icons.bookmark), findsNothing);

      router.go('/saved');
      await tester.pumpAndSettle();
      expect(find.text('Page not found'), findsOneWidget);
    });
  });

  group('the interim empty state', () {
    testWidgets('says nothing is scheduled and promises no live feature', (
      tester,
    ) async {
      await _openSchedule(tester);
      expect(find.text('Schedule'), findsWidgets);
      expect(find.text('Nothing scheduled yet'), findsOneWidget);
      expect(
        find.textContaining("Booking a place in a class isn't available"),
        findsOneWidget,
      );
      // The demo banner says nothing is active or sent.
      expect(
        find.text(
          'Demo build. No booking, reminder or notification is active, and '
          'nothing is sent.',
        ),
        findsOneWidget,
      );
      // No confirmation, reminder or payment wording anywhere on the screen.
      for (final word in ['Confirmed', 'Remind me', 'Paid', 'Reserved']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });

    testWidgets('a non-demo build shows no demo banner', (tester) async {
      await _openSchedule(tester, demo: false);
      expect(find.text('Nothing scheduled yet'), findsOneWidget);
      expect(find.textContaining('Demo build'), findsNothing);
    });

    testWidgets('Explore teachers opens Explore', (tester) async {
      final container = await _openSchedule(tester);
      await tester.tap(find.text('Explore teachers'));
      await tester.pumpAndSettle();
      expect(
        container.read(appRouterProvider).state.matchedLocation,
        '/explore',
      );
    });
  });

  group('layout and accessibility', () {
    for (final (width, scale) in const [
      (393.0, 1.0),
      (360.0, 1.3),
      (320.0, 2.0),
    ]) {
      testWidgets('no overflow at $width dp, ${(scale * 100).round()}% text', (
        tester,
      ) async {
        setPhoneScreen(tester, widthDp: width, heightDp: 640, textScale: scale);
        await startThanawia(tester);
        await tester.tap(
          find.bySemanticsLabel(RegExp('^Schedule, tab, 3 of 4')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Nothing scheduled yet'), findsOneWidget);
        expect(tester.takeException(), isNull);
        // The action stays reachable above the floating bar.
        await tester.ensureVisible(find.text('Explore teachers'));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('meets the tap-target and contrast guidelines', (tester) async {
      final handle = tester.ensureSemantics();
      await _openSchedule(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('the heading is announced as a heading', (tester) async {
      final handle = tester.ensureSemantics();
      await _openSchedule(tester);
      expect(
        tester
            .getSemantics(find.text('Nothing scheduled yet'))
            .flagsCollection
            .isHeader,
        isTrue,
      );
      handle.dispose();
    });
  });

  group('loading, failure and offline', () {
    testWidgets('shows skeleton rows while loading, then the result', (
      tester,
    ) async {
      final held = Completer<Result<ScheduleSnapshot>>();
      final repository = _ScriptedSchedule(() => held.future);
      await _openSchedule(tester, schedule: repository, settle: false);
      expect(find.bySemanticsLabel('Loading your schedule'), findsOneWidget);
      expect(find.text('Nothing scheduled yet'), findsNothing);

      held.complete(Ok(_emptySnapshot()));
      await tester.pumpAndSettle();
      expect(find.text('Nothing scheduled yet'), findsOneWidget);
    });

    testWidgets('an error offers Try again, which loads again', (tester) async {
      var fail = true;
      final repository = _ScriptedSchedule(
        () async =>
            fail ? const Err(UnexpectedFailure('boom')) : Ok(_emptySnapshot()),
      );
      await _openSchedule(tester, schedule: repository);
      await tester.pumpAndSettle();
      expect(find.text("We couldn't load your schedule."), findsOneWidget);
      expect(find.text('Nothing scheduled yet'), findsNothing);
      // The cause is never shown to the student.
      expect(find.textContaining('boom'), findsNothing);

      fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing scheduled yet'), findsOneWidget);
      expect(repository.calls, 2);
    });

    testWidgets('offline says so and offers Try again', (tester) async {
      final repository = _ScriptedSchedule(
        () async => const Err(OfflineFailure()),
      );
      await _openSchedule(tester, schedule: repository);
      await tester.pumpAndSettle();
      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('with demo bookings (a later step builds the list)', () {
    late DemoBookingWorld world;

    setUp(() {
      world = DemoBookingWorld(clock: FixedClock(_now));
    });

    Future<void> requestDecemberBooking() async {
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
      final outcome = world.requestBooking(
        BookingRequest(
          groupId: DemoIds.omarShoubra,
          periodId: world.periodIds(DemoIds.omarShoubra)[1],
          idempotencyKey: 'k-book',
        ),
      );
      expect(outcome, isA<BookingRequested>());
    }

    testWidgets('a pending request is counted as awaiting, not scheduled', (
      tester,
    ) async {
      await requestDecemberBooking();
      await _openSchedule(tester, world: world);
      expect(
        find.text("1 request awaiting a center's decision"),
        findsOneWidget,
      );
      expect(find.textContaining('upcoming'), findsNothing);
      expect(find.text('Nothing scheduled yet'), findsNothing);
    });

    testWidgets('a confirmed booking is counted as upcoming sessions', (
      tester,
    ) async {
      await requestDecemberBooking();
      final booking = world.bookings().single;
      world.confirmBookingByCenter(booking.booking.id);
      await _openSchedule(tester, world: world);
      expect(find.textContaining('upcoming sessions'), findsOneWidget);
      expect(find.textContaining('awaiting'), findsNothing);
    });
  });

  test('ScheduleLoaded reports empty only when every count is zero', () {
    const empty = ScheduleLoaded(
      showDemoBanner: false,
      upcomingCount: 0,
      awaitingCount: 0,
      pastCount: 0,
    );
    const some = ScheduleLoaded(
      showDemoBanner: false,
      upcomingCount: 0,
      awaitingCount: 1,
      pastCount: 0,
    );
    expect(empty.isEmpty, isTrue);
    expect(some.isEmpty, isFalse);
    expect(some, isNot(empty));
  });
}
