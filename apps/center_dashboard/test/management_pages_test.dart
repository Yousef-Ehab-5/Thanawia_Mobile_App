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
import 'package:thanawia/design_system/widgets/app_buttons.dart';

import 'package:thanawia_center_dashboard/app.dart';
import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/features/console/console_notifier.dart';
import 'package:thanawia_center_dashboard/features/registrations/registration_policy.dart';
import 'package:thanawia_center_dashboard/features/shell/dashboard_shell.dart';
import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/class_catalog.dart';
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

// NO SERVER: the Classes and groups page over an in-memory fake of the center
// functions. The fake applies the same refusals the server does for the cases
// tested here (listing without times, a quota below the seats taken); the
// server rules themselves are tested in supabase/tests/center_management_test.sql.

final class _Accounts implements DashboardAccountRepository {
  @override
  Future<ActivationResult> activate(ActivationForm form) async =>
      const ActivationResult.refused('Not used in this test.');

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
  @override
  Future<JoinOutcome> acceptInvitation(String code) async =>
      const JoinOutcome.refused(invalidInvitationMessage);
}

final class _FakeManagement implements CenterManagementRepository {
  _FakeManagement(this.classes);

  BookingEligibility? eligibility;

  @override
  Future<ManageResult> saveBranchLocation(
    String branchId, {
    required double? latitude,
    required double? longitude,
  }) async {
    calls.add('location:$branchId:$latitude:$longitude');
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<Result<DashboardHistory>> history(String entity, String id) async =>
      Ok(
        DashboardHistory(
          complete: true,
          confirmedAt: DateTime.utc(2026, 11, 20, 8),
          events: [
            DashboardHistoryEvent(
              event: '${entity}_requested',
              actor: 'student',
              at: DateTime.utc(2026, 11, 19, 8),
            ),
            DashboardHistoryEvent(
              event: '${entity}_confirmed',
              actor: 'center_staff',
              at: DateTime.utc(2026, 11, 20, 8),
            ),
          ],
        ),
      );

  final List<ManagedClass> classes;
  final calls = <String>[];

  /// The classification of the last saved class.
  ClassClassification? saved;
  final branches = <BranchRow>[
    const BranchRow(
      id: 'branch-1',
      name: 'Main branch',
      areaId: 'area-1',
      address: '1 Test Street',
      openingInformation: null,
      status: 'published',
    ),
  ];
  final changes = <SessionChange>[];

  /// Saved registration policies by academic year.
  final policies = <String, RegistrationPolicyRow>{};

  /// Seats taken in each period (confirmed bookings and live holds).
  final used = <String, int>{};

  ManagedClass _copy(
    ManagedClass c, {
    String? status,
    List<WeeklyTime>? times,
    bool? bookingsEnabled,
    bool? requiresRegistration,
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
    classification: c.classification,
    requiresRegistration: requiresRegistration ?? c.requiresRegistration,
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
      areas: const [
        AreaChoice(id: 'area-1', name: 'Test area', governorate: 'Cairo'),
      ],
      classes: List.of(classes),
      branchDetails: List.of(branches),
      changes: List.of(changes),
      catalog: testCatalog,
      years: [
        AcademicYearRow(
          id: '2026-2027',
          label: '2026–2027',
          startsOn: DateTime(2026, 9),
          endsOn: DateTime(2027, 8, 31),
        ),
      ],
      policies: List.of(policies.values),
      eligibility: eligibility,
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
    required ClassClassification classification,
  }) async {
    calls.add('saveClass:$subjectId:${gradeIds.join(',')}');
    saved = classification;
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
    required bool requiresRegistration,
  }) async {
    calls.add('bookings:$enabled:$requiresRegistration');
    _replace(
      classId,
      (c) => _copy(
        c,
        bookingsEnabled: enabled,
        requiresRegistration: requiresRegistration,
      ),
    );
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> savePolicy({
    required String centerId,
    required String yearId,
    required bool enabled,
    required DateTime opensOn,
    required DateTime closesOn,
    required int? feePiasters,
    required int submissionLimit,
    required int holdHours,
    required int cancelNoticeHours,
  }) async {
    calls.add(
      'policy:$centerId:$yearId:$enabled:${opensOn.day}-${closesOn.day}:'
      '$feePiasters:$submissionLimit:$holdHours:$cancelNoticeHours',
    );
    policies[yearId] = RegistrationPolicyRow(
      yearId: yearId,
      enabled: enabled,
      opensOn: opensOn,
      closesOn: closesOn,
      feePiasters: feePiasters,
      submissionLimit: submissionLimit,
      holdHours: holdHours,
      cancelNoticeHours: cancelNoticeHours,
    );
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
    changes.insert(
      0,
      SessionChange(
        periodId: periodId,
        oldDate: oldDate,
        oldStart: oldStart.substring(0, 5),
        newDate: newDate,
        newStart: newStart,
        newEnd: newEnd,
        reason: reason,
        changedAt: DateTime.utc(2026, 11, 27, 10),
      ),
    );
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
  }) async {
    calls.add('branch:$name:$status');
    if (branchId != null &&
        status != 'published' &&
        classes.any((c) => c.branchId == branchId && c.status == 'published')) {
      return ManageResult(
        false,
        manageMessage({'reason': 'branch_has_classes'}),
      );
    }
    final row = BranchRow(
      id: branchId ?? 'branch-${branches.length + 1}',
      name: name,
      areaId: areaId,
      address: address,
      openingInformation: openingInformation,
      status: status,
    );
    final i = branches.indexWhere((b) => b.id == branchId);
    if (i < 0) {
      branches.add(row);
    } else {
      branches[i] = row;
    }
    return const ManageResult(true, 'Saved.');
  }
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

/// A small catalog with the same shapes as the real one.
final testCatalog = ClassCatalog.fromJson({
  'systems': [
    {'id': 'thanaweya-amma', 'name': 'Thanaweya Amma'},
  ],
  'grades': [
    {'id': 'sec-1', 'name': 'Secondary 1', 'level': 1},
    {'id': 'sec-3', 'name': 'Secondary 3', 'level': 3},
  ],
  'subjects': [
    {'id': 'physics', 'name': 'Physics'},
    {'id': 'biology', 'name': 'Biology'},
  ],
  'tracks': [
    {
      'id': 'ta-science',
      'name': 'Science',
      'system_id': 'thanaweya-amma',
      'subjects': ['physics', 'biology'],
      'has_subject_list': true,
    },
    {
      'id': 'ta-mathematics',
      'name': 'Mathematics',
      'system_id': 'thanaweya-amma',
      'subjects': ['physics'],
      'has_subject_list': true,
    },
  ],
  'options': [
    {
      'system_id': 'thanaweya-amma',
      'grade_id': 'sec-3',
      'track_id': 'ta-science',
    },
    {
      'system_id': 'thanaweya-amma',
      'grade_id': 'sec-3',
      'track_id': 'ta-mathematics',
    },
  ],
  'years': [
    {'id': '2026-2027', 'label': '2026–2027'},
  ],
});

Future<void> _start(
  WidgetTester tester,
  _FakeManagement fake, {
  DashboardSection section = DashboardSection.classes,
  ServerCall? server,
}) async {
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
      if (server != null) serverCallProvider.overrideWithValue(server),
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
  container.read(dashboardSectionProvider.notifier).open(section);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the class form offers only valid classifications', (
    tester,
  ) async {
    final fake = _FakeManagement([_class()]);
    await _start(tester, fake);
    // An old class has no classification yet.
    expect(find.text('Needs classification'), findsOneWidget);

    await tester.tap(find.text('New class'));
    await tester.pumpAndSettle();
    Future<void> choose(String field, String option) async {
      await tester.tap(
        find.widgetWithText(DropdownButtonFormField<String>, field),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(option).last);
      await tester.pumpAndSettle();
    }

    await choose('Teacher', 'Mr. Test Teacher');
    await choose('Branch', 'Main branch');
    await choose('Education system', 'Thanaweya Amma');
    await tester.tap(find.widgetWithText(FilterChip, 'Secondary 3'));
    await tester.pumpAndSettle();
    // Secondary 3 has tracks: choose some of them.
    await tester.tap(find.text('Only some tracks'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Mathematics'));
    await tester.pumpAndSettle();
    // Biology is not taught in Mathematics: only Physics is offered.
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Subject'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Biology'), findsNothing);
    await tester.tap(find.text('Physics').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save class'));
    await tester.tap(find.text('Save class'));
    await tester.pumpAndSettle();
    expect(fake.calls, contains('saveClass:physics:sec-3'));
    expect(fake.saved!.trackScope, TrackScope.listed);
    expect(fake.saved!.trackIds, ['ta-mathematics']);
    expect(fake.saved!.academicYearId, '2026-2027');
  });

