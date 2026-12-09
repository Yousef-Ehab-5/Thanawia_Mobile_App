import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;
import 'package:thanawia_dashboard_kit/class_catalog.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';

// The center's own setup (branches, assigned teachers, classes with their
// grades, weekly times, booking settings and periods) and the server
// functions that change it (migration 9). Reads go through RLS (members read
// their drafts too); every change is a function call that checks the center
// again on the server.

final class Option with ValueEquality {
  const Option(this.id, this.name);
  final String id;
  final String name;
  @override
  List<Object?> get props => [id, name];
}

/// An area a branch can be placed in. Areas are managed in the Admin Dashboard
/// (Geography); this is what the branch form offers. An area that has been
/// switched off ([active] false) is still named for the branches that use it
/// but is not offered for a new choice.
final class AreaChoice with ValueEquality {
  const AreaChoice({
    required this.id,
    required this.name,
    required this.governorate,
    this.nameAr,
    this.governorateAr,
    this.active = true,
  });

  final String id;
  final String name;
  final String? nameAr;
  final String governorate;
  final String? governorateAr;
  final bool active;

  /// "Dokki, Giza".
  String get label => '$name, $governorate';

  /// The words a search over areas matches: both languages.
  String get searchText =>
      [name, ?nameAr, governorate, ?governorateAr].join(' ');

  @override
  List<Object?> get props => [
    id,
    name,
    nameAr,
    governorate,
    governorateAr,
    active,
  ];
}

final class WeeklyTime with ValueEquality {
  const WeeklyTime(this.day, this.start, this.end);

  /// `sunday` ... `saturday`.
  final String day;

  /// `HH:MM`, Africa/Cairo wall-clock time.
  final String start;
  final String end;

  Map<String, String> toJson() => {'day': day, 'start': start, 'end': end};

  @override
  List<Object?> get props => [day, start, end];
}

final class PeriodRow with ValueEquality {
  const PeriodRow({
    required this.id,
    required this.label,
    required this.kind,
    required this.startsOn,
    required this.endsOn,
    required this.opensOn,
    required this.pricePiasters,
    required this.quota,
    required this.bookingsOpen,
    required this.sessions,
  });

  final String id;
  final String label;
  final String kind;
  final DateTime startsOn;
  final DateTime endsOn;
  final DateTime opensOn;
  final int pricePiasters;
  final int quota;
  final bool bookingsOpen;

  /// (date, start, end) of each lecture, in order.
  final List<(DateTime, String, String)> sessions;

  @override
  List<Object?> get props => [id, label, quota, bookingsOpen, sessions.length];
}

final class ManagedClass with ValueEquality {
  const ManagedClass({
    required this.id,
    required this.teacherId,
    required this.teacherName,
    required this.subjectId,
    required this.subjectName,
    required this.branchId,
    required this.branchName,
    required this.groupLabel,
    required this.status,
    required this.pricePiasters,
    required this.priceUnit,
    required this.gradeIds,
    required this.times,
    required this.bookingsEnabled,
    required this.periods,
    this.classification,
    this.requiresRegistration = true,
  });

  final String id;
  final String teacherId;
  final String teacherName;
  final String subjectId;
  final String subjectName;
  final String branchId;
  final String branchName;
  final String? groupLabel;

  /// `draft`, `published` (listed for students) or `unlisted` (archived).
  final String status;
  final int? pricePiasters;
  final String? priceUnit;
  final List<String> gradeIds;
  final List<WeeklyTime> times;
  final bool bookingsEnabled;
  final List<PeriodRow> periods;

  /// Whether a booking needs a confirmed annual registration at the center
  /// (group_booking_settings.requires_registration; true when not set).
  final bool requiresRegistration;

  /// Null for a class made before classification existed (migration 21): it
  /// must be classified before it can be listed again.
  final ClassClassification? classification;

  String get title =>
      '$subjectName · $teacherName${groupLabel == null ? '' : ' · $groupLabel'}';

  @override
  List<Object?> get props => [
    id,
    status,
    times,
    periods,
    bookingsEnabled,
    requiresRegistration,
    classification?.systemId,
    classification?.trackScope,
    classification?.trackIds.join(','),
    classification?.academicYearId,
  ];
}

