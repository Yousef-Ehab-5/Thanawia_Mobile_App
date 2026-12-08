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

Future<(List<(String, Map<String, Object?>)>, List<bool>)> _pump(
  WidgetTester tester,
  String status,
) async {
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
                  'proposals': [_proposal(status)],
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

  testWidgets('decided proposals take no space', (tester) async {
    await _pump(tester, 'approved');
    expect(find.text('Class proposals from your teachers'), findsNothing);
  });
}
