import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/demo_auth_repository.dart';
import 'package:thanawia/data/models/account.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/features/account/presentation/delete_account_screen.dart';
import 'package:thanawia/features/auth/presentation/reset_password_screen.dart';
import 'package:thanawia/features/auth/presentation/sign_in_screen.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/location_picker.dart';
import '../../helpers/screen_size.dart';

// Authentication completion phase: the email-link flows (confirmation and
// password reset), the neutral "check your email" screen, and account deletion,
// driven through the real screens on the Demo accounts (no server needed).

SignUpData _data({String email = 'mariam@example.com'}) => SignUpData(
  firstName: 'Mariam',
  secondName: 'Adel',
  lastName: 'Hassan',
  dateOfBirth: CalendarDate(2010, 5, 3),
  whatsappNumber: '010 1234 5678',
  email: email,
  password: 'secret123',
  study: const StudentPreferences(
    areaId: shoubraArea,
    gradeId: secondary3,
    systemChoice: DecidedSystem(thanaweyaAmma),
    trackId: taScience,
  ),
);

DemoAuthRepository _auth({bool confirm = false}) =>
    DemoAuthRepository(clock: FixedClock(DateTime.utc(2026, 11, 24, 12)))
      ..requireEmailConfirmation = confirm;

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String label, String row) async {
  final selector = find.text(label).first;
  await _scrollTo(tester, selector);
  await tester.tap(selector);
  await tester.pumpAndSettle();
  if (label == 'Area') {
    // The two-level location picker: governorate, then area.
    await chooseInPicker(tester, '$row, Cairo');
    return;
  }
  await tester.tap(find.text(row).last);
  await tester.pumpAndSettle();
}

