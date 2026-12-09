import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/class_access_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_providers.dart';
import 'package:thanawia/data/demo/demo_booking_repositories.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_harness.dart';

// A waiting request while Thanawia reviews (migration 50): the booking page
// says so, and until when the request is kept.

/// The simulation, with every waiting request on hold.
final class _OnHold implements BookingRepository {
  _OnHold(DemoBookingWorld world) : _inner = DemoBookingRepository(world);

  final BookingRepository _inner;

  BookingDetails _held(BookingDetails d) => BookingDetails(
    booking: d.booking,
    period: d.period,
    view: d.view,
    cancelDeadline: d.cancelDeadline,
    underReview: d.view == BookingView.awaiting,
  );

  @override
  Future<Result<BookingDetails>> get(BookingId id) async =>
      switch (await _inner.get(id)) {
        Ok(:final value) => Ok(_held(value)),
        final other => other,
      };

  @override
  Future<Result<List<BookingDetails>>> mine() async =>
      switch (await _inner.mine()) {
        Ok(:final value) => Ok([for (final d in value) _held(d)]),
        final other => other,
      };

  @override
  Future<Result<GroupBookingInfo>> group(OfferingId groupId) =>
      _inner.group(groupId);

  @override
  Future<Result<BookingOutcome>> request(BookingRequest request) =>
      _inner.request(request);

  @override
  Future<Result<CancelOutcome>> cancel(BookingId id) => _inner.cancel(id);
}

void main() {
  test('a withheld joining link is still something to tell the student', () {
    final access = ClassAccess.fromAnswer(const {
      'outcome': 'access',
      'join_url': null,
      'link_withheld': true,
    });
    expect(access, isNotNull);
    expect(access!.joinLink, isNull);
    expect(access.linkWithheld, isTrue);
    expect(ClassAccess.fromAnswer(const {'outcome': 'access'}), isNull);
  });

  testWidgets('a request on hold says why and until when', (tester) async {
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(prototypeSections: true, bookings: _OnHold.new),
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
        idempotencyKey: 'under-review-registration',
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
            idempotencyKey: 'under-review-test',
          ),
        );
    final booking = switch (requested) {
      Ok(value: BookingRequested(:final booking)) => booking,
      _ => throw StateError('not requested: $requested'),
    };
    container.read(appRouterProvider).go(RoutePaths.booking(booking.id.value));
    await tester.pumpAndSettle();

    expect(find.text('Under review'), findsOneWidget);
    expect(
      find.textContaining(
        'Thanawia is reviewing this class. Your request is '
        'kept until',
      ),
      findsOneWidget,
    );
  });
}
