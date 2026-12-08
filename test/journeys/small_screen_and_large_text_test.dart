import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'package:thanawia/data/registration/registration_rules.dart';
import 'package:thanawia/routing/app_router.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/screen_size.dart';

// Every screen added after the Gate 2 screens (accounts, registration,
// booking, Schedule, profile, notifications, books, staff), on the smallest
// supported phone and at the largest text size: no overflow, no layout error.
// The discovery screens have their own size tests.

Future<void> _visit(
  WidgetTester tester,
  ProviderContainer container,
  String path,
) async {
  container.read(appRouterProvider).go(path);
  await tester.pumpAndSettle();
  final error = tester.takeException();
  expect(error, isNull, reason: '$path: $error');
}

/// A server history with long lines, so the History card is laid out too.
final class _LongHistory implements LifecycleHistoryRepository {
  const _LongHistory();

  @override
  Future<Result<LifecycleHistory>> history(
    HistoryEntity entity,
    String id,
  ) async => Ok(
    LifecycleHistory(
      complete: false,
      events: [
        HistoryEvent(
          kind: HistoryEventKind.bookingRequested,
          at: DateTime.utc(2026, 11, 17, 9),
          actor: HistoryActor.student,
        ),
        HistoryEvent(
          kind: HistoryEventKind.bookingCanceled,
          at: DateTime.utc(2026, 11, 17, 11),
          actor: HistoryActor.thanawia,
          reason:
              'The center closed for repairs this month and every class was '
              'moved to the next period, so this booking was canceled.',
        ),
      ],
    ),
  );
}

void main() {
  setUpAll(loadBrandFonts);

  for (final (width, scale) in const [
    (320.0, 1.0),
    (320.0, 2.0),
    (393.0, 1.3),
  ]) {
    testWidgets('$width dp at ${(scale * 100).round()}% text: every '
        'prototype screen lays out', (tester) async {
      // Tall enough that no text field sits half below the fold: Flutter flags
      // a password toggle there as an invisible accessibility node (a
      // transient framework state, recorded as a limitation); this test is
      // about width.
      setPhoneScreen(tester, widthDp: width, heightDp: 1600, textScale: scale);
      final container = await startThanawia(
        tester,
        overrides: demoOverrides(
          prototypeSections: true,
          history: const _LongHistory(),
        ),
      );

      // A registration (confirmed) and a booking (pending) to look at.
      final registrations = container.read(registrationRepositoryProvider);
      final world = container.read(demoBookingWorldProvider);
      final period = world.periodIds(DemoIds.omarShoubra)[1];
      final submitted = await registrations.submit(
        RegistrationSubmission(
          centerId: DemoIds.horizon,
          form: const RegistrationForm(
            studentName: 'Demo Student With A Rather Long Full Name',
            gradeId: DemoIds.secondary3,
            systemChoice: DecidedSystem(thanaweyaAmma),
            trackId: taScience,
            areaId: shoubraArea,
            guardianName: 'Demo Guardian',
            guardianPhone: '01012345678',
          ),
          consent: ConsentRecord(
            textVersion: 'prototype-1',
            givenAt: DateTime.utc(2026, 11, 24, 10),
          ),
          idempotencyKey: 'size-test-registration',
        ),
      );
      expect(
        submitted,
        isA<Ok<RegistrationOutcome>>().having(
          (r) => r.value,
          'outcome',
          isA<RegistrationAccepted>(),
        ),
      );
      final mine = await registrations.mine();
      final registration = (mine as Ok<List<Registration>>).value.single;
      final staff = container.read(staffRepositoryProvider);
      await staff.confirmRegistration(registration.id);
      final requested = await container
          .read(bookingRepositoryProvider)
          .request(
            BookingRequest(
              groupId: DemoIds.omarShoubra,
              periodId: period,
              idempotencyKey: 'size-test-booking',
            ),
          );
      final booking = switch (requested) {
        Ok(value: BookingRequested(:final booking)) => booking,
        _ => throw StateError('the booking was not requested: $requested'),
      };
      container.read(dataRevisionProvider.notifier).changed();

      for (final path in [
        '/schedule',
        '/profile',
        RoutePaths.studyPreferencesPath,
        RoutePaths.notificationsPath,
        RoutePaths.registrationsPath,
        RoutePaths.registration(registration.id.value),
        RoutePaths.register('demo-center-nile'),
        RoutePaths.book(DemoIds.omarShoubra.value, period.value),
        RoutePaths.booking(booking.id.value),
        RoutePaths.booksPath,
        RoutePaths.staffPath,
        RoutePaths.deleteAccountPath,
        RoutePaths.center(DemoIds.horizon.value),
        RoutePaths.teacher(DemoIds.omar.value),
      ]) {
        await _visit(tester, container, path);
      }
    });
  }
}
