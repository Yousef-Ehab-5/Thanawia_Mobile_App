import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestClient, PostgrestException;

import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/notification_rules.dart';
import 'package:thanawia/data/listings/supabase_listings_repository.dart'
    show catalogFailure;
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';

/// Rows from the registration and booking tables, and the app's models built
/// from them (`supabase/migrations/…_registration_booking.sql` and
/// `…_registration_workflow.sql`).
///
/// Every read goes through row level security: a student reads their own
/// registrations and bookings, everyone reads the periods of listed groups. The
/// student's lists are ALSO filtered by the student's own id, so an account that
/// is also a center operator never sees the center's records as its own.
final class StudentRecords {
  StudentRecords({
    required this.rest,
    required this.clock,
    required this.studentId,
  });

  final PostgrestClient rest;
  final Clock clock;

  /// The signed-in student's id, or `null` when nobody is signed in.
  final String? Function() studentId;

  static const String _periodColumns =
      'id,offering_id,kind,label,starts_on,ends_on,opens_on,price_piasters,'
      'pricing_model,session_price_piasters,'
      'quota,quota_confirmed_on,join_deadline,bookings_open,is_demo,'
      'period_sessions(session_date,start_time,end_time)';

  /// Runs [read] and turns anything it throws into a [Failure].
  static Future<Result<T>> guard<T>(Future<T> Function() read) async {
    try {
      return Ok(await read());
    } on RecordNotFound {
      return const Err(NotFoundFailure());
    } on Object catch (error) {
      return Err(catalogFailure(error));
    }
  }

  String requireStudent() {
    final id = studentId();
    if (id == null) throw StateError('not signed in');
    return id;
  }

  // ---------------------------------------------------------------- reads

  final Map<String, Future<Object?>> _inFlight = {};

  /// Identical reads that overlap share one request and its answer (a center
  /// page asks for the same bookings, policy and registrations once per class
  /// card: measured 30 requests for one page against the hosted project).
  /// Nothing is kept after the answer arrives, so no read is staler than one
  /// request; [key] includes the student, so two accounts never share.
  Future<T> _shared<T>(String key, Future<T> Function() read) {
    final running = _inFlight[key];
    if (running != null) return running.then((value) => value as T);
    final started = read();
    _inFlight[key] = started;
    started.whenComplete(() => _inFlight.remove(key)).ignore();
    return started;
  }

  Future<List<Registration>> myRegistrations({String? centerId}) {
    final student = requireStudent();
    return _shared('registrations:$student:${centerId ?? '*'}', () async {
      var query = rest
          .from('registrations')
          .select('*,registration_versions(version,form,saved_at)')
          .eq('student_id', student);
      if (centerId != null) query = query.eq('center_id', centerId);
      final rows = await query.order('submitted_at', ascending: true);
      return [for (final r in rows) registrationFromRow(r)];
    });
  }

  Future<Registration> registration(String id) async {
    final rows = await rest
        .from('registrations')
        .select('*,registration_versions(version,form,saved_at)')
        .eq('id', id)
        .eq('student_id', requireStudent());
    if (rows.isEmpty) throw const RecordNotFound();
    return registrationFromRow(rows.single);
  }

  /// The policies of [centerIds], with their academic years.
  Future<List<RegistrationPolicy>> policies(Iterable<String> centerIds) async {
    final ids = centerIds.toSet().toList()..sort();
    if (ids.isEmpty) return const [];
    return _shared('policies:${ids.join(',')}', () async {
      final rows = await rest
          .from('registration_policies')
          .select('*,academic_years(id,label,starts_on,ends_on)')
          .inFilter('center_id', ids);
      return [for (final r in rows) policyFromRow(r)];
    });
  }

