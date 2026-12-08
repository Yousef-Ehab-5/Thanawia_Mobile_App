import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia_center_dashboard/features/classes/teacher_proposals_panel.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

Map<String, Object?> _proposal(String status) => {
  'id': 'p1',
  'status': status,
  'teacher': 'A Teacher',
  'branch': 'Main branch',
  'subject': 'Physics',
  'grades': ['Secondary 3'],
  'offering_id': null,
  'data': {
    'title': 'Evening physics',
    'price_piasters': 20000,
    'price_unit': 'per_month',
    'delivery_mode': 'hybrid',
    'slots': <Object?>[],
  },
};

Map<String, Object?> _change({String? blocked, bool stale = false}) => {
  ..._proposal('pending'),
  'offering_id': 'o1',
  'before': {
    'title': 'Evening physics',
    'price_piasters': 15000,
    'price_unit': 'per_month',
    'delivery_mode': 'hybrid',
    'grade_ids': <Object?>[],
  },
  'commitments': {'bookings': 2},
  'stale': stale,
  'blocked': blocked,
};

Future<(List<(String, Map<String, Object?>)>, List<bool>)> _pump(
  WidgetTester tester,
  String status, {
  Map<String, Object?>? proposal,
}) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = <(String, Map<String, Object?>)>[];
  final changed = <bool>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        serverCallProvider.overrideWithValue((function, params) async {
          calls.add((function, params));
          return function == 'center_class_proposals'
              ? {
                  'outcome': 'proposals',
                  'proposals': [proposal ?? _proposal(status)],
                }
              : {'outcome': 'approved'};
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: TeacherProposalsPanel(
            centerId: 'c1',
            onChanged: () => changed.add(true),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (calls, changed);
}

void main() {
  testWidgets('a waiting proposal is approved by the center', (tester) async {
    final (calls, changed) = await _pump(tester, 'pending');
    expect(find.text('Evening physics'), findsOneWidget);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    final decision = calls.singleWhere(
      (c) => c.$1 == 'center_decide_class_proposal',
    );
    expect(decision.$2['p_approve'], isTrue);
    expect(changed, [true]);
  });

  testWidgets('a change shows what differs and the seats students hold', (
    tester,
  ) async {
    await _pump(tester, 'pending', proposal: _change());
    expect(find.text('Price: EGP 150.00 → EGP 200.00'), findsOneWidget);
    expect(find.text('Students hold 2 seats.'), findsOneWidget);
    final approve = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Approve'),
    );
    expect(approve.onPressed, isNotNull);
  });

  for (final (name, proposal, reason) in [
    ('that breaks bookings', _change(blocked: 'times_committed'), 'booked'),
    ('that is out of date', _change(stale: true), 'changed after'),
  ]) {
    testWidgets('a change $name cannot be approved', (tester) async {
      final (calls, _) = await _pump(tester, 'pending', proposal: proposal);
      expect(find.textContaining('Cannot be approved'), findsOneWidget);
      expect(find.textContaining(reason), findsWidgets);
      final approve = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Approve'),
      );
      expect(approve.onPressed, isNull);
      expect(
        calls.where((c) => c.$1 == 'center_decide_class_proposal'),
        isEmpty,
      );
    });
  }

  testWidgets('decided proposals take no space', (tester) async {
    await _pump(tester, 'approved');
    expect(find.text('Class proposals from your teachers'), findsNothing);
  });
}
