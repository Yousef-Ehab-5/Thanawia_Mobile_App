import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_staff_repositories.dart';
import 'package:thanawia/data/infrastructure_providers.dart';

import 'package:thanawia_center_dashboard/app.dart';
import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/data/center_team_repository.dart';
import 'package:thanawia_center_dashboard/features/console/console_notifier.dart';
import 'package:thanawia_center_dashboard/features/shell/dashboard_shell.dart';
import 'package:thanawia_dashboard_kit/account_activation.dart';

// NO SERVER: the Teachers, Staff and Center profile pages over in-memory
// fakes. The server rules (owner only, no escalation, own photo folder) are
// tested in supabase/tests/center_team_test.sql.

final class _Accounts implements DashboardAccountRepository {
  _Accounts(this.role, {this.hidden = false});

  final String role;
  final bool hidden;

  @override
  Future<ActivationResult> activate(ActivationForm form) async =>
      const ActivationResult.refused('Not used in this test.');

  @override
  String? get accountId => 'member-1';

  @override
  String? get email => 'member@example.test';

  @override
  Stream<String?> accountChanges() => Stream.value('member-1');

  @override
  Future<SignInOutcome> signIn(String email, String password) async =>
      SignInOutcome.signedIn;

  @override
  Future<void> signOut() async {}

  @override
  Future<Result<List<CenterAccess>>> centerAccess() async => Ok([
    CenterAccess(
      centerId: 'center-a',
      centerName: 'Test Center A',
      role: role,
      hidden: hidden,
    ),
  ]);
  @override
  Future<JoinOutcome> acceptInvitation(String code) async =>
      const JoinOutcome.refused(invalidInvitationMessage);
}

final class _FakeTeam implements CenterTeamRepository {
  final calls = <String>[];
  final assignments = <TeacherAssignment>[
    const TeacherAssignment(
      teacherId: 't1',
      name: 'Mr. Assigned',
      subject: 'Physics',
      status: 'active',
    ),
    const TeacherAssignment(
      teacherId: 't0',
      name: 'Mr. Former',
      subject: 'Math',
      status: 'ended',
    ),
  ];
  final members = <CenterMember>[
    CenterMember(
      grantId: 'g-owner',
      email: 'member@example.test',
      role: 'center_owner',
      since: DateTime.utc(2026, 11, 1),
      isMe: true,
    ),
  ];
  final invitations = <StaffInvitation>[];
  var profile = const CenterProfile(
    name: 'Test Center A',
    description: 'Old text',
    coverPath: null,
    coverUrl: null,
    isDemo: true,
  );

