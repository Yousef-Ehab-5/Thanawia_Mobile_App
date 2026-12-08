import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;

import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_dashboard_kit/image_picking.dart';

export 'package:thanawia_dashboard_kit/image_picking.dart';

// The center's teachers, staff and public profile (migrations 10 and 14).
// Reads go through RLS or the owner-only center_members and
// center_invitations functions; every change is a server function that checks
// the center and the caller's role again. Staff join only by invitation: the
// owner gets a one-time code, the invited person accepts it while signed in
// with the invited email (account_repository.dart).

/// A teacher's assignment to the center: `pending` (asked, waiting for the
/// teacher), `active`, or `ended`.
final class TeacherAssignment with ValueEquality {
  const TeacherAssignment({
    required this.teacherId,
    required this.name,
    required this.subject,
    required this.status,
  });

  final String teacherId;
  final String name;
  final String? subject;
  final String status;

  @override
  List<Object?> get props => [teacherId, name, subject, status];
}

/// A published teacher the center can ask to assign.
final class TeacherCandidate with ValueEquality {
  const TeacherCandidate(this.id, this.name, this.subject);

  final String id;
  final String name;
  final String? subject;

  @override
  List<Object?> get props => [id, name, subject];
}

final class CenterMember with ValueEquality {
  const CenterMember({
    required this.grantId,
    required this.email,
    required this.role,
    required this.since,
    required this.isMe,
  });

  final String grantId;
  final String email;

  /// `center_owner` or `center_staff`.
  final String role;
  final DateTime since;
  final bool isMe;

  bool get isOwner => role == 'center_owner';

  @override
  List<Object?> get props => [grantId, email, role, since, isMe];
}

/// An invitation to join the center as staff. [status] is `pending`,
/// `expired`, `accepted` or `revoked` (expiry is read by the server).
final class StaffInvitation with ValueEquality {
  const StaffInvitation({
    required this.id,
    required this.email,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
  });

  final String id;
  final String email;
  final String status;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool get isPending => status == 'pending';

  @override
  List<Object?> get props => [id, email, status, createdAt, expiresAt];
}

/// The answer to an invitation: on success the one-time [code], shown once.
final class StaffInviteResult with ValueEquality {
  const StaffInviteResult.invited(this.code, this.expiresAt)
    : ok = true,
      message = 'Invitation created.';
  const StaffInviteResult.refused(this.message)
    : ok = false,
      code = null,
      expiresAt = null;

  final bool ok;
  final String message;
  final String? code;
  final DateTime? expiresAt;

  @override
  List<Object?> get props => [ok, message, code, expiresAt];
}

final class CenterProfile with ValueEquality {
  const CenterProfile({
    required this.name,
    required this.description,
    required this.coverPath,
    required this.coverUrl,
    required this.isDemo,
    this.nameAr,
    this.businessEmail,
    this.website,
    this.logoPath,
    this.logoUrl,
  });

  final String name;
  final String? description;
  final String? coverPath;
  final String? coverUrl;
  final bool isDemo;

  /// Business details (pre-launch refinement, Part 8).
  final String? nameAr;
  final String? businessEmail;
  final String? website;
  final String? logoPath;
  final String? logoUrl;

  @override
  List<Object?> get props => [
    name,
    description,
    coverPath,
    isDemo,
    nameAr,
    businessEmail,
    website,
    logoPath,
  ];
}

final class CenterTeam with ValueEquality {
  const CenterTeam({
    required this.assignments,
    required this.members,
    required this.profile,
    this.invitations = const [],
  });

  final List<TeacherAssignment> assignments;

  /// Empty unless the caller is an owner of the center.
  final List<CenterMember> members;
  final CenterProfile profile;

  /// The latest invitations, newest first; empty unless the caller is an
  /// owner of the center.
  final List<StaffInvitation> invitations;

  @override
  List<Object?> get props => [assignments, members, profile, invitations];
}

abstract interface class CenterTeamRepository {
  Future<Result<CenterTeam>> team(String centerId);
  Future<Result<List<TeacherCandidate>>> findTeachers(String query);
  Future<ManageResult> requestTeacher(String centerId, String teacherId);
  Future<ManageResult> endTeacher(String centerId, String teacherId);

