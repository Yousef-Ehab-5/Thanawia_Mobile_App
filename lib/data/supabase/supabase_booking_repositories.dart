import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestClient, PostgrestException;
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/booking_server_codes.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/notification_rules.dart';
import 'package:thanawia/data/booking/notifications_repository.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/registration/registration_rules.dart';
import 'package:thanawia/data/supabase/supabase_student_records.dart';

// The student's registration, booking, Schedule and notifications on the real
// backend. Every change is a database function that checks the rules and who
// calls it (`supabase/migrations/…_registration_*.sql`); the app only reads its
// own rows back. The pure rules of `booking_rules.dart` turn rows into what the
// screens show, the same rules the demo simulation uses.

// ---------------------------------------------------------------------------
// Registration

final class SupabaseRegistrationRepository implements RegistrationRepository {
  SupabaseRegistrationRepository(
    this._records, {
    StudyCatalog Function()? catalog,
  }) : _catalogNow = catalog ?? (() => bundledStudyCatalog);

  final StudentRecords _records;

  /// The catalog in use now: the areas and grades are the database's.
  final StudyCatalog Function() _catalogNow;

  StudyCatalog get _catalog => _catalogNow();

  @override
  Future<Result<RegistrationOverview>> overview(CenterId centerId) =>
      StudentRecords.guard(() async {
        final policy = await _records.currentPolicy(centerId.value);
        if (policy == null) throw const RecordNotFound();
        final regs = [
          for (final r in await _records.myRegistrations(
            centerId: centerId.value,
          ))
            if (r.yearId == policy.year.id) r,
        ];
        final retries = [
          for (final q in await _records.myRetryRequests(centerId.value))
            if (q['academic_year_id'] == policy.year.id.value) q,
        ];
        final pending = retries.where((q) => q['status'] == 'pending');
        return RegistrationOverview(
          policy: policy,
          active: regs.where((r) => r.isActive).lastOrNull,
          latest: regs.lastOrNull,
          allowance: SubmissionAllowance(
            used: regs.length,
            limit: policy.submissionLimit,
            granted: retries.where((q) => q['status'] == 'granted').length,
          ),
          retryRequest: pending.isEmpty ? null : _retry(pending.first),
        );
      });

  @override
  Future<Result<List<Registration>>> mine() =>
      StudentRecords.guard(_records.myRegistrations);

  @override
  Future<Result<Registration>> get(RegistrationId id) =>
      StudentRecords.guard(() => _records.registration(id.value));

  @override
  Future<Result<RegistrationOutcome>> submit(
    RegistrationSubmission submission,
  ) async {
    final issues = validateRegistrationForm(submission.form, _catalog);
    if (issues.isNotEmpty) {
      return Ok(
        RegistrationRefused(RegistrationRefusal.invalidForm, issues: issues),
      );
    }
    return _outcome(
      () => _records.call('submit_registration', {
        'p_center_id': submission.centerId.value,
        'p_form': formToJson(cleanedForm(submission.form)),
        'p_consent_text_version': submission.consent.textVersion,
        'p_idempotency_key': submission.idempotencyKey,
        'p_previous_id': submission.previousId?.value,
      }),
    );
  }

  @override
  Future<Result<RegistrationOutcome>> edit(
    RegistrationId id,
    RegistrationForm form,
  ) => _edit(id, form, resubmit: false);

  @override
  Future<Result<RegistrationOutcome>> resubmitForReview(
    RegistrationId id,
    RegistrationForm form,
  ) => _edit(id, form, resubmit: true);

  Future<Result<RegistrationOutcome>> _edit(
    RegistrationId id,
    RegistrationForm form, {
    required bool resubmit,
  }) async {
    final issues = validateRegistrationForm(form, _catalog);
    if (issues.isNotEmpty) {
      return Ok(
        RegistrationRefused(RegistrationRefusal.invalidForm, issues: issues),
      );
    }
    return _outcome(
      () => _records.call('edit_registration', {
        'p_registration_id': id.value,
        'p_form': formToJson(cleanedForm(form)),
        'p_resubmit': resubmit,
      }),
    );
  }

