// Fakes live for one test each; their stream controllers end with it.
// ignore_for_file: close_sinks

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_attendance.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_rows.dart';
import 'package:thanawia_admin_dashboard/data/geography.dart';
import 'package:thanawia_admin_dashboard/data/onboarding_repository.dart';
import 'package:thanawia_dashboard_kit/account_activation.dart';
import 'package:thanawia_dashboard_kit/class_catalog.dart'
    show ClassCatalog, ClassClassification;
import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart' show SignInOutcome;

/// The answers of the admin server functions for a fixed scenario, exported
/// from a real PostgreSQL (supabase/local-postgres/export_admin_fixtures.py).
Json fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as Json;

final class FakeAccounts implements AdminAccountRepository {
  FakeAccounts({
    this.id,
    this.admin = true,
    this.owner = true,
    this.factor,
    this.aal2 = false,
    this.code = '123456',
  });

  String? id;
  bool admin;
  bool owner;
  String? factor;
  bool aal2;
  final String code;
  final _changes = StreamController<String?>.broadcast();
  final recoveries = StreamController<void>.broadcast();
  final calls = <String>[];

  /// A code that makes the account an administrator.
  String? joinable;

  @override
  Future<ActivationResult> activate(ActivationForm form) async =>
      const ActivationResult.refused('Not used in this test.');

  @override
  String? get accountId => id;

  @override
  String? get email => id == null ? null : 'admin@example.test';

  @override
  Stream<String?> accountChanges() async* {
    yield id;
    yield* _changes.stream;
  }

  @override
  Stream<void> passwordRecoveries() => recoveries.stream;

  @override
  Future<SignInOutcome> signIn(String email, String password) async {
    if (password != 'right-1') return SignInOutcome.wrongCredentials;
    id = 'account-1';
    aal2 = false;
    _changes.add(id);
    return SignInOutcome.signedIn;
  }

  @override
  Future<bool> requestPasswordReset(String email) async => true;

  @override
  Future<ActionResult> updatePassword(String newPassword) async =>
      const ActionResult(true, 'Your password was changed.');

  @override
  Future<void> signOut() async {
    id = null;
    _changes.add(null);
  }

  @override
  Future<Result<AdminIdentity>> whoami() async => Ok(
    admin
        ? AdminIdentity(isAdmin: true, isOwner: owner, email: email)
        : const AdminIdentity.none(),
  );

  @override
  Future<Result<MfaStatus>> mfaStatus() async =>
      Ok(MfaStatus(verifiedFactorId: factor, aal2: aal2));

  @override
  Future<(ActionResult, TotpEnrollment?)> enrollTotp() async {
    calls.add('enroll');
    return (
      const ActionResult(true, 'Add the key to your authenticator app.'),
      const TotpEnrollment(
        factorId: 'factor-new',
        secret: 'ABCDEFGHIJKLMNOP',
        uri: 'otpauth://totp/x',
      ),
    );
  }

  @override
  Future<ActionResult> verifyTotp(String factorId, String code) async {
    calls.add('verify:$factorId:$code');
    if (code != this.code) {
      return const ActionResult(
        false,
        'That code is not right or has expired. Use the current code.',
      );
    }
    factor = factorId;
    aal2 = true;
    return const ActionResult(true, 'Verified.');
  }

  @override
  Future<ActionResult> acceptInvitation(String code) async {
    calls.add('accept:$code');
    if (code.trim() != joinable) {
      return const ActionResult(false, invalidAdminInvitationMessage);
    }
    admin = true;
    owner = false;
    return const ActionResult(
      true,
      'You are now a Thanawia administrator (staff).',
    );
  }
}

/// Answers from the fixtures; changes are recorded and answered like the
/// server does for the cases tested.
final class FakeAdminRepository implements AdminRepository {
  final calls = <String>[];
  Failure? failWith;

  /// The refusal to answer every change with (null: accepted).
  String? refuseWith;

  Result<T> _or<T>(T Function() value) =>
      failWith == null ? Ok(value()) : Err<T>(failWith!);

  ActionResult _change(String call, [String done = 'Saved.']) {
    calls.add(call);
    return refuseWith == null
        ? ActionResult(true, done, id: 'new-id')
        : ActionResult(false, adminMessage(refuseWith));
  }

  @override
  Future<Result<Overview>> overview() async =>
      _or(() => overviewFromJson(fixture('overview')));

  @override
  Future<Result<Queues>> queues() async =>
      _or(() => queuesFromJson(fixture('queues')));

  @override
  Future<Result<SystemStatus>> systemStatus() async =>
      _or(() => statusFromJson(fixture('status')));