final class BranchRow with ValueEquality {
  const BranchRow({
    required this.id,
    required this.name,
    required this.areaId,
    required this.address,
    required this.openingInformation,
    required this.status,
    this.latitude,
    this.longitude,
    this.addressVerifiedOn,
  });

  final String id;
  final String name;
  final String areaId;
  final String? address;
  final String? openingInformation;

  /// The branch's position on the map, when the center gave one.
  final double? latitude;
  final double? longitude;

  /// When Thanawia checked the address (cleared when it changes).
  final DateTime? addressVerifiedOn;

  /// `draft`, `published` (shown to students) or `unlisted` (archived).
  final String status;

  @override
  List<Object?> get props => [
    id,
    name,
    areaId,
    address,
    openingInformation,
    status,
    latitude,
    longitude,
    addressVerifiedOn,
  ];
}

/// Whether the center's real classes can take bookings, and why not
/// (center_booking_eligibility). Demo centers are never blocked by it.
final class BookingEligibility with ValueEquality {
  const BookingEligibility({
    required this.demo,
    required this.eligible,
    required this.reasons,
    this.agreementReference,
    this.agreementUntil,
    this.agreementStatus,
    this.agreementFrom,
  });

  final bool demo;
  final bool eligible;

  /// `center_not_verified`, `center_suspended`, `no_agreement_in_effect`,
  /// `real_bookings_not_open`.
  final List<String> reasons;
  final String? agreementReference;
  final DateTime? agreementUntil;

  /// `active`, `scheduled` (recorded, its first day has not come) or
  /// `expired`; null when no agreement is recorded.
  final String? agreementStatus;

  /// The agreement's first effective day.
  final DateTime? agreementFrom;

  @override
  List<Object?> get props => [
    demo,
    eligible,
    reasons,
    agreementReference,
    agreementUntil,
    agreementStatus,
    agreementFrom,
  ];
}

/// The words for one reason real bookings cannot open.
String eligibilityReasonText(String reason) => switch (reason) {
  'center_not_verified' =>
    'Thanawia has not verified your center yet. Verification happens after '
        'Thanawia checks your center\'s details with you.',
  'center_suspended' => 'Your center is suspended by Thanawia.',
  'no_agreement_in_effect' =>
    'There is no written agreement between your center and Thanawia in '
        'effect today. Thanawia records it after both sides sign.',
  'real_bookings_not_open' =>
    'Thanawia has not opened real bookings on the platform yet. Until then, '
        'students can see your classes but cannot book them.',
  _ => 'A condition for real bookings is not met yet.',
};

/// A lecture a center moved or canceled (newDate null), with the reason the
/// booked students see.
final class SessionChange with ValueEquality {
  const SessionChange({
    required this.periodId,
    required this.oldDate,
    required this.oldStart,
    required this.newDate,
    required this.newStart,
    required this.newEnd,
    required this.reason,
    required this.changedAt,
  });

  final String periodId;
  final DateTime oldDate;
  final String oldStart;
  final DateTime? newDate;
  final String? newStart;
  final String? newEnd;
  final String reason;
  final DateTime changedAt;

  @override
  List<Object?> get props => [periodId, oldDate, oldStart, newDate, changedAt];
}

final class CenterSetup with ValueEquality {
  const CenterSetup({
    required this.branches,
    required this.teachers,
    required this.subjects,
    required this.grades,
    required this.areas,
    required this.classes,
    required this.branchDetails,
    this.changes = const [],
    this.catalog,
    this.years = const [],
    this.policies = const [],
    this.eligibility,
  });

  /// Whether real bookings can open (null when it could not be read).
  final BookingEligibility? eligibility;

  final List<Option> branches;
  final List<Option> teachers;
  final List<Option> subjects;
  final List<Option> grades;
  final List<AreaChoice> areas;
  final List<ManagedClass> classes;

  /// Each branch with its address and status (for the Branches page).
  final List<BranchRow> branchDetails;

  /// Lectures moved or canceled, newest first.
  final List<SessionChange> changes;

  /// The education catalog the class form chooses from (class_catalog).
  final ClassCatalog? catalog;

