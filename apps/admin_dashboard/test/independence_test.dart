import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/centers/center_registration_section.dart';
import 'package:thanawia_admin_dashboard/features/classes/class_booking_panels.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/features/teachers/teacher_independence_sections.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

const _owner = AdminIdentity(isAdmin: true, isOwner: true, email: 'o@x.test');
const _staff = AdminIdentity(isAdmin: true, isOwner: false, email: 's@x.test');

Map<String, Object?> _booking({
  String state = 'closed',
  List<String> eligibility = const [],
}) => {
  'outcome': 'booking',
  'state': state,
  'is_demo': false,
  'publication_status': 'published',
  'teacher': 'A Teacher',
  'teacher_status': 'published',
  'teacher_verification': 'verified',
  'platform_open': eligibility.isEmpty,
  'organizer_enabled': true,
  'confirmed_bookings': 0,
  'eligibility_reasons': eligibility,
  'block_reasons': [...eligibility, if (state != 'open') 'class_closed'],
  'periods': <Object?>[],
  'history': <Object?>[],
};

Future<List<(String, Map<String, Object?>)>> _pump(
  WidgetTester tester,
  Widget child, {
  required AdminIdentity identity,
  required Object? Function(String function) answer,
}) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = <(String, Map<String, Object?>)>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        identityProvider.overrideWithValue(identity),
        clockProvider.overrideWithValue(FixedClock(DateTime.utc(2026, 12, 8))),
        refreshIntervalProvider.overrideWithValue(null),
        serverCallProvider.overrideWithValue((function, params) async {
          calls.add((function, params));
          return answer(function);
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

const _dialog = ClassBookingDialog(offeringId: 'o1', title: 'Physics');

bool _enabled(WidgetTester tester, String label) =>
    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, label))
        .onPressed !=
    null;

void main() {
  testWidgets('an ineligible class cannot be opened and says why', (
    tester,
  ) async {
    await _pump(
      tester,
      _dialog,
      identity: _owner,
      answer: (_) => _booking(eligibility: ['real_bookings_not_open']),
    );
    expect(_enabled(tester, 'Open booking'), isFalse);
    expect(find.text('Platform-wide booking switch on'), findsOneWidget);
    expect(
      find.text('Admin Dashboard › Booking settings (platform owner only).'),
      findsOneWidget,
    );
    expect(find.textContaining('No booking period yet'), findsWidgets);
    expect(find.text('Students cannot request yet'), findsOneWidget);
    expect(find.text('Go to Booking settings'), findsOneWidget);
  });

  testWidgets('opening needs a reason and changes only this class', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      _dialog,
      identity: _owner,
      answer: (f) =>
          f == 'admin_class_booking' ? _booking() : {'outcome': 'saved'},
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    );
    final before = container.read(refreshTickProvider).tick;
    await tester.tap(find.widgetWithText(FilledButton, 'Open booking'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Checked and agreed');
    await tester.tap(find.widgetWithText(FilledButton, 'Open booking').last);
    await tester.pumpAndSettle();
    final change = calls.singleWhere((c) => c.$1 == 'admin_set_class_booking');
    expect(change.$2, {
      'p_offering_id': 'o1',
      'p_action': 'open',
      'p_reason': 'Checked and agreed',
    });
    // The lists behind the panel are read again after a change.
    expect(container.read(refreshTickProvider).tick, before + 1);
  });

  testWidgets('staff see the state but no booking controls', (tester) async {
    await _pump(
      tester,
      _dialog,
      identity: _staff,
      answer: (_) => _booking(state: 'open'),
    );
    expect(find.text('Pause'), findsNothing);
    expect(find.text('Close booking'), findsNothing);
    expect(
      find.text('Only a platform owner can change booking.'),
      findsOneWidget,
    );
  });

  testWidgets('a missing database update is explained, not shown as empty', (
    tester,
  ) async {
    await _pump(
      tester,
      _dialog,
      identity: _owner,
      answer: (_) => throw const ServerRefusal('update_needed'),
    );
    expect(
      find.text('This needs a database update that has not been applied yet.'),
      findsOneWidget,
    );
  });

  testWidgets('a profile with history offers archiving, never deleting', (
    tester,
  ) async {
    await _pump(
      tester,
      const TeacherLifecycleSection(teacherId: 't', teacherName: 'A Teacher'),
      identity: _owner,
      answer: (_) => {
        'outcome': 'lifecycle',
        'account': 'none',
        'dependencies': {
          'classes': 1,
          'blockers': ['not_archived', 'has_classes'],
        },
      },
    );
    expect(find.text('No login account'), findsOneWidget);
    expect(find.text('Archive the profile'), findsOneWidget);
    expect(find.text('Delete permanently'), findsNothing);
    expect(find.text('Disconnect the account'), findsNothing);
    expect(find.textContaining('It has classes'), findsOneWidget);
  });

  testWidgets('annual registration is opened on its own, by an owner', (
    tester,
  ) async {
    Map<String, Object?> answer(String function) =>
        function == 'admin_center_registration'
        ? {
            'outcome': 'registration',
            'authorized': false,
            'open': false,
            'block_reasons': ['real_bookings_not_open'],
          }
        : {'outcome': 'saved'};
    await _pump(
      tester,
      const CenterRegistrationSection(centerId: 'c1'),
      identity: _staff,
      answer: answer,
    );
    expect(find.text('Open registration'), findsNothing);
    final calls = await _pump(
      tester,
      const CenterRegistrationSection(centerId: 'c1'),
      identity: _owner,
      answer: answer,
    );
    expect(
      find.text('The platform-wide booking switch is off.'),
      findsOneWidget,
    );
    expect(
      calls.map((c) => c.$1),
      isNot(contains('admin_set_center_registration')),
    );
  });
}