  /// The policy of [centerId] whose academic year contains today, if any.
  Future<RegistrationPolicy?> currentPolicy(String centerId) async {
    final today = clock.today();
    for (final p in await policies([centerId])) {
      if (!today.isBefore(p.year.startsOn) && !today.isAfter(p.year.endsOn)) {
        return p;
      }
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> myRetryRequests(String centerId) => rest
      .from('retry_requests')
      .select()
      .eq('student_id', requireStudent())
      .eq('center_id', centerId);

  /// The student's bookings with their periods and each period's group and
  /// center.
  Future<List<BookingRow>> myBookingRows() {
    final student = requireStudent();
    return _shared('bookings:$student', () async {
      final rows = await rest
          .from('bookings')
          .select(
            '*,booking_periods($_periodColumns,'
            'offerings(id,branch_id,branches(center_id)))',
          )
          .eq('student_id', student)
          .order('requested_at', ascending: true);
      return [for (final r in rows) BookingRow.from(r)];
    });
  }

  Future<List<BookingPeriod>> periodsOf(String offeringId) async {
    final rows = await rest
        .from('booking_periods')
        .select(_periodColumns)
        .eq('offering_id', offeringId)
        .order('starts_on', ascending: true);
    return [for (final r in rows) periodFromRow(r)];
  }

  /// Seats of every period of a group: period id → availability.
  Future<Map<String, SeatAvailability>> availability(
    String offeringId,
    Map<String, BookingPeriod> periods,
  ) async {
    final rows = await rest.rpc<List<dynamic>>(
      'group_availability',
      params: {'p_offering_id': offeringId},
    );
    return {
      for (final r in rows.cast<Map<String, dynamic>>())
        r['period_id'] as String: availabilityFromCode(
          r['code'] as String,
          r['seats_left'] as int?,
          periods[r['period_id']],
        ),
    };
  }

  /// Calls a database function that answers with a JSON object.
  Future<Map<String, Object?>> call(
    String function,
    Map<String, Object?> params,
  ) async {
    final answer = await rest.rpc<dynamic>(function, params: params);
    if (answer is Map) return answer.cast<String, Object?>();
    throw FormatException('$function answered $answer');
  }

  // ---------------------------------------------------------------- details

  /// The student's bookings as the screens show them: view, cancellation
  /// deadline, registration state.
  /// Lectures moved or canceled in the periods the student booked (RLS
  /// returns only those), newest first.
  Future<List<LectureChange>> myLectureChanges() async {
    requireStudent();
    final List<Map<String, dynamic>> rows;
    try {
      rows = await rest
          .from('session_changes')
          .select(
            'period_id,old_date,old_start,new_date,new_start,reason,changed_at',
          )
          .order('changed_at', ascending: false)
          .limit(100);
    } on PostgrestException catch (e) {
      // A database without migration 9 has no lecture changes to show; the
      // rest of the feed still works.
      if (e.code == 'PGRST205' || e.code == '42P01') return const [];
      rethrow;
    }
    return [
      for (final r in rows)
        LectureChange(
          periodId: PeriodId(r['period_id'] as String),
          fromDate: _date(r['old_date']),
          fromStart: _time(r['old_start'] as String),
          toDate: r['new_date'] == null ? null : _date(r['new_date']),
          toStart: r['new_start'] == null
              ? null
              : _time(r['new_start'] as String),
          reason: r['reason'] as String? ?? '',
          changedAt: _instant(r['changed_at']),
        ),
    ];
  }

  /// The waiting requests on hold while Thanawia reviews (migration 50).
  Future<Set<String>> requestsUnderReview() async {
    try {
      final ids = await rest.rpc<List<dynamic>>('my_requests_under_review');
      return {for (final id in ids) '$id'};
    } on PostgrestException catch (e) {
      // A database without migration 50 holds none.
      if (e.code == 'PGRST202') return const {};
      rethrow;
    }
  }

  Future<List<BookingDetails>> myBookingDetails() async {
    final rows = await myBookingRows();
    final centers = {for (final r in rows) ?r.centerId};
    final policies = await this.policies(centers);
    final registrations = await myRegistrations();
    final now = clock.now();
    final onHold = rows.any((r) => r.booking.status == BookingStatus.pending)
        ? await requestsUnderReview()
        : const <String>{};
    return [
      for (final r in rows)
        bookingDetails(
          r.booking,
          r.period,
          underReview: onHold.contains(r.booking.id.value),
          centerId: r.centerId,
          promisedFirstStart: r.promisedFirstStart,
          policies: policies,
          registrations: registrations,
          now: now,
        ),
    ];
  }

  static BookingDetails bookingDetails(
    Booking booking,
    BookingPeriod period, {
    required String? centerId,
    required List<RegistrationPolicy> policies,
    required List<Registration> registrations,
    required DateTime now,
    DateTime? promisedFirstStart,
    bool underReview = false,
  }) {
    final policy = _policyFor(policies, centerId, period.startsOn);
    final registration = centerId == null
        ? null
        : _registrationFor(registrations, centerId, policy?.year.id);
    final view = bookingView(booking, period, now);
    return BookingDetails(
      booking: booking,
      period: period,
      view: view,
      cancelDeadline: cancellationDeadline(
        period,
        policy?.cancelNoticeHours ?? RegistrationPolicy.minCancelNoticeHours,
        promisedFirstStart: promisedFirstStart,
      ),
      registrationStatus: registration?.status,
      underReview: underReview && view == BookingView.awaiting,
      awaitingRegistration:
          view == BookingView.awaiting &&
          registration != null &&
          registration.status != RegistrationStatus.confirmed,
    );
  }

  static RegistrationPolicy? _policyFor(
    List<RegistrationPolicy> policies,
    String? centerId,
    CalendarDate day,
  ) {
    for (final p in policies) {
      if (p.centerId.value == centerId &&
          !day.isBefore(p.year.startsOn) &&
          !day.isAfter(p.year.endsOn)) {
        return p;
      }
    }
    return null;
  }

  static Registration? _registrationFor(
    List<Registration> registrations,
    String centerId,
    AcademicYearId? yearId,
  ) {
    Registration? best;
    for (final r in registrations.reversed) {
      if (r.centerId.value != centerId) continue;
      if (yearId != null && r.yearId != yearId) continue;
      if (r.isActive) return r;
      best ??= r;
    }
    return best;
  }
}

/// A record the student may not see, or that does not exist (the same answer).
final class RecordNotFound implements Exception {
  const RecordNotFound();
}

final class BookingRow {
  BookingRow(
    this.booking,
    this.period,
    this.centerId, {
    this.promisedFirstStart,
  });

  factory BookingRow.from(Map<String, dynamic> row) {
    final periodRow = row['booking_periods'] as Map<String, dynamic>;
    final offering = periodRow['offerings'] as Map<String, dynamic>?;
    final branch = offering?['branches'] as Map<String, dynamic>?;
    final period = periodFromRow(periodRow);
    return BookingRow(
      bookingFromRow(row, period.groupId),
      period,
      branch?['center_id'] as String?,
      promisedFirstStart: _instantOrNull(row['promised_first_start']),
    );
  }

  final Booking booking;
  final BookingPeriod period;
  final String? centerId;

  /// The first lecture as it stood when the seat was requested (migration 50);
  /// `null` on older bookings.
  final DateTime? promisedFirstStart;
}

// ---------------------------------------------------------------------------
// Row mapping (top level, so tests can use it without a server)

/// The form as the database stores it.
Map<String, Object?> formToJson(RegistrationForm form) => {
  'student_name': form.studentName,
  'grade_id': form.gradeId.value,
  'system_id': switch (form.systemChoice) {
    DecidedSystem(:final id) => id.value,
    UndecidedSystem() => null,
  },
  'track_id': form.trackId?.value,
  'area_id': form.areaId.value,
  'guardian_name': form.guardianName,
  'guardian_phone': form.guardianPhone,
  'student_phone': form.studentPhone,
  'school': form.school,
  'note': form.note,
};

RegistrationForm formFromJson(Map<String, dynamic> json) {
  String? text(String key) {
    final v = json[key];
    return v is String && v.trim().isNotEmpty ? v : null;
  }

  final system = text('system_id');
  final track = text('track_id');
  return RegistrationForm(
    studentName: text('student_name') ?? '',
    gradeId: GradeId(text('grade_id') ?? ''),
    systemChoice: system == null
        ? const UndecidedSystem()
        : DecidedSystem(EducationSystemId(system)),
    trackId: track == null ? null : AcademicTrackId(track),
    areaId: AreaId(text('area_id') ?? ''),
    guardianName: text('guardian_name') ?? '',
    guardianPhone: text('guardian_phone') ?? '',
    studentPhone: text('student_phone'),
    school: text('school'),
    note: text('note'),
  );
}

Registration registrationFromRow(Map<String, dynamic> row) {
  final versionRows =
      (row['registration_versions'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .toList()
        ..sort((a, b) => (a['version'] as int).compareTo(b['version'] as int));
  final versions = [
    for (final v in versionRows)
      RegistrationVersion(
        number: v['version'] as int,
        form: formFromJson(v['form'] as Map<String, dynamic>),
        savedAt: _instant(v['saved_at']),
      ),
  ];
  if (versions.isEmpty) {
    // A registration from before versions were kept: its form is version 1.
    versions.add(
      RegistrationVersion(
        number: row['version'] as int? ?? 1,
        form: formFromJson(row['form'] as Map<String, dynamic>),
        savedAt: _instant(row['submitted_at']),
      ),
    );
  }
  final fee = row['fee_piasters'] as int?;
  final previous = row['previous_id'] as String?;
  return Registration(
    id: RegistrationId(row['id'] as String),
    studentId: StudentId(row['student_id'] as String),
    centerId: CenterId(row['center_id'] as String),
    yearId: AcademicYearId(row['academic_year_id'] as String),
    status: RegistrationStatus.values.byName(row['status'] as String),
    versions: versions,
    submittedAt: _instant(row['submitted_at']),
    consent: ConsentRecord(
      textVersion: row['consent_text_version'] as String? ?? 'unspecified',
      givenAt: _instant(row['consent_at']),
    ),
    feeStatus: switch (row['fee_status']) {
      'due' => FeeStatus.due,
      'received' => FeeStatus.received,
      _ => FeeStatus.notApplicable,
    },
    feeAmount: fee == null ? null : Money.piasters(fee),
    decidedAt: _instantOrNull(row['decided_at']),
    decidedVersion: row['decided_version'] as int?,
    decisionReason: row['reason'] as String?,
    correctionMessage: row['correction_message'] as String?,
    endedBy: switch (row['ended_by']) {
      'student' => EndedBy.student,
      'center' => EndedBy.center,
      'system' => EndedBy.system,
      _ => null,
    },
    previousId: previous == null ? null : RegistrationId(previous),
    isDemo: row['is_demo'] as bool? ?? false,
  );
}

RegistrationPolicy policyFromRow(Map<String, dynamic> row) {
  final year = row['academic_years'] as Map<String, dynamic>;
  final fee = row['fee_piasters'] as int?;
  return RegistrationPolicy(
    centerId: CenterId(row['center_id'] as String),
    year: AcademicYear(
      id: AcademicYearId(year['id'] as String),
      label: year['label'] as String,
      startsOn: _date(year['starts_on']),
      endsOn: _date(year['ends_on']),
    ),
    enabled: row['enabled'] as bool,
    opensOn: _date(row['opens_on']),
    closesOn: _date(row['closes_on']),
    fee: fee == null ? null : Money.piasters(fee),
    submissionLimit: row['submission_limit'] as int,
    holdHours: row['hold_hours'] as int,
    cancelNoticeHours: row['cancel_notice_hours'] as int,
    isDemo: row['is_demo'] as bool? ?? false,
  );
}

BookingPeriod periodFromRow(Map<String, dynamic> row) => BookingPeriod(
  id: PeriodId(row['id'] as String),
  groupId: OfferingId(row['offering_id'] as String),
  kind: PeriodKind.values.byName(row['kind'] as String),
  label: row['label'] as String,
  startsOn: _date(row['starts_on']),
  endsOn: _date(row['ends_on']),
  opensOn: _date(row['opens_on']),
  sessions: [
    for (final s
        in (row['period_sessions'] as List? ?? const [])
            .cast<Map<String, dynamic>>())
      PeriodSession(
        date: _date(s['session_date']),
        start: _time(s['start_time'] as String),
        end: _time(s['end_time'] as String),
      ),
  ],
  price: Money.piasters(row['price_piasters'] as int),
  pricingModel: row['pricing_model'] == 'calculated'
      ? PricingModel.calculated
      : PricingModel.fixed,
  sessionPrice: row['session_price_piasters'] == null
      ? null
      : Money.piasters(row['session_price_piasters'] as int),
  quota: row['quota'] as int,
  quotaConfirmedOn: row['quota_confirmed_on'] == null
      ? null
      : _date(row['quota_confirmed_on']),
  joinDeadline: _instantOrNull(row['join_deadline']),
  bookingsOpen: row['bookings_open'] as bool? ?? true,
  isDemo: row['is_demo'] as bool? ?? false,
);

Booking bookingFromRow(Map<String, dynamic> row, OfferingId groupId) => Booking(
  id: BookingId(row['id'] as String),
  studentId: StudentId(row['student_id'] as String),
  groupId: groupId,
  periodId: PeriodId(row['period_id'] as String),
  status: BookingStatus.values.byName(row['status'] as String),
  requestedAt: _instant(row['requested_at']),
  holdEndsAt: _instant(row['hold_ends_at']),
  idempotencyKey: row['idempotency_key'] as String,
  agreedPrice: row['agreed_price_piasters'] == null
      ? null
      : Money.piasters(row['agreed_price_piasters'] as int),
  agreedSessionCount: row['agreed_session_count'] as int?,
  decidedAt: _instantOrNull(row['decided_at']),
  reason: row['reason'] as String?,
  endedBy: switch (row['ended_by']) {
    'student' => EndedBy.student,
    'center' => EndedBy.center,
    'system' => EndedBy.system,
    _ => null,
  },
  expiredHold: row['expired_hold'] as bool? ?? false,
  isDemo: row['is_demo'] as bool? ?? false,
);

SeatAvailability availabilityFromCode(
  String code,
  int? seatsLeft,
  BookingPeriod? period,
) => switch (code) {
  'available' => SeatsAvailable(seatsLeft ?? 0),
  'no_seats' => const NoSeatsLeft(),
  'availability_not_confirmed' => const AvailabilityNotConfirmed(),
  'not_open_yet' => NotOpenYet(period?.opensOn ?? CalendarDate(2100, 1, 1)),
  'joining_closed' => const BookingClosed(ClosedReason.joiningClosed),
  'ended' => const BookingClosed(ClosedReason.ended),
  'closed_by_center' => const BookingClosed(ClosedReason.closedByCenter),
  _ => const BookingNotEnabled(),
};

DateTime _instant(Object? value) => DateTime.parse(value! as String).toUtc();

DateTime? _instantOrNull(Object? value) =>
    value == null ? null : _instant(value);

CalendarDate _date(Object? value) {
  final parts = (value! as String).substring(0, 10).split('-');
  return CalendarDate(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

ClockTime _time(String value) {
  final parts = value.split(':');
  return ClockTime(int.parse(parts[0]), int.parse(parts[1]));
}
