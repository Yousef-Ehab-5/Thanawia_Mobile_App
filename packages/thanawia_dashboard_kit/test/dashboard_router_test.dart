import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia_dashboard_kit/dashboard_router.dart';
import 'package:thanawia_dashboard_kit/startup.dart';

void main() {
  test('a location survives the round trip through the address', () {
    const at = DashboardLocation('teachers', {'id': 't1', 'filter': 'a b'});
    expect(DashboardLocation.parse(at.uri), at);
  });

  test('anything unknown or oversized in an address is dropped', () {
    final at = DashboardLocation.parse(
      Uri.parse('/te%20ach?token=secret&id=${'x' * 200}&page=25'),
    );
    expect(at.section, '');
    expect(at.params, {'page': '25'});
  });

  test('start-up reports failure and timeout instead of waiting', () async {
    expect(await startUp(() async {}), isNull);
    expect(
      await startUp(() async => throw StateError('no')),
      contains('try again'),
    );
    expect(
      await startUp(
        () => Future<void>.delayed(const Duration(seconds: 1)),
        limit: const Duration(milliseconds: 10),
      ),
      contains('did not answer in time'),
    );
  });

  testWidgets('a start-up failure offers to try again', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      StartupFailureApp(
        theme: AppTheme.light(),
        message: 'Check your connection.',
        onRetry: () => retried++,
      ),
    );
    expect(find.text('The dashboard couldn\'t start'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
  });
}
