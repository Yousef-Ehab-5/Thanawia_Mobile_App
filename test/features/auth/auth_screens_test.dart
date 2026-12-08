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
import 'package:thanawia/features/auth/presentation/sign_in_screen.dart';
import 'package:thanawia/features/auth/presentation/sign_up_screen.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';
import 'package:thanawia/features/onboarding/presentation/study_form_screen.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/location_picker.dart';
import '../../helpers/screen_size.dart';

// Opening the app signed out shows Sign in; Create account asks for everything
// and only the branches that fit the system and grade; signing up or in leads
// to Home; signing out leads back.

SignUpData _signUpData() => SignUpData(
  firstName: 'Mariam',
  secondName: 'Adel',
  lastName: 'Hassan',
  dateOfBirth: CalendarDate(2010, 5, 3),
  whatsappNumber: '010 1234 5678',
  email: 'mariam@example.com',
  password: 'secret123',
  study: const StudentPreferences(
    areaId: shoubraArea,
    gradeId: secondary3,
    systemChoice: DecidedSystem(thanaweyaAmma),
    trackId: taScience,
  ),
);

DemoAuthRepository _auth() =>
    DemoAuthRepository(clock: FixedClock(DateTime.utc(2026, 11, 24, 12)));

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
}

/// Opens the sheet of a selector by its label and chooses a row.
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

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a signed-out student sees Sign in first, with both options', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
    await startThanawia(tester, overrides: demoOverrides(accounts: _auth()));
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('wrong credentials are refused without saying which was wrong', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
    await startThanawia(tester, overrides: demoOverrides(accounts: _auth()));
    await tester.enterText(find.byType(TextField).at(0), 'nobody@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'whatever1');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('empty fields ask for the email and password', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
    await startThanawia(tester, overrides: demoOverrides(accounts: _auth()));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your email and your password.'), findsOneWidget);
  });

  testWidgets('Create account marks every missing field', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
    await startThanawia(tester, overrides: demoOverrides(accounts: _auth()));
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);

    await _scrollTo(
      tester,
      find.widgetWithText(FilledButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your first name.'), findsOneWidget);
    expect(find.text('Enter your second name.'), findsOneWidget);
    expect(find.text('Enter your last name.'), findsOneWidget);
    expect(find.text('Choose your date of birth.'), findsOneWidget);
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Choose a password.'), findsOneWidget);
    expect(find.text('Choose the area where you live.'), findsOneWidget);
    expect(find.text('Choose your education system.'), findsOneWidget);
    expect(find.text('Choose your grade.'), findsOneWidget);
  });

  testWidgets('the branch question follows the system and the grade', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
    await startThanawia(tester, overrides: demoOverrides(accounts: _auth()));
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    // Nothing asked until both are chosen.
    expect(find.text('Branch'), findsNothing);

    await _choose(tester, 'Education system', 'Thanaweya Amma');
    await _choose(tester, 'Grade', 'Secondary 1');
    // Grade 1: no branch yet.
    expect(find.text('Branch'), findsNothing);
    expect(find.textContaining('has no branch yet'), findsOneWidget);

    await _choose(tester, 'Grade', 'Secondary 2');
    expect(find.text('Branch'), findsOneWidget);
    await _scrollTo(tester, find.text('Branch'));
    await tester.tap(find.text('Branch'));
    await tester.pumpAndSettle();
    // Grade 2 of Thanaweya Amma: Literary or Scientific, nothing else.
    expect(find.text('Literary'), findsOneWidget);
    expect(find.text('Scientific'), findsOneWidget);
    expect(find.text('Science'), findsNothing);
    expect(find.text('Business'), findsNothing);
    await tester.tap(find.text('Scientific'));
    await tester.pumpAndSettle();

    // Grade 3: Literary, Science, Mathematics; the chosen branch is cleared
    // because it is not one of them.
    await _choose(tester, 'Grade', 'Secondary 3');
    expect(find.text('Choose your branch'), findsOneWidget);
    await tester.tap(find.text('Branch'));
    await tester.pumpAndSettle();
    expect(find.text('Literary'), findsOneWidget);
    expect(find.text('Science'), findsOneWidget);
    expect(find.text('Mathematics'), findsOneWidget);
    await tester.tap(find.text('Mathematics'));
    await tester.pumpAndSettle();

    // Changing the system asks for the branch again, with the other system's
    // four choices.
    await _choose(tester, 'Education system', 'Egyptian Baccalaureate');
    expect(find.text('Choose your branch'), findsOneWidget);
    await tester.tap(find.text('Branch'));
    await tester.pumpAndSettle();
    expect(find.text('Medicine and Life Sciences'), findsOneWidget);
    expect(find.text('Engineering and Computer Science'), findsOneWidget);
    expect(find.text('Business'), findsOneWidget);
    expect(find.text('Arts and Literature'), findsOneWidget);
    expect(find.text('Mathematics'), findsNothing);
  });

  testWidgets('a complete sign-up creates the account and opens Home', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
    final auth = _auth();
    await startThanawia(tester, overrides: demoOverrides(accounts: auth));
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Mariam');
    await tester.enterText(fields.at(1), 'Adel');
    await tester.enterText(fields.at(2), 'Hassan');
    await tester.enterText(fields.at(3), '010 1234 5678');
    await tester.enterText(fields.at(4), 'mariam@example.com');
    await tester.enterText(fields.at(5), 'secret123');
    await tester.pumpAndSettle();

    // Date of birth: the picker opens on a 16-year-old; confirm it.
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

    expect(auth.current, isNotNull);
    expect(auth.current!.fullName, 'Mariam Adel Hassan');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(SignInScreen), findsNothing);
  });

  testWidgets(
    'an account without a student profile completes one, then opens Home',
    (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
      final auth = _auth()
        ..addAccountWithoutStudentProfile('owner@example.com', 'secret123');
      await startThanawia(tester, overrides: demoOverrides(accounts: auth));
      await tester.enterText(find.byType(TextField).at(0), 'owner@example.com');
      await tester.enterText(find.byType(TextField).at(1), 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      // Not turned away: offered the student profile, with no email or
      // password fields.
      expect(find.text('Complete your student profile'), findsOneWidget);
      expect(find.text('Email'), findsNothing);
      expect(auth.current, isNull);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Mona');
      await tester.enterText(fields.at(1), 'Adel');
      await tester.enterText(fields.at(2), 'Sami');
      await tester.enterText(fields.at(3), '010 1234 5678');
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Date of birth').first);
      await tester.tap(find.text('Date of birth').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await _choose(tester, 'Area', 'Shoubra');
      await _choose(tester, 'Education system', 'Thanaweya Amma');
      await _choose(tester, 'Grade', 'Secondary 1');

      final button = find.widgetWithText(FilledButton, 'Save student profile');
      await _scrollTo(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(auth.current!.fullName, 'Mona Adel Sami');
      expect(find.byType(HomeScreen), findsOneWidget);
    },
  );

  testWidgets('"Not a student? Sign out" leaves without a profile', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 2400);
    final auth = _auth()
      ..addAccountWithoutStudentProfile('staff@example.com', 'secret123');
    await startThanawia(tester, overrides: demoOverrides(accounts: auth));
    await tester.enterText(find.byType(TextField).at(0), 'staff@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    final leave = find.text('Not a student? Sign out');
    await _scrollTo(tester, leave);
    await tester.tap(leave);
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(auth.current, isNull);
    // Signing in again offers the profile again: nothing was created.
    expect(
      await auth.signIn(email: 'staff@example.com', password: 'secret123'),
      const Ok<AuthOutcome>(NeedsStudentProfile('staff@example.com')),
    );
  });

  testWidgets('signing out leads back to Sign in', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1600);
    final auth = _auth();
    await startThanawia(tester, overrides: demoOverrides(accounts: auth));
    // Create the account the quick way, through the repository.
    await auth.signUp(_signUpData());
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNavigation),
        matching: find.text('Profile'),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(auth.current, isNull);
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets(
    'signing in never shows the study-details onboarding in between',
    (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1600);
      final auth = _auth();
      await auth.signUp(_signUpData());
      await auth.signOut();
      await startThanawia(tester, overrides: demoOverrides(accounts: auth));
      expect(find.byType(SignInScreen), findsOneWidget);

      await tester.enterText(
        find.byType(TextField).at(0),
        'mariam@example.com',
      );
      await tester.enterText(find.byType(TextField).at(1), 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      // Frame by frame, so a one-frame detour would be seen.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          find.byType(StudyFormScreen),
          findsNothing,
          reason: 'onboarding flashed at frame $i',
        );
      }
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    },
  );

  testWidgets('the study details of the account drive Home after sign in', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1600);
    final auth = _auth();
    await auth.signUp(_signUpData());
    await startThanawia(tester, overrides: demoOverrides(accounts: auth));
    // Signed in from the start (the saved session): straight to Home, and the
    // area shown is the account's (Shoubra), not a default.
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.textContaining('Shoubra'), findsWidgets);
  });
}
