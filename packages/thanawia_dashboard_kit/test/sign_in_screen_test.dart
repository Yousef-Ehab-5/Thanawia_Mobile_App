import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart';

Future<void> _pump(
  WidgetTester tester, {
  required Future<SignInOutcome> Function(String, String) onSignIn,
  Future<bool> Function(String)? onReset,
}) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: DashboardSignInScreen(
        title: 'Test Dashboard',
        intro: 'Sign in.',
        onSignIn: onSignIn,
        onRequestReset: onReset,
      ),
    ),
  );
}

void main() {
  testWidgets('asks for both fields, then reports a wrong password', (
    tester,
  ) async {
    final calls = <String>[];
    await _pump(
      tester,
      onSignIn: (email, password) async {
        calls.add(email);
        return SignInOutcome.wrongCredentials;
      },
    );
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your email and password.'), findsOneWidget);
    expect(calls, isEmpty);
    expect(find.text('Forgot password?'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'a@example.test');
    await tester.enterText(find.byType(TextField).last, 'secret');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(calls, ['a@example.test']);
    expect(find.text('Wrong email or password.'), findsOneWidget);
  });

  testWidgets('a reset link answer never tells whether the email exists', (
    tester,
  ) async {
    final sent = <String>[];
    await _pump(
      tester,
      onSignIn: (_, _) async => SignInOutcome.failed,
      onReset: (email) async {
        sent.add(email);
        return true;
      },
    );
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter your email above'), findsOneWidget);
    expect(sent, isEmpty);

    await tester.enterText(find.byType(TextField).first, ' t@example.test ');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(sent, ['t@example.test']);
    expect(
      find.text(
        'If an account uses this email, a link to choose a new password is '
        'on its way.',
      ),
      findsOneWidget,
    );
  });
}
