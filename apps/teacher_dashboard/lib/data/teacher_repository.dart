import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;

import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_attendance.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_rows.dart';

/// Everything a teacher reads or changes, through the teacher server functions
/// of migration 15 (each checks the account's active teacher grant) and
/// decide_teacher_assignment (migration 10). The dashboard trusts nothing it
/// shows: rosters, counts and decisions are the server's.
abstract interface class TeacherRepository {
  Future<Result<List<TeacherClass>>> classes(String teacherId);
  Future<Result<List<Lecture>>> schedule(
    String teacherId,
    CalendarDate from,
    CalendarDate to,
  );
  Future<Result<List<RosterEntry>>> roster(String teacherId);
  Future<Result<List<CenterAffiliation>>> centers(String teacherId);

  /// The lectures of the teacher's classes between [from] and [to] with their
  /// attendance counts (`teacher_attendance_sessions`, at most 31 days).
  Future<Result<List<AttendanceSession>>> attendanceSessions(
    String teacherId,
    CalendarDate from,
    CalendarDate to,
  );

  /// The confirmed students of one lecture and how each was recorded.
  Future<Result<List<AttendanceStudent>>> attendanceRoster(
    String teacherId,
    LectureKey lecture,
  );

  /// Marks or corrects one student for one lecture (`teacher_set_attendance`).
  /// A reason is always required: the server keeps it in the lecture's
  /// history with the teacher's name.
  Future<ActionResult> setAttendance(
    String teacherId, {
    required String bookingId,
    required LectureKey lecture,
    required String status,
    required String reason,
  });

  /// Accepts or declines a center's pending request.
  Future<ActionResult> decide(
    String teacherId,
    String centerId, {
    required bool accept,
  });
  Future<Result<TeacherOverview>> overview(String teacherId);
  Future<Result<TeacherReport>> report(
    String teacherId,
    CalendarDate from,
    CalendarDate to, {
    String? centerId,
  });
  Future<Result<List<TeacherEvent>>> notifications(String teacherId);
  Future<Result<TeacherProfile>> profile(String teacherId);

  /// Uploads a photo into the teacher's own folder; the path to save.
  Future<ActionResult> uploadPhoto(
    String teacherId,
    String fileName,
    PickedImage image,
  );
  Future<ActionResult> saveProfile(
    String teacherId, {
    required String? about,
    required String? photoPath,
  });
}

/// The English sentence for each refusal of the teacher functions.
String teacherMessage(Object? reason) => switch (reason) {
  'not_found' => 'This is not available to your teacher account.',
  'not_pending' => 'This request was already answered.',
  'invalid_description' => 'The biography is too long (1200 characters).',
  'invalid_photo' => 'Upload the photo again, then save.',
  'invalid_range' => 'Choose a shorter date range.',
  final other => 'The server refused this change ($other).',
};

final class SupabaseTeacherRepository implements TeacherRepository {
  SupabaseTeacherRepository(this._client);

  final SupabaseClient _client;

  static const bucket = 'teacher-photos';

