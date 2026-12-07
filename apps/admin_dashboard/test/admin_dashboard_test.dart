import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia_admin_dashboard/app.dart';
import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart';
import 'package:thanawia_admin_dashboard/data/onboarding_repository.dart';
import 'package:thanawia_admin_dashboard/features/geography/geography_forms.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_dashboard_kit/image_picking.dart';

import 'support/fakes.dart';

// NO SERVER: the dashboard over fakes that return real server output (test/
// fixtures). The server rules themselves (administrator gate, two-step
// verification, owner-only work, audit) are tested in
// supabase/tests/admin_dashboard_test.sql.

Future<ProviderContainer> _start(
  WidgetTester tester, {
  FakeAccounts? accounts,
  FakeAdminRepository? repo,
  FakePicker? picker,
  FakeOnboarding? onboarding,
  Size size = const Size(1400, 1100),
  AdminSection? section,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      clockProvider.overrideWithValue(
        FixedClock(DateTime.utc(2026, 11, 28, 10)),
      ),
      adminAccountRepositoryProvider.overrideWithValue(
        accounts ?? FakeAccounts(id: 'account-1', factor: 'f1', aal2: true),
      ),
      adminRepositoryProvider.overrideWithValue(repo ?? FakeAdminRepository()),
      imageFilePickerProvider.overrideWithValue(picker ?? FakePicker()),
      onboardingRepositoryProvider.overrideWithValue(
        onboarding ?? FakeOnboarding(),
      ),
      refreshIntervalProvider.overrideWithValue(null),
      attendancePollProvider.overrideWithValue(null),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const AdminDashboardApp(),
    ),
  );
  await tester.pumpAndSettle();
  if (section != null) await _open(tester, container, section);
  return container;
}

Future<void> _open(
  WidgetTester tester,
  ProviderContainer c,
  AdminSection s,
) async {
  c.read(adminSectionProvider.notifier).open(s);
  await tester.pumpAndSettle();
}

