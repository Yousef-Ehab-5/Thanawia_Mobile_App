import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_repositories.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_staff_repositories.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia_center_dashboard/app.dart';
import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_report_repository.dart';
import 'package:thanawia_center_dashboard/data/console_change_feed.dart';
import 'package:thanawia_center_dashboard/features/console/console_notifier.dart';
import 'package:thanawia_center_dashboard/features/shell/dashboard_shell.dart';
import 'package:thanawia_center_dashboard/ui/history_button.dart';
import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';

// NO SERVER: the dashboard over the student app's in-memory demo world, which
// passes the same registration and booking contract as the Supabase
// repositories. The hosted journey is checked on the real backend separately.

final class _Accounts implements DashboardAccountRepository {
  _Accounts({
    this.id,
    this.centers = const [],
    this.joinable,
    this.joinAs = 'center_staff',
  });

  String? id;
  List<CenterAccess> centers;

  /// A code that joins Horizon as [joinAs] (anything else is refused).
  final String? joinable;
  final String joinAs;
  final joinCodes = <String>[];
  final _changes = StreamController<String?>.broadcast();

  @override
  Future<ActivationResult> activate(ActivationForm form) async =>
      const ActivationResult.refused('Not used in this test.');

  @override
  String? get accountId => id;

  @override
  String? get email => id == null ? null : 'staff@example.test';

  @override
  Stream<String?> accountChanges() async* {
    yield id;
    yield* _changes.stream;
  }

  @override
  Future<SignInOutcome> signIn(String email, String password) async {
    if (password != 'right-password') return SignInOutcome.wrongCredentials;
    id = 'staff-1';
    _changes.add(id);
    return SignInOutcome.signedIn;
  }

  @override
  Future<void> signOut() async {
    id = null;
    _changes.add(null);
  }

  @override
  Future<Result<List<CenterAccess>>> centerAccess() async => Ok(centers);

  @override
  Future<JoinOutcome> acceptInvitation(String code) async {
    joinCodes.add(code);
    if (code != joinable) {
      return const JoinOutcome.refused(invalidInvitationMessage);
    }
    centers = [
      CenterAccess(
        centerId: 'demo-center-horizon',
        centerName: 'Horizon Learning Center',
        role: joinAs,
      ),
    ];
    return JoinOutcome.joined('Horizon Learning Center', role: joinAs);
  }
}

const _horizon = CenterAccess(
  centerId: 'demo-center-horizon',
  centerName: 'Horizon Learning Center',
  role: 'center_owner',
);
const _nile = CenterAccess(
  centerId: 'demo-center-nile',
  centerName: 'Nile Academy',
  role: 'center_staff',
);

/// A student registered at Horizon with one pending booking of Omar's
/// Shoubra group.
Future<(DemoBookingWorld, BookingId)> _worldWithRequest() async {
  final world = DemoBookingWorld(
    clock: FixedClock(DateTime.utc(2026, 11, 24, 10)),
  );
  return (world, await _addRequest(world));
}

Future<BookingId> _addRequest(DemoBookingWorld world) async {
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
      idempotencyKey: 'dashboard-test-registration',
    ),
  );
  final mine = await registrations.mine();
  final reg = (mine as Ok<List<Registration>>).value.single;
  await DemoStaffRepository(world).confirmRegistration(reg.id);
  final period = world.periodIds(DemoIds.omarShoubra)[1];
  final requested = await DemoBookingRepository(world).request(
    BookingRequest(
      groupId: DemoIds.omarShoubra,
      periodId: period,
      idempotencyKey: 'dashboard-test-booking',
    ),
  );
  final booking = switch (requested) {
    Ok(value: BookingRequested(:final booking)) => booking,
    _ => throw StateError('$requested'),
  };
  return booking.id;
}

final class _Feed implements ConsoleChangeFeed {
  // Closed by the test's tearDown.
  // ignore: close_sinks
  final events = StreamController<LiveEvent>.broadcast();

  @override
  Stream<LiveEvent> watch() => events.stream;
}

final class _Reports implements CenterReportRepository {
  _Reports(this.answer);