/// Fills in and sends the Create account form for [email].
Future<void> _signUpThroughTheForm(
  WidgetTester tester, {
  String email = 'mariam@example.com',
}) async {
  await tester.tap(find.text('Create an account'));
  await tester.pumpAndSettle();
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), 'Mariam');
  await tester.enterText(fields.at(1), 'Adel');
  await tester.enterText(fields.at(2), 'Hassan');
  await tester.enterText(fields.at(3), '010 1234 5678');
  await tester.enterText(fields.at(4), email);
  await tester.enterText(fields.at(5), 'secret123');
  await tester.pumpAndSettle();
  await _scrollTo(tester, find.text('Date of birth').first);
  await tester.tap(find.text('Date of birth').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  await _choose(tester, 'Area', 'Shoubra');
  await _choose(tester, 'Education system', 'Thanaweya Amma');
  await _choose(tester, 'Grade', 'Secondary 3');
  await _scrollTo(tester, find.text('Branch').first);
  await tester.tap(find.text('Branch').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Science'));
  await tester.pumpAndSettle();
  final button = find.widgetWithText(FilledButton, 'Create account');
  await _scrollTo(tester, button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  group('Check your email (Confirm email on)', () {
    testWidgets('says the same neutral thing and offers to send it again', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
      final auth = _auth(confirm: true);
      await startThanawia(tester, overrides: demoOverrides(accounts: auth));
      await _signUpThroughTheForm(tester);

      expect(find.text('Check your email'), findsWidgets);
      expect(
        find.textContaining(
          'If mariam@example.com can be used for a new account, we have sent it '
          'a message.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('already exists'), findsNothing);
      expect(find.byType(HomeScreen), findsNothing);
    });

    testWidgets('an address that already has an account sees the same screen', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
      final auth = _auth(confirm: true);
      // The address is taken (by a signed-up, not yet confirmed student).
      await auth.signUp(_data());
      await startThanawia(tester, overrides: demoOverrides(accounts: auth));
      await _signUpThroughTheForm(tester);

      expect(
        find.textContaining(
          'If mariam@example.com can be used for a new '
          'account, we have sent it a message.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('already exists'), findsNothing);
    });

    testWidgets('Send it again works once a minute', (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
      final auth = _auth(confirm: true);
      await startThanawia(tester, overrides: demoOverrides(accounts: auth));
      await _signUpThroughTheForm(tester);

      await tester.tap(find.text('Send it again'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(auth.resendCount, 1);
      expect(
        find.text('If this email can be used, we sent it another message.'),
        findsOneWidget,
      );
      expect(find.text('Sent. Try again in a minute'), findsOneWidget);

      // Pressing while it waits does nothing.
      await tester.tap(find.text('Sent. Try again in a minute'));
      await tester.pump();
      expect(auth.resendCount, 1);

      // After a minute it is available again.
      await tester.pump(const Duration(seconds: 61));
      expect(find.text('Send it again'), findsOneWidget);
      await tester.tap(find.text('Send it again'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(auth.resendCount, 2);
      // Let the second cooldown end, so no timer is left pending.
      await tester.pump(const Duration(seconds: 61));
    });
  });

  group('Email confirmation link', () {
    testWidgets('opening it signs the student in and says so', (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
      final auth = _auth(confirm: true);
      await startThanawia(tester, overrides: demoOverrides(accounts: auth));
      await _signUpThroughTheForm(tester);
      expect(find.byType(HomeScreen), findsNothing);

      auth.simulateConfirmationLink('mariam@example.com');
      await tester.pumpAndSettle();

      expect(auth.current, isNotNull);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Your email is confirmed. Welcome!'), findsOneWidget);
    });

    testWidgets('a link that cannot be used says what to do next', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
      final auth = _auth();
      await startThanawia(tester, overrides: demoOverrides(accounts: auth));
      expect(find.byType(SignInScreen), findsOneWidget);

      auth.simulateFailedLink();
      await tester.pumpAndSettle();

      expect(
        find.textContaining('That link could not be used'),
        findsOneWidget,
      );
      // Still signed out, still on Sign in.
      expect(auth.current, isNull);
      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });

  group('Password reset link', () {
    Future<DemoAuthRepository> openResetLink(WidgetTester tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1600);
      final auth = _auth();
      await auth.signUp(_data());
      await auth.signOut();
      await startThanawia(tester, overrides: demoOverrides(accounts: auth));
      expect(find.byType(SignInScreen), findsOneWidget);
      auth.simulateRecoveryLink('mariam@example.com');
      await tester.pumpAndSettle();
      return auth;
    }

    testWidgets('holds the app on the new-password screen, not Home', (
      tester,
    ) async {
      final auth = await openResetLink(tester);
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(SignInScreen), findsNothing);
      // The link gave a session, but the app is not "open" yet.
      expect(auth.inPasswordRecovery, isTrue);
    });

    testWidgets('refuses a weak password and a mismatch', (tester) async {
      await openResetLink(tester);
      final fields = find.byType(TextField);

      await tester.enterText(fields.at(0), 'short1');
      await tester.enterText(fields.at(1), 'short1');
      await tester.tap(find.widgetWithText(FilledButton, 'Save new password'));
      await tester.pumpAndSettle();
      expect(
        find.text('Use at least 8 characters with a letter and a number.'),
        findsOneWidget,
      );

      await tester.enterText(fields.at(0), 'brandnew456');
      await tester.enterText(fields.at(1), 'brandnew457');
      await tester.tap(find.widgetWithText(FilledButton, 'Save new password'));
      await tester.pumpAndSettle();
      expect(find.text('The two passwords are not the same.'), findsOneWidget);
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
    });

    testWidgets('saving a new password signs the student in', (tester) async {
      final auth = await openResetLink(tester);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'brandnew456');
      await tester.enterText(fields.at(1), 'brandnew456');
      await tester.tap(find.widgetWithText(FilledButton, 'Save new password'));
      await tester.pumpAndSettle();

      expect(auth.inPasswordRecovery, isFalse);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ResetPasswordScreen), findsNothing);

      // The new password works, the old one does not.
      await auth.signOut();
      await tester.pumpAndSettle();
      final old = await auth.signIn(
        email: 'mariam@example.com',
        password: 'secret123',
      );
      expect(
        old,
        const Ok<AuthOutcome>(AuthRefused(AuthRefusal.invalidCredentials)),
      );
    });

    testWidgets('cancelling signs the student out', (tester) async {
      final auth = await openResetLink(tester);
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(auth.inPasswordRecovery, isFalse);
      expect(auth.current, isNull);
      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });

  group('Delete account', () {
    Future<DemoAuthRepository> openDeleteScreen(WidgetTester tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1600);
      final auth = _auth();
      await auth.signUp(_data());
      await startThanawia(tester, overrides: demoOverrides(accounts: auth));
      await tester.tap(
        find.descendant(
          of: find.byType(AppBottomNavigation),
          matching: find.text('Profile'),
        ),
      );
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Delete account'));
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      return auth;
    }

    testWidgets('says exactly what is deleted and asks for the password', (
      tester,
    ) async {
      await openDeleteScreen(tester);
      expect(find.byType(DeleteAccountScreen), findsOneWidget);
      expect(find.text('Delete your account?'), findsOneWidget);
      expect(find.textContaining('This cannot be undone'), findsOneWidget);
      expect(find.text('Your password'), findsOneWidget);
    });

    testWidgets('an empty or wrong password deletes nothing', (tester) async {
      final auth = await openDeleteScreen(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete my account'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your password to confirm.'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'not-the-password1');
      await tester.tap(find.widgetWithText(FilledButton, 'Delete my account'));
      await tester.pumpAndSettle();
      expect(find.text('That password is not right.'), findsOneWidget);
      expect(auth.current, isNotNull);
      expect(find.byType(DeleteAccountScreen), findsOneWidget);
    });

    testWidgets('the right password deletes the account and signs out', (
      tester,
    ) async {
      final auth = await openDeleteScreen(tester);
      await tester.enterText(find.byType(TextField).first, 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Delete my account'));
      await tester.pumpAndSettle();

      expect(auth.current, isNull);
      expect(find.byType(SignInScreen), findsOneWidget);
      final again = await auth.signIn(
        email: 'mariam@example.com',
        password: 'secret123',
      );
      expect(
        again,
        const Ok<AuthOutcome>(AuthRefused(AuthRefusal.invalidCredentials)),
      );
    });

    testWidgets('Keep my account leaves the account untouched', (tester) async {
      final auth = await openDeleteScreen(tester);
      await tester.tap(find.text('Keep my account'));
      await tester.pumpAndSettle();
      expect(find.byType(DeleteAccountScreen), findsNothing);
      expect(auth.current, isNotNull);
    });
  });
}