Future<void> _reason(WidgetTester tester, String text, String confirm) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'Reason (recorded in the audit log)'),
    text,
  );
  await tester.tap(find.widgetWithText(FilledButton, confirm));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signed out: the sign-in screen, then the code step', (
    tester,
  ) async {
    final accounts = FakeAccounts(factor: 'f1');
    await _start(tester, accounts: accounts);
    expect(find.text('Admin Dashboard'), findsWidgets);
    await tester.enterText(find.byType(TextField).first, 'a@example.test');
    await tester.enterText(find.byType(TextField).last, 'right-1');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    // Signed in with a password only: no administrator data yet.
    expect(find.text('Enter your verification code'), findsOneWidget);
    expect(find.text('Overview'), findsNothing);

    await tester.enterText(find.byType(TextField), '000000');
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not right or has expired'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(accounts.calls, ['verify:f1:000000', 'verify:f1:123456']);
    expect(find.text('Needs attention'), findsOneWidget);
  });

  testWidgets('a first sign-in sets up the authenticator app', (tester) async {
    final accounts = FakeAccounts(id: 'account-1');
    await _start(tester, accounts: accounts);
    expect(find.text('Set up two-step verification'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('ABCD EFGH IJKL MNOP'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Turn on two-step verification'));
    await tester.pumpAndSettle();
    expect(accounts.calls, ['enroll', 'verify:factor-new:123456']);
    expect(find.text('Needs attention'), findsOneWidget);
  });

  testWidgets('an account without an administrator grant sees no data', (
    tester,
  ) async {
    final accounts = FakeAccounts(id: 'student-1', admin: false)
      ..joinable = 'ADMIN-CODE1';
    final repo = FakeAdminRepository();
    await _start(tester, accounts: accounts, repo: repo);
    expect(find.text('No administrator access'), findsOneWidget);
    expect(find.textContaining('never by signing up'), findsOneWidget);
    expect(repo.calls, isEmpty);

    await tester.tap(find.text('I have an administrator invitation code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'WRONG');
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    expect(find.text(invalidAdminInvitationMessage), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ADMIN-CODE1');
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    // Joined as staff: two-step verification comes first.
    expect(find.text('Set up two-step verification'), findsOneWidget);
  });

  testWidgets('overview shows server figures with their definitions', (
    tester,
  ) async {
    await _start(tester);
    expect(find.text('Students with a place'), findsOneWidget);
    expect(
      find.text(
        'Students with a confirmed booking in a period that has not '
        'ended.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('processes no payments'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Latest recorded actions'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Latest recorded actions'), findsOneWidget);
  });

  testWidgets('students: search, open (audited) and suspend with a reason', (
    tester,
  ) async {
    final repo = FakeAdminRepository();
    await _start(tester, repo: repo, section: AdminSection.students);
    await tester.enterText(find.widgetWithText(TextField, 'Search'), 'Ad');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repo.calls, contains('students:Ad:all:0'));
    await tester.tap(find.text('With a place now'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('students:Ad:booked:0'));

    await tester.tap(find.text('Ad Student').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('recorded in the audit log'), findsWidgets);
    expect(find.textContaining('Birth date'), findsOneWidget);
    await tester.tap(find.text('Suspend the account'));
    await tester.pumpAndSettle();
    await _reason(tester, 'x', 'Suspend');
    expect(find.textContaining('at least 3 characters'), findsOneWidget);
    await _reason(tester, 'Spam messages', 'Suspend');
    expect(
      repo.calls.where((c) => c.startsWith('suspend:')).single,
      endsWith(':true:Spam messages'),
    );
  });

  testWidgets('centers: suspension shows its impact first (owner)', (
    tester,
  ) async {
    final repo = FakeAdminRepository();
    await _start(tester, repo: repo, section: AdminSection.centers);
    await tester.tap(find.text('AD A'));
    await tester.pumpAndSettle();
    expect(find.text('What depends on it now'), findsOneWidget);
    await tester.tap(find.text('Suspend'));
    await tester.pumpAndSettle();
    expect(find.textContaining('This touches: 1 listed class'), findsOneWidget);
    expect(find.textContaining('are NOT canceled'), findsOneWidget);
    await _reason(tester, 'Agreement expired', 'Suspend');
    expect(repo.calls, contains('centerState:ad-a:suspend:Agreement expired'));
  });

  testWidgets("an agreement is recorded only with the owner's statement", (
    tester,
  ) async {
    final onboarding = FakeOnboarding();
    await _start(tester, onboarding: onboarding, section: AdminSection.centers);
    await tester.tap(find.text('AD A'));
    await tester.pumpAndSettle();
    expect(
      find.text('•  No written agreement is in effect today.'),
      findsOneWidget,
    );
    final record = find.text('Record a signed agreement');
    Future<void> fillForm() async {
      await tester.ensureVisible(record);
      await tester.tap(record);
      await tester.pumpAndSettle();
      Future<void> fill(String label, String text) =>
          tester.enterText(find.widgetWithText(TextField, label), text);
      await fill('Agreement reference', 'TH-AGR-TEST-1');
      await fill('Signed on', '2026-11-20');
      await fill('Effective from', '2026-12-01');
      await fill(
        'Your statement for the audit log',
        'Signed copy in the office file, both sides signed',
      );
    }

    // Without the box ticked, nothing is recorded.
    await fillForm();
    await tester.tap(find.widgetWithText(FilledButton, 'Record agreement'));
    await tester.pumpAndSettle();
    expect(find.textContaining('confirm that you hold'), findsOneWidget);
    expect(onboarding.calls, isEmpty);

    await fillForm();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.tap(find.widgetWithText(FilledButton, 'Record agreement'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, [
      'agreement:ad-a:TH-AGR-TEST-1:2026-11-20:2026-12-01',
    ]);
    // Recorded for a date that has not come: not "In effect" yet (the owner
    // saw it labelled "Revoked"), and still revocable by the owner.
    expect(find.text('Starts 1 Dec 2026'), findsOneWidget);
    expect(find.text('In effect'), findsNothing);
    expect(find.text('Revoked'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Revoke'), findsWidgets);
    expect(
      find.text('•  No written agreement is in effect today.'),
      findsOneWidget,
    );
    // The other conditions also keep real bookings closed.
    expect(find.text('•  The center is not verified.'), findsOneWidget);
    expect(find.textContaining('closed on the whole platform'), findsOneWidget);
  });

  testWidgets('an agreement already in effect, ended or revoked is labelled', (
    tester,
  ) async {
    AgreementRow row(String id, String status) => AgreementRow(
      id: id,
      reference: 'REF-$id',
      signedOn: CalendarDate(2026, 10, 1),
      effectiveFrom: CalendarDate(2026, 10, 15),
      effectiveUntil: null,
      status: status,
      recordedBy: 'owner@example.test',
      recordedAt: DateTime.utc(2026, 10, 1),
    );
    final onboarding = FakeOnboarding()
      ..agreements.addAll([
        row('a', 'active'),
        row('b', 'expired'),
        row('c', 'revoked'),
      ]);
    await _start(tester, onboarding: onboarding, section: AdminSection.centers);
    await tester.tap(find.text('AD A'));
    await tester.pumpAndSettle();
    expect(find.text('In effect'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
    expect(find.text('Revoked'), findsOneWidget);
    expect(
      find.textContaining('No written agreement is in effect'),
      findsNothing,
    );
  });

  group('attendance', () {
    testWidgets('shows counts, scanners, centers and the scan log', (
      tester,
    ) async {
      final repo = FakeAdminRepository();
      await _start(
        tester,
        repo: repo,
        section: AdminSection.attendance,
        size: const Size(1400, 6000),
      );
      expect(find.textContaining('Monitoring only'), findsOneWidget);
      expect(repo.calls, contains('attendance:2026-11-22:2026-11-28:null'));
      expect(find.text('Lectures held'), findsOneWidget);
      expect(find.text('25'), findsWidgets);
      expect(find.text('86%'), findsOneWidget);
      expect(find.text('By QR ticket'), findsOneWidget);
      expect(find.text('AD Center A'), findsWidgets);
      expect(find.textContaining('15 present · 3 late'), findsOneWidget);
      expect(find.text('EGP 4800'), findsOneWidget);
      expect(find.text('Scan log'), findsOneWidget);
      // Nothing to record or change, and no student is named.
      expect(find.text('Mark…'), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('the range and the center filter read again', (tester) async {
      final repo = FakeAdminRepository();
      await _start(
        tester,
        repo: repo,
        section: AdminSection.attendance,
        size: const Size(1400, 6000),
      );
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('attendance:2026-11-28:2026-11-28:null'));
      await tester.tap(find.text('Last 30 days'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('attendance:2026-10-30:2026-11-28:null'));
      await tester.tap(find.text('All centers'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AD Center B').last);
      await tester.pumpAndSettle();
      expect(repo.calls, contains('attendance:2026-10-30:2026-11-28:ad-b'));
      expect(repo.calls, contains('scans:0:ad-b:null'));
    });

    testWidgets('the scan log pages and filters', (tester) async {
      final repo = FakeAdminRepository();
      // Tall, so the whole page is built (a list builds only what is near).
      await _start(
        tester,
        repo: repo,
        section: AdminSection.attendance,
        size: const Size(1400, 6000),
      );
      final more = find.text('Show more (25 of 27)');
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(repo.calls, contains('scans:25:null:null'));
      expect(find.text('Show more (25 of 27)'), findsNothing);
      expect(find.textContaining('Refused: code expired'), findsWidgets);
    });

    testWidgets('a failed read offers Try again', (tester) async {
      final repo = FakeAdminRepository()..failWith = const OfflineFailure();
      await _start(tester, repo: repo, section: AdminSection.attendance);
      expect(find.text("You're offline"), findsWidgets);
      repo.failWith = null;
      await tester.tap(find.text('Try again').first);
      await tester.pumpAndSettle();
      expect(find.text('Lectures held'), findsOneWidget);
    });
  });

  testWidgets('an old student profile is decided with a reason, kept', (
    tester,
  ) async {
    final onboarding = FakeOnboarding();
    await _start(
      tester,
      onboarding: onboarding,
      section: AdminSection.approvals,
      // Tall enough for the reviews below the verification queues.
      size: const Size(1400, 2600),
    );
    final decide = find.text('Not a student');
    expect(find.text('owner@example.test'), findsOneWidget);
    await tester.tap(decide);
    await tester.pumpAndSettle();
    await _reason(tester, 'Center owner account only', 'Keep as not a student');
    expect(onboarding.calls, [
      'review:acc-owner:false:Center owner account only',
    ]);
  });

  testWidgets('a new teacher with a similar name is checked first', (
    tester,
  ) async {
    final repo = FakeAdminRepository();
    final onboarding = FakeOnboarding(
      similar: const [
        SimilarTeacher(
          id: 't-1',
          name: 'Ahmed Samir',
          nameAr: null,
          isDemo: false,
          status: 'published',
        ),
      ],
    );
    await _start(
      tester,
      repo: repo,
      onboarding: onboarding,
      section: AdminSection.teachers,
    );
    await tester.tap(find.text('New teacher'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Full name'),
      'Mr. Ahmed Samir',
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownMenuItem<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Create the draft'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['similar:Mr. Ahmed Samir']);
    expect(find.text('This teacher may already exist'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(repo.calls.where((c) => c.startsWith('saveTeacher')), isEmpty);
  });

  testWidgets('center owner invitation: the code is shown once', (
    tester,
  ) async {
    final repo = FakeAdminRepository();
    await _start(tester, repo: repo, section: AdminSection.centers);
    await tester.tap(find.text('AD A'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Invite an owner'));
    await tester.tap(find.text('Invite an owner'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Email of the person'),
      'Owner@Example.test',
    );
    await tester.tap(find.text('Create the invitation'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('invite:center_owner:ad-a:owner@example.test'));
    expect(find.text('AAAAA-BBBBB-CCCCC-DDDDD'), findsOneWidget);
    expect(find.textContaining('shown only now'), findsOneWidget);
  });

  testWidgets('administrator staff do not get owner-only controls', (
    tester,
  ) async {
    final accounts = FakeAccounts(
      id: 'account-2',
      owner: false,
      factor: 'f1',
      aal2: true,
    );
    final c = await _start(
      tester,
      accounts: accounts,
      section: AdminSection.centers,
    );
    expect(find.text('Administrator staff'), findsOneWidget);
    await tester.tap(find.text('AD A'));
    await tester.pumpAndSettle();
    expect(find.text('Suspend'), findsNothing);
    expect(
      find.text('Suspending and reactivating are for platform owners.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    await _open(tester, c, AdminSection.permissions);
    expect(find.text('Invite an administrator'), findsNothing);
    await _open(tester, c, AdminSection.catalog);
    expect(
      find.text('Read only: catalog changes are for platform owners.'),
      findsOneWidget,
    );
    final toggle = tester.widget<Switch>(find.byType(Switch).first);
    expect(toggle.onChanged, isNull);

    await _open(tester, c, AdminSection.bookings);
    await tester.tap(find.textContaining('Ad Student').first);
    await tester.pumpAndSettle();
    expect(find.text('Cancel this booking'), findsNothing);
    expect(
      find.textContaining('Only a platform owner can cancel'),
      findsOneWidget,
    );
  });

  testWidgets('an owner cancels a booking only with a 10-character reason', (
    tester,
  ) async {
    final repo = FakeAdminRepository();
    await _start(tester, repo: repo, section: AdminSection.bookings);
    await tester.tap(find.textContaining('Ad Student').first);
    await tester.pumpAndSettle();
    // The booking's lifecycle history, from the server.
    expect(find.text('Lifecycle history'), findsOneWidget);
    expect(
      find.text('Booking confirmed by a center owner', skipOffstage: false),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Cancel this booking'));
    await tester.tap(find.text('Cancel this booking'));
    await tester.pumpAndSettle();
    await _reason(tester, 'too short', 'Cancel the booking');
    expect(
      find.text('Write a reason of at least 10 characters.'),
      findsOneWidget,
    );
    await _reason(tester, 'Duplicate account, confirmed', 'Cancel the booking');
    expect(
      repo.calls.where((c) => c.startsWith('cancelBooking:')).single,
      endsWith(':Duplicate account, confirmed'),
    );
  });

  testWidgets('the legacy review classifies a class with a reason', (
    tester,
  ) async {
    final repo = FakeAdminRepository();
    await _start(tester, repo: repo, section: AdminSection.classes);
    await tester.tap(find.text('Physics · AD Teacher X'));
    await tester.pumpAndSettle();
    expect(find.text('Classify this class'), findsOneWidget);
    expect(find.textContaining('nothing is assumed'), findsOneWidget);
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Education system'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thanaweya Amma').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Only some tracks'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Science'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Academic year'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('2026–2027').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save the classification'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Write a reason'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Reason (recorded in the audit log)'),
      'Confirmed with the center',
    );
    await tester.tap(find.text('Save the classification'));
    await tester.pumpAndSettle();
    expect(
      repo.calls.where((c) => c.startsWith('classify:')).single,
      'classify:ad-o:thanaweya-amma:listed:ta-science:2026-2027:'
      'Confirmed with the center',
    );
  });

  testWidgets('a refused change shows the server\'s reason', (tester) async {
    final repo = FakeAdminRepository()..refuseWith = 'last_owner';
    await _start(tester, repo: repo, section: AdminSection.permissions);
    // Your own grant has no buttons (nobody changes their own access).
    expect(find.text('admin@example.test (you)'), findsNothing);
    await tester.tap(find.text('Make owner').first);
    await tester.pumpAndSettle();
    await _reason(tester, 'Rotation of duties', 'Make owner');
    expect(find.textContaining('at least one platform owner'), findsOneWidget);
  });

  testWidgets('catalog: an owner turns an item off', (tester) async {
    final repo = FakeAdminRepository();
    await _start(tester, repo: repo, section: AdminSection.catalog);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(
      repo.calls.where((c) => c.startsWith('catalogActive:system:')).single,
      endsWith(':false'),
    );
    expect(find.text('Saved.'), findsOneWidget);
  });

  group('catalog names', () {
    // A database with migration 40 returns the Arabic name of each item.
    Map<String, dynamic> withArabic() {
      final json = fixture('catalog');
      for (final key in ['systems', 'grades', 'tracks', 'subjects']) {
        for (final item in json[key] as List) {
          (item as Map<String, dynamic>)['name_ar'] = null;
        }
      }
      return json;
    }

    testWidgets('an older database offers no Arabic name', (tester) async {
      await _start(
        tester,
        repo: FakeAdminRepository(),
        section: AdminSection.catalog,
      );
      await tester.tap(find.byTooltip('Rename').first);
      await tester.pumpAndSettle();
      expect(find.text('Arabic name (optional)'), findsNothing);
    });

    testWidgets('an Arabic name is entered and saved', (tester) async {
      final repo = FakeAdminRepository()..catalogJson = withArabic();
      await _start(tester, repo: repo, section: AdminSection.catalog);
      await tester.tap(find.byTooltip('Edit names').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Arabic name (optional)'),
        'اختبار',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      final call = repo.calls.singleWhere(
        (c) => c.startsWith('saveCatalog:system:'),
      );
      expect(call, contains('"name_ar":"اختبار"'));
    });

    testWidgets('a grade-to-track link offers only that system tracks', (
      tester,
    ) async {
      await _start(
        tester,
        repo: FakeAdminRepository(),
        section: AdminSection.catalog,
      );
      await tester.tap(find.textContaining('Track options').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Add a link'));
      await tester.pumpAndSettle();
      Finder dropdown(String label) => find.ancestor(
        of: find.text(label),
        matching: find.byType(DropdownButtonFormField<String>),
      );
      await tester.tap(dropdown('Education systems').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thanaweya Amma').last);
      await tester.pumpAndSettle();
      await tester.tap(dropdown('Tracks').first);
      await tester.pumpAndSettle();
      // The menu holds that system's tracks and none of the Baccalaureate's.
      expect(find.text('Literary'), findsWidgets);
      expect(find.text('Business'), findsNothing);
    });
  });

  group('catalog subjects', () {
    // A database with migration 42 returns each subject's icon; one subject
    // (a test fixture) is on no track list.
    Map<String, dynamic> withIcons() {
      final json = fixture('catalog');
      for (final item in json['subjects'] as List) {
        (item as Map<String, dynamic>)['icon_key'] = null;
      }
      (json['subjects'] as List).add(<String, dynamic>{
        'id': 'test-subject',
        'name': 'Test Subject',
        'curriculum_order': 99,
        'active': true,
        'used': 0,
        'icon_key': null,
      });
      return json;
    }

    Future<FakeAdminRepository> openSubjects(
      WidgetTester tester,
      Map<String, dynamic>? json,
    ) async {
      final repo = FakeAdminRepository();
      if (json != null) repo.catalogJson = json;
      await _start(tester, repo: repo, section: AdminSection.catalog);
      await tester.tap(find.textContaining('Subjects (').first);
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('a subject on no track list says so, with how to fix it', (
      tester,
    ) async {
      await openSubjects(tester, withIcons());
      expect(find.textContaining('under "Track subjects"'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Test Subject'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('On no track list'), findsOneWidget);
    });

    testWidgets('an icon is chosen and saved', (tester) async {
      final repo = await openSubjects(tester, withIcons());
      await tester.tap(find.byTooltip('Rename').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Default icon'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      final call = repo.calls.singleWhere(
        (c) => c.startsWith('saveCatalog:subject:'),
      );
      expect(call, contains('"icon_key":"history"'));
    });

    testWidgets('an older database offers no icon', (tester) async {
      await openSubjects(tester, null);
      await tester.tap(find.byTooltip('Rename').first);
      await tester.pumpAndSettle();
      expect(find.text('Default icon'), findsNothing);
    });

    testWidgets('the first link of a track warns that its list starts', (
      tester,
    ) async {
      await _start(
        tester,
        repo: FakeAdminRepository(),
        section: AdminSection.catalog,
      );
      await tester.tap(find.textContaining('Track subjects (').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Add a link'));
      await tester.pumpAndSettle();
      Future<void> chooseTrack(String name) async {
        await tester.tap(
          find
              .ancestor(
                of: find.text('Tracks'),
                matching: find.byType(DropdownButtonFormField<String>),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(name).last);
        await tester.pumpAndSettle();
      }

      final warning = find.textContaining('has no subject list yet');
      await chooseTrack('Scientific');
      expect(warning, findsOneWidget);
    });
  });

  group('geography', () {
    testWidgets('lists governorates and areas with usage, English and Arabic', (
      tester,
    ) async {
      await _start(
        tester,
        repo: FakeAdminRepository(),
        section: AdminSection.geography,
      );
      expect(find.text('Cairo'), findsWidgets);
      expect(find.text('Qalyubia'), findsWidgets);
      expect(find.textContaining('Shoubra'), findsWidgets);
      expect(find.textContaining('Dokki'), findsWidgets);
      expect(find.textContaining('0 centers, 0 listed'), findsWidgets);
    });

    testWidgets('search finds an area by its Arabic name', (tester) async {
      await _start(
        tester,
        repo: FakeAdminRepository(),
        section: AdminSection.geography,
      );
      await tester.enterText(
        find.byType(TextField).first,
        '\u0634\u0628\u0631\u0627',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Shoubra'), findsWidgets);
      expect(find.textContaining('Dokki'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No place matches'), findsOneWidget);
    });

    testWidgets('a duplicate is stopped before saving', (tester) async {
      final repo = FakeAdminRepository();
      await _start(tester, repo: repo, section: AdminSection.geography);
      await tester.tap(find.text('Add area'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(geoNameFieldKey), 'Dokki');
      await tester.pumpAndSettle();
      // The fixture says an exact duplicate exists: the button is disabled.
      expect(find.textContaining('already exists'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Add the area'),
            )
            .onPressed,
        isNull,
      );
      expect(repo.calls.any((c) => c.startsWith('saveArea')), isFalse);
    });

    testWidgets('an owner turns an area off with a reason', (tester) async {
      final repo = FakeAdminRepository();
      await _start(tester, repo: repo, section: AdminSection.geography);
      await tester.tap(find.byType(Switch).at(1));
      await tester.pumpAndSettle();
      await _reason(tester, 'Not served any more', 'Turn off');
      expect(
        repo.calls.where((c) => c.startsWith('geoActive:')).single,
        contains(':false:Not served any more'),
      );
    });

    testWidgets('a governorate still needs its English name', (tester) async {
      final repo = FakeAdminRepository();
      await _start(tester, repo: repo, section: AdminSection.geography);
      await tester.tap(find.text('Add governorate'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      expect(find.text('Fill in "English name".'), findsOneWidget);
      expect(repo.calls.any((c) => c.startsWith('saveGovernorate')), isFalse);

      await tester.enterText(find.byKey(geoNameFieldKey), ' Alexandria ');
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      expect(
        repo.calls.singleWhere((c) => c.startsWith('saveGovernorate')),
        'saveGovernorate:null:{"name":"Alexandria","name_ar":null,'
        '"sort_order":null,"country_id":"egypt"}',
      );
    });

    // Field groups never crowd each other: each label starts well below what
    // precedes it, counters and helper text included.
    // The wide window is tall enough for the side menu; the narrow one is short
    // so the dialog has to scroll.
    for (final (open, width, height) in [
      ('Add area', 1400.0, 900.0),
      ('Add area', 390.0, 560.0),
      ('Add governorate', 1400.0, 900.0),
      ('Add governorate', 390.0, 560.0),
    ]) {
      testWidgets('$open at $width: spaced, scrollable, no overflow', (
        tester,
      ) async {
        await _start(
          tester,
          repo: FakeAdminRepository(),
          section: AdminSection.geography,
          size: Size(width, height),
        );
        await tester.scrollUntilVisible(
          find.text(open),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(open));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final area = open == 'Add area';
        final english = tester.getRect(find.byKey(geoNameFieldKey));
        final arabicLabel = tester.getRect(find.text('Arabic name (optional)'));
        // The English field's own box includes its character counter.
        expect(arabicLabel.top - english.bottom, greaterThanOrEqualTo(16));
        if (area) {
          final governorate = tester.getRect(
            find.byKey(geoGovernorateFieldKey),
          );
          final englishLabel = tester.getRect(find.text('English name'));
          expect(
            englishLabel.top - governorate.bottom,
            greaterThanOrEqualTo(16),
          );
          final lat = tester.getRect(find.byKey(geoLatitudeFieldKey));
          final lng = tester.getRect(find.byKey(geoLongitudeFieldKey));
          if (width > 600) {
            expect(lng.top, lat.top);
            expect(lng.left - lat.right, greaterThanOrEqualTo(16));
          } else {
            expect(lng.top, greaterThan(lat.bottom + 16));
          }
        }
        // The last field can be scrolled into view on a short window.
        await tester.ensureVisible(find.byKey(geoOrderFieldKey));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byKey(geoOrderFieldKey)).bottom,
          lessThan(height),
        );
      });
    }

    testWidgets('every unused place offers delete', (tester) async {
      await _start(
        tester,
        repo: FakeAdminRepository(),
        section: AdminSection.geography,
      );
      expect(find.byIcon(Icons.delete_outline), findsWidgets);
      expect(find.text('In use'), findsNothing);
    });
  });

  testWidgets('analytics: rates with their definitions', (tester) async {
    final repo = FakeAdminRepository();
    final c = await _start(tester, repo: repo, section: AdminSection.analytics);
    expect(find.text('Approval rate'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Unique students'), findsOneWidget);
    await tester.tap(find.text('Last 90 days'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 'report:2026-08-31:2026-11-28');
    expect(c.read(reportRangeProvider), 90);
  });

  testWidgets('a failed read offers Try again', (tester) async {
    final repo = FakeAdminRepository()..failWith = const OfflineFailure();
    await _start(tester, repo: repo);
    expect(find.text('You\'re offline'), findsOneWidget);
    repo.failWith = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Needs attention'), findsOneWidget);
  });

  for (final width in [390.0, 820.0, 1400.0]) {
    testWidgets('every section lays out at $width wide', (tester) async {
      final c = await _start(tester, size: Size(width, 900));
      for (final s in AdminSection.values) {
        await _open(tester, c, s);
        expect(tester.takeException(), isNull, reason: s.label);
      }
    });
  }
}
