import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/booking_settings/booking_settings_page.dart';
import 'package:thanawia_admin_dashboard/features/classes/class_booking_checklist.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

// The platform owner's booking settings and the class checklist (migration 53).
// Invented answers; the rules themselves are tested in the database.

const _owner = AdminIdentity(
  isAdmin: true,
  isOwner: true,
  email: 'owner@sample.test',
);

Map<String, Object?> _settings({bool on = false}) => {
  'outcome': 'settings',
  'enabled': on,
  'environment': 'development',
  'would_open': <Object?>[],
  'registration_centers': <Object?>[],
  'waiting_requests': 0,
  'confirmed_bookings': 0,
  'history': <Object?>[],
};

Future<List<(String, Map<String, Object?>)>> _pump(
  WidgetTester tester,
  Object? Function(String function) answer,
) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = <(String, Map<String, Object?>)>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        identityProvider.overrideWithValue(_owner),
        clockProvider.overrideWithValue(FixedClock(DateTime.utc(2026, 12, 9))),
        refreshIntervalProvider.overrideWithValue(null),
        serverCallProvider.overrideWithValue((function, params) async {
          calls.add((function, params));
          return answer(function);
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: BookingSettingsPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

/// A published real center class where only the switch, a period and the
/// organizer are missing.
Map<String, Object?> _class() => {
  'is_demo': false,
  'publication_status': 'published',
  'teacher': 'A Teacher',
  'center': 'A Center',
  'eligibility_reasons': ['real_bookings_not_open'],
  'organizer_enabled': false,
  'state': 'closed',
  'weekly_times': 1,
  'decider_account': true,
  'requires_registration': false,
  'registration_open': false,
  'periods': <Object?>[],
};

Map<String, BookingCheck> _checks(Map<String, Object?> d) => {
  for (final c in bookingChecklist(d)) c.title: c,
};

void main() {
  testWidgets('shows it off; switching on sends the reason and the words', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      (f) => f == 'admin_booking_settings' ? _settings() : {'outcome': 'saved'},
    );
    expect(find.text('Switched off'), findsOneWidget);
    expect(find.textContaining('development project'), findsOneWidget);
    expect(
      find.textContaining('No center is authorized for annual registration'),
      findsOneWidget,
    );
    // Nothing is changed by looking.
    expect(calls.map((c) => c.$1).toSet(), {'admin_booking_settings'});

    await tester.tap(find.text('Switch real bookings on'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Ready for one class');
    await tester.enterText(find.byType(TextField).last, 'OPEN REAL BOOKINGS');
    await tester.tap(find.widgetWithText(FilledButton, 'Switch on'));
    await tester.pumpAndSettle();
    final change = calls.singleWhere((c) => c.$1 == 'admin_set_real_bookings');
    expect(change.$2, {
      'p_enabled': true,
      'p_reason': 'Ready for one class',
      'p_confirmation': 'OPEN REAL BOOKINGS',
    });
  });

  testWidgets('cancelling the dialog changes nothing', (tester) async {
    final calls = await _pump(tester, (_) => _settings());
    await tester.tap(find.text('Switch real bookings on'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.$1).toSet(), {'admin_booking_settings'});
  });

  testWidgets('anyone but an owner sees why, and no switch', (tester) async {
    await _pump(tester, (_) => {'reason': 'owner_only'});
    expect(find.text('Only a platform owner can do this.'), findsOneWidget);
    expect(find.text('Switch real bookings on'), findsNothing);
  });

  test('the checklist names the missing period, organizer and switch', () {
    final checks = _checks(_class());
    expect(
      checks['Platform-wide booking switch on']!.fix,
      contains('Booking settings'),
    );
    expect(
      checks['A booking period students can join']!.fix,
      allOf(contains('No booking period yet'), contains('New period')),
    );
    expect(
      checks['Organizer takes requests']!.fix,
      allOf(contains('Open bookings'), contains('after the platform switch')),
    );
    expect(
      checks['Booking opened for this class by a platform owner']!.fix,
      contains('Open booking'),
    );
    for (final done in [
      'Class listed for students',
      'Teacher listed, verified and active',
      'Center verified and active',
      'Written agreement in effect',
      'Weekly lecture times',
      'Someone can accept or decline requests',
    ]) {
      expect(checks[done]!.done, isTrue, reason: done);
    }
    expect(checks, isNot(contains('Annual registration for new students')));
  });

  test('a period\'s own problems and a closed registration are explained', () {
    final checks = _checks({
      ..._class(),
      'eligibility_reasons': <Object?>[],
      'organizer_enabled': true,
      'state': 'open',
      'requires_registration': true,
      'periods': [
        {
          'label': 'Month one',
          'problems': ['availability_not_confirmed', 'no_seats'],
        },
      ],
    });
    expect(
      checks['A booking period students can join']!.fix,
      allOf(contains('Month one'), contains('14 days'), contains('no seat')),
    );
    expect(
      checks['Annual registration for new students']!.fix,
      contains('controlled separately'),
    );

    final ready = bookingChecklist({
      ..._class(),
      'eligibility_reasons': <Object?>[],
      'organizer_enabled': true,
      'state': 'open',
      'periods': [
        {'label': 'Month one', 'problems': <Object?>[]},
      ],
    });
    expect(ready.where((c) => !c.done), isEmpty);
  });
}
