import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;
import 'package:thanawia_admin_dashboard/data/admin_attendance.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/data/admin_rows.dart';
import 'package:thanawia_admin_dashboard/data/geography.dart';
import 'package:thanawia_dashboard_kit/class_catalog.dart'
    show ClassCatalog, ClassClassification, classificationMessage;
import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';

/// Everything an administrator reads or changes, through the admin server
/// functions of migration 17. Each one checks, on the server, an active
/// administrator grant, a session that passed two-step verification and,
/// for owner work, the platform owner level. The dashboard trusts nothing it
/// shows and never writes a table directly.
abstract interface class AdminRepository {
  Future<Result<Overview>> overview();
  Future<Result<Queues>> queues();
  Future<Result<SystemStatus>> systemStatus();

  Future<Result<PageOf<StudentRow>>> students({
    required String search,
    required String filter,
    required int offset,
  });

  /// One student's details (each view is recorded in the audit log).
  Future<Result<StudentDetail>> studentDetail(String accountId);

  /// Suspends or reactivates an account, with a reason.
  Future<ActionResult> setSuspension(
    String accountId, {
    required bool suspend,
    required String reason,
  });

  Future<Result<PageOf<CenterRow>>> centers({
    required String search,
    required String filter,
    required int offset,
  });
  Future<Result<CenterDetail>> centerDetail(String centerId);

  /// Creates a draft center ([centerId] null) or edits one.
  Future<ActionResult> saveCenter({
    required String? centerId,
    required String name,
    required String description,
    required bool isDemo,
  });

  /// verify, reject, publish, unlist, suspend or reactivate.
  Future<ActionResult> setCenterState(
    String centerId,
    String action, {
    String? reason,
  });
  Future<ActionResult> uploadCenterCover(String centerId, PickedImage image);
  Future<ActionResult> addContact({
    required String ownerKind,
    required String ownerId,
    required String kind,
    required String phone,
  });

  Future<Result<PageOf<BranchRow>>> branches({
    required String search,
    required int offset,
  });

  Future<Result<PageOf<TeacherRow>>> teachers({
    required String search,
    required String filter,
    required int offset,
  });
  Future<Result<TeacherDetail>> teacherDetail(String teacherId);
  Future<ActionResult> saveTeacher({
    required String? teacherId,
    required String name,
    required String subjectId,
    required String about,
    required bool isDemo,
  });
  Future<ActionResult> setTeacherState(
    String teacherId,
    String action, {
    String? reason,
  });
  Future<ActionResult> uploadTeacherPhoto(String teacherId, PickedImage image);

  /// Invites a center owner, a teacher's account or an administrator. The
  /// code is returned once, to be given to the person.
  Future<(ActionResult, NewInvitation?)> invite({
    required String role,
    required String? targetId,
    required String email,
  });
  Future<ActionResult> revokeInvitation(String invitationId);
  Future<Result<PageOf<InvitationRow>>> invitations({
    required String status,
    required String role,
    required int offset,
  });

  Future<Result<PageOf<ClassRow>>> classes({
    required String search,
    required String status,
    required int offset,
  });
  Future<Result<PageOf<RegistrationRow>>> registrations({
    required String search,
    required String status,
    required int offset,
  });
  Future<Result<PageOf<BookingRow>>> bookings({
    required String search,
    required String status,
    required int offset,
  });

  /// The education catalog a classification chooses from.
  Future<Result<ClassCatalog>> classCatalog();

  /// The legacy review: classifies an existing class, with a reason.
  Future<ActionResult> classifyClass(
    String classId,
    ClassClassification classification,
    String reason,
  );

  /// One booking with its history (each view is audited).
  Future<Result<BookingDetail>> bookingDetail(String bookingId);

  /// The lifecycle history of a registration or booking (Phase 7B; audited).
  Future<Result<DashboardHistory>> history(String entity, String id);

  /// The exceptional cancellation (platform owners, a reason of at least 10
  /// characters, audited, under the same seat lock as every booking change).
  Future<ActionResult> cancelBooking(String bookingId, String reason);

  Future<Result<Catalog>> catalog();
  Future<ActionResult> saveCatalog(
    CatalogKind kind, {
    required String? id,
    required Map<String, Object?> data,
  });
  Future<ActionResult> setCatalogActive(
    CatalogKind kind,
    String id, {
    required bool active,
  });

