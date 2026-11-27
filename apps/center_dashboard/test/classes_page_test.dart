import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_staff_repositories.dart';
import 'package:thanawia/data/infrastructure_providers.dart';

import 'package:thanawia_center_dashboard/app.dart';
import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/features/console/console_notifier.dart';
import 'package:thanawia_center_dashboard/features/shell/dashboard_shell.dart';

// NO SERVER: the Classes and groups page over an in-memory fake of the center
// functions. The fake applies the same refusals the server does for the cases
// tested here (listing without times, a quota below the seats taken); the
// server rules themselves are tested in supabase/tests/center_management_test.sql.

final class _Accounts implements DashboardAccountRepository {
  @override
  String? get accountId => 'owner-1';

  @override
  String? get email => 'owner@example.test';

  @override
  Stream<String?> accountChanges() => Stream.value('owner-1');

  @override
  Future<SignInOutcome> signIn(String email, String password) async =>
      SignInOutcome.signedIn;

  @override
  Future<void> signOut() async {}

  @override
  Future<Result<List<CenterAccess>>> centerAccess() async => const Ok([
    CenterAccess(
      centerId: 'center-a',
      centerName: 'Test Center A',
      role: 'center_owner',
    ),
  ]);
}

final class _FakeManagement implements CenterManagementRepository {
  _FakeManagement(this.classes);

  final List<ManagedClass> classes;
  final calls = <String>[];

  /// Seats taken in each period (confirmed bookings and live holds).
  final used = <String, int>{};

  ManagedClass _copy(
    ManagedClass c, {
    String? status,
    List<WeeklyTime>? times,
    bool? bookingsEnabled,
    List<PeriodRow>? periods,
  }) => ManagedClass(
    id: c.id,
    teacherId: c.teacherId,
    teacherName: c.teacherName,
    subjectId: c.subjectId,
    subjectName: c.subjectName,
    branchId: c.branchId,
    branchName: c.branchName,
    groupLabel: c.groupLabel,
    status: status ?? c.status,
    pricePiasters: c.pricePiasters,
    priceUnit: c.priceUnit,
    gradeIds: c.gradeIds,
    times: times ?? c.times,
    bookingsEnabled: bookingsEnabled ?? c.bookingsEnabled,
    periods: periods ?? c.periods,
  );

  void _replace(String id, ManagedClass Function(ManagedClass) change) {
    final i = classes.indexWhere((c) => c.id == id);
    classes[i] = change(classes[i]);
  }

  @override
  Future<Result<CenterSetup>> setup(String centerId) async => Ok(
    CenterSetup(
      branches: const [Option('branch-1', 'Main branch')],
      teachers: const [Option('teacher-1', 'Mr. Test Teacher')],
      subjects: const [Option('physics', 'Physics')],
      grades: const [Option('sec-3', 'Secondary 3')],
      areas: const [Option('area-1', 'Test area')],
      classes: List.of(classes),
      branchDetails: const [],
    ),
  );