  @override
  Future<Result<PageOf<StudentRow>>> students({
    required String search,
    required String filter,
    required int offset,
  }) async {
    calls.add('students:$search:$filter:$offset');
    return _or(() => pageOf(fixture('students'), studentFromJson));
  }

  @override
  Future<Result<StudentDetail>> studentDetail(String accountId) async {
    calls.add('student:$accountId');
    return _or(
      () => studentDetailFromJson(fixture('student_detail')['student'] as Json),
    );
  }

  @override
  Future<ActionResult> setSuspension(
    String accountId, {
    required bool suspend,
    required String reason,
  }) async => _change('suspend:$accountId:$suspend:$reason');

  @override
  Future<Result<PageOf<CenterRow>>> centers({
    required String search,
    required String filter,
    required int offset,
  }) async {
    calls.add('centers:$search:$filter:$offset');
    return _or(() => pageOf(fixture('centers'), centerFromJson));
  }

  @override
  Future<Result<CenterDetail>> centerDetail(String centerId) async =>
      _or(() => centerDetailFromJson(fixture('center_detail')));

  @override
  Future<ActionResult> saveCenter({
    required String? centerId,
    required String name,
    required String description,
    required bool isDemo,
  }) async => _change('saveCenter:$centerId:$name:$isDemo');

  @override
  Future<ActionResult> setCenterState(
    String centerId,
    String action, {
    String? reason,
  }) async => _change('centerState:$centerId:$action:$reason');

  @override
  Future<ActionResult> uploadCenterCover(
    String centerId,
    PickedImage image,
  ) async => _change('cover:$centerId:${image.name}');

  @override
  Future<ActionResult> addContact({
    required String ownerKind,
    required String ownerId,
    required String kind,
    required String phone,
  }) async => _change('contact:$ownerKind:$ownerId:$kind:$phone');

  @override
  Future<Result<PageOf<BranchRow>>> branches({
    required String search,
    required int offset,
  }) async => _or(() => pageOf(fixture('branches'), branchFromJson));

  @override
  Future<Result<PageOf<TeacherRow>>> teachers({
    required String search,
    required String filter,
    required int offset,
  }) async => _or(() => pageOf(fixture('teachers'), teacherFromJson));

  @override
  Future<Result<TeacherDetail>> teacherDetail(String teacherId) async =>
      _or(() => teacherDetailFromJson(fixture('teacher_detail')));

  @override
  Future<ActionResult> saveTeacher({
    required String? teacherId,
    required String name,
    required String subjectId,
    required String about,
    required bool isDemo,
  }) async => _change('saveTeacher:$teacherId:$name:$subjectId');

  @override
  Future<ActionResult> setTeacherState(
    String teacherId,
    String action, {
    String? reason,
  }) async => _change('teacherState:$teacherId:$action:$reason');

  @override
  Future<ActionResult> uploadTeacherPhoto(
    String teacherId,
    PickedImage image,
  ) async => _change('photo:$teacherId');

  @override
  Future<(ActionResult, NewInvitation?)> invite({
    required String role,
    required String? targetId,
    required String email,
  }) async {
    calls.add('invite:$role:$targetId:$email');
    if (refuseWith != null) {
      return (ActionResult(false, adminMessage(refuseWith)), null);
    }
    return (
      const ActionResult(true, 'The invitation is ready.'),
      NewInvitation(
        id: 'inv-1',
        code: 'AAAAA-BBBBB-CCCCC-DDDDD',
        expiresAt: DateTime.utc(2026, 12, 5, 10),
      ),
    );
  }

  @override
  Future<ActionResult> revokeInvitation(String invitationId) async =>
      _change('revokeInvitation:$invitationId');

  @override
  Future<Result<PageOf<InvitationRow>>> invitations({
    required String status,
    required String role,
    required int offset,
  }) async {
    calls.add('invitations:$status:$role');
    return _or(() => pageOf(fixture('invitations'), invitationFromJson));
  }

  @override
  Future<Result<PageOf<ClassRow>>> classes({
    required String search,
    required String status,
    required int offset,
  }) async => _or(() => pageOf(fixture('classes'), classFromJson));

  @override
  Future<Result<PageOf<RegistrationRow>>> registrations({
    required String search,
    required String status,
    required int offset,
  }) async => _or(() => pageOf(fixture('registrations'), registrationFromJson));

  @override
  Future<Result<PageOf<BookingRow>>> bookings({
    required String search,
    required String status,
    required int offset,
  }) async {
    calls.add('bookings:$search:$status:$offset');
    return _or(() => pageOf(fixture('bookings'), bookingFromJson));
  }