  /// Geography (migration 37): countries, governorates and areas with usage.
  Future<Result<Geography>> geography();

  /// Places with an equal or similar name, to warn before saving.
  Future<Result<List<SimilarArea>>> similarAreas({
    required String governorateId,
    required String name,
    required String? nameAr,
    required String? excludeId,
  });

  Future<ActionResult> saveGovernorate({
    required String? id,
    required Map<String, Object?> data,
  });
  Future<ActionResult> saveArea({
    required String? id,
    required Map<String, Object?> data,
  });
  Future<ActionResult> setGeoActive(
    String kind,
    String id, {
    required bool active,
    String? reason,
  });

  /// Removes a place that nothing refers to (a reason is required).
  Future<ActionResult> deleteGeo(String kind, String id, String reason);

  Future<Result<PageOf<GrantRow>>> grants({
    required String role,
    required String status,
    required String search,
    required int offset,
  });
  Future<ActionResult> revokeGrant(String grantId, String reason);
  Future<ActionResult> setAdminLevel(
    String grantId,
    String level,
    String reason,
  );

  Future<Result<PageOf<AuditEntry>>> auditLog({
    required String search,
    required String action,
    required String entity,
    required int offset,
  });

  Future<Result<AdminReport>> report(CalendarDate from, CalendarDate to);

  /// Attendance, scans, corrections and cash receipts counted by the server
  /// between [from] and [to] (at most 92 days), for all centers or one. Counts
  /// only: no student names.
  Future<Result<AttendanceOverview>> attendanceOverview(
    CalendarDate from,
    CalendarDate to, {
    String? centerId,
  });

  /// One page (25) of the scan log, newest first.
  Future<Result<ScanLog>> scanLog({
    required int offset,
    String? centerId,
    String? result,
  });
}

/// Rows per page in every list.
const pageSize = 25;

/// The English sentence for each refusal of the admin functions.
String adminMessage(Object? reason) => switch (reason) {
  'not_found' =>
    'This is not available. It may have changed, or your administrator '
        'access ended.',
  'mfa_required' =>
    'Two-step verification is needed. Sign out and sign in again.',
  'owner_only' => 'Only a platform owner can do this.',
  'reason_required' => 'Write a reason (it goes into the audit log).',
  'not_yourself' => 'You cannot do this to your own account.',
  'last_owner' =>
    'Thanawia must keep at least one platform owner. Raise another '
        'administrator to owner first.',
  'already_suspended' => 'This is already suspended.',
  'not_suspended' => 'This is not suspended.',
  'not_verified' => 'Verify it before listing it for students.',
  'suspended' => 'Reactivate it first.',
  'unlist_first' => 'Unlist it before rejecting its verification.',
  'invalid_name' => 'Enter a name of 2 to 120 characters.',
  'duplicate_name' =>
    'A place with this name (English or Arabic) already exists in this '
        'governorate.',
  'invalid_coordinates' =>
    'Give both the latitude (-90 to 90) and the longitude (-180 to 180), or '
        'neither.',
  'invalid_number' => 'Latitude, longitude and order must be numbers.',
  'unknown_governorate' => 'Choose a governorate.',
  'unknown_country' => 'Choose a country.',
  'governorate_inactive' =>
    'This governorate is turned off. Turn it on before adding areas to it.',
  'in_use' =>
    'People or branches already use this, so it cannot be deleted or moved. '
        'Turn it off instead: existing records keep it.',
  'invalid_description' => 'The description is too long.',
  'invalid_subject' => 'Choose an active subject.',
  'invalid_email' => 'Enter a valid email address.',
  'invalid_phone' =>
    'Enter the number with its country code, for example +201001234567.',
  'invalid_photo' => 'Upload the photo again.',
  'demo_no_contact' => 'A fictional demo listing never has a phone number.',
  'teacher_already_linked' =>
    'This teacher is already linked to an account. Revoke that access first.',
  'too_many_invitations' => 'Too many open invitations. Revoke unused ones.',
  'not_pending' => 'This was already used, revoked or expired.',
  'not_cancelable' => 'Only a waiting or confirmed booking can be canceled.',
  'classification_committed' =>
    'Students hold seats in this class, so its classification cannot change.',
  'invalid_values' => 'Check the values: one of them was not accepted.',
  'invalid_icon' => 'Choose one of the listed icons.',
  'track_of_another_system' =>
    'That track belongs to another education system.',
  'invalid_level' ||
  'invalid_action' ||
  'invalid_kind' ||
  'invalid_role' => 'This change is not available.',
  'unchanged' => 'Nothing changed.',
  'invalid_range' => 'Choose a range of at most a year.',
  'invalid_system' ||
  'invalid_year' ||
  'invalid_track_scope' ||
  'tracks_required' ||
  'tracks_not_applicable' ||
  'invalid_tracks' ||
  'tracks_missing_for_grade' ||
  'subject_not_in_tracks' => classificationMessage(reason! as String),
  final other => 'The server refused this change ($other).',
};