  @override
  Future<Result<RegistrationOutcome>> updateContact(
    RegistrationId id,
    ContactDetails details,
  ) async {
    final patch = <String, Object?>{
      'guardian_name': ?details.guardianName,
      'guardian_phone': ?details.guardianPhone,
      'student_phone': ?details.studentPhone,
      'school': ?details.school,
      'note': ?details.note,
    };
    // Check the merged form first, with field-by-field messages.
    final current = await get(id);
    if (current case Ok(value: final registration)) {
      final merged = registration.form.copyWith(
        guardianName: details.guardianName,
        guardianPhone: details.guardianPhone,
        studentPhone: details.studentPhone,
        school: details.school,
        note: details.note,
      );
      final issues = validateRegistrationForm(merged, _catalog);
      if (issues.isNotEmpty) {
        return Ok(
          RegistrationRefused(RegistrationRefusal.invalidForm, issues: issues),
        );
      }
      final cleaned = formToJson(cleanedForm(merged));
      for (final key in patch.keys.toList()) {
        patch[key] = cleaned[key];
      }
    }
    return _outcome(
      () => _records.call('update_registration_contact', {
        'p_registration_id': id.value,
        'p_contact': patch,
      }),
    );
  }

  @override
  Future<Result<CorrectionRequestOutcome>> requestCorrection(
    RegistrationId id,
    RegistrationForm proposed,
    String note,
  ) async {
    final issues = validateRegistrationForm(proposed, _catalog);
    if (issues.isNotEmpty) {
      return Ok(
        CorrectionRefused(RegistrationRefusal.invalidForm, issues: issues),
      );
    }
    return StudentRecords.guard(() async {
      final answer = await _records.call('request_registration_correction', {
        'p_registration_id': id.value,
        'p_proposed': formToJson(cleanedForm(proposed)),
        'p_note': note,
      });
      if (answer['outcome'] == 'requested') {
        final rows = await _records.rest
            .from('correction_requests')
            .select()
            .eq('id', answer['correction_id']! as String);
        final row = rows.single;
        return CorrectionRequested(
          CorrectionRequest(
            id: row['id'] as String,
            registrationId: id,
            proposed: formFromJson(
              row['proposed_form'] as Map<String, dynamic>,
            ),
            note: row['note'] as String,
            createdAt: DateTime.parse(row['created_at'] as String).toUtc(),
          ),
        );
      }
      final reason = registrationRefusalFromCode(answer['reason'].toString());
      if (reason == null) {
        throw FormatException('unknown server answer: $answer');
      }
      return CorrectionRefused(reason);
    });
  }

  @override
  Future<Result<RegistrationOutcome>> cancel(RegistrationId id) => _outcome(
    () => _records.call('cancel_registration', {'p_registration_id': id.value}),
  );

  @override
  Future<Result<RetryRequestOutcome>> requestRetry(
    CenterId centerId, {
    String? message,
  }) => StudentRecords.guard(() async {
    final answer = await _records.call('request_submission_retry', {
      'p_center_id': centerId.value,
      'p_message': message,
    });
    if (answer['outcome'] == 'requested') {
      final rows = await _records.rest
          .from('retry_requests')
          .select()
          .eq('id', answer['retry_id']! as String);
      return RetryRequested(_retry(rows.single)) as RetryRequestOutcome;
    }
    return switch (answer['reason']) {
      'not_needed' => const RetryRefused(RetryRefusal.notNeeded),
      'center_not_enabled' => const RetryRefused(RetryRefusal.centerNotEnabled),
      'window_closed' => const RetryRefused(RetryRefusal.windowClosed),
      'already_active' => const RetryRefused(RetryRefusal.alreadyActive),
      _ => throw FormatException('unknown server answer: $answer'),
    };
  });

  RetryRequest _retry(Map<String, dynamic> row) => RetryRequest(
    id: row['id'] as String,
    centerId: CenterId(row['center_id'] as String),
    yearId: AcademicYearId(row['academic_year_id'] as String),
    createdAt: DateTime.parse(row['created_at'] as String).toUtc(),
    message: row['message'] as String?,
    answeredAt: row['decided_at'] == null
        ? null
        : DateTime.parse(row['decided_at'] as String).toUtc(),
  );

