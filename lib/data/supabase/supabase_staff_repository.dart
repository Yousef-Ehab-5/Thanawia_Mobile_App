import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestClient;
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/booking_server_codes.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/registration/registration_rules.dart';
import 'package:thanawia/data/supabase/supabase_student_records.dart';

/// The minimal center-staff workflow (R6) on the real backend: the signed-in
/// account sees and decides ONLY for the centers it holds a center role for
/// (`role_grants`, which nobody can give themselves). Every decision is a
/// database function that checks the role, the status and the seats again.
///
/// The simulation's controls (moving the clock, changing quotas, resetting,
/// recording fees) do not exist on the real backend and answer so.
final class SupabaseStaffRepository implements StaffRepository {
  SupabaseStaffRepository({
    required this.rest,
    required this.clock,
    required this.accountId,
    required this.groups,
  });

  final PostgrestClient rest;
  final Clock clock;
  final String? Function() accountId;
  final GroupDirectoryRepository groups;

  static const _notHere = StaffResult(
    ok: false,
    message:
        'Not available on the real backend: the center sets this in its '
        'agreement with Thanawia.',
  );

  Future<List<String>> _myCenters() async {
    final me = accountId();
    if (me == null) return const [];
    final rows = await rest
        .from('role_grants')
        .select('center_id,role')
        .eq('account_id', me)
        .eq('status', 'active');
    return [
      for (final r in rows)
        if (r['center_id'] != null) r['center_id'] as String,
    ];
  }

  @override
  Future<Result<StaffConsole>> console() => StudentRecords.guard(() async {
    final centers = await _myCenters();
    final now = clock.now();
    if (centers.isEmpty) {
      return StaffConsole(
        now: now,
        registrations: const [],
        bookings: const [],
        groups: const {},
        centerNames: const {},
        periods: const [],
      );
    }
    final regRows = await rest
        .from('registrations')
        .select('*,registration_versions(version,form,saved_at)')
        .inFilter('center_id', centers)
        .order('submitted_at', ascending: true);
    final registrations = [for (final r in regRows) registrationFromRow(r)];

    // One request per center, then per group, all at once: a console with
    // many groups otherwise waits on each answer in turn.
    final groupList = <GroupSummary>[
      for (final found in await Future.wait([
        for (final c in centers)
          groups.forCenter(CenterId(c), includeUnlisted: true),
      ]))
        if (found case Ok(:final value)) ...value,
    ];
    final groupIds = [for (final g in groupList) g.groupId.value];
    final records = StudentRecords(
      rest: rest,
      clock: clock,
      studentId: accountId,
    );
    final policies = await records.policies(centers);

    final periods = <StaffPeriodRow>[];
    final periodById = <String, BookingPeriod>{};
    final perGroup = await Future.wait([
      for (final g in groupList)
        () async {
          final ps = await records.periodsOf(g.groupId.value);
          final byId = {for (final p in ps) p.id.value: p};
          return (ps, byId, await records.availability(g.groupId.value, byId));
        }(),
    ]);
    for (final (i, g) in groupList.indexed) {
      final (ps, byId, seats) = perGroup[i];
      periodById.addAll(byId);
      for (final p in ps) {
        periods.add(
          StaffPeriodRow(
            group: g,
            period: p,
            availability: seats[p.id.value] ?? const BookingNotEnabled(),
          ),
        );
      }
    }

    final bookings = <BookingDetails>[];
    if (groupIds.isNotEmpty && periodById.isNotEmpty) {
      final rows = await rest
          .from('bookings')
          .select()
          .inFilter('period_id', periodById.keys.toList())
          .order('requested_at', ascending: true);
      for (final row in rows) {
        final period = periodById[row['period_id'] as String]!;
        final group = groupList.firstWhere((g) => g.groupId == period.groupId);
        bookings.add(
          StudentRecords.bookingDetails(
            bookingFromRow(row, period.groupId),
            period,
            centerId: group.centerId?.value,
            promisedFirstStart: DateTime.tryParse(
              row['promised_first_start'] as String? ?? '',
            )?.toUtc(),
            policies: policies,
            registrations: [
              for (final r in registrations)
                if (r.studentId.value == row['student_id']) r,
            ],
            now: now,
          ),
        );
      }
    }
    final names = await groups.centerNames();
    return StaffConsole(
      now: now,
      registrations: registrations,
      bookings: bookings,
      groups: {for (final g in groupList) g.groupId: g},
      centerNames: names is Ok<Map<CenterId, String>> ? names.value : const {},
      periods: periods,
    );
  });

