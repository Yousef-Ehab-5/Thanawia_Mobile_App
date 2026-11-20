import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';

import '../../tool/launcher_harness/main.dart';
import '../helpers/fake_external_launcher.dart';

// The harness screen, with a recording fake in place of the real launcher: it
// asks for exactly the two hand-offs, with the fictional number, and nothing
// else. (The real launcher is tested in test/data/launch.)

void main() {
  testWidgets('it has two buttons and no input of any kind', (tester) async {
    await tester.pumpWidget(HarnessApp(launcher: FakeExternalLauncher()));
    expect(find.byType(FilledButton), findsNWidgets(3));
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    expect(find.text('Marker: $harnessMarker'), findsOneWidget);
  });

  testWidgets('the dialer button asks for the dialer with the fictional '
      'number, once', (tester) async {
    final launcher = FakeExternalLauncher();
    await tester.pumpWidget(HarnessApp(launcher: launcher));
    await tester.tap(find.text('Open the dialer'));
    await tester.pumpAndSettle();
    expect(launcher.calls, [(FakeLaunch.dial, harnessNumber)]);
    expect(find.text('Last result: Dialer: opened'), findsOneWidget);
  });

  testWidgets('the WhatsApp button opens a chat with the fictional number and '
      'no message', (tester) async {
    final launcher = FakeExternalLauncher();
    await tester.pumpWidget(HarnessApp(launcher: launcher));
    await tester.tap(find.text('Open a WhatsApp chat (no message)'));
    await tester.pumpAndSettle();
    expect(launcher.calls, [(FakeLaunch.whatsApp, harnessNumber)]);
    expect(find.text('Last result: WhatsApp: opened'), findsOneWidget);
  });

  testWidgets('the directions button asks for directions to the fictional '
      'address, once', (tester) async {
    final launcher = FakeExternalLauncher();
    await tester.pumpWidget(HarnessApp(launcher: launcher));
    await tester.tap(find.text('Ask for directions'));
    await tester.pumpAndSettle();
    expect(launcher.calls, [(FakeLaunch.directions, harnessAddress)]);
    expect(find.text('Last result: Directions: opened'), findsOneWidget);
  });

  testWidgets('a refused hand-off is reported as failed', (tester) async {
    final launcher = FakeExternalLauncher()
      ..result = const Err(UnexpectedFailure('x'));
    await tester.pumpWidget(HarnessApp(launcher: launcher));
    await tester.tap(find.text('Open a WhatsApp chat (no message)'));
    await tester.pumpAndSettle();
    expect(find.text('Last result: WhatsApp: failed'), findsOneWidget);
  });

  test('the number is the fictional one (…555 01xx range)', () {
    expect(harnessNumber, '+12025550100');
  });
}
