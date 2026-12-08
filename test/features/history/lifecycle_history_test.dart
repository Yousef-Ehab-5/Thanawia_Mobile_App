import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_providers.dart';
import 'package:thanawia/data/history/lifecycle_history.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/display/history_lines.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';

// Phase 7B: the student sees the server's history of a booking or a
// registration. The server rules are tested in
// supabase/tests/lifecycle_history_test.sql.

const _answer = <String, Object?>{
  'outcome': 'history',
  'status': 'canceled',
  'confirmed_at': '2026-11-20T08:00:00+00:00',
  'complete': true,
  'events': [
    {
      'event': 'booking_requested',
      'at': '2026-11-19T08:00:00+00:00',
      'actor': 'student',
    },
    {
      'event': 'booking_confirmed',
      'at': '2026-11-20T08:00:00+00:00',
      'actor': 'center',
    },
    {
      'event': 'booking_canceled',
      'at': '2026-11-21T08:00:00+00:00',
      'actor': 'thanawia',
      'reason': 'Center closed for repairs',
    },
    {'event': 'something_new', 'at': '2026-11-22T08:00:00Z', 'actor': 'x'},
  ],
};

final class _FixedHistory implements LifecycleHistoryRepository {
  const _FixedHistory(this.answer);

  final LifecycleHistory answer;

  @override
  Future<Result<LifecycleHistory>> history(
    HistoryEntity entity,
    String id,
  ) async => Ok(answer);
}

void main() {
  setUpAll(loadBrandFonts);

  test('the server answer maps to events, oldest first', () {
    final h = lifecycleHistoryFromJson(_answer);
    expect(h.kept, isTrue);
    expect(h.complete, isTrue);
    expect(h.confirmedAt, DateTime.utc(2026, 11, 20, 8));
    expect(
      [for (final e in h.events) e.kind],
      [
        HistoryEventKind.bookingRequested,
        HistoryEventKind.bookingConfirmed,
        HistoryEventKind.bookingCanceled,
        HistoryEventKind.unknown,
      ],
    );
    expect(h.events[2].actor, HistoryActor.thanawia);
    expect(h.events[3].actor, HistoryActor.other);
  });

  test('lines in words; an older record says the history is partial', () {
    final view = historyView(lifecycleHistoryFromJson(_answer))!;
    expect(
      [for (final l in view.lines) l.title],
      [
        'Place requested',
        'Confirmed by the center',
        'Canceled by Thanawia',
        'Updated',
      ],
    );
    expect(view.lines[2].reason, 'Center closed for repairs');
    expect(view.lines[0].when, 'Thu 19 Nov, 10:00 AM');
    expect(view.note, isNull);
    expect(
      historyView(
        lifecycleHistoryFromJson({..._answer, 'complete': false}),
      )!.note,
      isNotNull,
    );
    // The simulation keeps none: no section, nothing invented.
    expect(historyView(const LifecycleHistory.notKept()), isNull);
  });

  testWidgets('the booking page shows the history from the server', (
    tester,
  ) async {
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(
        prototypeSections: true,
        history: _FixedHistory(lifecycleHistoryFromJson(_answer)),
      ),
    );
    final registrations = container.read(registrationRepositoryProvider);
    await registrations.submit(
      RegistrationSubmission(
        centerId: DemoIds.horizon,
        form: const RegistrationForm(
          studentName: 'Demo Student',
          gradeId: DemoIds.secondary3,
          systemChoice: DecidedSystem(thanaweyaAmma),
          trackId: taScience,
          areaId: shoubraArea,
          guardianName: 'Demo Guardian',
          guardianPhone: '01012345678',
        ),
        consent: ConsentRecord(
          textVersion: 'prototype-1',
          givenAt: DateTime.utc(2026, 11, 17, 10),
        ),
        idempotencyKey: 'history-test-registration',
      ),
    );
    final registration =
        (await registrations.mine() as Ok<List<Registration>>).value.single;
    await container
        .read(staffRepositoryProvider)
        .confirmRegistration(registration.id);
    final world = container.read(demoBookingWorldProvider);
    final requested = await container
        .read(bookingRepositoryProvider)
        .request(
          BookingRequest(
            groupId: DemoIds.omarShoubra,
            periodId: world.periodIds(DemoIds.omarShoubra)[1],
            idempotencyKey: 'history-test-booking',
          ),
        );
    final booking = switch (requested) {
      Ok(value: BookingRequested(:final booking)) => booking,
      _ => throw StateError('not requested: $requested'),
    };
    container.read(appRouterProvider).go(RoutePaths.booking(booking.id.value));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Canceled by Thanawia'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Place requested'), findsOneWidget);
    expect(find.text('“Center closed for repairs”'), findsOneWidget);

    // The registration page shows its own history the same way.
    container
        .read(appRouterProvider)
        .go(RoutePaths.registration(registration.id.value));
    await tester.pumpAndSettle();
    expect(find.text('History', skipOffstage: false), findsOneWidget);
  });

  testWidgets('the simulation shows no history section', (tester) async {
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(prototypeSections: true),
    );
    final registrations = container.read(registrationRepositoryProvider);
    await registrations.submit(
      RegistrationSubmission(
        centerId: DemoIds.horizon,
        form: const RegistrationForm(
          studentName: 'Demo Student',
          gradeId: DemoIds.secondary3,
          systemChoice: DecidedSystem(thanaweyaAmma),
          trackId: taScience,
          areaId: shoubraArea,
          guardianName: 'Demo Guardian',
          guardianPhone: '01012345678',
        ),
        consent: ConsentRecord(
          textVersion: 'prototype-1',
          givenAt: DateTime.utc(2026, 11, 17, 10),
        ),
        idempotencyKey: 'history-test-registration-2',
      ),
    );
    final registration =
        (await registrations.mine() as Ok<List<Registration>>).value.single;
    container
        .read(appRouterProvider)
        .go(RoutePaths.registration(registration.id.value));
    await tester.pumpAndSettle();
    expect(find.text('History', skipOffstage: false), findsNothing);
  });
}