  @override
  Future<ManageResult> saveClass({
    required String centerId,
    String? classId,
    required String teacherId,
    required String branchId,
    required String subjectId,
    String? groupLabel,
    int? pricePiasters,
    String? priceUnit,
    required List<String> gradeIds,
  }) async {
    calls.add('saveClass');
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> setClassStatus(String classId, String status) async {
    calls.add('status:$status');
    final c = classes.firstWhere((c) => c.id == classId);
    if (status == 'published' && c.times.isEmpty) {
      return ManageResult(false, manageMessage({'reason': 'times_missing'}));
    }
    _replace(classId, (c) => _copy(c, status: status));
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> setTimes(String classId, List<WeeklyTime> times) async {
    calls.add('times:${times.length}');
    _replace(classId, (c) => _copy(c, times: times));
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> setBookingSettings(
    String classId, {
    required bool enabled,
  }) async {
    calls.add('bookings:$enabled');
    _replace(classId, (c) => _copy(c, bookingsEnabled: enabled));
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> savePeriod({
    required String classId,
    String? periodId,
    required String label,
    required String kind,
    required DateTime startsOn,
    required DateTime endsOn,
    required DateTime opensOn,
    required int pricePiasters,
    required int quota,
    required bool bookingsOpen,
  }) async {
    calls.add('period:$quota');
    final taken = used[periodId] ?? 0;
    if (quota < taken) {
      return ManageResult(
        false,
        manageMessage({'reason': 'quota_below_used', 'used': taken}),
      );
    }
    _replace(classId, (c) {
      final periods = [
        for (final p in c.periods)
          p.id == periodId
              ? PeriodRow(
                  id: p.id,
                  label: label,
                  kind: kind,
                  startsOn: p.startsOn,
                  endsOn: p.endsOn,
                  opensOn: opensOn,
                  pricePiasters: pricePiasters,
                  quota: quota,
                  bookingsOpen: bookingsOpen,
                  sessions: p.sessions,
                )
              : p,
      ];
      return _copy(c, periods: periods);
    });
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> rescheduleSession({
    required String periodId,
    required DateTime oldDate,
    required String oldStart,
    DateTime? newDate,
    String? newStart,
    String? newEnd,
    required String reason,
  }) async {
    calls.add('session:${newDate == null ? 'cancel' : 'move'}:$reason');
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> saveBranch({
    required String centerId,
    String? branchId,
    required String name,
    required String areaId,
    String? address,
    String? openingInformation,
    required String status,
  }) async => const ManageResult(true, 'Saved.');
}

ManagedClass _class({
  String id = 'class-1',
  String status = 'draft',
  List<WeeklyTime> times = const [],
  List<PeriodRow> periods = const [],
}) => ManagedClass(
  id: id,
  teacherId: 'teacher-1',
  teacherName: 'Mr. Test Teacher',
  subjectId: 'physics',
  subjectName: 'Physics',
  branchId: 'branch-1',
  branchName: 'Main branch',
  groupLabel: 'Group A',
  status: status,
  pricePiasters: 20000,
  priceUnit: 'per_session',
  gradeIds: const ['sec-3'],
  times: times,
  bookingsEnabled: false,
  periods: periods,
);

final _period = PeriodRow(
  id: 'period-1',
  label: 'December',
  kind: 'month',
  startsOn: DateTime(2026, 12, 1),
  endsOn: DateTime(2026, 12, 31),
  opensOn: DateTime(2026, 11, 20),
  pricePiasters: 80000,
  quota: 10,
  bookingsOpen: true,
  sessions: [
    (DateTime(2026, 12, 6), '18:00', '20:00'),
    (DateTime(2026, 12, 13), '18:00', '20:00'),
  ],
);

Future<void> _start(WidgetTester tester, _FakeManagement fake) async {
  tester.view.physicalSize = const Size(1400, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final world = DemoBookingWorld(
    clock: FixedClock(DateTime.utc(2026, 11, 27, 10)),
  );
  final container = ProviderContainer(
    overrides: [
      clockProvider.overrideWithValue(world.clock),
      dashboardAccountRepositoryProvider.overrideWithValue(_Accounts()),
      staffRepositoryProvider.overrideWithValue(DemoStaffRepository(world)),
      centerManagementRepositoryProvider.overrideWithValue(fake),
      consoleRefreshIntervalProvider.overrideWithValue(null),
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
  container
      .read(dashboardSectionProvider.notifier)
      .open(DashboardSection.classes);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a draft cannot be listed before it has weekly times', (
    tester,
  ) async {
    final fake = _FakeManagement([_class()]);
    await _start(tester, fake);
    expect(find.text('Physics · Mr. Test Teacher · Group A'), findsOneWidget);
    expect(find.text('Draft'), findsWidgets);

    await tester.tap(find.text('List for students'));
    await tester.pumpAndSettle();
    expect(find.text('Add the weekly lecture times first.'), findsOneWidget);
    expect(fake.classes.single.status, 'draft');
  });

  testWidgets('adding weekly times, then listing the class', (tester) async {
    final fake = _FakeManagement([_class()]);
    await _start(tester, fake);

    await tester.tap(find.text('Weekly times').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a lecture time'));
    await tester.pumpAndSettle();
    // A lecture that ends before it starts is refused in the form.
    await tester.enterText(find.widgetWithText(TextField, 'Ends'), '17:00');
    await tester.tap(find.text('Save times'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Use 24-hour times'), findsOneWidget);
    expect(fake.calls, isEmpty);

    await tester.enterText(find.widgetWithText(TextField, 'Ends'), '20:00');
    await tester.tap(find.text('Save times'));
    await tester.pumpAndSettle();
    expect(fake.calls, ['times:1']);
    expect(find.text('Weekly times saved.'), findsOneWidget);
    expect(find.text('Sunday 18:00–20:00'), findsOneWidget);

    await tester.tap(find.text('List for students'));
    await tester.pumpAndSettle();
    expect(fake.classes.single.status, 'published');
    expect(find.text('Listed'), findsWidgets);
    expect(find.text('Bookings closed'), findsOneWidget);
  });

  testWidgets('the quota cannot go below the seats already taken', (
    tester,
  ) async {
    final fake = _FakeManagement([
      _class(
        status: 'published',
        times: const [WeeklyTime('sunday', '18:00', '20:00')],
        periods: [_period],
      ),
    ])..used['period-1'] = 4;
    await _start(tester, fake);

    await tester.tap(find.textContaining('December'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit period and seats'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Seats for Thanawia'),
      '3',
    );
    await tester.tap(find.text('Save period'));
    await tester.pumpAndSettle();
    expect(
      find.text('The quota cannot be lower than the seats already taken (4).'),
      findsOneWidget,
    );
    expect(fake.classes.single.periods.single.quota, 10);
  });

  testWidgets('archived classes are filtered apart from listed ones', (
    tester,
  ) async {
    final fake = _FakeManagement([
      _class(
        status: 'published',
        times: const [WeeklyTime('sunday', '18:00', '20:00')],
      ),
      _class(id: 'class-2', status: 'unlisted'),
    ]);
    await _start(tester, fake);
    expect(find.text('Physics · Mr. Test Teacher · Group A'), findsNWidgets(2));

    await tester.tap(find.textContaining('Archived ('));
    await tester.pumpAndSettle();
    expect(find.text('Physics · Mr. Test Teacher · Group A'), findsOneWidget);
    expect(find.text('List for students'), findsOneWidget);
  });

  testWidgets('a lecture change needs a reason for the students', (
    tester,
  ) async {
    final fake = _FakeManagement([
      _class(
        status: 'published',
        times: const [WeeklyTime('sunday', '18:00', '20:00')],
        periods: [_period],
      ),
    ]);
    await _start(tester, fake);
    await tester.tap(find.textContaining('December'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel it'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Reason for the students'),
      'Teacher is ill',
    );
    await tester.pump();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(fake.calls, ['session:cancel:Teacher is ill']);
  });
}