  /// Academic years, oldest first.
  final List<AcademicYearRow> years;

  /// The center's annual registration policy of each year that has one.
  final List<RegistrationPolicyRow> policies;

  RegistrationPolicyRow? policyFor(String yearId) {
    for (final p in policies) {
      if (p.yearId == yearId) return p;
    }
    return null;
  }

  @override
  List<Object?> get props => [
    branches,
    teachers,
    classes,
    branchDetails,
    changes,
    years,
    policies,
    eligibility,
  ];
}

final class AcademicYearRow with ValueEquality {
  const AcademicYearRow({
    required this.id,
    required this.label,
    required this.startsOn,
    required this.endsOn,
    this.active = true,
  });

  final String id;
  final String label;
  final DateTime startsOn;
  final DateTime endsOn;

  /// False once Thanawia stops offering the year for new choices.
  final bool active;

  @override
  List<Object?> get props => [id, label, startsOn, endsOn, active];
}

/// A center's annual registration policy for one academic year
/// (registration_policies; set through center_set_registration_policy).
final class RegistrationPolicyRow with ValueEquality {
  const RegistrationPolicyRow({
    required this.yearId,
    required this.enabled,
    required this.opensOn,
    required this.closesOn,
    required this.feePiasters,
    required this.submissionLimit,
    required this.holdHours,
    required this.cancelNoticeHours,
  });

  final String yearId;

  /// Whether the center accepts applications at all for the year.
  final bool enabled;
  final DateTime opensOn;
  final DateTime closesOn;

  /// Paid at the center, outside the app; null = no fee.
  final int? feePiasters;
  final int submissionLimit;
  final int holdHours;
  final int cancelNoticeHours;

  /// Whether a student can send an application on [day].
  bool acceptsOn(DateTime day) =>
      enabled && !day.isBefore(opensOn) && !day.isAfter(closesOn);

  @override
  List<Object?> get props => [
    yearId,
    enabled,
    opensOn,
    closesOn,
    feePiasters,
    submissionLimit,
    holdHours,
    cancelNoticeHours,
  ];
}

/// What a change did: saved, or the server's reason in plain words.
final class ManageResult with ValueEquality {
  const ManageResult(this.ok, this.message, {this.id});

  final bool ok;
  final String message;
  final String? id;

  @override
  List<Object?> get props => [ok, message, id];
}