  /// Invites [email] to join the center as staff. The answer is the same
  /// whether or not the email has an account.
  Future<StaffInviteResult> inviteStaff(String centerId, String email);
  Future<ManageResult> revokeInvitation(String centerId, String invitationId);
  Future<ManageResult> removeStaff(String centerId, String grantId);

  /// Uploads a cover photo to the center's own folder; the path to save.
  Future<ManageResult> uploadCover(
    String centerId,
    String fileName,
    PickedImage image,
  );
  Future<ManageResult> saveProfile(
    String centerId, {
    required String? description,
    required String? coverPath,
  });

  /// The Arabic name, business email, website and logo (owners only).
  Future<ManageResult> saveDetails(
    String centerId, {
    required String? nameAr,
    required String? businessEmail,
    required String? website,
    required String? logoPath,
  });
}

final class SupabaseCenterTeamRepository implements CenterTeamRepository {
  SupabaseCenterTeamRepository(this._client);

  final SupabaseClient _client;

  static const bucket = 'center-photos';

  ManageResult _failure(Object e) => ManageResult(
    false,
    catalogFailure(e) is OfflineFailure
        ? 'You\'re offline. Nothing was changed.'
        : 'Something went wrong. Nothing was changed.',
  );

  Future<ManageResult> _call(String fn, Map<String, dynamic> params) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        fn,
        params: params,
      );
      final ok = answer['outcome'] != null;
      return ManageResult(ok, ok ? 'Saved.' : manageMessage(answer));
    } on Object catch (e) {
      return _failure(e);
    }
  }

  @override
  Future<Result<CenterTeam>> team(String centerId) async {
    try {
      final (assignments, members, center, invitations) = await (
        _client
            .from('teacher_center_affiliations')
            .select(
              // The main subject: since migration 29 teachers also reach
              // subjects through teacher_subjects, so the link is named.
              'teacher_id,status,teachers(name,subjects!teachers_main_subject_id_fkey(name))',
            )
            .eq('center_id', centerId),
        _client.rpc<List<dynamic>>(
          'center_members',
          params: {'p_center_id': centerId},
        ),
        _client
            .from('centers')
            // Named columns: internal ones are not readable by clients
            // (migration 43), so `*` would be refused.
            .select(
              'name,name_ar,description,cover_path,logo_path,is_demo,'
              'business_email,website',
            )
            .eq('id', centerId)
            .single(),
        _client.rpc<List<dynamic>>(
          'center_invitations',
          params: {'p_center_id': centerId},
        ),
      ).wait;
      final cover = center['cover_path'] as String?;
      final logo = center['logo_path'] as String?;
      return Ok(
        CenterTeam(
          assignments: [
            for (final a in assignments)
              () {
                final t = a['teachers'] as Map<String, dynamic>?;
                return TeacherAssignment(
                  teacherId: a['teacher_id'] as String,
                  name: t?['name'] as String? ?? 'Teacher',
                  subject:
                      (t?['subjects'] as Map<String, dynamic>?)?['name']
                          as String?,
                  status: a['status'] as String,
                );
              }(),
          ]..sort((a, b) => a.name.compareTo(b.name)),
          members: [
            for (final m in members.cast<Map<String, dynamic>>())
              CenterMember(
                grantId: m['grant_id'] as String,
                email: m['email'] as String? ?? '',
                role: m['role'] as String,
                since: DateTime.parse(m['granted_at'] as String),
                isMe: m['is_me'] as bool? ?? false,
              ),
          ],
          invitations: [
            for (final i in invitations.cast<Map<String, dynamic>>())
              StaffInvitation(
                id: i['invitation_id'] as String,
                email: i['email'] as String,
                status: i['status'] as String,
                createdAt: DateTime.parse(i['created_at'] as String),
                expiresAt: DateTime.parse(i['expires_at'] as String),
              ),
          ],
          profile: CenterProfile(
            name: center['name'] as String,
            description: center['description'] as String?,
            coverPath: cover,
            coverUrl: cover == null
                ? null
                : _client.storage.from(bucket).getPublicUrl(cover),
            isDemo: center['is_demo'] as bool? ?? false,
            nameAr: center['name_ar'] as String?,
            businessEmail: center['business_email'] as String?,
            website: center['website'] as String?,
            logoPath: logo,
            logoUrl: logo == null
                ? null
                : _client.storage.from(bucket).getPublicUrl(logo),
          ),
        ),
      );
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  @override
  Future<Result<List<TeacherCandidate>>> findTeachers(String query) async {
    try {
      // Published teachers are public; % and _ are matched literally.
      final pattern = query.trim().replaceAll(RegExp(r'[%_\\]'), '');
      final rows = await _client
          .from('teachers')
          .select('id,name,subjects!teachers_main_subject_id_fkey(name)')
          .eq('status', 'published')
          .ilike('name', '%$pattern%')
          .order('name', ascending: true)
          .limit(20);
      return Ok([
        for (final r in rows)
          TeacherCandidate(
            r['id'] as String,
            r['name'] as String,
            (r['subjects'] as Map<String, dynamic>?)?['name'] as String?,
          ),
      ]);
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  @override
  Future<ManageResult> requestTeacher(String centerId, String teacherId) =>
      _call('center_request_teacher', {
        'p_center_id': centerId,
        'p_teacher_id': teacherId,
      });

  @override
  Future<ManageResult> endTeacher(String centerId, String teacherId) => _call(
    'center_end_teacher',
    {'p_center_id': centerId, 'p_teacher_id': teacherId},
  );

  @override
  Future<StaffInviteResult> inviteStaff(String centerId, String email) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        'center_invite_staff',
        params: {'p_center_id': centerId, 'p_email': email},
      );
      if (answer['outcome'] == 'invited') {
        return StaffInviteResult.invited(
          answer['code'] as String,
          DateTime.parse(answer['expires_at'] as String),
        );
      }
      return StaffInviteResult.refused(manageMessage(answer));
    } on Object catch (e) {
      return StaffInviteResult.refused(_failure(e).message);
    }
  }

  @override
  Future<ManageResult> revokeInvitation(
    String centerId,
    String invitationId,
  ) async {
    final r = await _call('center_revoke_invitation', {
      'p_center_id': centerId,
      'p_invitation_id': invitationId,
    });
    return r.ok || r.message != manageMessage({'reason': 'not_pending'})
        ? r
        : const ManageResult(
            false,
            'This invitation was already accepted, revoked or replaced.',
          );
  }

  @override
  Future<ManageResult> removeStaff(String centerId, String grantId) => _call(
    'center_remove_staff',
    {'p_center_id': centerId, 'p_grant_id': grantId},
  );

  @override
  Future<ManageResult> uploadCover(
    String centerId,
    String fileName,
    PickedImage image,
  ) async {
    final path = '$centerId/$fileName';
    try {
      await _client.storage
          .from(bucket)
          .uploadBinary(
            path,
            image.bytes,
            fileOptions: FileOptions(contentType: image.contentType),
          );
      return ManageResult(true, 'Uploaded.', id: path);
    } on StorageException {
      return const ManageResult(
        false,
        'The photo was not accepted. Use a JPEG, PNG or WebP image under 2 MB.',
      );
    } on Object catch (e) {
      return _failure(e);
    }
  }

  @override
  Future<ManageResult> saveProfile(
    String centerId, {
    required String? description,
    required String? coverPath,
  }) => _call('center_save_profile', {
    'p_center_id': centerId,
    'p_description': description,
    'p_cover_path': coverPath,
  });

  @override
  Future<ManageResult> saveDetails(
    String centerId, {
    required String? nameAr,
    required String? businessEmail,
    required String? website,
    required String? logoPath,
  }) => _call('center_save_details', {
    'p_center_id': centerId,
    'p_name_ar': nameAr,
    'p_business_email': businessEmail,
    'p_website': website,
    'p_logo_path': logoPath,
  });
}

final centerTeamRepositoryProvider = Provider<CenterTeamRepository>(
  (ref) => throw UnimplementedError(
    'centerTeamRepositoryProvider must be overridden in main.dart or in the '
    'test.',
  ),
);
