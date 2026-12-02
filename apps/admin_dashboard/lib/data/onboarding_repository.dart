import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart'
    show adminMessage;
import 'package:thanawia_admin_dashboard/data/admin_rows.dart';

// Real catalog onboarding and center agreements (pre-launch refinement,
// migration 29), and the review of old student profiles (migration 28). The
// server checks the administrator, two-step verification and, for agreements,
// the platform owner level; this only shows and asks.

/// A center's written agreement with Thanawia.
final class AgreementRow with ValueEquality {
  const AgreementRow({
    required this.id,
    required this.reference,
    required this.signedOn,
    required this.effectiveFrom,
    required this.effectiveUntil,
    required this.status,
    required this.recordedBy,
    required this.recordedAt,
    this.revokedBy,
    this.revokedAt,
    this.revokeReason,
  });

  final String id;
  final String reference;
  final CalendarDate signedOn;
  final CalendarDate effectiveFrom;
  final CalendarDate? effectiveUntil;

  /// `active`, `scheduled` (recorded, effective date not yet come),
  /// `expired` (its last day passed) or `revoked`.
  final String status;
  final String? recordedBy;
  final DateTime recordedAt;
  final String? revokedBy;
  final DateTime? revokedAt;
  final String? revokeReason;

  @override
  List<Object?> get props => [id, status, revokedAt];
}

/// A branch's map position and Thanawia's address check.
final class BranchPlace with ValueEquality {
  const BranchPlace({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.verifiedOn,
  });

  final String id;
  final String name;
  final String? address;
  final double? latitude;
  final double? longitude;
  final CalendarDate? verifiedOn;

  @override
  List<Object?> get props => [id, address, latitude, longitude, verifiedOn];
}

/// What an administrator needs to onboard a real center.
final class CenterOnboarding with ValueEquality {
  const CenterOnboarding({
    required this.demo,
    required this.reasons,
    required this.realBookingsOpen,
    required this.nameAr,
    required this.businessEmail,
    required this.website,
    required this.hasLogo,
    required this.branches,
    required this.agreements,
  });

  final bool demo;

  /// Why the center's real classes cannot take bookings (empty: they can).
  final List<String> reasons;

  /// The platform's overall switch for real bookings (never changed here).
  final bool realBookingsOpen;
  final String? nameAr;
  final String? businessEmail;
  final String? website;
  final bool hasLogo;
  final List<BranchPlace> branches;
  final List<AgreementRow> agreements;

  AgreementRow? get activeAgreement {
    for (final a in agreements) {
      if (a.status == 'active') return a;
    }
    return null;
  }

  @override
  List<Object?> get props => [
    demo,
    reasons,
    realBookingsOpen,
    nameAr,
    businessEmail,
    website,
    hasLogo,
    branches,
    agreements,
  ];
}

/// A teacher's Arabic name and the subjects Thanawia approved.
final class TeacherOnboarding with ValueEquality {
  const TeacherOnboarding({required this.nameAr, required this.subjectIds});

  final String? nameAr;
  final List<String> subjectIds;

  @override
  List<Object?> get props => [nameAr, subjectIds];
}

/// A teacher who may be the person about to be created.
final class SimilarTeacher with ValueEquality {
  const SimilarTeacher({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.isDemo,
    required this.status,
  });

  final String id;
  final String name;
  final String? nameAr;
  final bool isDemo;
  final String status;

  @override
  List<Object?> get props => [id];
}

/// A student profile made by the old sign-up for an account with a role,
/// kept for a decision (never deleted).
final class ProfileReview with ValueEquality {
  const ProfileReview({
    required this.accountId,
    required this.email,
    required this.name,
    required this.status,
    required this.roles,
    required this.registrations,
    required this.bookings,
    required this.createdAt,
  });

  final String accountId;
  final String email;
  final String name;

  /// `review` (waiting) or `retired` (decided: not a student).
  final String status;
  final List<String> roles;
  final int registrations;
  final int bookings;
  final DateTime createdAt;

  @override
  List<Object?> get props => [accountId, status];
}

/// The words for a reason real bookings cannot open, for administrators.
String bookingBlockText(String reason) => switch (reason) {
  'center_not_verified' => 'The center is not verified.',
  'center_suspended' => 'The center is suspended.',
  'no_agreement_in_effect' => 'No written agreement is in effect today.',
  'real_bookings_not_open' =>
    'Real bookings are closed on the whole platform (decided separately by '
        'the owner on the production project).',
  _ => 'A condition is not met ($reason).',
};

