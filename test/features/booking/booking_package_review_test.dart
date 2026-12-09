import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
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

// The booking review shows the complete package: type, lectures, how the price
// was made, seats, cancellation, hold, payment and confirmation; and when the
// price changes while the student is reviewing, nothing is booked.

/// The simulation, but every package is priced from a session price of EGP 150
/// (calculated), and a request can be answered "the terms changed".
final class _Calculated implements BookingRepository {
  _Calculated(DemoBookingWorld world, {this.changeTerms = false})
    : _inner = DemoBookingRepository(world);

  final BookingRepository _inner;
  final bool changeTerms;
  BookingRequest? lastRequest;

  BookingPeriod _priced(BookingPeriod p) => BookingPeriod(
    id: p.id,
    groupId: p.groupId,
    kind: p.kind,
    label: p.label,
    startsOn: p.startsOn,
    endsOn: p.endsOn,
    opensOn: p.opensOn,
    sessions: p.sessions,
    price: Money.pounds(150 * p.sessionCount),
    pricingModel: PricingModel.calculated,
    sessionPrice: Money.pounds(150),
    quota: p.quota,
    quotaConfirmedOn: p.quotaConfirmedOn,
    joinDeadline: p.joinDeadline,
    bookingsOpen: p.bookingsOpen,
    isDemo: p.isDemo,
  );

  @override
  Future<Result<GroupBookingInfo>> group(OfferingId groupId) async {
    final info = await _inner.group(groupId);
    if (info is! Ok<GroupBookingInfo>) return info;
    final v = info.value;
    return Ok(
      GroupBookingInfo(
        config: v.config,
        offers: [
          for (final o in v.offers)
            PeriodOffer(
              period: _priced(o.period),
              availability: o.availability,
              cancelDeadline: o.cancelDeadline,
              holdHours: o.holdHours,
              studentBookingId: o.studentBookingId,
            ),
        ],
        registrationGate: v.registrationGate,
        registration: v.registration,
        registrationPolicy: v.registrationPolicy,
      ),
    );
  }

  @override
  Future<Result<BookingOutcome>> request(BookingRequest request) async {
    lastRequest = request;
    if (changeTerms) {
      return const Ok(BookingRefused(BookingRefusal.termsChanged));
    }
    // The simulation holds its own (older) prices, so its own check is skipped.
    return _inner.request(
      BookingRequest(
        groupId: request.groupId,
        periodId: request.periodId,
        idempotencyKey: request.idempotencyKey,
      ),
    );
  }

  @override
  Future<Result<List<BookingDetails>>> mine() => _inner.mine();

  @override
  Future<Result<BookingDetails>> get(BookingId id) => _inner.get(id);

  @override
  Future<Result<CancelOutcome>> cancel(BookingId id) => _inner.cancel(id);
}

Future<void> _register(ProviderContainer container) async {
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
      idempotencyKey: 'package-review-registration',
    ),
  );
  final registration =
      (await registrations.mine() as Ok<List<Registration>>).value.single;
  await container
      .read(staffRepositoryProvider)
      .confirmRegistration(registration.id);
}

void main() {
  testWidgets('the review shows the type, the price made of lectures, and the '
      'payment and confirmation terms', (tester) async {
    late _Calculated repo;
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(
        prototypeSections: true,
        bookings: (world) => repo = _Calculated(world),
      ),
    );
    final world = container.read(demoBookingWorldProvider);
    final period = world.periodIds(DemoIds.omarShoubra)[1];
    final count = world.periodById(period)!.sessionCount;
    container
        .read(appRouterProvider)
        .go(RoutePaths.book(DemoIds.omarShoubra.value, period.value));
    await tester.pumpAndSettle();

    expect(find.text('Booking type'), findsOneWidget);
    expect(find.text('Monthly package'), findsOneWidget);
    expect(find.text('Session price'), findsOneWidget);
    expect(find.text('EGP 150'), findsOneWidget);
    expect(find.text('Included sessions'), findsOneWidget);
    expect(find.text('$count'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('EGP 150 × $count = EGP ${150 * count}'), findsOneWidget);
    expect(find.text('Payment'), findsOneWidget);
    expect(
      find.textContaining('Nothing is charged in the app'),
      findsOneWidget,
    );
    expect(find.text('Confirmation'), findsOneWidget);
    expect(find.textContaining('It is not yours until then'), findsOneWidget);
    expect(find.text('Cancel in the app until'), findsOneWidget);
    expect(find.text('Your place is held for'), findsOneWidget);
    expect(find.text('Seats'), findsOneWidget);
    // Never the old ambiguous wording.
    expect(find.textContaining('/ month'), findsNothing);
    expect(repo.lastRequest, isNull);
  });

  testWidgets('the request carries the total and lectures that were reviewed', (
    tester,
  ) async {
    late _Calculated repo;
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(
        prototypeSections: true,
        bookings: (world) => repo = _Calculated(world),
      ),
    );
    await _register(container);
    final world = container.read(demoBookingWorldProvider);
    final period = world.periodIds(DemoIds.omarShoubra)[1];
    final count = world.periodById(period)!.sessionCount;
    container
        .read(appRouterProvider)
        .go(RoutePaths.book(DemoIds.omarShoubra.value, period.value));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Request this booking'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request this booking'));
    await tester.pumpAndSettle();

    expect(repo.lastRequest?.expectedPrice, Money.pounds(150 * count));
    expect(repo.lastRequest?.expectedSessions, count);
    expect(find.text('Your request is pending'), findsOneWidget);
  });

  testWidgets('a package that changed while reviewing books nothing and says '
      'so', (tester) async {
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(
        prototypeSections: true,
        bookings: (world) => _Calculated(world, changeTerms: true),
      ),
    );
    await _register(container);
    final world = container.read(demoBookingWorldProvider);
    final period = world.periodIds(DemoIds.omarShoubra)[1];
    container
        .read(appRouterProvider)
        .go(RoutePaths.book(DemoIds.omarShoubra.value, period.value));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Request this booking'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request this booking'));
    await tester.pumpAndSettle();

    expect(find.text('Your request is pending'), findsNothing);
    expect(
      find.textContaining('changed while you were reviewing it'),
      findsOneWidget,
    );
    expect(find.text('Request this booking'), findsOneWidget);
  });
}