  Future<int> _version(RegistrationId id) async =>
      (await rest.from('registrations').select('version').eq('id', id.value))
              .single['version']
          as int;

  Future<Result<StaffResult>> _act(
    String function,
    Map<String, Object?> params,
    String done,
    String Function(String code) refused,
  ) => StudentRecords.guard(() async {
    final answer = await rest.rpc<Map<String, dynamic>>(
      function,
      params: params,
    );
    final outcome = answer['outcome'];
    if (outcome == 'decided' || outcome == 'canceled') {
      return StaffResult(ok: true, message: done);
    }
    return StaffResult(
      ok: false,
      message: refused(answer['reason'].toString()),
    );
  });

  static String _registrationMessage(String code) =>
      switch (registrationRefusalFromCode(code)) {
        RegistrationRefusal.versionConflict =>
          'The student changed the application. Review the new version.',
        RegistrationRefusal.correctionPending =>
          'Waiting for the student to correct the application.',
        RegistrationRefusal.notPending =>
          'This application is no longer pending.',
        RegistrationRefusal.reasonRequired => 'Give the student a reason.',
        RegistrationRefusal.notFound => 'Application not found.',
        _ => 'The server refused this ($code).',
      };

  static String _bookingMessage(String code) =>
      switch (confirmRefusalFromCode(code)) {
        ConfirmRefusal.registrationNotConfirmed =>
          'Confirm the student\'s registration first.',
        ConfirmRefusal.expired =>
          'The hold expired, so this request can\'t be confirmed.',
        ConfirmRefusal.notPending => 'This request is no longer pending.',
        ConfirmRefusal.noSeats =>
          'No seat is left in this period, so it can\'t be confirmed.',
        ConfirmRefusal.reasonRequired => 'Give the student a reason.',
        ConfirmRefusal.notFound => 'Request not found.',
        null => 'The server refused this ($code).',
      };

  @override
  Future<Result<StaffResult>> confirmRegistration(RegistrationId id) async =>
      _act(
        'decide_registration',
        {
          'p_registration_id': id.value,
          'p_confirm': true,
          'p_version': await _version(id),
        },
        'Registration confirmed.',
        _registrationMessage,
      );

  @override
  Future<Result<StaffResult>> rejectRegistration(
    RegistrationId id,
    String reason,
  ) async => _act(
    'decide_registration',
    {
      'p_registration_id': id.value,
      'p_confirm': false,
      'p_version': await _version(id),
      'p_reason': reason,
    },
    'Registration rejected.',
    _registrationMessage,
  );

  @override
  Future<Result<StaffResult>> returnForCorrection(
    RegistrationId id,
    String message,
  ) async => _act(
    'return_registration_for_correction',
    {
      'p_registration_id': id.value,
      'p_version': await _version(id),
      'p_message': message,
    },
    'Returned to the student for correction.',
    _registrationMessage,
  );

  @override
  Future<Result<StaffResult>> markFeeReceived(RegistrationId id) async =>
      const Ok(_notHere);

  @override
  Future<Result<StaffResult>> confirmBooking(BookingId id) => _act(
    'decide_booking',
    {'p_booking_id': id.value, 'p_confirm': true},
    'Booking confirmed.',
    _bookingMessage,
  );

  @override
  Future<Result<StaffResult>> rejectBooking(BookingId id, String reason) =>
      _act(
        'decide_booking',
        {'p_booking_id': id.value, 'p_confirm': false, 'p_reason': reason},
        'Booking rejected.',
        _bookingMessage,
      );

  @override
  Future<Result<StaffResult>> cancelBooking(BookingId id, String reason) =>
      _act(
        'cancel_booking_by_center',
        {'p_booking_id': id.value, 'p_reason': reason},
        'Booking canceled.',
        _bookingMessage,
      );

  @override
  Future<Result<StaffResult>> setQuota(PeriodId id, int quota) async =>
      const Ok(_notHere);

  @override
  Future<Result<StaffResult>> advanceClock(Duration by) async =>
      const Ok(_notHere);

  @override
  Future<Result<StaffResult>> reset() async => const Ok(_notHere);
}