  testWidgets('the form explains a missing track choice', (tester) async {
    final fake = _FakeManagement([]);
    await _start(tester, fake);
    await tester.tap(find.text('New class'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Teacher'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mr. Test Teacher').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Branch'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Main branch').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Education system'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thanaweya Amma').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Secondary 3'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Subject'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Physics').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save class'));
    await tester.tap(find.text('Save class'));
    await tester.pumpAndSettle();
    expect(
      find.text(classificationMessage('invalid_track_scope')),
      findsOneWidget,
    );
    expect(fake.calls.where((c) => c.startsWith('saveClass')), isEmpty);
  });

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

  testWidgets('a package shows how its price was made and warns when a fixed '
      'price is not the class rate times the lectures', (tester) async {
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

    // EGP 800 fixed for two lectures at the class rate of EGP 200: EGP 400.
    expect(
      find.textContaining('Fixed price: EGP 800 for 2 lectures'),
      findsOneWidget,
    );
    expect(find.text('Monthly package', skipOffstage: false), findsNothing);
    expect(
      find.textContaining('The class rate for 2 lectures is EGP 400'),
      findsOneWidget,
    );
    expect(find.text('Edit package and seats'), findsOneWidget);
  });

  testWidgets('the seats of a package cannot go below the seats already '
      'taken at one lecture', (tester) async {
    final saves = <Map<String, Object?>>[];
    Future<Object?> server(String function, Map<String, Object?> params) async {
      switch (function) {
        case 'class_packages':
          return {
            'outcome': 'packages',
            'capacity': 10,
            'capacity_floor': 4,
            'capacity_fixed_by_class': false,
            'class_rate_piasters': 20000,
            'weekly_times': 1,
            'academic_years': <Object?>[],
            'packages': [
              {
                'id': 'period-1',
                'kind': 'month',
                'label': 'December',
                'starts_on': '2026-12-06',
                'ends_on': '2026-12-13',
                'opens_on': '2026-11-20',
                'closes_on': null,
                'pricing_model': 'fixed',
                'session_price_piasters': null,
                'price_piasters': 80000,
                'session_count': 2,
                'quota': 10,
                'used': 4,
                'seats_free': 6,
                'bookings_open': true,
                'availability': 'available',
                'problems': <Object?>[],
                'price_locked': true,
                'dates_locked': true,
                'class_rate_total_piasters': 40000,
                'academic_year_id': null,
                'sessions': [
                  {'date': '2026-12-06', 'start': '18:00', 'end': '20:00'},
                  {'date': '2026-12-13', 'start': '18:00', 'end': '20:00'},
                ],
              },
            ],
          };
        case 'package_preview':
          return {
            'outcome': 'preview',
            'kind': 'month',
            'pricing_model': 'fixed',
            'packages': 1,
            'session_count': 2,
            'session_price_piasters': null,
            'total_piasters': 80000,
            'list_price_piasters': null,
            'discount_piasters': 0,
            'class_rate_total_piasters': 40000,
            'lectures': [
              {'date': '2026-12-06', 'start': '18:00', 'end': '20:00'},
              {'date': '2026-12-13', 'start': '18:00', 'end': '20:00'},
            ],
          };
        case 'center_save_package':
          saves.add(params);
          return {'reason': 'capacity_below_used', 'used': 4};
        default:
          // Everything else this page asks for is not part of this test.
          throw const ServerRefusal('update_needed');
      }
    }

    final fake = _FakeManagement([
      _class(
        status: 'published',
        times: const [WeeklyTime('sunday', '18:00', '20:00')],
        periods: [_period],
      ),
    ]);
    await _start(tester, fake, server: server);

    await tester.tap(find.textContaining('December'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit package and seats'));
    await tester.pumpAndSettle();
    // A package students hold seats in keeps its dates and its price.
    expect(
      find.textContaining('The price is fixed: a student holds a seat'),
      findsOneWidget,
    );
    expect(find.textContaining('The dates are fixed'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Seats at each lecture'),
      '3',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save package'));
    await tester.pumpAndSettle();

    expect(saves.single['p_seat_capacity'], 3);
    expect(saves.single['p_period_id'], 'period-1');
    expect(
      find.textContaining('Seats cannot be fewer than the most already taken'),
      findsOneWidget,
    );
  });

  testWidgets('Open bookings is not offered until the center can take them', (
    tester,
  ) async {
    final fake =
        _FakeManagement([
            _class(
              status: 'published',
              times: const [WeeklyTime('sunday', '18:00', '20:00')],
            ),
          ])
          ..eligibility = BookingEligibility(
            demo: false,
            eligible: false,
            reasons: const ['no_agreement_in_effect', 'real_bookings_not_open'],
            agreementReference: 'AGR-1',
            agreementStatus: 'scheduled',
            agreementFrom: DateTime(2026, 12, 10),
          );
    await _start(tester, fake);
    AppSecondaryButton open() =>
        tester.widget(find.widgetWithText(AppSecondaryButton, 'Open bookings'));
    expect(open().onPressed, isNull);
    // The agreement is recorded but not in effect: said so, with its date.
    expect(find.textContaining('is not in effect yet'), findsOneWidget);
    expect(find.textContaining('starts on'), findsOneWidget);
    expect(find.textContaining('has ended'), findsNothing);
  });

  testWidgets('Open bookings works for a center that may take bookings', (
    tester,
  ) async {
    final fake =
        _FakeManagement([
            _class(
              status: 'published',
              times: const [WeeklyTime('sunday', '18:00', '20:00')],
            ),
          ])
          ..eligibility = const BookingEligibility(
            demo: true,
            eligible: true,
            reasons: [],
          );
    await _start(tester, fake);
    await tester.tap(find.widgetWithText(AppSecondaryButton, 'Open bookings'));
    await tester.pumpAndSettle();
    expect(fake.calls, contains('bookings:true:true'));
  });

  testWidgets('a real center sees what is missing before bookings open', (
    tester,
  ) async {
    final fake = _FakeManagement([])
      ..eligibility = const BookingEligibility(
        demo: false,
        eligible: false,
        reasons: ['no_agreement_in_effect', 'real_bookings_not_open'],
      );
    await _start(tester, fake);
    expect(
      find.text('Real bookings are not open for your center yet'),
      findsOneWidget,
    );
    expect(find.textContaining('no written agreement'), findsOneWidget);
    expect(find.textContaining('not opened real bookings'), findsOneWidget);
    expect(find.textContaining('not verified'), findsNothing);
  });

  testWidgets('a demo center sees the simulation note instead', (tester) async {
    final fake = _FakeManagement([])
      ..eligibility = const BookingEligibility(
        demo: true,
        eligible: true,
        reasons: [],
      );
    await _start(tester, fake);
    expect(find.textContaining('labelled simulation'), findsOneWidget);
    expect(find.textContaining('Real bookings are not open'), findsNothing);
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

  group('Branches', () {
    testWidgets('a new branch starts as a draft', (tester) async {
      final fake = _FakeManagement([]);
      await _start(tester, fake, section: DashboardSection.branches);
      expect(find.text('Main branch'), findsOneWidget);

      await tester.tap(find.text('New branch'));
      await tester.pumpAndSettle();
      // The name and area are required.
      await tester.tap(find.text('Save branch'));
      await tester.pumpAndSettle();
      expect(
        find.text('Write the branch name and choose its area.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Branch name'),
        'Second branch',
      );
      // The area list is searchable (English or Arabic): typing narrows it.
      await tester.tap(find.byType(DropdownMenu<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Test area').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save branch'));
      await tester.pumpAndSettle();
      expect(fake.calls, ['branch:Second branch:draft']);
      expect(find.text('Second branch'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
    });

    testWidgets('an owner gives a branch its map position', (tester) async {
      final fake = _FakeManagement([]);
      await _start(tester, fake, section: DashboardSection.branches);
      expect(find.text('Not yet'), findsOneWidget);
      await tester.tap(find.text('Map position').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Latitude'),
        '30.0444',
      );
      await tester.tap(find.text('Save position'));
      await tester.pumpAndSettle();
      // One number alone is refused before anything is sent.
      expect(find.textContaining('Enter both numbers'), findsOneWidget);
      expect(fake.calls, isEmpty);
      await tester.enterText(
        find.widgetWithText(TextField, 'Longitude'),
        '31.2357',
      );
      await tester.tap(find.text('Save position'));
      await tester.pumpAndSettle();
      expect(fake.calls, ['location:branch-1:30.0444:31.2357']);
    });

    testWidgets('a branch with listed classes is not archived', (tester) async {
      final fake = _FakeManagement([
        _class(
          status: 'published',
          times: const [WeeklyTime('sunday', '18:00', '20:00')],
        ),
      ]);
      await _start(tester, fake, section: DashboardSection.branches);
      expect(find.text('1 listed of 1'), findsOneWidget);
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(
        find.text('Archive or move the listed classes of this branch first.'),
        findsOneWidget,
      );
      expect(fake.branches.single.status, 'published');
    });
  });

  group('Schedule', () {
    testWidgets('shows the week and records a lecture change', (tester) async {
      // Today is Friday 27 Nov 2026 (Cairo); the week starts Saturday 21 Nov.
      final period = PeriodRow(
        id: 'period-1',
        label: 'Late November',
        kind: 'month',
        startsOn: DateTime(2026, 11, 22),
        endsOn: DateTime(2026, 12, 6),
        opensOn: DateTime(2026, 11, 15),
        pricePiasters: 80000,
        quota: 10,
        bookingsOpen: true,
        sessions: [
          (DateTime(2026, 11, 22), '18:00', '20:00'),
          (DateTime(2026, 11, 29), '18:00', '20:00'),
          (DateTime(2026, 12, 6), '18:00', '20:00'),
        ],
      );
      final fake = _FakeManagement([
        // Archived, but its booked students still attend.
        _class(status: 'unlisted', periods: [period]),
      ]);
      await _start(tester, fake, section: DashboardSection.schedule);
      expect(find.text('21 Nov 2026 to 27 Nov 2026'), findsOneWidget);
      expect(find.text('Sunday, 22 Nov 2026'), findsOneWidget);
      // A past lecture cannot be changed.
      expect(find.text('Change'), findsNothing);

      await tester.tap(find.byTooltip('Next week'));
      await tester.pumpAndSettle();
      expect(find.text('Sunday, 29 Nov 2026'), findsOneWidget);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      // Moving needs valid times.
      await tester.enterText(find.widgetWithText(TextField, 'Starts'), '9');
      await tester.enterText(
        find.widgetWithText(TextField, 'Reason for the students'),
        'Hall maintenance',
      );
      await tester.tap(find.text('Move lecture'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Use 24-hour times'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Starts'), '16:00');
      await tester.enterText(find.widgetWithText(TextField, 'Ends'), '18:00');
      await tester.tap(find.text('Move lecture'));
      await tester.pumpAndSettle();
      expect(fake.calls, ['session:move:Hall maintenance']);
      expect(find.text('Recent changes'), findsOneWidget);
      expect(
        find.textContaining('Moved 29 Nov 2026, 18:00 to 29 Nov 2026, 16:00'),
        findsOneWidget,
      );
    });
  });

  group('Registration policy (Phase 7C)', () {
    test('the status of a year in words, and the form checks', () {
      final p = RegistrationPolicyRow(
        yearId: 'y',
        enabled: true,
        opensOn: DateTime(2026, 9),
        closesOn: DateTime(2026, 9, 30),
        feePiasters: null,
        submissionLimit: 3,
        holdHours: 48,
        cancelNoticeHours: 24,
      );
      expect(
        policyStatus(null, DateTime(2026, 9, 5)),
        startsWith('Not set up'),
      );
      expect(
        policyStatus(p, DateTime(2026, 8, 30)),
        'Applications open on 1 Sep 2026.',
      );
      expect(
        policyStatus(p, DateTime(2026, 9, 5)),
        'Accepting applications until 30 Sep 2026.',
      );
      expect(
        policyStatus(p, DateTime(2026, 10)),
        'Applications closed on 30 Sep 2026.',
      );
      String? check({
        String fee = '',
        String limit = '3',
        String hold = '48',
        String notice = '24',
        int closesDay = 30,
      }) => policyProblem(
        opensOn: DateTime(2026, 9, 10),
        closesOn: DateTime(2026, 9, closesDay),
        fee: fee,
        limit: limit,
        hold: hold,
        notice: notice,
      );
      // The current year first, then the next, never an ended one.
      AcademicYearRow year(String id, int from) => AcademicYearRow(
        id: id,
        label: id,
        startsOn: DateTime(from, 9),
        endsOn: DateTime(from + 1, 8, 31),
      );
      final setup = CenterSetup(
        branches: const [],
        teachers: const [],
        subjects: const [],
        grades: const [],
        areas: const [],
        classes: const [],
        branchDetails: const [],
        years: [year('next', 2027), year('old', 2025), year('now', 2026)],
      );
      expect(
        [for (final y in plannedYears(setup, DateTime(2026, 11, 29))) y.id],
        ['now', 'next'],
      );
      // A year turned off is not offered for a new policy.
      final off = CenterSetup(
        branches: const [],
        teachers: const [],
        subjects: const [],
        grades: const [],
        areas: const [],
        classes: const [],
        branchDetails: const [],
        years: [
          year('now', 2026),
          AcademicYearRow(
            id: 'off',
            label: 'off',
            startsOn: DateTime(2027, 9),
            endsOn: DateTime(2028, 8, 31),
            active: false,
          ),
        ],
      );
      expect(
        [for (final y in plannedYears(off, DateTime(2026, 11, 29))) y.id],
        ['now'],
      );
      expect(check(), isNull);
      expect(check(fee: '250'), isNull);
      expect(check(closesDay: 9), isNotNull);
      expect(check(limit: '0'), isNotNull);
      expect(check(limit: '11'), isNotNull);
      expect(check(hold: '11'), isNotNull);
      expect(check(hold: '73'), isNotNull);
      expect(check(notice: '23'), isNotNull);
      expect(check(notice: '337'), isNotNull);
    });

    testWidgets('an owner sets up the year and sees what changes do', (
      tester,
    ) async {
      final fake = _FakeManagement([_class()]);
      await _start(tester, fake, section: DashboardSection.registrations);
      expect(find.text('Annual registration · 2026–2027'), findsOneWidget);
      expect(find.textContaining('Not set up'), findsOneWidget);
      expect(find.text('1 of 1 listed classes'), findsNothing);

      await tester.tap(find.text('Set up registration'));
      await tester.pumpAndSettle();
      expect(find.text('What a change does'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Applications per student'),
        '0',
      );
      await tester.tap(find.text('Save policy'));
      await tester.pumpAndSettle();
      expect(
        find.text('Applications per student: from 1 to 10.'),
        findsOneWidget,
      );
      expect(fake.calls, isEmpty);

      await tester.enterText(
        find.widgetWithText(TextField, 'Applications per student'),
        '2',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Registration fee (EGP)'),
        '150',
      );
      await tester.tap(find.text('Save policy'));
      await tester.pumpAndSettle();
      expect(fake.calls.single, startsWith('policy:center-a:2026-2027:true:'));
      expect(fake.calls.single, endsWith(':15000:2:48:24'));
      expect(find.text('Registration policy saved.'), findsOneWidget);
      expect(
        find.textContaining('Accepting applications until'),
        findsOneWidget,
      );
      expect(find.text('EGP 150, paid at the center'), findsOneWidget);
    });

    testWidgets('a class can be booked without a registration, on purpose', (
      tester,
    ) async {
      final fake = _FakeManagement([_class()]);
      await _start(tester, fake);
      expect(find.text('Needed before booking'), findsOneWidget);
      await tester.tap(find.text('Book without registration'));
      await tester.pumpAndSettle();
      expect(find.textContaining('are not changed'), findsOneWidget);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      // The booking switch keeps its value; only the rule changes.
      expect(fake.calls, ['bookings:false:false']);
      expect(find.text('Not needed for this class'), findsOneWidget);
      // Opening bookings keeps the class's own rule (it used to be reset).
    });
  });
}