  /// Calls a registration function and reads the registration back.
  Future<Result<RegistrationOutcome>> _outcome(
    Future<Map<String, Object?>> Function() call,
  ) => StudentRecords.guard(() async {
    final answer = await call();
    if (answer['outcome'] == 'accepted') {
      return RegistrationAccepted(
            await _records.registration(answer['registration_id']! as String),
          )
          as RegistrationOutcome;
    }
    final reason = registrationRefusalFromCode(answer['reason'].toString());
    if (reason == null) throw FormatException('unknown server answer: $answer');
    return RegistrationRefused(reason);
  });
}

// ---------------------------------------------------------------------------
// Booking

final class SupabaseBookingRepository implements BookingRepository {
  SupabaseBookingRepository(this._records);

  final StudentRecords _records;

  @override
  Future<Result<GroupBookingInfo>> group(
    OfferingId groupId,
  ) => StudentRecords.guard(() async {
    final rest = _records.rest;
    // Two rounds instead of seven calls in a row (measured 5.3 s for the
    // review on the emulator against the hosted project): everything that
    // needs only the group's id first, then what needs its center.
    final offeringsCall = _started(
      rest
          .from('offerings')
          .select('id,branch_id,is_demo,branches(center_id)')
          .eq('id', groupId.value),
    );
    final settingsCall = _started(
      rest
          .from('group_booking_settings')
          // Named columns: the agreement reference is not readable by
          // clients (migration 43), so `*` would be refused.
          .select('offering_id,bookings_enabled,requires_registration,is_demo')
          .eq('offering_id', groupId.value),
    );
    final periodsCall = _started(_records.periodsOf(groupId.value));
    final myRowsCall = _started(_records.myBookingRows());
    final offerings = await offeringsCall;
    final settingsRows = await settingsCall;
    final periods = await periodsCall;
    final myRows = await myRowsCall;
    if (offerings.isEmpty) throw const RecordNotFound();
    final offering = offerings.single;
    final branch = offering['branches'] as Map<String, dynamic>?;
    final centerId = branch?['center_id'] as String?;
    final settings = settingsRows.isEmpty ? null : settingsRows.single;
    final byId = {for (final p in periods) p.id.value: p};
    final seatsCall = _started(_records.availability(groupId.value, byId));
    final policyCall = _started(
      centerId == null
          ? Future<RegistrationPolicy?>.value()
          : _records.currentPolicy(centerId),
    );
    final regsCall = _started(
      centerId == null
          ? Future.value(const <Registration>[])
          : _records.myRegistrations(centerId: centerId),
    );
    final seats = await seatsCall;
    final policy = await policyCall;
    final regs = await regsCall;
    final enabled = settings?['bookings_enabled'] as bool? ?? false;
    final config = GroupBookingConfig(
      groupId: groupId,
      centerId: centerId == null ? null : CenterId(centerId),
      bookingsEnabled: enabled,
      requiresRegistration:
          centerId != null &&
          (settings?['requires_registration'] as bool? ?? true),
      // The server answers "not enabled" for every period when nobody can
      // confirm; one other answer means someone can.
      hasConfirmingParty:
          enabled &&
          (seats.isEmpty || seats.values.any((a) => a is! BookingNotEnabled)),
      isDemo: offering['is_demo'] as bool? ?? false,
    );
    Registration? registration;
    if (centerId != null) {
      final ofYear = [
        for (final r in regs)
          if (policy == null || r.yearId == policy.year.id) r,
      ];
      registration =
          ofYear.where((r) => r.isActive).lastOrNull ?? ofYear.lastOrNull;
    }
    final now = _records.clock.now();
    final mine = [
      for (final row in myRows)
        if (row.period.groupId == groupId) row.booking,
    ];
    return GroupBookingInfo(
      config: config,
      offers: [
        for (final p in periods)
          PeriodOffer(
            period: p,
            availability: seats[p.id.value] ?? const BookingNotEnabled(),
            cancelDeadline: cancellationDeadline(
              p,
              policy?.cancelNoticeHours ??
                  RegistrationPolicy.minCancelNoticeHours,
            ),
            holdHours: policy?.holdHours ?? RegistrationPolicy.defaultHoldHours,
            studentBookingId: mine
                .where((b) => b.periodId == p.id && holdsSeat(b, now))
                .firstOrNull
                ?.id,
          ),
      ],
      registrationGate: registrationGate(
        config: config,
        registration: registration,
      ),
      registration: registration,
      registrationPolicy: policy,
    );
  });

