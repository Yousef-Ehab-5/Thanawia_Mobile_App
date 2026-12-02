import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_teacher_dashboard/app.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_account_repository.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_change_feed.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_repository.dart';
import 'package:thanawia_teacher_dashboard/features/shell/teacher_shell.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';

import 'support/fakes.dart';

// NO SERVER: the dashboard over fakes that return real server output (test/
// fixtures). The server rules themselves (teacher-only access, rosters,
// decisions) are tested in supabase/tests/teacher_dashboard_test.sql.

const _teacher = TeacherAccess(teacherId: 'td-t1', teacherName: 'TD One');

Future<ProviderContainer> _start(
  WidgetTester tester, {
  FakeAccounts? accounts,
  FakeTeacherRepository? repo,
  FakeFeed? feed,
  FakePicker? picker,
  Size size = const Size(1400, 1100),
  TeacherSection? section,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    // A failed read is shown at once (no automatic retry in tests).
    retry: (_, _) => null,
    overrides: [
      clockProvider.overrideWithValue(
        FixedClock(DateTime.utc(2026, 11, 28, 10)),
      ),
      teacherAccountRepositoryProvider.overrideWithValue(
        accounts ?? FakeAccounts(id: 'account-1', teachers: const [_teacher]),
      ),
      teacherRepositoryProvider.overrideWithValue(
        repo ?? FakeTeacherRepository(),
      ),
      teacherChangeFeedProvider.overrideWithValue(feed),
      imageFilePickerProvider.overrideWithValue(picker ?? FakePicker(null)),
      refreshIntervalProvider.overrideWithValue(null),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const TeacherDashboardApp(),
    ),
  );
  await tester.pumpAndSettle();
  if (section != null) {
    container.read(teacherSectionProvider.notifier).open(section);
    await tester.pumpAndSettle();
  }
  return container;
}