/// The English sentence for each answer of the center functions.
String manageMessage(Map<String, dynamic> answer) {
  final reason = answer['reason'] as String?;
  if (reason != null && _classificationReasons.contains(reason)) {
    return classificationMessage(reason);
  }
  return switch (reason) {
    null => 'Saved.',
    'not_found' => 'This is not available to your account at this center.',
    'invalid_branch' => 'Choose one of your center\'s branches.',
    'teacher_not_assigned' => 'This teacher is not assigned to your center.',
    'invalid_subject' => 'Choose a subject.',
    'invalid_grades' => 'Choose at least one grade.',
    'invalid_price' => 'Enter a valid price and unit.',
    'invalid_label' => 'The group name is too long (60 characters at most).',
    'invalid_status' => 'That status is not allowed.',
    'grades_missing' => 'Add the grades before listing the class.',
    'times_missing' => 'Add the weekly lecture times first.',
    'price_missing' => 'Add a price before listing the class.',
    'invalid_times' =>
      'Check the days and times: each lecture must end after it starts.',
    'times_overlap' => 'Two lecture times of this class overlap.',
    'teacher_busy' =>
      'The teacher already teaches at that time in another class '
          '(${answer['day']}, ${answer['start']}).',
    'agreement_required' =>
      'Bookings for this class cannot open yet: see "Real bookings" at the '
          'top of this page for what is missing.',
    'invalid_location' =>
      'Enter both the latitude and the longitude (for example 30.0444 and '
          '31.2357), or leave both empty.',
    'invalid_details' =>
      'Check the details: a valid business email, and a website starting with '
          'https://.',
    'invalid_dates' =>
      'Check the dates: the period must end on or after its first day, open '
          'before it starts, and not end in the past.',
    'invalid_quota' => 'Enter a seat quota between 0 and 1000.',
    'quota_below_used' =>
      'The quota cannot be lower than the seats already taken '
          '(${answer['used']}).',
    'no_sessions' => 'No weekly lecture falls between these dates.',
    'dates_fixed' =>
      'The first and last day cannot change once sessions exist; move single '
          'sessions instead.',
    // Booked terms (migrations 49 and 50): the same words in every dashboard.
    'branch_committed' ||
    'capacity_below_used' ||
    'classification_committed' ||
    'delivery_committed' ||
    'location_committed' ||
    'teacher_committed' ||
    'times_committed' ||
    'dates_committed' ||
    'price_committed' ||
    'terms_committed' ||
    'cancel_terms_committed' ||
    'center_suspended' => independenceMessage(reason),
    'reason_required' => 'Write a reason the students will see.',
    'session_past' => 'Past lectures cannot be changed.',
    'last_lecture' =>
      'This is the only lecture left in this period. Move it to another day '
          'instead.',
    'session_exists' => 'There is already a lecture at that date and time.',
    'branch_has_classes' =>
      'Archive or move the listed classes of this branch first.',
    'invalid_policy' => 'Check the registration policy values.',
    'invalid_teacher' =>
      'Choose a teacher listed on Thanawia. Demo centers take demo teachers '
          'only.',
    'already_assigned' =>
      'This teacher is already assigned or asked for at your center.',
    'not_pending' => 'This request was already answered.',
    'teacher_has_classes' =>
      "Archive this teacher's listed classes at your center first.",
    'invalid_email' => 'Enter a valid email address.',
    'too_many_invitations' =>
      'Your center has 20 open invitations. Revoke some or wait until they '
          'expire.',
    'invitation_required' => 'Staff join by invitation. Invite them instead.',
    'owner_grant' =>
      'Owners are changed only by Thanawia. Contact Thanawia for this.',
    'invalid_description' => 'The description is too long (1000 characters).',
    'invalid_photo' => 'Upload the photo again, then save.',
    final other => 'The server refused this change ($other).',
  };
}

const _classificationReasons = {
  'invalid_system',
  'invalid_year',
  'invalid_track_scope',
  'tracks_required',
  'tracks_not_applicable',
  'invalid_tracks',
  'tracks_missing_for_grade',
  'subject_not_in_tracks',
  'not_classified',
};

abstract interface class CenterManagementRepository {
  Future<Result<CenterSetup>> setup(String centerId);

  /// The history of a registration or booking of the center (Phase 7B).
  Future<Result<DashboardHistory>> history(String entity, String id);

  Future<ManageResult> saveClass({
    required String centerId,
    String? classId,
    required String teacherId,
    required String branchId,
    required String subjectId,
    String? groupLabel,
    int? pricePiasters,
    String? priceUnit,
    required List<String> gradeIds,
    required ClassClassification classification,
  });
  Future<ManageResult> setClassStatus(String classId, String status);
  Future<ManageResult> setTimes(String classId, List<WeeklyTime> times);
  Future<ManageResult> setBookingSettings(
    String classId, {
    required bool enabled,
    required bool requiresRegistration,
  });

  /// Saves the annual registration policy of a year (owners only).
  Future<ManageResult> savePolicy({
    required String centerId,
    required String yearId,
    required bool enabled,
    required DateTime opensOn,
    required DateTime closesOn,
    required int? feePiasters,
    required int submissionLimit,
    required int holdHours,
    required int cancelNoticeHours,
  });
  Future<ManageResult> savePeriod({
    required String classId,
    String? periodId,
    required String label,
    required String kind,
    required DateTime startsOn,
    required DateTime endsOn,
    required DateTime opensOn,
    required int pricePiasters,
    required int quota,
    required bool bookingsOpen,
  });
  Future<ManageResult> rescheduleSession({
    required String periodId,
    required DateTime oldDate,
    required String oldStart,
    DateTime? newDate,
    String? newStart,
    String? newEnd,
    required String reason,
  });
  Future<ManageResult> saveBranch({
    required String centerId,
    String? branchId,
    required String name,
    required String areaId,
    String? address,
    String? openingInformation,
    required String status,
  });