  Future<Result<Json>> _read(String fn, Map<String, dynamic> params) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        fn,
        params: params,
      );
      if (answer['outcome'] == null) return const Err(NotFoundFailure());
      return Ok(answer);
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  Future<Result<List<T>>> _rows<T>(
    String fn,
    Map<String, dynamic> params,
    String key,
    T Function(Json) map,
  ) async => switch (await _read(fn, params)) {
    Ok(:final value) => Ok([
      for (final row in value[key] as List<dynamic>) map(row as Json),
    ]),
    Err(:final failure) => Err(failure),
  };

  ActionResult _failure(Object e) => ActionResult(
    false,
    catalogFailure(e) is OfflineFailure
        ? 'You\'re offline. Nothing was changed.'
        : 'Something went wrong. Nothing was changed.',
  );

  @override
  Future<Result<List<TeacherClass>>> classes(String teacherId) => _rows(
    'teacher_classes',
    {'p_teacher_id': teacherId},
    'classes',
    classFromJson,
  );

  @override
  Future<Result<List<Lecture>>> schedule(
    String teacherId,
    CalendarDate from,
    CalendarDate to,
  ) => _rows(
    'teacher_schedule',
    {'p_teacher_id': teacherId, 'p_from': '$from', 'p_to': '$to'},
    'lectures',
    lectureFromJson,
  );

  @override
  Future<Result<List<RosterEntry>>> roster(String teacherId) => _rows(
    'teacher_roster',
    {'p_teacher_id': teacherId},
    'students',
    rosterFromJson,
  );

  @override
  Future<Result<List<CenterAffiliation>>> centers(String teacherId) => _rows(
    'teacher_affiliations',
    {'p_teacher_id': teacherId},
    'centers',
    affiliationFromJson,
  );

  @override
  Future<Result<List<AttendanceSession>>> attendanceSessions(
    String teacherId,
    CalendarDate from,
    CalendarDate to,
  ) => _rows(
    'teacher_attendance_sessions',
    {'p_teacher_id': teacherId, 'p_from': '$from', 'p_to': '$to'},
    'rows',
    attendanceSessionFromJson,
  );

  @override
  Future<Result<List<AttendanceStudent>>> attendanceRoster(
    String teacherId,
    LectureKey lecture,
  ) => _rows(
    'teacher_attendance_roster',
    {
      'p_teacher_id': teacherId,
      'p_period_id': lecture.periodId,
      'p_date': '${lecture.date}',
      'p_start': lecture.start,
    },
    'rows',
    attendanceStudentFromJson,
  );

  @override
  Future<ActionResult> setAttendance(
    String teacherId, {
    required String bookingId,
    required LectureKey lecture,
    required String status,
    required String reason,
  }) async {
    try {
      final a = await _client.rpc<Map<String, dynamic>>(
        'teacher_set_attendance',
        params: {
          'p_teacher_id': teacherId,
          'p_booking_id': bookingId,
          'p_date': '${lecture.date}',
          'p_start': lecture.start,
          'p_status': status,
          'p_reason': reason.trim(),
        },
      );
      if (a['outcome'] == null) {
        return ActionResult(false, attendanceMessage(a['reason']));
      }
      return ActionResult(
        true,
        a['outcome'] == 'unchanged'
            ? 'Already recorded that way.'
            : 'Attendance saved.',
      );
    } on Object catch (e) {
      return _failure(e);
    }
  }

  @override
  Future<ActionResult> decide(
    String teacherId,
    String centerId, {
    required bool accept,
  }) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        'decide_teacher_assignment',
        params: {
          'p_teacher_id': teacherId,
          'p_center_id': centerId,
          'p_accept': accept,
        },
      );
      return answer['outcome'] != null
          ? ActionResult(true, accept ? 'Accepted.' : 'Declined.')
          : ActionResult(false, teacherMessage(answer['reason']));
    } on Object catch (e) {
      return _failure(e);
    }
  }

  @override
  Future<Result<TeacherOverview>> overview(String teacherId) async =>
      switch (await _read('teacher_overview', {'p_teacher_id': teacherId})) {
        Ok(:final value) => Ok(overviewFromJson(value)),
        Err(:final failure) => Err(failure),
      };

  @override
  Future<Result<TeacherReport>> report(
    String teacherId,
    CalendarDate from,
    CalendarDate to, {
    String? centerId,
  }) async => switch (await _read('teacher_report', {
    'p_teacher_id': teacherId,
    'p_from': '$from',
    'p_to': '$to',
    'p_center_id': centerId,
  })) {
    Ok(:final value) => Ok(reportFromJson(value)),
    Err(:final failure) => Err(failure),
  };

  @override
  Future<Result<List<TeacherEvent>>> notifications(String teacherId) => _rows(
    'teacher_notifications',
    {'p_teacher_id': teacherId, 'p_limit': 100},
    'events',
    eventFromJson,
  );

  @override
  Future<Result<TeacherProfile>> profile(String teacherId) async {
    try {
      // The teacher reads their own record (policy "teachers read their own
      // record"), listed or not.
      final row = await _client
          .from('teachers')
          .select(
            // The main subject (the link is named since migration 29).
            'name,about,photo_path,status,is_demo,'
            'subjects!teachers_main_subject_id_fkey(name)',
          )
          .eq('id', teacherId)
          .single();
      final photo = row['photo_path'] as String?;
      return Ok(
        TeacherProfile(
          name: row['name'] as String,
          subject: (row['subjects'] as Json?)?['name'] as String?,
          about: row['about'] as String?,
          photoPath: photo,
          photoUrl: photo == null
              ? null
              : _client.storage.from(bucket).getPublicUrl(photo),
          listed: row['status'] == 'published',
          isDemo: row['is_demo'] as bool? ?? false,
        ),
      );
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  @override
  Future<ActionResult> uploadPhoto(
    String teacherId,
    String fileName,
    PickedImage image,
  ) async {
    final path = '$teacherId/$fileName';
    try {
      await _client.storage
          .from(bucket)
          .uploadBinary(
            path,
            image.bytes,
            fileOptions: FileOptions(contentType: image.contentType),
          );
      return ActionResult(true, 'Uploaded.', id: path);
    } on StorageException {
      return const ActionResult(
        false,
        'The photo was not accepted. Use a JPEG, PNG or WebP image under 2 MB.',
      );
    } on Object catch (e) {
      return _failure(e);
    }
  }

  @override
  Future<ActionResult> saveProfile(
    String teacherId, {
    required String? about,
    required String? photoPath,
  }) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        'teacher_save_profile',
        params: {
          'p_teacher_id': teacherId,
          'p_about': about,
          'p_photo_path': photoPath,
        },
      );
      return answer['outcome'] != null
          ? const ActionResult(true, 'Saved.')
          : ActionResult(false, teacherMessage(answer['reason']));
    } on Object catch (e) {
      return _failure(e);
    }
  }
}

final teacherRepositoryProvider = Provider<TeacherRepository>(
  (ref) => throw UnimplementedError(
    'teacherRepositoryProvider must be overridden in main.dart or in the test.',
  ),
);