  @override
  Future<Result<ClassCatalog>> classCatalog() async =>
      _or(() => ClassCatalog.fromJson(fixture('class_catalog')));

  @override
  Future<ActionResult> classifyClass(
    String classId,
    ClassClassification classification,
    String reason,
  ) async => _change(
    'classify:$classId:${classification.systemId}:'
    '${classification.trackScope.key}:${classification.trackIds.join(',')}:'
    '${classification.academicYearId}:$reason',
  );

  @override
  Future<Result<DashboardHistory>> history(String entity, String id) async =>
      _or(() => dashboardHistoryFromJson(fixture('booking_history')));

  @override
  Future<Result<BookingDetail>> bookingDetail(String bookingId) async =>
      _or(() => bookingDetailFromJson(fixture('booking_detail')));

  @override
  Future<ActionResult> cancelBooking(String bookingId, String reason) async =>
      _change('cancelBooking:$bookingId:$reason');

  @override
  Future<Result<Catalog>> catalog() async =>
      _or(() => catalogFromJson(catalogJson ?? fixture('catalog')));

  /// Replaces the catalog fixture.
  Map<String, dynamic>? catalogJson;

  @override
  Future<ActionResult> saveCatalog(
    CatalogKind kind, {
    required String? id,
    required Map<String, Object?> data,
  }) async => _change('saveCatalog:${kind.key}:$id:${jsonEncode(data)}');

  @override
  Future<ActionResult> setCatalogActive(
    CatalogKind kind,
    String id, {
    required bool active,
  }) async => _change('catalogActive:${kind.key}:$id:$active');

  @override
  Future<Result<Geography>> geography() async =>
      _or(() => Geography.fromJson(fixture('geography')));

  @override
  Future<Result<List<SimilarArea>>> similarAreas({
    required String governorateId,
    required String name,
    required String? nameAr,
    required String? excludeId,
  }) async {
    calls.add('similar:$governorateId:$name');
    return _or(
      () => [
        for (final a in fixture('geography_similar')['areas'] as List)
          SimilarArea.fromJson(a as Map<String, dynamic>),
      ],
    );
  }

  @override
  Future<ActionResult> saveGovernorate({
    required String? id,
    required Map<String, Object?> data,
  }) async => _change('saveGovernorate:$id:${jsonEncode(data)}');

  @override
  Future<ActionResult> saveArea({
    required String? id,
    required Map<String, Object?> data,
  }) async => _change('saveArea:$id:${jsonEncode(data)}');

  @override
  Future<ActionResult> setGeoActive(
    String kind,
    String id, {
    required bool active,
    String? reason,
  }) async => _change('geoActive:$kind:$id:$active:$reason');

  @override
  Future<ActionResult> deleteGeo(String kind, String id, String reason) async =>
      _change('geoDelete:$kind:$id:$reason');

  @override
  Future<Result<PageOf<GrantRow>>> grants({
    required String role,
    required String status,
    required String search,
    required int offset,
  }) async {
    calls.add('grants:$role:$status:$search');
    return _or(() => pageOf(fixture('grants'), grantFromJson));
  }

  @override
  Future<ActionResult> revokeGrant(String grantId, String reason) async =>
      _change('revokeGrant:$grantId:$reason');

  @override
  Future<ActionResult> setAdminLevel(
    String grantId,
    String level,
    String reason,
  ) async => _change('level:$grantId:$level:$reason');

  @override
  Future<Result<PageOf<AuditEntry>>> auditLog({
    required String search,
    required String action,
    required String entity,
    required int offset,
  }) async {
    calls.add('audit:$search:$action:$entity');
    return _or(() => pageOf(fixture('audit'), auditFromJson));
  }

  @override
  Future<Result<AdminReport>> report(CalendarDate from, CalendarDate to) async {
    calls.add('report:$from:$to');
    return _or(() => reportFromJson(fixture('report')));
  }

  /// 27 scans, newest first (ids 27 down to 1): two pages of 25.
  List<Json> get _scans => [
    for (var i = 27; i >= 1; i--)
      {
        'id': i,
        'at': '2026-11-28T08:${(i % 60).toString().padLeft(2, '0')}:00+00:00',
        'center_name': 'AD Center A',
        'staff': 'staff@example.test',
        'method': i.isEven ? 'qr' : 'code',
        'result': i % 9 == 0 ? 'expired' : 'checked_in',
        'class_title': 'Physics · G1',
        'session_date': '2026-11-28',
      },
  ];

  @override
  Future<Result<AttendanceOverview>> attendanceOverview(
    CalendarDate from,
    CalendarDate to, {
    String? centerId,
  }) async {
    calls.add('attendance:$from:$to:$centerId');
    return _or(
      () => attendanceOverviewFromJson(fixture('attendance_overview')),
    );
  }