/// The sentence for the refusals of these functions.
String onboardingMessage(Object? reason) => switch (reason) {
  'demo_center' =>
    'A demo center never has a real agreement. Agreements are only for real '
        'centers.',
  'invalid_agreement' =>
    'Check the dates: signed on or before today, effective from the signing '
        'date or later, and an end after the start.',
  'agreement_exists' =>
    'This center already has an active agreement. Revoke it first to record '
        'a new one.',
  'not_active' => 'This agreement is no longer active.',
  'reason_required' =>
    'Write a statement of at least 10 characters (it goes into the audit '
        'log).',
  'invalid_details' =>
    'Check the details: a valid business email, and a website starting with '
        'https://.',
  'no_address' => 'Add the branch address before checking it.',
  'invalid_decision' => 'Choose a decision.',
  'not_under_review' => 'This profile is already an active student profile.',
  final other => adminMessage(other),
};

abstract interface class OnboardingRepository {
  Future<Result<CenterOnboarding>> center(String centerId);
  Future<ActionResult> recordAgreement({
    required String centerId,
    required String reference,
    required CalendarDate signedOn,
    required CalendarDate effectiveFrom,
    required CalendarDate? effectiveUntil,
    required String statement,
  });
  Future<ActionResult> revokeAgreement(String agreementId, String reason);
  Future<ActionResult> saveCenterDetails({
    required String centerId,
    required String nameAr,
    required String businessEmail,
    required String website,
  });
  Future<ActionResult> verifyBranchAddress(String branchId, String reason);
  Future<Result<TeacherOnboarding>> teacher(String teacherId);
  Future<ActionResult> saveTeacherDetails({
    required String teacherId,
    required String nameAr,
    required List<String> subjectIds,
  });
  Future<Result<List<SimilarTeacher>>> similarTeachers(
    String name,
    String nameAr,
  );
  Future<Result<List<ProfileReview>>> profileReviews();
  Future<ActionResult> resolveProfileReview(
    String accountId, {
    required bool student,
    required String reason,
  });
}

String _iso(CalendarDate d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}'
    '-${d.day.toString().padLeft(2, '0')}';

String? _blank(String s) => s.trim().isEmpty ? null : s.trim();

AgreementRow agreementFromJson(Json j) => AgreementRow(
  id: j['id'] as String,
  reference: j['reference'] as String,
  signedOn: dateOf(j['signed_on'] as String),
  effectiveFrom: dateOf(j['effective_from'] as String),
  effectiveUntil: maybeDate(j['effective_until']),
  status: j['status'] as String,
  recordedBy: str(j['recorded_by']),
  recordedAt: instantOf(j['recorded_at']),
  revokedBy: str(j['revoked_by']),
  revokedAt: maybeInstant(j['revoked_at']),
  revokeReason: str(j['revoke_reason']),
);

CenterOnboarding centerOnboardingFromJson(Json j) {
  final details = (j['details'] as Json?) ?? const {};
  return CenterOnboarding(
    demo: j['demo'] as bool? ?? false,
    reasons: [for (final r in j['reasons'] as List<dynamic>? ?? []) '$r'],
    realBookingsOpen: j['real_bookings_open'] as bool? ?? false,
    nameAr: str(details['name_ar']),
    businessEmail: str(details['business_email']),
    website: str(details['website']),
    hasLogo: details['logo_path'] != null,
    branches: listOf(
      j['branches'],
      (b) => BranchPlace(
        id: b['id'] as String,
        name: b['name'] as String,
        address: str(b['address']),
        latitude: (b['latitude'] as num?)?.toDouble(),
        longitude: (b['longitude'] as num?)?.toDouble(),
        verifiedOn: maybeDate(b['address_verified_on']),
      ),
    ),
    agreements: listOf(j['rows'], agreementFromJson),
  );
}

final class SupabaseOnboardingRepository implements OnboardingRepository {
  SupabaseOnboardingRepository(this._client);

  final SupabaseClient _client;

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

