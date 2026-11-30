import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart';

void main() {
  group('activationProblem', () {
    String? check({
      String code = 'ABCDE-FGHIJ-KLMNO-PQRST',
      String name = 'Mona Adel',
      String email = 'mona@example.com',
      String password = 'secret123',
      String confirm = 'secret123',
      String phone = '010 1234 5678',
      bool askPhone = true,
    }) => activationProblem(
      code: code,
      fullName: name,
      email: email,
      password: password,
      confirm: confirm,
      phone: phone,
      askPhone: askPhone,
    );

    test('a complete form passes', () {
      expect(check(), isNull);
      expect(check(phone: '+201012345678'), isNull);
      expect(check(phone: '', askPhone: false), isNull);
    });

    test('each field is checked', () {
      expect(check(code: 'ABC'), contains('invitation code'));
      expect(check(name: 'Mona'), contains('full name'));
      expect(check(email: 'mona'), contains('email'));
      expect(check(phone: '123'), contains('mobile'));
      expect(check(password: 'short1', confirm: 'short1'), contains('8'));
      expect(
        check(password: 'longpassword', confirm: 'longpassword'),
        contains('numbers'),
      );
      expect(check(confirm: 'secret124'), contains('not the same'));
    });

    test('no school details are asked', () {
      // The form has no grade, area, system or track: nothing to check.
      expect(check(askPhone: false), isNull);
    });
  });

  testWidgets('sign-in offers activation; the form sends the details', (
    tester,
  ) async {
    ActivationForm? sent;
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DashboardSignInScreen(
          title: 'Center Dashboard',
          intro: 'Sign in.',
          onSignIn: (_, _) async => SignInOutcome.failed,
          activationPage: () => DashboardActivationScreen(
            dashboardName: 'Center Dashboard',
            intro: 'For invited people.',
            onActivate: (form) async {
              sent = form;
              return const ActivationResult.pending(confirmEmailFirstMessage);
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Activate your account'));
    await tester.pumpAndSettle();
    expect(find.text('Invitation code'), findsOneWidget);
    expect(find.text('Mobile number'), findsOneWidget);
    expect(find.textContaining('Grade'), findsNothing);
    expect(find.textContaining('Area'), findsNothing);

    await tester.tap(find.text('Activate account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('invitation code you received'), findsOneWidget);
    expect(sent, isNull);

    // Fields in order: code, name, email, mobile, password, confirm.
    final values = [
      'ABCDE-FGHIJ-KLMNO-PQRST',
      'Mona Adel',
      'mona@example.com',
      '010 1234 5678',
      'secret123',
      'secret123',
    ];
    for (final (i, v) in values.indexed) {
      await tester.enterText(find.byType(TextField).at(i), v);
    }
    await tester.tap(find.text('Activate account'));
    await tester.pumpAndSettle();
    expect(sent!.code, 'ABCDE-FGHIJ-KLMNO-PQRST');
    expect(sent!.phone, '010 1234 5678');
    // The email must be confirmed first: said as information, page stays.
    expect(find.textContaining('confirmation link'), findsOneWidget);
    expect(find.text('Activate your account'), findsOneWidget);
  });

  testWidgets('the administrator form asks no mobile number', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DashboardActivationScreen(
          dashboardName: 'Admin Dashboard',
          intro: 'Administrators.',
          askPhone: false,
          onActivate: (_) async => const ActivationResult.done('Done.'),
        ),
      ),
    );
    expect(find.text('Mobile number'), findsNothing);
    expect(find.text('Confirm password'), findsOneWidget);
  });
}