  @override
  Future<Result<BookingOutcome>> request(BookingRequest request) =>
      StudentRecords.guard(() async {
        final answer = await _records.call('request_booking', {
          'p_period_id': request.periodId.value,
          'p_idempotency_key': request.idempotencyKey,
          'p_expected_price': request.expectedPrice?.piasters,
          'p_expected_sessions': request.expectedSessions,
        });
        if (answer['outcome'] == 'requested') {
          final id = answer['booking_id']! as String;
          final details = (await _records.myBookingDetails()).firstWhere(
            (d) => d.booking.id.value == id,
          );
          return BookingRequested(details.booking) as BookingOutcome;
        }
        final reason = bookingRefusalFromCode(answer['reason'].toString());
        if (reason == null) {
          throw FormatException('unknown server answer: $answer');
        }
        return BookingRefused(reason);
      });

  @override
  Future<Result<List<BookingDetails>>> mine() =>
      StudentRecords.guard(_records.myBookingDetails);

  @override
  Future<Result<BookingDetails>> get(BookingId id) =>
      StudentRecords.guard(() async {
        final found = (await _records.myBookingDetails()).where(
          (d) => d.booking.id == id,
        );
        if (found.isEmpty) throw const RecordNotFound();
        return found.single;
      });

  @override
  Future<Result<CancelOutcome>> cancel(BookingId id) =>
      StudentRecords.guard(() async {
        final answer = await _records.call('cancel_booking', {
          'p_booking_id': id.value,
        });
        final decision = cancelAnswerFromJson(answer);
        switch (decision) {
          case CancelDone():
            final details = (await _records.myBookingDetails()).firstWhere(
              (d) => d.booking.id == id,
            );
            return BookingCanceled(details.booking) as CancelOutcome;
          case CancelNeedsCenter(:final reason):
            return CancelRefused(ContactCenterToCancel(reason));
          case CancelNotPossible():
            return const CancelRefused(NotCancelable());
          case null:
            throw FormatException('unknown server answer: $answer');
        }
      });
}

// ---------------------------------------------------------------------------
// Schedule and notifications

final class SupabaseScheduleRepository implements ScheduleRepository {
  SupabaseScheduleRepository(this._records);

  final StudentRecords _records;

  @override
  Future<Result<ScheduleSnapshot>> schedule() => StudentRecords.guard(() async {
    final bookings = await _records.myBookingDetails();
    final registrations = await _records.myRegistrations();
    return buildSchedule(
      bookings: bookings,
      registrations: registrations,
      now: _records.clock.now(),
    );
  });
}

final class SupabaseNotificationsRepository implements NotificationsRepository {
  SupabaseNotificationsRepository(this._records, this._groups);

  final StudentRecords _records;
  final GroupDirectoryRepository _groups;

  @override
  Future<Result<List<AppNotification>>> feed() =>
      StudentRecords.guard(() async {
        final bookings = await _records.myBookingDetails();
        final registrations = await _records.myRegistrations();
        final groups = await _groups.summaries({
          for (final b in bookings) b.booking.groupId,
        });
        final names = await _groups.centerNames();
        final changes = await _records.myLectureChanges();
        return buildNotifications(
          lectureChanges: changes,
          registrations: registrations,
          bookings: bookings,
          groups: groups is Ok<Map<OfferingId, GroupSummary>>
              ? groups.value
              : const {},
          centerNames: names is Ok<Map<CenterId, String>>
              ? names.value
              : const {},
          now: _records.clock.now(),
        );
      });
}

// ---------------------------------------------------------------------------
// Group directory (names and places of groups, from the catalog tables)