  Future<ActionResult> _change(
    String fn,
    Map<String, dynamic> params,
    String done,
  ) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        fn,
        params: params,
      );
      if (answer['outcome'] == null) {
        return ActionResult(false, onboardingMessage(answer['reason']));
      }
      return ActionResult(true, done);
    } on Object catch (e) {
      return ActionResult(
        false,
        catalogFailure(e) is OfflineFailure
            ? 'You\'re offline. Nothing was changed.'
            : 'Something went wrong. Nothing was changed.',
      );
    }
  }

  @override
  Future<Result<CenterOnboarding>> center(String centerId) => _read(
    'admin_center_agreements',
    {'p_center_id': centerId},
    centerOnboardingFromJson,
  );

  @override
  Future<ActionResult> recordAgreement({
    required String centerId,
    required String reference,
    required CalendarDate signedOn,
    required CalendarDate effectiveFrom,
    required CalendarDate? effectiveUntil,
    required String statement,
  }) => _change(
    'admin_record_agreement',
    {
      'p_center_id': centerId,
      'p_reference': reference.trim(),
      'p_signed_on': _iso(signedOn),
      'p_effective_from': _iso(effectiveFrom),
      'p_effective_until': effectiveUntil == null ? null : _iso(effectiveUntil),
      'p_reason': statement.trim(),
    },
    'The agreement is recorded. Real bookings still need every other '
        'condition.',
  );

  @override
  Future<ActionResult> revokeAgreement(String agreementId, String reason) =>
      _change(
        'admin_revoke_agreement',
        {'p_agreement_id': agreementId, 'p_reason': reason.trim()},
        'The agreement is revoked. Bookings of the center\'s real classes are '
            'closed.',
      );

  @override
  Future<ActionResult> saveCenterDetails({
    required String centerId,
    required String nameAr,
    required String businessEmail,
    required String website,
  }) => _change('admin_save_center_details', {
    'p_center_id': centerId,
    'p_name_ar': _blank(nameAr),
    'p_business_email': _blank(businessEmail),
    'p_website': _blank(website),
  }, 'Saved.');

  @override
  Future<ActionResult> verifyBranchAddress(String branchId, String reason) =>
      _change('admin_verify_branch_address', {
        'p_branch_id': branchId,
        'p_reason': reason.trim(),
      }, 'The address is marked as checked today.');

  @override
  Future<Result<TeacherOnboarding>> teacher(String teacherId) => _read(
    'admin_teacher_details',
    {'p_teacher_id': teacherId},
    (j) => TeacherOnboarding(
      nameAr: str(j['name_ar']),
      subjectIds: [for (final s in j['subject_ids'] as List<dynamic>) '$s'],
    ),
  );

  @override
  Future<ActionResult> saveTeacherDetails({
    required String teacherId,
    required String nameAr,
    required List<String> subjectIds,
  }) => _change('admin_save_teacher_details', {
    'p_teacher_id': teacherId,
    'p_name_ar': _blank(nameAr),
    'p_subject_ids': subjectIds,
  }, 'Saved.');

  @override
  Future<Result<List<SimilarTeacher>>> similarTeachers(
    String name,
    String nameAr,
  ) => _read(
    'admin_find_similar_teachers',
    {'p_name': _blank(name), 'p_name_ar': _blank(nameAr)},
    (j) => listOf(
      j['rows'],
      (t) => SimilarTeacher(
        id: t['id'] as String,
        name: t['name'] as String,
        nameAr: str(t['name_ar']),
        isDemo: t['is_demo'] as bool? ?? false,
        status: t['status'] as String,
      ),
    ),
  );

  @override
  Future<Result<List<ProfileReview>>> profileReviews() => _read(
    'admin_profile_reviews',
    const {},
    (j) => listOf(
      j['rows'],
      (r) => ProfileReview(
        accountId: r['account_id'] as String,
        email: r['email'] as String? ?? '',
        name: r['name'] as String? ?? '',
        status: r['status'] as String,
        roles: [for (final x in r['roles'] as List<dynamic>? ?? []) '$x'],
        registrations: intOf(r['registrations']),
        bookings: intOf(r['bookings']),
        createdAt: instantOf(r['created_at']),
      ),
    ),
  );

  @override
  Future<ActionResult> resolveProfileReview(
    String accountId, {
    required bool student,
    required String reason,
  }) => _change(
    'admin_resolve_profile_review',
    {
      'p_account': accountId,
      'p_decision': student ? 'student' : 'not_student',
      'p_reason': reason.trim(),
    },
    student
        ? 'The profile is an active student profile again.'
        : 'Kept as not a student. Nothing was deleted.',
  );
}

final onboardingRepositoryProvider = Provider<OnboardingRepository>(
  (ref) => throw UnimplementedError(
    'onboardingRepositoryProvider must be overridden in main.dart or in the '
    'test.',
  ),
);