final class SupabaseAdminRepository implements AdminRepository {
  SupabaseAdminRepository(this._client, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final SupabaseClient _client;

  /// Only for unique photo file names (never for a rule).
  final DateTime Function() _now;

  Future<Result<T>> _read<T>(
    String fn,
    Map<String, dynamic> params,
    T Function(Json) map,
  ) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        fn,
        params: params,
      );
      if (answer['outcome'] == null) return const Err(NotFoundFailure());
      return Ok(map(answer));
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  Future<Result<PageOf<T>>> _page<T>(
    String fn,
    Map<String, dynamic> params,
    T Function(Json) map,
  ) => _read(fn, {...params, 'p_limit': pageSize}, (j) => pageOf(j, map));

  Future<ActionResult> _change(
    String fn,
    Map<String, dynamic> params,
    String done, {
    String idKey = '',
  }) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        fn,
        params: params,
      );
      if (answer['outcome'] == null) {
        return ActionResult(false, adminMessage(answer['reason']));
      }
      return ActionResult(
        true,
        done,
        id: idKey.isEmpty ? null : answer[idKey] as String?,
      );
    } on Object catch (e) {
      return _failure(e);
    }
  }

  ActionResult _failure(Object e) => ActionResult(
    false,
    catalogFailure(e) is OfflineFailure
        ? 'You\'re offline. Nothing was changed.'
        : 'Something went wrong. Nothing was changed.',
  );

  String? _blankToNull(String s) => s.trim().isEmpty ? null : s.trim();

  @override
  Future<Result<Overview>> overview() =>
      _read('admin_overview', const {}, overviewFromJson);

  @override
  Future<Result<Queues>> queues() =>
      _read('admin_queues', const {}, queuesFromJson);

  @override
  Future<Result<SystemStatus>> systemStatus() =>
      _read('admin_system_status', const {}, statusFromJson);

  @override
  Future<Result<PageOf<StudentRow>>> students({
    required String search,
    required String filter,
    required int offset,
  }) => _page('admin_students', {
    'p_search': search,
    'p_filter': filter,
    'p_offset': offset,
  }, studentFromJson);

  @override
  Future<Result<StudentDetail>> studentDetail(String accountId) => _read(
    'admin_student_detail',
    {'p_account': accountId},
    (j) => studentDetailFromJson(j['student'] as Json),
  );

  @override
  Future<ActionResult> setSuspension(
    String accountId, {
    required bool suspend,
    required String reason,
  }) => _change(
    'admin_set_suspension',
    {'p_account': accountId, 'p_suspend': suspend, 'p_reason': reason},
    suspend
        ? 'The account is suspended: it cannot sign in and its sessions end.'
        : 'The account is reactivated.',
  );

  @override
  Future<Result<PageOf<CenterRow>>> centers({
    required String search,
    required String filter,
    required int offset,
  }) => _page('admin_centers', {
    'p_search': search,
    'p_filter': filter,
    'p_offset': offset,
  }, centerFromJson);

  @override
  Future<Result<CenterDetail>> centerDetail(String centerId) => _read(
    'admin_center_detail',
    {'p_center_id': centerId},
    centerDetailFromJson,
  );

  @override
  Future<ActionResult> saveCenter({
    required String? centerId,
    required String name,
    required String description,
    required bool isDemo,
  }) => _change(
    'admin_save_center',
    {
      'p_center_id': centerId,
      'p_name': name,
      'p_description': _blankToNull(description),
      'p_is_demo': isDemo,
    },
    centerId == null ? 'The draft center is created.' : 'Saved.',
    idKey: 'center_id',
  );

  @override
  Future<ActionResult> setCenterState(
    String centerId,
    String action, {
    String? reason,
  }) => _change('admin_set_center_state', {
    'p_center_id': centerId,
    'p_action': action,
    'p_reason': reason,
  }, stateDoneMessage(action));

  Future<ActionResult> _upload(
    String bucket,
    String ownerId,
    PickedImage image,
    String saveFn,
    String ownerParam,
  ) async {
    final path =
        '$ownerId/admin-${_now().millisecondsSinceEpoch}.'
        '${imageExtension(image.contentType)}';
    try {
      await _client.storage
          .from(bucket)
          .uploadBinary(
            path,
            image.bytes,
            fileOptions: FileOptions(contentType: image.contentType),
          );
    } on StorageException {
      return const ActionResult(
        false,
        'The photo was not accepted. Use a JPEG, PNG or WebP image under 2 MB.',
      );
    } on Object catch (e) {
      return _failure(e);
    }
    return _change(saveFn, {
      ownerParam: ownerId,
      'p_path': path,
    }, 'The photo is saved.');
  }

  @override
  Future<ActionResult> uploadCenterCover(String centerId, PickedImage image) =>
      _upload(
        'center-photos',
        centerId,
        image,
        'admin_set_center_cover',
        'p_center_id',
      );

  @override
  Future<ActionResult> addContact({
    required String ownerKind,
    required String ownerId,
    required String kind,
    required String phone,
  }) => _change('admin_add_contact', {
    'p_owner_kind': ownerKind,
    'p_owner_id': ownerId,
    'p_kind': kind,
    'p_phone': phone,
  }, 'The number is added as verified today.');

  @override
  Future<Result<PageOf<BranchRow>>> branches({
    required String search,
    required int offset,
  }) => _page('admin_branches', {
    'p_search': search,
    'p_center_id': null,
    'p_offset': offset,
  }, branchFromJson);

  @override
  Future<Result<PageOf<TeacherRow>>> teachers({
    required String search,
    required String filter,
    required int offset,
  }) => _page('admin_teachers', {
    'p_search': search,
    'p_filter': filter,
    'p_offset': offset,
  }, teacherFromJson);

  @override
  Future<Result<TeacherDetail>> teacherDetail(String teacherId) => _read(
    'admin_teacher_detail',
    {'p_teacher_id': teacherId},
    teacherDetailFromJson,
  );

  @override
  Future<ActionResult> saveTeacher({
    required String? teacherId,
    required String name,
    required String subjectId,
    required String about,
    required bool isDemo,
  }) => _change(
    'admin_save_teacher',
    {
      'p_teacher_id': teacherId,
      'p_name': name,
      'p_subject_id': subjectId,
      'p_about': _blankToNull(about),
      'p_is_demo': isDemo,
    },
    teacherId == null ? 'The draft teacher is created.' : 'Saved.',
    idKey: 'teacher_id',
  );

  @override
  Future<ActionResult> setTeacherState(
    String teacherId,
    String action, {
    String? reason,
  }) => _change('admin_set_teacher_state', {
    'p_teacher_id': teacherId,
    'p_action': action,
    'p_reason': reason,
  }, stateDoneMessage(action));

  @override
  Future<ActionResult> uploadTeacherPhoto(
    String teacherId,
    PickedImage image,
  ) => _upload(
    'teacher-photos',
    teacherId,
    image,
    'admin_set_teacher_photo',
    'p_teacher_id',
  );

  @override
  Future<(ActionResult, NewInvitation?)> invite({
    required String role,
    required String? targetId,
    required String email,
  }) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        'admin_invite',
        params: {'p_role': role, 'p_target_id': targetId, 'p_email': email},
      );
      if (answer['outcome'] == null) {
        return (ActionResult(false, adminMessage(answer['reason'])), null);
      }
      return (
        const ActionResult(true, 'The invitation is ready.'),
        NewInvitation(
          id: answer['invitation_id'] as String,
          code: answer['code'] as String,
          expiresAt: instantOf(answer['expires_at']),
        ),
      );
    } on Object catch (e) {
      return (_failure(e), null);
    }
  }

  @override
  Future<ActionResult> revokeInvitation(String invitationId) => _change(
    'admin_revoke_invitation',
    {'p_invitation_id': invitationId},
    'The invitation is revoked; its code no longer works.',
  );

  @override
  Future<Result<PageOf<InvitationRow>>> invitations({
    required String status,
    required String role,
    required int offset,
  }) => _page('admin_invitations', {
    'p_status': status,
    'p_role': role,
    'p_offset': offset,
  }, invitationFromJson);

  @override
  Future<Result<PageOf<ClassRow>>> classes({
    required String search,
    required String status,
    required int offset,
  }) => _page('admin_classes', {
    'p_search': search,
    'p_center_id': null,
    'p_status': status,
    'p_offset': offset,
  }, classFromJson);

  @override
  Future<Result<PageOf<RegistrationRow>>> registrations({
    required String search,
    required String status,
    required int offset,
  }) => _page('admin_registrations', {
    'p_search': search,
    'p_status': status,
    'p_center_id': null,
    'p_offset': offset,
  }, registrationFromJson);

  @override
  Future<Result<PageOf<BookingRow>>> bookings({
    required String search,
    required String status,
    required int offset,
  }) => _page('admin_bookings', {
    'p_search': search,
    'p_status': status,
    'p_center_id': null,
    'p_offset': offset,
  }, bookingFromJson);

  @override
  Future<Result<ClassCatalog>> classCatalog() =>
      _read('class_catalog', const {}, ClassCatalog.fromJson);

  @override
  Future<ActionResult> classifyClass(
    String classId,
    ClassClassification classification,
    String reason,
  ) => _change(
    'admin_classify_offering',
    {
      'p_offering_id': classId,
      'p_system_id': classification.systemId,
      'p_track_scope': classification.trackScope.key,
      'p_track_ids': classification.trackIds,
      'p_academic_year_id': classification.academicYearId,
      'p_reason': reason,
    },
    'The class is classified. The center sees it in its dashboard.',
  );

  @override
  Future<Result<DashboardHistory>> history(String entity, String id) => _read(
    'admin_lifecycle_history',
    {'p_entity': entity, 'p_id': id},
    dashboardHistoryFromJson,
  );

  @override
  Future<Result<BookingDetail>> bookingDetail(String bookingId) => _read(
    'admin_booking_detail',
    {'p_booking_id': bookingId},
    bookingDetailFromJson,
  );

  @override
  Future<ActionResult> cancelBooking(String bookingId, String reason) =>
      _change('admin_cancel_booking', {
        'p_booking_id': bookingId,
        'p_reason': reason,
      }, 'The booking is canceled and its seat is free again.');

  @override
  Future<Result<Catalog>> catalog() =>
      _read('admin_catalog', const {}, catalogFromJson);

  @override
  Future<ActionResult> saveCatalog(
    CatalogKind kind, {
    required String? id,
    required Map<String, Object?> data,
  }) => _change(
    'admin_save_catalog',
    {'p_kind': kind.key, 'p_id': id, 'p_data': data},
    id == null ? 'Added.' : 'Saved.',
    idKey: 'id',
  );

  @override
  Future<ActionResult> setCatalogActive(
    CatalogKind kind,
    String id, {
    required bool active,
  }) => _change(
    'admin_set_catalog_active',
    {'p_kind': kind.key, 'p_id': id, 'p_active': active},
    active
        ? 'Turned on: it can be chosen again.'
        : 'Turned off: it can no longer be chosen. Existing records keep it.',
  );

  @override
  Future<Result<Geography>> geography() =>
      _read('admin_geography', const {}, Geography.fromJson);

  @override
  Future<Result<List<SimilarArea>>> similarAreas({
    required String governorateId,
    required String name,
    required String? nameAr,
    required String? excludeId,
  }) => _read(
    'admin_find_similar_areas',
    {
      'p_governorate_id': governorateId,
      'p_name': name,
      'p_name_ar': nameAr,
      'p_exclude_id': excludeId,
    },
    (j) => [
      for (final a in j['areas'] as List) SimilarArea.fromJson(a as Json),
    ],
  );

  @override
  Future<ActionResult> saveGovernorate({
    required String? id,
    required Map<String, Object?> data,
  }) => _change(
    'admin_save_governorate',
    {'p_id': id, 'p_data': data},
    id == null ? 'The governorate was added.' : 'Saved.',
    idKey: 'id',
  );

  @override
  Future<ActionResult> saveArea({
    required String? id,
    required Map<String, Object?> data,
  }) => _change(
    'admin_save_area',
    {'p_id': id, 'p_data': data},
    id == null
        ? 'The area was added. It is offered in every app within a few '
              'minutes.'
        : 'Saved.',
    idKey: 'id',
  );

  @override
  Future<ActionResult> setGeoActive(
    String kind,
    String id, {
    required bool active,
    String? reason,
  }) => _change(
    'admin_set_geo_active',
    {'p_kind': kind, 'p_id': id, 'p_active': active, 'p_reason': reason},
    active
        ? 'Turned on: it can be chosen again.'
        : 'Turned off: it can no longer be chosen for anything new. '
              'Students, branches and classes that use it keep it.',
  );

  @override
  Future<ActionResult> deleteGeo(String kind, String id, String reason) =>
      _change('admin_delete_geo', {
        'p_kind': kind,
        'p_id': id,
        'p_reason': reason,
      }, 'Deleted.');

  @override
  Future<Result<PageOf<GrantRow>>> grants({
    required String role,
    required String status,
    required String search,
    required int offset,
  }) => _page('admin_grants', {
    'p_role': role,
    'p_status': status,
    'p_search': search,
    'p_offset': offset,
  }, grantFromJson);

  @override
  Future<ActionResult> revokeGrant(String grantId, String reason) => _change(
    'admin_revoke_grant',
    {'p_grant_id': grantId, 'p_reason': reason},
    'Access is revoked. The account loses it at its next request.',
  );

  @override
  Future<ActionResult> setAdminLevel(
    String grantId,
    String level,
    String reason,
  ) => _change(
    'admin_set_admin_level',
    {'p_grant_id': grantId, 'p_level': level, 'p_reason': reason},
    level == 'owner'
        ? 'The administrator is now a platform owner.'
        : 'The administrator is now staff.',
  );

  @override
  Future<Result<PageOf<AuditEntry>>> auditLog({
    required String search,
    required String action,
    required String entity,
    required int offset,
  }) => _page('admin_audit_log', {
    'p_search': search,
    'p_action': action,
    'p_entity': entity,
    'p_from': null,
    'p_to': null,
    'p_offset': offset,
  }, auditFromJson);

  @override
  Future<Result<AdminReport>> report(CalendarDate from, CalendarDate to) =>
      _read('admin_report', {
        'p_from': '$from',
        'p_to': '$to',
        'p_center_id': null,
        'p_area_id': null,
      }, reportFromJson);

  @override
  Future<Result<AttendanceOverview>> attendanceOverview(
    CalendarDate from,
    CalendarDate to, {
    String? centerId,
  }) => _read('admin_attendance_overview', {
    'p_from': '$from',
    'p_to': '$to',
    'p_center_id': centerId,
  }, attendanceOverviewFromJson);

  @override
  Future<Result<ScanLog>> scanLog({
    required int offset,
    String? centerId,
    String? result,
  }) => _read('admin_scan_log', {
    'p_offset': offset,
    'p_center_id': centerId,
    'p_result': result,
  }, scanLogFromJson);
}

/// What a status change did, in words.
String stateDoneMessage(String action) => switch (action) {
  'verify' => 'Verified.',
  'reject' => 'Verification rejected.',
  'publish' => 'Listed: students can see it.',
  'unlist' => 'Unlisted: students no longer see it.',
  'suspend' =>
    'Suspended: hidden from students and closed to new requests. Current '
        'bookings stay.',
  'reactivate' => 'Reactivated with the status it had before.',
  _ => 'Saved.',
};

/// Overridden in `main.dart` (and in tests).
final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => throw UnimplementedError(
    'adminRepositoryProvider must be overridden in main.dart or in the test.',
  ),
);