Future<void> _open(
  WidgetTester tester,
  ProviderContainer c,
  TeacherSection s,
) async {
  c.read(teacherSectionProvider.notifier).open(s);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sign in; an account without a teacher grant has no access', (
    tester,
  ) async {
    final accounts = FakeAccounts();
    await _start(tester, accounts: accounts);
    expect(find.text('Teacher Dashboard'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'x@example.test');
    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'right-1');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('No teacher access'), findsOneWidget);
    expect(find.textContaining('never by signing up'), findsOneWidget);
    expect(find.text('My classes'), findsNothing);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Teacher Dashboard'), findsOneWidget);
  });

  testWidgets('an invitation code from Thanawia links the teacher', (
    tester,
  ) async {
    final accounts = FakeAccounts(id: 'invited-1')
      ..joinable = 'ABCDE-12345'
      ..joinTeacher = _teacher;
    await _start(tester, accounts: accounts);
    expect(find.text('No teacher access'), findsOneWidget);
    await tester.tap(find.text('Join with an invitation code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'WRONG');
    await tester.tap(find.text('Link'));
    await tester.pumpAndSettle();
    expect(find.text(invalidTeacherInvitationMessage), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' ABCDE-12345 ');
    await tester.tap(find.text('Link'));
    await tester.pumpAndSettle();
    expect(accounts.joinCodes, ['WRONG', 'ABCDE-12345']);
    expect(find.text('No teacher access'), findsNothing);
    expect(find.textContaining('now linked to'), findsOneWidget);
  });

  test('a code for another dashboard says where it gave access', () {
    expect(otherDashboardMessage('teacher', null), isNull);
    expect(
      otherDashboardMessage('center_owner', 'Horizon'),
      contains('Center Dashboard for Horizon'),
    );
    expect(
      otherDashboardMessage('thanawia_admin', null),
      contains('Admin Dashboard'),
    );
  });

  testWidgets('a reset link asks for a new password first', (tester) async {
    final accounts = FakeAccounts(id: 'account-1', teachers: const [_teacher]);
    await _start(tester, accounts: accounts);
    accounts.recoveries.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Choose a new password'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'short');
    await tester.tap(find.text('Save the new password'));
    await tester.pumpAndSettle();
    expect(find.textContaining('at least 8 characters'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'longer-pass-9');
    await tester.enterText(find.byType(TextField).last, 'other-pass-9');
    await tester.tap(find.text('Save the new password'));
    await tester.pumpAndSettle();
    expect(find.text('The two passwords are not the same.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'longer-pass-9');
    await tester.tap(find.text('Save the new password'));
    await tester.pumpAndSettle();
    expect(accounts.newPasswords, ['longer-pass-9']);
    expect(find.text('Choose a new password'), findsNothing);
    expect(find.bySemanticsLabel('Confirmed students: 1'), findsOneWidget);
  });

  testWidgets('overview figures come from the server', (tester) async {
    await _start(tester);
    expect(find.bySemanticsLabel('Confirmed students: 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Confirmed enrollments: 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Groups listed: 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Centers: 1'), findsOneWidget);
    expect(find.text('Lecture moved'), findsWidgets);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Physics · G1 · TD A, TD month: 1 confirmed \+ 1 waiting of 5',
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('my classes: read-only details and filters', (tester) async {
    await _start(tester, section: TeacherSection.classes);
    expect(find.text('Physics · G1'), findsOneWidget);
    expect(find.text('Not set by the center'), findsOneWidget);
    expect(find.text('Sunday 6:00–8:00 PM'), findsOneWidget);
    expect(
      find.text('1 confirmed · 1 waiting · 3 seats left of 5'),
      findsOneWidget,
    );
    // No editing controls for center-owned settings.
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Close bookings'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'chemistry');
    await tester.pumpAndSettle();
    expect(find.text('No class matches these filters'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'phys');
    await tester.pumpAndSettle();
    expect(find.text('Physics · G1'), findsOneWidget);
  });

  testWidgets(
    'schedule: weeks in Cairo, moves and cancellations with reasons',
    (tester) async {
      await _start(tester, section: TeacherSection.schedule);
      expect(find.text('28 Nov 2026 to 4 Dec 2026'), findsOneWidget);
      await tester.tap(find.byTooltip('Next week'));
      await tester.pumpAndSettle();
      expect(find.text('5 Dec 2026 to 11 Dec 2026'), findsOneWidget);
      expect(find.text('Physics · G1'), findsOneWidget);
      await tester.tap(find.byTooltip('Next week'));
      await tester.pumpAndSettle();
      expect(find.text('Moved: Teacher travel'), findsOneWidget);
      await tester.tap(find.byTooltip('Next week'));
      await tester.pumpAndSettle();
      expect(find.text('Canceled: Holiday'), findsOneWidget);

      // The day agenda of the canceled lecture tells the same.
      await tester.tap(find.text('Day'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Sat 19 Dec ('));
      await tester.pumpAndSettle();
      expect(
        find.text('Canceled by the center. Reason: Holiday'),
        findsOneWidget,
      );
    },
  );

  testWidgets('my students: confirmed students only, minimum details', (
    tester,
  ) async {
    await _start(tester, section: TeacherSection.students);
    expect(find.text('Salma Family'), findsOneWidget);
    expect(find.textContaining('Secondary 3'), findsOneWidget);
    expect(find.text('1 confirmed enrollment'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'nobody');
    await tester.pumpAndSettle();
    expect(find.text('No student matches'), findsOneWidget);
  });

  testWidgets('invitations: accept after confirming; the center moves on', (
    tester,
  ) async {
    final repo = FakeTeacherRepository();
    final c = await _start(tester, repo: repo);
    // The waiting request shows as a badge on Invitations.
    expect(find.text('1'), findsWidgets);
    await _open(tester, c, TeacherSection.invitations);
    expect(find.text('TD A'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.text('Teach at TD A?'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(repo.calls.where((x) => x.startsWith('decide')), isEmpty);

    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.calls, contains('decide:td-a:true'));
    expect(find.text('You now teach at TD A.'), findsOneWidget);
    expect(find.text('No requests waiting'), findsOneWidget);
    await _open(tester, c, TeacherSection.centers);
    expect(find.text('You teach here'), findsNWidgets(2));
  });

  testWidgets('profile: photo checks, then upload and save', (tester) async {
    final repo = FakeTeacherRepository();
    final picker = FakePicker(
      PickedImage(
        bytes: Uint8List(10),
        name: 'a.gif',
        contentType: 'image/gif',
      ),
    );
    await _start(
      tester,
      repo: repo,
      picker: picker,
      section: TeacherSection.profile,
    );
    expect(find.text('TD One'), findsWidgets);
    expect(find.textContaining('kept by Thanawia'), findsOneWidget);
    await tester.tap(find.text('Choose a photo'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a JPEG, PNG or WebP image.'), findsOneWidget);

    picker.image = PickedImage(
      bytes: Uint8List.fromList(_png),
      name: 'me.png',
      contentType: 'image/png',
    );
    await tester.tap(find.text('Choose a photo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  I teach physics.  ');
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(
      repo.calls.where((x) => x.startsWith('upload:td-t1/photo-')),
      hasLength(1),
    );
    expect(
      repo.calls.last,
      startsWith('save:  I teach physics.  :td-t1/photo-'),
    );
    expect(
      find.text('Saved. Students see it on your profile.'),
      findsOneWidget,
    );
  });

  testWidgets('notifications say they are in-app only and open their page', (
    tester,
  ) async {
    final c = await _start(tester, section: TeacherSection.notifications);
    expect(find.textContaining('no email or push'), findsOneWidget);
    expect(find.text('Lecture canceled'), findsOneWidget);
    await tester.tap(find.text('Lecture canceled'));
    await tester.pumpAndSettle();
    expect(c.read(teacherSectionProvider), TeacherSection.schedule);
  });

  testWidgets('analytics ask the server for the chosen range', (tester) async {
    final repo = FakeTeacherRepository();
    await _start(tester, repo: repo, section: TeacherSection.analytics);
    expect(
      find.bySemanticsLabel('New enrollments in range: 1'),
      findsOneWidget,
    );
    expect(repo.calls.last, 'report:2026-10-30:2026-11-28:null');
    await tester.tap(find.text('90 days'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 'report:2026-08-31:2026-11-28:null');
  });

  testWidgets('a live signal reads again; the feed stops at sign-out', (
    tester,
  ) async {
    final repo = FakeTeacherRepository();
    final feed = FakeFeed();
    final accounts = FakeAccounts(id: 'account-1', teachers: const [_teacher]);
    await _start(
      tester,
      repo: repo,
      feed: feed,
      accounts: accounts,
      section: TeacherSection.classes,
    );
    expect(feed.watched, ['td-t1']);
    feed.events.add(LiveEvent.connected);
    await tester.pumpAndSettle();
    expect(find.text('Live'), findsOneWidget);
    final before = repo.calls.where((x) => x.startsWith('classes')).length;
    feed.events.add(LiveEvent.changed);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(repo.calls.where((x) => x.startsWith('classes')).length, before + 1);
    feed.events.add(LiveEvent.lost);
    await tester.pumpAndSettle();
    expect(find.text('Live'), findsNothing);
    await accounts.signOut();
    await tester.pumpAndSettle();
    expect(find.text('Teacher Dashboard'), findsOneWidget);
  });

  testWidgets('a failed read offers a retry', (tester) async {
    final repo = FakeTeacherRepository()..failWith = const OfflineFailure();
    await _start(tester, repo: repo, section: TeacherSection.classes);
    expect(find.text('You\'re offline'), findsOneWidget);
    repo.failWith = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Physics · G1'), findsOneWidget);
  });

  group('attendance', () {
    testWidgets("shows the day's lectures with counts and opens the roster", (
      tester,
    ) async {
      final repo = FakeTeacherRepository();
      await _start(tester, repo: repo, section: TeacherSection.attendance);
      expect(find.text('Physics · G1'), findsNWidgets(2));
      expect(find.text('12:00–13:30'), findsOneWidget);
      expect(find.text('3 booked'), findsNWidgets(2));
      expect(find.text('1 present'), findsOneWidget);
      expect(find.text('2 not recorded'), findsOneWidget);
      await tester.tap(find.text('12:00–13:30'));
      await tester.pumpAndSettle();
      expect(find.text('Sara Demo'), findsOneWidget);
      expect(find.text('Omar Demo'), findsOneWidget);
      expect(find.text('Present'), findsOneWidget);
      expect(find.textContaining('QR ticket'), findsOneWidget);
      expect(find.textContaining('by the center'), findsOneWidget);
      expect(find.text('Not recorded'), findsNWidgets(2));
      // The teacher never sees payments here.
      expect(find.textContaining('cash'), findsNothing);
      expect(repo.calls, contains('attendance-roster:td-p1'));
    });

    testWidgets('marking needs a reason, saves and shows the new status', (
      tester,
    ) async {
      final repo = FakeTeacherRepository();
      await _start(tester, repo: repo, section: TeacherSection.attendance);
      await tester.tap(find.text('12:00–13:30'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark…').at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark late'));
      await tester.pumpAndSettle();
      // The button stays disabled until a reason is written.
      final save = find.widgetWithText(TextButton, 'Save');
      expect(tester.widget<TextButton>(save).onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'Arrived after 15 min');
      await tester.pump();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        repo.calls,
        contains('set-attendance:b-2:late:Arrived after 15 min'),
      );
      expect(find.text('Attendance saved.'), findsOneWidget);
      expect(find.text('Late'), findsOneWidget);
      expect(find.textContaining('Marked by hand'), findsOneWidget);
      expect(find.textContaining('by you'), findsOneWidget);
    });

    testWidgets('keeping things as they are changes nothing', (tester) async {
      final repo = FakeTeacherRepository();
      await _start(tester, repo: repo, section: TeacherSection.attendance);
      await tester.tap(find.text('12:00–13:30'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark…').at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark absent'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep as it is'));
      await tester.pumpAndSettle();
      expect(repo.calls.where((c) => c.startsWith('set-attendance')), isEmpty);
    });

    testWidgets('a refusal from the server is shown, nothing changes', (
      tester,
    ) async {
      final repo = FakeTeacherRepository()..attendanceRefusal = 'not_confirmed';
      await _start(tester, repo: repo, section: TeacherSection.attendance);
      await tester.tap(find.text('12:00–13:30'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark…').at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark absent'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Did not come');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.text('This booking is no longer confirmed.'), findsOneWidget);
      expect(find.text('Absent'), findsNothing);
    });

    testWidgets('a lecture more than an hour away cannot be marked yet', (
      tester,
    ) async {
      await _start(tester, section: TeacherSection.attendance);
      // The 20:00 lecture opens at 19:00; it is 12:00 in Cairo.
      await tester.tap(find.text('20:00–21:30'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('one hour before the lecture'),
        findsOneWidget,
      );
      final menus = tester
          .widgetList<PopupMenuButton<String>>(
            find.ancestor(
              of: find.text('Mark…'),
              matching: find.byType(PopupMenuButton<String>),
            ),
          )
          .toList();
      expect(menus, isNotEmpty);
      expect(menus.every((m) => !m.enabled), isTrue);
    });

    testWidgets('another day without lectures says so', (tester) async {
      await _start(tester, section: TeacherSection.attendance);
      await tester.tap(find.byTooltip('Next day'));
      await tester.pumpAndSettle();
      expect(find.text('No lectures on this day'), findsOneWidget);
    });

    testWidgets('a failed read offers Try again', (tester) async {
      final repo = FakeTeacherRepository()..failWith = const OfflineFailure();
      await _start(tester, repo: repo, section: TeacherSection.attendance);
      expect(find.text("You're offline"), findsOneWidget);
      repo.failWith = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('12:00–13:30'), findsOneWidget);
    });
  });

  for (final width in [390.0, 820.0, 1400.0]) {
    testWidgets('every section lays out at $width wide', (tester) async {
      final c = await _start(tester, size: Size(width, 900));
      for (final s in TeacherSection.values) {
        await _open(tester, c, s);
        expect(tester.takeException(), isNull, reason: s.label);
      }
    });
  }
}

// A 1x1 transparent PNG.
const _png = [
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
  0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0d, 0x0a, 0x2d, 0xb4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
];
