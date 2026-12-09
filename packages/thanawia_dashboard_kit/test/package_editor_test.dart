import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia_dashboard_kit/package_editor.dart';

// The package editor asks the server for the setup and a live preview, shows the
// lectures and the total, and saves exactly what was typed.

final _setup = <String, Object?>{
  'outcome': 'packages',
  'capacity': 8,
  'capacity_floor': 0,
  'capacity_fixed_by_class': false,
  'class_rate_piasters': 15000,
  'weekly_times': 1,
  'academic_years': [
    {
      'id': 'ay-1',
      'label': '2026/2027',
      'starts_on': '2026-09-01',
      'ends_on': '2027-06-30',
    },
  ],
  'packages': <Object?>[],
};

/// A server that counts three Mondays whatever the dates are.
final class _Server {
  final calls = <(String, Map<String, Object?>)>[];
  String? previewRefusal;

  Future<Object?> call(String function, Map<String, Object?> params) async {
    calls.add((function, params));
    switch (function) {
      case 'class_packages':
        return _setup;
      case 'package_preview':
        if (previewRefusal != null) {
          return {'reason': previewRefusal};
        }
        final session = params['p_session_price_piasters'] as int?;
        final fixed = params['p_price_piasters'] as int?;
        final calculated = params['p_pricing_model'] == 'calculated';
        final list = session == null ? null : session * 3;
        final total = calculated ? list : fixed;
        return {
          'outcome': 'preview',
          'kind': params['p_kind'],
          'pricing_model': params['p_pricing_model'],
          'packages': 1,
          'session_count': 3,
          'session_price_piasters': session,
          'total_piasters': total,
          'list_price_piasters': list,
          'discount_piasters': list == null
              ? 0
              : (list - total!).clamp(0, 1 << 30),
          'class_rate_piasters': 15000,
          'class_rate_total_piasters': 45000,
          'lectures': [
            {'date': '2026-12-14', 'start': '16:00', 'end': '18:00'},
            {'date': '2026-12-21', 'start': '16:00', 'end': '18:00'},
            {'date': '2026-12-28', 'start': '16:00', 'end': '18:00'},
          ],
        };
      default:
        return {'outcome': 'saved', 'period_id': 'p-new'};
    }
  }
}

Future<void> _open(
  WidgetTester tester,
  _Server server, {
  bool independent = false,
}) async {
  tester.view.physicalSize = const Size(1400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showPackageEditor(
              context,
              call: server.call,
              offeringId: 'class-1',
              independent: independent,
              today: DateTime(2026, 12, 9),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  // The preview waits a moment after the last change.
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a calculated month shows the total of the lectures included', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server);

    expect(find.text('New booking package'), findsOneWidget);
    // The class rate is the starting session price.
    expect(find.text('150'), findsOneWidget);
    expect(find.text('Total EGP 450 for 3 lectures'), findsOneWidget);
    expect(
      find.text('Calculated: EGP 150 × 3 lectures = EGP 450'),
      findsOneWidget,
    );
    expect(find.text('Included lectures (3)'), findsOneWidget);
    final preview = server.calls.lastWhere((c) => c.$1 == 'package_preview').$2;
    expect(preview['p_pricing_model'], 'calculated');
    expect(preview['p_price_piasters'], isNull);
    expect(preview['p_kind'], 'month');
  });

  testWidgets('a fixed package shows the saving and warns about the class '
      'rate', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await tester.tap(find.text('Fixed package price'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, 'Package price (EGP)'),
      '600',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Total EGP 600 for 3 lectures'), findsOneWidget);
    expect(
      find.textContaining('The class rate for 3 lectures is EGP 450'),
      findsOneWidget,
    );
  });

  testWidgets('saving sends what was typed, including the seats per lecture', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server);
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'December');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save package'));
    await tester.pumpAndSettle();

    final saved = server.calls
        .lastWhere((c) => c.$1 == 'center_save_package')
        .$2;
    expect(saved['p_offering_id'], 'class-1');
    expect(saved['p_kind'], 'month');
    expect(saved['p_label'], 'December');
    expect(saved['p_pricing_model'], 'calculated');
    expect(saved['p_session_price_piasters'], 15000);
    expect(saved['p_price_piasters'], isNull);
    expect(saved['p_seat_capacity'], 8);
    expect(find.text('New booking package'), findsNothing);
  });

  testWidgets('a teacher\'s own class sends no seat count of its own', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server, independent: true);
    await tester.enterText(
      find.widgetWithText(TextField, 'Name'),
      'First term',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save package'));
    await tester.pumpAndSettle();

    final saved = server.calls
        .lastWhere((c) => c.$1 == 'teacher_save_package')
        .$2;
    expect(saved.containsKey('p_seat_capacity'), isFalse);
    expect(saved['p_pricing_model'], 'calculated');
  });

  testWidgets('a refusal of the dates is explained and nothing is saved', (
    tester,
  ) async {
    final server = _Server()..previewRefusal = 'no_sessions';
    await _open(tester, server);

    expect(
      find.textContaining('No lecture of this class falls between'),
      findsOneWidget,
    );
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save package'),
    );
    expect(save.onPressed, isNull);
    expect(server.calls.any((c) => c.$1 == 'center_save_package'), isFalse);
  });
}