  @override
  Future<Result<ScanLog>> scanLog({
    required int offset,
    String? centerId,
    String? result,
  }) async {
    calls.add('scans:$offset:$centerId:$result');
    return _or(() {
      final all = [
        for (final r in _scans)
          if (result == null || r['result'] == result) r,
      ];
      return scanLogFromJson({
        'total': all.length,
        'rows': all.skip(offset).take(pageSize).toList(),
      });
    });
  }
}

final class FakePicker implements ImageFilePicker {
  FakePicker({this.image});

  PickedImage? image;

  @override
  Future<PickedImage?> pick() async => image;
}

final tinyPng = PickedImage(
  bytes: Uint8List.fromList(const [137, 80, 78, 71]),
  name: 'cover.png',
  contentType: 'image/png',
);

/// The onboarding functions (migrations 28 and 29), in memory.
final class FakeOnboarding implements OnboardingRepository {
  FakeOnboarding({this.similar = const []});

  final List<String> calls = [];
  final List<SimilarTeacher> similar;
  final List<AgreementRow> agreements = [];
  final List<ProfileReview> reviews = [
    ProfileReview(
      accountId: 'acc-owner',
      email: 'owner@example.test',
      name: 'Old Owner',
      status: 'review',
      roles: const ['center_owner'],
      registrations: 0,
      bookings: 0,
      createdAt: DateTime.utc(2026, 11, 25),
    ),
  ];

  ActionResult _ok(String call) {
    calls.add(call);
    return const ActionResult(true, 'Saved.');
  }

  @override
  Future<Result<CenterOnboarding>> center(String centerId) async => Ok(
    CenterOnboarding(
      demo: false,
      reasons: [
        'center_not_verified',
        if (!agreements.any((a) => a.status == 'active'))
          'no_agreement_in_effect',
        'real_bookings_not_open',
      ],
      realBookingsOpen: false,
      nameAr: null,
      businessEmail: null,
      website: null,
      hasLogo: false,
      branches: const [
        BranchPlace(
          id: 'br-1',
          name: 'Main branch',
          address: '1 Test Street',
          latitude: null,
          longitude: null,
          verifiedOn: null,
        ),
      ],
      agreements: List.of(agreements),
    ),
  );

  @override
  Future<ActionResult> recordAgreement({
    required String centerId,
    required String reference,
    required CalendarDate signedOn,
    required CalendarDate effectiveFrom,
    required CalendarDate? effectiveUntil,
    required String statement,
  }) async {
    agreements.add(
      AgreementRow(
        id: 'agr-1',
        reference: reference,
        signedOn: signedOn,
        effectiveFrom: effectiveFrom,
        effectiveUntil: effectiveUntil,
        // The server's rule: recorded, but not in effect before its date.
        status: effectiveFrom.isAfter(CalendarDate(2026, 11, 28))
            ? 'scheduled'
            : 'active',
        recordedBy: 'owner@example.test',
        recordedAt: DateTime.utc(2026, 11, 28, 10),
      ),
    );
    return _ok('agreement:$centerId:$reference:$signedOn:$effectiveFrom');
  }

  @override
  Future<ActionResult> revokeAgreement(
    String agreementId,
    String reason,
  ) async => _ok('revoke:$agreementId:$reason');

  @override
  Future<ActionResult> saveCenterDetails({
    required String centerId,
    required String nameAr,
    required String businessEmail,
    required String website,
  }) async => _ok('centerDetails:$centerId:$nameAr:$businessEmail:$website');

  @override
  Future<ActionResult> verifyBranchAddress(
    String branchId,
    String reason,
  ) async => _ok('verifyAddress:$branchId:$reason');

  @override
  Future<Result<TeacherOnboarding>> teacher(String teacherId) async =>
      const Ok(TeacherOnboarding(nameAr: null, subjectIds: ['physics']));

  @override
  Future<ActionResult> saveTeacherDetails({
    required String teacherId,
    required String nameAr,
    required List<String> subjectIds,
  }) async => _ok('teacherDetails:$teacherId:$nameAr:${subjectIds.join(',')}');

  @override
  Future<Result<List<SimilarTeacher>>> similarTeachers(
    String name,
    String nameAr,
  ) async {
    calls.add('similar:$name');
    return Ok(similar);
  }

  @override
  Future<Result<List<ProfileReview>>> profileReviews() async =>
      Ok(List.of(reviews));

  @override
  Future<ActionResult> resolveProfileReview(
    String accountId, {
    required bool student,
    required String reason,
  }) async => _ok('review:$accountId:$student:$reason');
}