  /// Saves (or clears, with both null) a branch's position on the map. A
  /// change clears Thanawia's address check.
  Future<ManageResult> saveBranchLocation(
    String branchId, {
    required double? latitude,
    required double? longitude,
  });
}

/// The classification columns of an offerings row (null when unclassified).
ClassClassification? classificationFromRow(Map<String, dynamic> o) {
  final system = o['system_id'] as String?;
  final scope = TrackScope.fromKey(o['track_scope'] as String?);
  final year = o['academic_year_id'] as String?;
  if (system == null || scope == null || year == null) return null;
  return ClassClassification(
    systemId: system,
    trackScope: scope,
    trackIds: [
      for (final t in o['track_ids'] as List<dynamic>? ?? const []) '$t',
    ],
    academicYearId: year,
  );
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}'
    '-${d.day.toString().padLeft(2, '0')}';

String _hm(String time) => time.length >= 5 ? time.substring(0, 5) : time;

final class SupabaseCenterManagementRepository
    implements CenterManagementRepository {
  SupabaseCenterManagementRepository(this._client);

  final SupabaseClient _client;

  Future<ManageResult> _call(
    String fn,
    Map<String, dynamic> params, {
    String? idKey,
  }) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        fn,
        params: params,
      );
      final ok = answer['outcome'] != null;
      return ManageResult(
        ok,
        ok ? 'Saved.' : manageMessage(answer),
        id: idKey == null ? null : answer[idKey] as String?,
      );
    } on Object catch (e) {
      final failure = catalogFailure(e);
      return ManageResult(
        false,
        failure is OfflineFailure
            ? 'You\'re offline. Nothing was changed.'
            : 'Something went wrong. Nothing was changed.',
      );
    }
  }

  @override
  Future<Result<DashboardHistory>> history(String entity, String id) async {
    try {
      final answer = await _client.rpc<Map<String, dynamic>>(
        'center_lifecycle_history',
        params: {'p_entity': entity, 'p_id': id},
      );
      if (answer['outcome'] != 'history') return const Err(NotFoundFailure());
      return Ok(dashboardHistoryFromJson(answer));
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  @override
  Future<Result<CenterSetup>> setup(String centerId) async {
    try {
      final (
        branches,
        teachers,
        subjects,
        grades,
        areas,
        classes,
        catalog,
        years,
        policies,
      ) = await (
        _client
            .from('branches')
            .select()
            .eq('center_id', centerId)
            .order('sort_order', ascending: true),
        _client
            .from('teacher_center_affiliations')
            .select('teacher_id,teachers(name)')
            .eq('center_id', centerId)
            .eq('status', 'active'),
        _client
            .from('subjects')
            .select('id,name')
            .order('curriculum_order', ascending: true),
        _client
            .from('grades')
            .select('id,name')
            .order('level', ascending: true),
        _client
            .from('areas')
            .select('id,name,name_ar,governorate,governorate_ar,active')
            .order('sort_order', ascending: true),
        _client
            .from('offerings')
            .select(
              'id,teacher_id,branch_id,subject_id,group_label,status,'
              'price_piasters,price_unit,system_id,track_scope,track_ids,'
              'academic_year_id,teachers(name),subjects(name),'
              'branches!inner(name,center_id),offering_grades(grade_id),'
              'schedule_slots(day,start_time,end_time),'
              'group_booking_settings(bookings_enabled,requires_registration),'
              'booking_periods(id,label,kind,starts_on,ends_on,opens_on,'
              'price_piasters,quota,bookings_open,'
              'period_sessions(session_date,start_time,end_time))',
            )
            .eq('branches.center_id', centerId)
            .order('created_at', ascending: true),
        _client.rpc<Map<String, dynamic>>('class_catalog'),
        _client
            .from('academic_years')
            .select('id,label,starts_on,ends_on,active')
            .order('starts_on', ascending: true),
        _client
            .from('registration_policies')
            .select(
              'academic_year_id,enabled,opens_on,closes_on,fee_piasters,'
              'submission_limit,hold_hours,cancel_notice_hours',
            )
            .eq('center_id', centerId),
      ).wait;
      final periodIds = [
        for (final o in classes)
          for (final p in o['booking_periods'] as List<dynamic>)
            (p as Map<String, dynamic>)['id'] as String,
      ];
      final changes = periodIds.isEmpty
          ? const <Map<String, dynamic>>[]
          : await _client
                .from('session_changes')
                .select(
                  'period_id,old_date,old_start,new_date,new_start,new_end,'
                  'reason,changed_at',
                )
                .inFilter('period_id', periodIds)
                .order('changed_at', ascending: false)
                .limit(200);
      final eligibility = await _eligibility(centerId);
      Option opt(Map<String, dynamic> r) =>
          Option(r['id'] as String, r['name'] as String);
      const days = [
        'saturday',
        'sunday',
        'monday',
        'tuesday',
        'wednesday',
        'thursday',
        'friday',
      ];
      return Ok(
        CenterSetup(
          eligibility: eligibility,
          branches: [for (final b in branches) opt(b)],
          branchDetails: [
            for (final b in branches)
              BranchRow(
                id: b['id'] as String,
                name: b['name'] as String,
                areaId: b['area_id'] as String,
                address: b['address'] as String?,
                openingInformation: b['opening_information'] as String?,
                status: b['status'] as String,
                latitude: (b['latitude'] as num?)?.toDouble(),
                longitude: (b['longitude'] as num?)?.toDouble(),
                addressVerifiedOn: b['address_verified_on'] == null
                    ? null
                    : DateTime.parse(b['address_verified_on'] as String),
              ),
          ],
          changes: [
            for (final c in changes)
              SessionChange(
                periodId: c['period_id'] as String,
                oldDate: DateTime.parse(c['old_date'] as String),
                oldStart: _hm(c['old_start'] as String),
                newDate: c['new_date'] == null
                    ? null
                    : DateTime.parse(c['new_date'] as String),
                newStart: c['new_start'] == null
                    ? null
                    : _hm(c['new_start'] as String),
                newEnd: c['new_end'] == null
                    ? null
                    : _hm(c['new_end'] as String),
                reason: c['reason'] as String? ?? '',
                changedAt: DateTime.parse(c['changed_at'] as String),
              ),
          ],
          teachers: [
            for (final t in teachers)
              Option(
                t['teacher_id'] as String,
                (t['teachers'] as Map<String, dynamic>?)?['name'] as String? ??
                    'Teacher',
              ),
          ]..sort((a, b) => a.name.compareTo(b.name)),
          subjects: [for (final s in subjects) opt(s)],
          grades: [for (final g in grades) opt(g)],
          areas: [
            for (final a in areas)
              AreaChoice(
                id: a['id'] as String,
                name: a['name'] as String,
                nameAr: a['name_ar'] as String?,
                governorate: a['governorate'] as String,
                governorateAr: a['governorate_ar'] as String?,
                active: a['active'] as bool? ?? true,
              ),
          ],
          catalog: ClassCatalog.fromJson(catalog),
          years: [
            for (final y in years)
              AcademicYearRow(
                id: y['id'] as String,
                label: y['label'] as String,
                startsOn: DateTime.parse(y['starts_on'] as String),
                endsOn: DateTime.parse(y['ends_on'] as String),
                active: y['active'] as bool? ?? true,
              ),
          ],
          policies: [
            for (final p in policies)
              RegistrationPolicyRow(
                yearId: p['academic_year_id'] as String,
                enabled: p['enabled'] as bool,
                opensOn: DateTime.parse(p['opens_on'] as String),
                closesOn: DateTime.parse(p['closes_on'] as String),
                feePiasters: p['fee_piasters'] as int?,
                submissionLimit: p['submission_limit'] as int,
                holdHours: p['hold_hours'] as int,
                cancelNoticeHours: p['cancel_notice_hours'] as int,
              ),
          ],
          classes: [
            for (final o in classes)
              ManagedClass(
                id: o['id'] as String,
                teacherId: o['teacher_id'] as String,
                teacherName:
                    (o['teachers'] as Map<String, dynamic>?)?['name']
                        as String? ??
                    '',
                subjectId: o['subject_id'] as String,
                subjectName:
                    (o['subjects'] as Map<String, dynamic>?)?['name']
                        as String? ??
                    '',
                branchId: o['branch_id'] as String,
                branchName:
                    (o['branches'] as Map<String, dynamic>)['name'] as String,
                groupLabel: o['group_label'] as String?,
                status: o['status'] as String,
                pricePiasters: o['price_piasters'] as int?,
                priceUnit: o['price_unit'] as String?,
                gradeIds: [
                  for (final g in o['offering_grades'] as List<dynamic>)
                    (g as Map<String, dynamic>)['grade_id'] as String,
                ],
                times:
                    [
                      for (final s in o['schedule_slots'] as List<dynamic>)
                        WeeklyTime(
                          (s as Map<String, dynamic>)['day'] as String,
                          _hm(s['start_time'] as String),
                          _hm(s['end_time'] as String),
                        ),
                    ]..sort((a, b) {
                      final d = days
                          .indexOf(a.day)
                          .compareTo(days.indexOf(b.day));
                      return d != 0 ? d : a.start.compareTo(b.start);
                    }),
                bookingsEnabled:
                    ((o['group_booking_settings']
                            as Map<String, dynamic>?)?['bookings_enabled']
                        as bool?) ??
                    false,
                requiresRegistration:
                    ((o['group_booking_settings']
                            as Map<String, dynamic>?)?['requires_registration']
                        as bool?) ??
                    true,
                periods: [
                  for (final p in o['booking_periods'] as List<dynamic>)
                    _period(p as Map<String, dynamic>),
                ]..sort((a, b) => a.startsOn.compareTo(b.startsOn)),
                classification: classificationFromRow(o),
              ),
          ],
        ),
      );
    } on Object catch (e) {
      return Err(catalogFailure(e));
    }
  }

  PeriodRow _period(Map<String, dynamic> p) => PeriodRow(
    id: p['id'] as String,
    label: p['label'] as String,
    kind: p['kind'] as String,
    startsOn: DateTime.parse(p['starts_on'] as String),
    endsOn: DateTime.parse(p['ends_on'] as String),
    opensOn: DateTime.parse(p['opens_on'] as String),
    pricePiasters: p['price_piasters'] as int,
    quota: p['quota'] as int,
    bookingsOpen: p['bookings_open'] as bool,
    sessions:
        [
          for (final s in p['period_sessions'] as List<dynamic>)
            (
              DateTime.parse(
                (s as Map<String, dynamic>)['session_date'] as String,
              ),
              _hm(s['start_time'] as String),
              _hm(s['end_time'] as String),
            ),
        ]..sort((a, b) {
          final d = a.$1.compareTo(b.$1);
          return d != 0 ? d : a.$2.compareTo(b.$2);
        }),
  );

  @override
  Future<ManageResult> saveClass({
    required String centerId,
    String? classId,
    required String teacherId,
    required String branchId,
    required String subjectId,
    String? groupLabel,
    int? pricePiasters,
    String? priceUnit,
    required List<String> gradeIds,
    required ClassClassification classification,
  }) => _call('center_save_class', {
    'p_center_id': centerId,
    'p_offering_id': classId,
    'p_teacher_id': teacherId,
    'p_branch_id': branchId,
    'p_subject_id': subjectId,
    'p_group_label': groupLabel,
    'p_price_piasters': pricePiasters,
    'p_price_unit': priceUnit,
    'p_grade_ids': gradeIds,
    'p_system_id': classification.systemId,
    'p_track_scope': classification.trackScope.key,
    'p_track_ids': classification.trackIds,
    'p_academic_year_id': classification.academicYearId,
  }, idKey: 'offering_id');

  @override
  Future<ManageResult> setClassStatus(String classId, String status) => _call(
    'center_set_offering_status',
    {'p_offering_id': classId, 'p_status': status},
  );

  @override
  Future<ManageResult> setTimes(String classId, List<WeeklyTime> times) =>
      _call('center_set_slots', {
        'p_offering_id': classId,
        'p_slots': [for (final t in times) t.toJson()],
      });

  @override
  Future<ManageResult> setBookingSettings(
    String classId, {
    required bool enabled,
    required bool requiresRegistration,
  }) => _call('center_set_booking_settings', {
    'p_offering_id': classId,
    'p_enabled': enabled,
    // The class's own setting, never a fixed value (Phase 7C: the dashboard
    // used to send true and silently overwrite it).
    'p_requires_registration': requiresRegistration,
  });

  @override
  Future<ManageResult> savePolicy({
    required String centerId,
    required String yearId,
    required bool enabled,
    required DateTime opensOn,
    required DateTime closesOn,
    required int? feePiasters,
    required int submissionLimit,
    required int holdHours,
    required int cancelNoticeHours,
  }) => _call('center_set_registration_policy', {
    'p_center_id': centerId,
    'p_academic_year_id': yearId,
    'p_enabled': enabled,
    'p_opens_on': _date(opensOn),
    'p_closes_on': _date(closesOn),
    'p_fee_piasters': feePiasters,
    'p_submission_limit': submissionLimit,
    'p_hold_hours': holdHours,
    'p_cancel_notice_hours': cancelNoticeHours,
  });

  @override
  Future<ManageResult> savePeriod({
    required String classId,
    String? periodId,
    required String label,
    required String kind,
    required DateTime startsOn,
    required DateTime endsOn,
    required DateTime opensOn,
    required int pricePiasters,
    required int quota,
    required bool bookingsOpen,
  }) => _call('center_save_period', {
    'p_offering_id': classId,
    'p_period_id': periodId,
    'p_kind': kind,
    'p_label': label,
    'p_starts_on': _date(startsOn),
    'p_ends_on': _date(endsOn),
    'p_opens_on': _date(opensOn),
    'p_price_piasters': pricePiasters,
    'p_quota': quota,
    'p_bookings_open': bookingsOpen,
  }, idKey: 'period_id');

  @override
  Future<ManageResult> rescheduleSession({
    required String periodId,
    required DateTime oldDate,
    required String oldStart,
    DateTime? newDate,
    String? newStart,
    String? newEnd,
    required String reason,
  }) => _call('center_reschedule_session', {
    'p_period_id': periodId,
    'p_old_date': _date(oldDate),
    'p_old_start': oldStart,
    'p_new_date': newDate == null ? null : _date(newDate),
    'p_new_start': newStart,
    'p_new_end': newEnd,
    'p_reason': reason,
  });

  @override
  Future<ManageResult> saveBranch({
    required String centerId,
    String? branchId,
    required String name,
    required String areaId,
    String? address,
    String? openingInformation,
    required String status,
  }) => _call('center_save_branch', {
    'p_center_id': centerId,
    'p_branch_id': branchId,
    'p_name': name,
    'p_area_id': areaId,
    'p_address': address,
    'p_opening_information': openingInformation,
    'p_status': status,
  }, idKey: 'branch_id');

  @override
  Future<ManageResult> saveBranchLocation(
    String branchId, {
    required double? latitude,
    required double? longitude,
  }) => _call('center_save_branch_location', {
    'p_branch_id': branchId,
    'p_latitude': latitude,
    'p_longitude': longitude,
  });

  /// Read on its own: a problem here never hides the rest of the setup.
  Future<BookingEligibility?> _eligibility(String centerId) async {
    try {
      final a = await _client.rpc<Map<String, dynamic>>(
        'center_booking_eligibility',
        params: {'p_center_id': centerId},
      );
      if (a['outcome'] != 'eligibility') return null;
      final agreement = a['agreement'] as Map<String, dynamic>?;
      final until = agreement?['effective_until'] as String?;
      return BookingEligibility(
        demo: a['demo'] as bool? ?? false,
        eligible: a['eligible'] as bool? ?? false,
        reasons: [for (final r in a['reasons'] as List<dynamic>? ?? []) '$r'],
        agreementReference: agreement?['reference'] as String?,
        agreementUntil: until == null ? null : DateTime.parse(until),
        agreementStatus: agreement?['status'] as String?,
        agreementFrom: agreement?['effective_from'] == null
            ? null
            : DateTime.parse(agreement!['effective_from'] as String),
      );
    } on Object {
      return null;
    }
  }
}

final centerManagementRepositoryProvider = Provider<CenterManagementRepository>(
  (ref) => throw UnimplementedError(
    'centerManagementRepositoryProvider must be overridden in main.dart or in '
    'the test.',
  ),
);