  Result<CenterReport> answer;
  final asked = <String>[];

  @override
  Future<Result<CenterReport>> report(
    String centerId,
    DateTime from,
    DateTime to,
  ) async {
    asked.add('$centerId ${from.toIso8601String()} ${to.toIso8601String()}');
    return answer;
  }
}

Future<ProviderContainer> _start(
  WidgetTester tester, {
  required _Accounts accounts,
  DemoBookingWorld? world,
  ConsoleChangeFeed? feed,
  CenterReportRepository? reports,
  List<Override> extra = const [],
}) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final w = world ?? DemoBookingWorld(clock: const SystemClock());
  final container = ProviderContainer(
    overrides: [
      clockProvider.overrideWithValue(w.clock),
      dashboardAccountRepositoryProvider.overrideWithValue(accounts),
      staffRepositoryProvider.overrideWithValue(DemoStaffRepository(w)),
      consoleRefreshIntervalProvider.overrideWithValue(null),
      if (feed != null) consoleChangeFeedProvider.overrideWithValue(feed),
      if (reports != null)
        centerReportRepositoryProvider.overrideWithValue(reports),
      ...extra,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const CenterDashboardApp(),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('signed out: the sign-in form; a wrong password says so', (
    tester,
  ) async {
    final accounts = _Accounts(centers: [_horizon]);
    await _start(tester, accounts: accounts);
    expect(find.text('Center Dashboard'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'staff@example.test');
    await tester.enterText(find.byType(TextField).at(1), 'wrong');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'right-password');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Booking requests waiting'), findsOneWidget);
  });

  testWidgets('an account without a center grant sees no center data', (
    tester,
  ) async {
    await _start(tester, accounts: _Accounts(id: 'student-1'));
    expect(find.text('No center access'), findsOneWidget);
    expect(find.text('Booking requests'), findsNothing);
  });

  testWidgets('an invitation code opens the center it was sent for', (
    tester,
  ) async {
    final accounts = _Accounts(id: 'invited-1', joinable: 'ABCDE-12345');
    await _start(tester, accounts: accounts);
    expect(find.text('No center access'), findsOneWidget);

    await tester.tap(find.text('Join with an invitation code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'WRONG-CODE');
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    expect(find.text(invalidInvitationMessage), findsOneWidget);
    expect(find.text('No center access'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  ABCDE-12345 ');
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    // Sent trimmed; the center opens, as staff (no owner sections).
    expect(accounts.joinCodes, ['WRONG-CODE', 'ABCDE-12345']);
    expect(find.text('No center access'), findsNothing);
    expect(
      find.text('You joined Horizon Learning Center as staff.'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('^Booking requests')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('^Staff')), findsNothing);
  });

  testWidgets('an owner invitation from Thanawia opens the center as owner', (
    tester,
  ) async {
    final accounts = _Accounts(
      id: 'invited-2',
      joinable: 'OWNER-12345',
      joinAs: 'center_owner',
    );
    await _start(tester, accounts: accounts);
    await tester.tap(find.text('Join with an invitation code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'OWNER-12345');
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    expect(
      find.text('You are now an owner of Horizon Learning Center.'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('^Staff')), findsWidgets);
  });

  testWidgets('the request reaches its center; accepting confirms it', (
    tester,
  ) async {
    final (world, bookingId) = await _worldWithRequest();
    final container = await _start(
      tester,
      accounts: _Accounts(id: 'staff-1', centers: [_horizon]),
      world: world,
    );
    expect(
      find.bySemanticsLabel('Booking requests waiting: 1'),
      findsOneWidget,
    );
    container
        .read(dashboardSectionProvider.notifier)
        .open(DashboardSection.bookings);
    await tester.pumpAndSettle();
    expect(find.text('Mariam Adel Hassan'), findsOneWidget);
    expect(find.text('Awaiting confirmation'), findsOneWidget);

    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Booking confirmed.'), findsOneWidget);
    final booking = world.bookings().firstWhere(
      (d) => d.booking.id == bookingId,
    );
    expect(booking.view, BookingView.confirmed);
    // It left the Pending list.
    expect(find.text('No booking requests waiting'), findsOneWidget);
  });

  testWidgets('a request shows its history from the server', (tester) async {
    final (world, bookingId) = await _worldWithRequest();
    final asked = <(String, String)>[];
    final container = await _start(
      tester,
      accounts: _Accounts(id: 'staff-1', centers: [_horizon]),
      world: world,
      extra: [
        centerHistoryProvider.overrideWith((ref, key) async {
          asked.add(key);
          return DashboardHistory(
            complete: false,
            events: [
              DashboardHistoryEvent(
                event: 'booking_requested',
                actor: 'student',
                at: DateTime.utc(2026, 11, 19, 8),
              ),
              DashboardHistoryEvent(
                event: 'booking_rejected',
                actor: 'center_staff',
                at: DateTime.utc(2026, 11, 20, 8),
                reason: 'The group is full',
              ),
            ],
          );
        }),
      ],
    );
    container
        .read(dashboardSectionProvider.notifier)
        .open(DashboardSection.bookings);
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(asked, [('booking', bookingId.value)]);
    expect(find.text('Booking requested by the student'), findsOneWidget);
    expect(find.text('Booking rejected by center staff'), findsOneWidget);
    expect(find.text('“The group is full”'), findsOneWidget);
    expect(find.textContaining('older than the history'), findsOneWidget);
  });

  testWidgets('rejecting needs a reason and releases the seat', (tester) async {
    final (world, bookingId) = await _worldWithRequest();
    final container = await _start(
      tester,
      accounts: _Accounts(id: 'staff-1', centers: [_horizon]),
      world: world,
    );
    final period = world.periodIds(DemoIds.omarShoubra)[1];
    Future<int> seats() async {
      final console = await DemoStaffRepository(world).console();
      final row = (console as Ok<StaffConsole>).value.periods.firstWhere(
        (p) => p.period.id == period,
      );
      return switch (row.availability) {
        SeatsAvailable(:final count) => count,
        _ => -1,
      };
    }

    final before = await seats();
    container
        .read(dashboardSectionProvider.notifier)
        .open(DashboardSection.bookings);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(TextButton, 'Reject request');
    expect(tester.widget<TextButton>(confirm).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'The group is full');
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    final booking = world.bookings().firstWhere(
      (d) => d.booking.id == bookingId,
    );
    expect(booking.view, BookingView.rejected);
    expect(booking.booking.reason, 'The group is full');
    expect(await seats(), before + 1);
  });

  testWidgets('another center never sees the request', (tester) async {
    final (world, _) = await _worldWithRequest();
    final container = await _start(
      tester,
      accounts: _Accounts(id: 'staff-2', centers: [_nile]),
      world: world,
    );
    container
        .read(dashboardSectionProvider.notifier)
        .open(DashboardSection.bookings);
    await tester.pumpAndSettle();
    expect(find.text('Mariam Adel Hassan'), findsNothing);
    expect(find.text('No booking requests waiting'), findsOneWidget);
  });

  testWidgets('students: registration and bookings; search by mobile', (
    tester,
  ) async {
    final (world, _) = await _worldWithRequest();
    final container = await _start(
      tester,
      accounts: _Accounts(id: 'staff-1', centers: [_horizon]),
      world: world,
    );
    container
        .read(dashboardSectionProvider.notifier)
        .open(DashboardSection.students);
    await tester.pumpAndSettle();
    expect(find.text('Mariam Adel Hassan'), findsOneWidget);
    expect(find.text('Adel Hassan'), findsOneWidget);
    expect(find.text('0 confirmed · 1 waiting'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '0101234');
    await tester.pumpAndSettle();
    expect(find.text('Mariam Adel Hassan'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.pumpAndSettle();
    expect(find.text('No student matches'), findsOneWidget);
  });

  testWidgets('students of another center are not listed', (tester) async {
    final (world, _) = await _worldWithRequest();
    final container = await _start(
      tester,
      accounts: _Accounts(id: 'staff-2', centers: [_nile]),
      world: world,
    );
    container
        .read(dashboardSectionProvider.notifier)
        .open(DashboardSection.students);
    await tester.pumpAndSettle();
    expect(find.text('Mariam Adel Hassan'), findsNothing);
    expect(find.text('No students yet'), findsOneWidget);
  });

  testWidgets('live: a change event reads the console again', (tester) async {
    final world = DemoBookingWorld(
      clock: FixedClock(DateTime.utc(2026, 11, 24, 10)),
    );
    final feed = _Feed();
    addTearDown(feed.events.close);
    await _start(
      tester,
      accounts: _Accounts(id: 'staff-1', centers: [_horizon]),
      world: world,
      feed: feed,
    );
    expect(find.text('Live'), findsNothing);
    feed.events.add(LiveEvent.connected);
    await tester.pumpAndSettle();
    expect(find.text('Live'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Booking requests waiting: 0'),
      findsOneWidget,
    );

    // A student asks for a place: the event alone brings it in.
    await _addRequest(world);
    feed.events.add(LiveEvent.changed);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Booking requests waiting: 1'),
      findsOneWidget,
    );

    feed.events.add(LiveEvent.lost);
    await tester.pumpAndSettle();
    expect(find.text('Live'), findsNothing);
  });

  testWidgets('notifications list the request and open its page', (
    tester,
  ) async {
    final (world, _) = await _worldWithRequest();
    final container = await _start(
      tester,
      accounts: _Accounts(id: 'staff-1', centers: [_horizon]),
      world: world,
    );
    container
        .read(dashboardSectionProvider.notifier)
        .open(DashboardSection.notifications);
    await tester.pumpAndSettle();
    final item = find.textContaining('Mariam Adel Hassan');
    expect(item, findsOneWidget);
    await tester.tap(item);
    await tester.pumpAndSettle();
    expect(container.read(dashboardSectionProvider), DashboardSection.bookings);
  });

  testWidgets('reports show the server figures for the chosen range', (
    tester,
  ) async {
    final reports = _Reports(
      const Ok(
        CenterReport(
          requests: 6,
          confirmed: 2,
          rejected: 1,
          waiting: 1,
          expired: 1,
          canceledByStudent: 1,
          canceledByCenter: 0,
          medianDecisionHours: 4,
          registrations: 3,
          registrationsConfirmed: 2,
          registrationsPending: 1,
          registrationsRejected: 0,
          studentsConfirmed: 2,
          periods: [
            PeriodFill(
              classTitle: 'Physics · Mr. Test',
              branchName: 'Main',
              label: 'December',
              quota: 10,
              confirmed: 2,
              held: 1,
            ),
          ],
        ),
      ),
    );
    final container = await _start(
      tester,
      accounts: _Accounts(id: 'staff-1', centers: [_horizon]),
      world: DemoBookingWorld(
        clock: FixedClock(DateTime.utc(2026, 11, 27, 10)),
      ),
      reports: reports,
    );
    container
        .read(dashboardSectionProvider.notifier)
        .open(DashboardSection.reports);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Booking requests: 6'), findsOneWidget);
    expect(find.bySemanticsLabel('Accepted of decided: 67%'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Median time to decide: 4.0 h'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Physics · Mr. Test, December: 2 confirmed + 1 held of 10',
      ),
      findsOneWidget,
    );
    // The last 30 days, today (Cairo) included.
    expect(
      reports.asked.single,
      'demo-center-horizon 2026-10-29T00:00:00.000 2026-11-27T00:00:00.000',
    );

    // Another range is asked for again; a failure offers a retry.
    reports.answer = const Err(OfflineFailure());
    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    // The 7-day range (Riverpod may retry a failed read on its own).
    expect(reports.asked[1], contains('2026-11-21'));
    expect(find.text('You\'re offline'), findsOneWidget);
  });

  for (final width in [390.0, 820.0, 1400.0]) {
    testWidgets('lays out at $width wide', (tester) async {
      final (world, _) = await _worldWithRequest();
      await _start(
        tester,
        accounts: _Accounts(id: 'staff-1', centers: [_horizon]),
        world: world,
      );
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Booking requests waiting'), findsOneWidget);
    });
  }
}