final class SupabaseGroupDirectoryRepository
    implements GroupDirectoryRepository {
  SupabaseGroupDirectoryRepository(this._rest);

  final PostgrestClient _rest;

  /// [listedOnly] leaves out classes that are no longer listed: a student with
  /// a booking can still read theirs (migration 50), and they must show in
  /// the bookings, never as a class to choose.
  Future<List<GroupSummary>> _all({bool listedOnly = false}) async {
    final rows = await _rest
        .from('offerings')
        .select(
          'id,status,group_label,branch_id,is_demo,teacher_id,teachers(id,name),'
          'subjects(name),offering_grades(grade_id,grades(name,level)),'
          'schedule_slots(day,start_time,end_time,valid_from,valid_until),'
          'branches(id,name,address,center_id,centers(name),areas(name))',
        )
        .order('id', ascending: true);
    final details = await _classDetails();
    return [
      for (final r in rows)
        if (!listedOnly || r['status'] == 'published')
          _summary(r, details[r['id']]),
    ];
  }

  /// Migration 46; none of it on a database that does not have it yet.
  Future<Map<Object?, Map<String, dynamic>>> _classDetails() async {
    try {
      final rows = await _rest
          .from('class_details')
          .select('offering_id,hosting,delivery_mode,group_name,areas(name)');
      return {for (final r in rows) r['offering_id']: r};
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST205' || error.code == '42P01') return const {};
      rethrow;
    }
  }

  GroupSummary _summary(Map<String, dynamic> r, Map<String, dynamic>? details) {
    final teacher = r['teachers'] as Map<String, dynamic>;
    final branch = r['branches'] as Map<String, dynamic>?;
    final grades =
        (r['offering_grades'] as List)
            .cast<Map<String, dynamic>>()
            .map((g) => g['grades'] as Map<String, dynamic>)
            .toList()
          ..sort((a, b) => (a['level'] as int).compareTo(b['level'] as int));
    return GroupSummary(
      groupId: OfferingId(r['id'] as String),
      teacherId: TeacherId(teacher['id'] as String),
      teacherName: teacher['name'] as String,
      subjectName: (r['subjects'] as Map<String, dynamic>)['name'] as String,
      gradeNames: grades.map((g) => g['name']).join(', '),
      slots: [
        for (final s
            in (r['schedule_slots'] as List).cast<Map<String, dynamic>>())
          ScheduleSlot(
            day: Weekday.values.byName(s['day'] as String),
            start: _time(s['start_time'] as String),
            end: _time(s['end_time'] as String),
          ),
      ]..sort(),
      isOnline: details == null
          ? branch == null
          : details['delivery_mode'] == 'online',
      privateGroupName: details?['hosting'] == 'private_group'
          ? details!['group_name'] as String?
          : null,
      groupLabel: r['group_label'] as String?,
      centerId: branch == null ? null : CenterId(branch['center_id'] as String),
      centerName:
          (branch?['centers'] as Map<String, dynamic>?)?['name'] as String?,
      branchId: branch == null ? null : BranchId(branch['id'] as String),
      branchName: branch?['name'] as String?,
      address: branch?['address'] as String?,
      areaName:
          ((branch ?? details)?['areas'] as Map<String, dynamic>?)?['name']
              as String?,
      isDemo: r['is_demo'] as bool? ?? false,
    );
  }

  @override
  Future<Result<List<GroupSummary>>> forTeacher(TeacherId teacherId) =>
      StudentRecords.guard(
        () async => [
          for (final g in await _all(listedOnly: true))
            if (g.teacherId == teacherId) g,
        ],
      );

  @override
  Future<Result<List<GroupSummary>>> forCenter(
    CenterId centerId, {
    bool includeUnlisted = false,
  }) => StudentRecords.guard(
    () async => [
      for (final g in await _all(listedOnly: !includeUnlisted))
        if (g.centerId == centerId) g,
    ],
  );

  @override
  Future<Result<Map<OfferingId, GroupSummary>>> summaries(
    Iterable<OfferingId> ids,
  ) => StudentRecords.guard(() async {
    final wanted = ids.toSet();
    return {
      for (final g in await _all())
        if (wanted.contains(g.groupId)) g.groupId: g,
    };
  });

  @override
  Future<Result<Map<CenterId, String>>> centerNames() => StudentRecords.guard(
    () async {
      final rows = await _rest.from('centers').select('id,name');
      return {
        for (final r in rows) CenterId(r['id'] as String): r['name'] as String,
      };
    },
  );
}

ClockTime _time(String value) {
  final parts = value.split(':');
  return ClockTime(int.parse(parts[0]), int.parse(parts[1]));
}

/// Starts [call] now so several can run at once, then awaited one by one: the
/// first failure reaches the caller as itself (an offline error stays
/// offline), and a later failure is never reported as unhandled. A query
/// builder runs its request each time it is awaited, so it is awaited once,
/// here, and the plain future is what the caller awaits.
Future<T> _started<T>(Future<T> call) {
  final started = _once(call);
  started.ignore();
  return started;
}

Future<T> _once<T>(Future<T> call) async => await call;