  @override
  Future<ManageResult> saveDetails(
    String centerId, {
    required String? nameAr,
    required String? businessEmail,
    required String? website,
    required String? logoPath,
  }) async {
    calls.add('details:$nameAr:$businessEmail:$website');
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<Result<CenterTeam>> team(String centerId) async => Ok(
    CenterTeam(
      assignments: List.of(assignments),
      members: List.of(members),
      profile: profile,
      invitations: List.of(invitations),
    ),
  );

  @override
  Future<Result<List<TeacherCandidate>>> findTeachers(String query) async =>
      Ok([
        for (final t in const [
          TeacherCandidate('t2', 'Ms. Candidate', 'Chemistry'),
          TeacherCandidate('t3', 'Mr. Someone', 'Biology'),
        ])
          if (t.name.toLowerCase().contains(query.trim().toLowerCase())) t,
      ]);

  @override
  Future<ManageResult> requestTeacher(String centerId, String teacherId) async {
    calls.add('request:$teacherId');
    assignments.add(
      TeacherAssignment(
        teacherId: teacherId,
        name: 'Ms. Candidate',
        subject: 'Chemistry',
        status: 'pending',
      ),
    );
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> endTeacher(String centerId, String teacherId) async {
    calls.add('end:$teacherId');
    return ManageResult(
      false,
      manageMessage({'reason': 'teacher_has_classes'}),
    );
  }

  @override
  Future<StaffInviteResult> inviteStaff(String centerId, String email) async {
    calls.add('invite:$email');
    invitations.insert(
      0,
      StaffInvitation(
        id: 'inv-${invitations.length + 1}',
        email: email,
        status: 'pending',
        createdAt: DateTime.utc(2026, 11, 27, 10),
        expiresAt: DateTime.utc(2026, 12, 4, 10),
      ),
    );
    return StaffInviteResult.invited(
      '1A2B3-C4D5E-6F7A8-B9C0D',
      DateTime.utc(2026, 12, 4, 10),
    );
  }

  @override
  Future<ManageResult> revokeInvitation(
    String centerId,
    String invitationId,
  ) async {
    calls.add('revoke:$invitationId');
    final i = invitations.indexWhere((x) => x.id == invitationId);
    final old = invitations[i];
    invitations[i] = StaffInvitation(
      id: old.id,
      email: old.email,
      status: 'revoked',
      createdAt: old.createdAt,
      expiresAt: old.expiresAt,
    );
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> removeStaff(String centerId, String grantId) async {
    calls.add('remove:$grantId');
    members.removeWhere((m) => m.grantId == grantId);
    return const ManageResult(true, 'Saved.');
  }

  @override
  Future<ManageResult> uploadCover(
    String centerId,
    String fileName,
    PickedImage image,
  ) async {
    calls.add('upload:$centerId/$fileName:${image.bytes.length}');
    return ManageResult(true, 'Uploaded.', id: '$centerId/$fileName');
  }

  @override
  Future<ManageResult> saveProfile(
    String centerId, {
    required String? description,
    required String? coverPath,
  }) async {
    calls.add('profile:$description:$coverPath');
    profile = CenterProfile(
      name: profile.name,
      description: description,
      coverPath: coverPath,
      coverUrl: null,
      isDemo: true,
    );
    return const ManageResult(true, 'Saved.');
  }
}

final class _Picker implements ImageFilePicker {
  _Picker(this.image);

  final PickedImage? image;

  @override
  Future<PickedImage?> pick() async => image;
}

// A 1x1 transparent PNG.
final _png = Uint8List.fromList([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
  0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0d, 0x0a, 0x2d, 0xb4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
]);

Future<ProviderContainer> _start(
  WidgetTester tester, {
  required String role,
  required _FakeTeam team,
  DashboardSection? section,
  PickedImage? picked,
  bool hidden = false,
}) async {
  tester.view.physicalSize = const Size(1400, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final world = DemoBookingWorld(
    clock: FixedClock(DateTime.utc(2026, 11, 27, 10)),
  );
  final container = ProviderContainer(
    overrides: [
      clockProvider.overrideWithValue(world.clock),
      dashboardAccountRepositoryProvider.overrideWithValue(
        _Accounts(role, hidden: hidden),
      ),
      staffRepositoryProvider.overrideWithValue(DemoStaffRepository(world)),
      centerTeamRepositoryProvider.overrideWithValue(team),
      imageFilePickerProvider.overrideWithValue(_Picker(picked)),
      consoleRefreshIntervalProvider.overrideWithValue(null),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const CenterDashboardApp(),
    ),
  );
  await tester.pumpAndSettle();
  if (section != null) {
    container.read(dashboardSectionProvider.notifier).open(section);
    await tester.pumpAndSettle();
  }
  return container;
}

void main() {
  testWidgets('a hidden test center explains itself instead of failing', (
    tester,
  ) async {
    final container = await _start(
      tester,
      role: 'center_owner',
      team: _FakeTeam(),
      hidden: true,
    );
    for (final section in [
      DashboardSection.teachers,
      DashboardSection.staff,
      DashboardSection.profile,
    ]) {
      container.read(dashboardSectionProvider.notifier).open(section);
      await tester.pumpAndSettle();
      expect(find.text('Hidden test center'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    }
  });

  testWidgets('staff do not see the owner sections', (tester) async {
    await _start(tester, role: 'center_staff', team: _FakeTeam());
    expect(find.text('Teachers'), findsOneWidget);
    expect(find.text('Staff'), findsNothing);
    expect(find.text('Center profile'), findsNothing);
  });

  testWidgets('an owner asks for a teacher; it waits for the teacher', (
    tester,
  ) async {
    final team = _FakeTeam();
    await _start(
      tester,
      role: 'center_owner',
      team: team,
      section: DashboardSection.teachers,
    );
    expect(find.text('Mr. Assigned'), findsOneWidget);
    // Ended assignments are not listed.
    expect(find.text('Mr. Former'), findsNothing);

    await tester.tap(find.text('Ask for a teacher'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Teacher name'), 'c');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Type at least two letters of the name.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Teacher name'),
      'cand',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ms. Candidate'));
    await tester.pumpAndSettle();
    expect(team.calls, ['request:t2']);
    expect(find.text('Waiting for the teacher'), findsOneWidget);
    expect(find.text('Withdraw'), findsOneWidget);
  });

  testWidgets('ending an assignment shows the server refusal', (tester) async {
    final team = _FakeTeam();
    await _start(
      tester,
      role: 'center_owner',
      team: team,
      section: DashboardSection.teachers,
    );
    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, continue'));
    await tester.pumpAndSettle();
    expect(team.calls, ['end:t1']);
    expect(
      find.text("Archive this teacher's listed classes at your center first."),
      findsOneWidget,
    );
  });

  testWidgets('staff see the teachers without owner actions', (tester) async {
    await _start(
      tester,
      role: 'center_staff',
      team: _FakeTeam(),
      section: DashboardSection.teachers,
    );
    expect(find.text('Mr. Assigned'), findsOneWidget);
    expect(find.text('Ask for a teacher'), findsNothing);
    expect(find.text('End'), findsNothing);
  });

  testWidgets('an owner invites staff with a one-time code and revokes it', (
    tester,
  ) async {
    final team = _FakeTeam()
      ..members.add(
        CenterMember(
          grantId: 'g-staff',
          email: 'helper@example.test',
          role: 'center_staff',
          since: DateTime.utc(2026, 11, 20),
          isMe: false,
        ),
      );
    await _start(
      tester,
      role: 'center_owner',
      team: team,
      section: DashboardSection.staff,
    );
    expect(find.text('member@example.test (you)'), findsOneWidget);
    expect(find.text('Invitations'), findsNothing);

    await tester.tap(find.text('Invite staff'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'not-an-email');
    await tester.tap(find.text('Create invitation'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(team.calls, isEmpty);
    await tester.enterText(find.byType(TextField).last, 'new@example.test');
    await tester.tap(find.text('Create invitation'));
    await tester.pumpAndSettle();
    expect(team.calls, ['invite:new@example.test']);
    // The code is shown once, in a dialog with a copy button.
    expect(find.text('Invitation created'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Invitation code 1A2B3-C4D5E-6F7A8-B9C0D'),
      findsOneWidget,
    );
    expect(find.text('Copy code'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('1A2B3-C4D5E-6F7A8-B9C0D'), findsNothing);

    // Listed as waiting; revoking it.
    expect(find.text('Invitations'), findsOneWidget);
    expect(find.text('new@example.test'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    await tester.tap(find.text('Revoke'));
    await tester.pumpAndSettle();
    expect(team.calls.last, 'revoke:inv-1');
    expect(find.text('Revoked'), findsOneWidget);
    expect(find.text('Revoke'), findsNothing);

    // Existing staff are removed; the owner's own grant has no Remove.
    expect(find.text('Remove'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(team.calls.last, 'remove:g-staff');
    expect(find.text('helper@example.test'), findsNothing);
  });

  testWidgets('the profile uploads the chosen photo, then saves its path', (
    tester,
  ) async {
    final team = _FakeTeam();
    await _start(
      tester,
      role: 'center_owner',
      team: team,
      section: DashboardSection.profile,
      picked: PickedImage(bytes: _png, name: 'x.png', contentType: 'image/png'),
    );
    expect(find.text('Old text'), findsOneWidget);
    await tester.tap(find.text('Choose a photo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'About the center'),
      '  New text  ',
    );
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    final stem = DateTime.utc(2026, 11, 27, 10).millisecondsSinceEpoch;
    expect(team.calls, [
      'upload:center-a/cover-$stem.png:${_png.length}',
      'profile:New text:center-a/cover-$stem.png',
    ]);
    expect(find.text('Profile saved. Students see it now.'), findsOneWidget);
  });

  testWidgets('a file that is not an accepted image is refused', (
    tester,
  ) async {
    final team = _FakeTeam();
    await _start(
      tester,
      role: 'center_owner',
      team: team,
      section: DashboardSection.profile,
      picked: PickedImage(
        bytes: Uint8List(10),
        name: 'x.gif',
        contentType: 'image/gif',
      ),
    );
    await tester.tap(find.text('Choose a photo'));
    await tester.pumpAndSettle();
    expect(
      find.text('Use a JPEG, PNG or WebP image under 2 MB.'),
      findsOneWidget,
    );
    expect(team.calls, isEmpty);
  });

  testWidgets('business details: checked first, then the logo and details', (
    tester,
  ) async {
    final team = _FakeTeam();
    await _start(
      tester,
      role: 'center_owner',
      team: team,
      section: DashboardSection.profile,
      picked: PickedImage(bytes: _png, name: 'l.png', contentType: 'image/png'),
    );
    // A taller window: the details card sits below the cover photo.
    tester.view.physicalSize = const Size(1400, 2400);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Center name in Arabic'),
      'مركز الاختبار',
    );
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Website (optional, starts with https://)',
      ),
      'http://example.test',
    );
    final save = find.text('Save business details');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('The website must start with https://.'), findsOneWidget);
    expect(team.calls, isEmpty);

    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Website (optional, starts with https://)',
      ),
      'https://example.test',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Business email'),
      'office@example.test',
    );
    await tester.tap(find.text('Choose a logo'));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    final stem = DateTime.utc(2026, 11, 27, 10).millisecondsSinceEpoch;
    expect(team.calls, [
      'upload:center-a/logo-$stem.png:${_png.length}',
      'details:مركز الاختبار:office@example.test:https://example.test',
    ]);
  });
}
