@Tags(['local_postgrest'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestClient;
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/booking_server_codes.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/registration/registration_rules.dart';
import 'package:thanawia/data/supabase/supabase_booking_repositories.dart';
import 'package:thanawia/data/supabase/supabase_student_records.dart';

import '../helpers/registration_booking_contract.dart';
import 'local_rest.dart';

// The SAME contract the demo simulation passes, run against the Supabase
// repositories on the LOCAL test database (PostgreSQL 17 + PostgREST, real
// migrations, stubbed Supabase schemas; see supabase/local-postgres/README.md).
// Each test gets its own synthetic center, groups, periods, student and center
// operator. Staff decisions go through the real staff functions as an operator
// with a center role; only time, other students' seats and quota ageing use
// test support. Skipped, with the reason, when no local REST API is configured.

/// The server clock as moved by the test (system time + offset).
final class _OffsetClock implements Clock {
  Duration offset = Duration.zero;

  @override
  DateTime now() => DateTime.now().toUtc().add(offset);
}

final class SupabaseContractHarness implements ContractHarness {
  SupabaseContractHarness._(this._scenarioRow, this._clock) {
    final student = LocalRest.asUser(_scenarioRow['student_id']! as String);
    _operator = LocalRest.asUser(_scenarioRow['operator_id']! as String);
    _service = LocalRest.asService();
    final records = StudentRecords(
      rest: student,
      clock: _clock,
      studentId: () => _scenarioRow['student_id']! as String,
    );
    registrations = SupabaseRegistrationRepository(records);
    bookings = SupabaseBookingRepository(records);
    schedule = SupabaseScheduleRepository(records);
    staff = _OperatorStaff(this);
  }

  static Future<SupabaseContractHarness> create() async {
    final row = await LocalRest.asService()
        .schema('test_support')
        .rpc<Map<String, dynamic>>('new_contract_scenario');
    return SupabaseContractHarness._(row, _OffsetClock());
  }

  final Map<String, dynamic> _scenarioRow;
  final _OffsetClock _clock;
  late final PostgrestClient _operator;
  late final PostgrestClient _service;

  String _s(String key) => _scenarioRow[key]! as String;

  @override
  late final RegistrationRepository registrations;
  @override
  late final BookingRepository bookings;
  @override
  late final ScheduleRepository schedule;
  @override
  late final ContractStaff staff;

  @override
  Clock get clock => _clock;

  @override
  ContractScenario get scenario => ContractScenario(
    centerId: CenterId(_s('center_id')),
    group: OfferingId(_s('group')),
    openPeriod: PeriodId(_s('open_period')),
    startedPeriod: PeriodId(_s('started_period')),
    notYetOpenPeriod: PeriodId(_s('not_yet_open_period')),
    lastSeatGroup: OfferingId(_s('last_seat_group')),
    lastSeatPeriod: PeriodId(_s('last_seat_period')),
    staleQuotaGroup: OfferingId(_s('stale_group')),
    staleQuotaPeriod: PeriodId(_s('stale_period')),
    notEnabledGroup: OfferingId(_s('not_enabled_group')),
    notEnabledPeriod: PeriodId(_s('not_enabled_period')),
    noRegistrationGroup: OfferingId(_s('no_registration_group')),
    noRegistrationPeriod: PeriodId(_s('no_registration_period')),
  );
}

/// The center operator of the scenario's center, through the real staff
/// functions (the same the Center Management Portal will call).
final class _OperatorStaff implements ContractStaff {
  _OperatorStaff(this._h);

  final SupabaseContractHarness _h;

  Future<Map<String, Object?>> _call(
    String fn,
    Map<String, Object?> params,
  ) async => (await _h._operator.rpc<Map<String, dynamic>>(
    fn,
    params: params,
  )).cast<String, Object?>();

  Future<Map<String, dynamic>> _registrationRow(RegistrationId id) async =>
      (await _h._operator
              .from('registrations')
              .select('*,registration_versions(version,form,saved_at)')
              .eq('id', id.value))
          .single;

  Future<RegistrationOutcome> _registrationOutcome(
    RegistrationId id,
    Map<String, Object?> answer,
  ) async {
    if (answer['outcome'] == 'decided') {
      return RegistrationAccepted(
        registrationFromRow(await _registrationRow(id)),
      );
    }
    return RegistrationRefused(
      registrationRefusalFromCode(answer['reason']! as String)!,
    );
  }

  Future<int> _version(RegistrationId id) async =>
      (await _registrationRow(id))['version'] as int;

  @override
  Future<RegistrationOutcome> confirmRegistration(
    RegistrationId id, {
    int? version,
  }) async => _registrationOutcome(
    id,
    await _call('decide_registration', {
      'p_registration_id': id.value,
      'p_confirm': true,
      'p_version': version ?? await _version(id),
    }),
  );

  @override
  Future<RegistrationOutcome> rejectRegistration(
    RegistrationId id,
    String reason, {
    int? version,
  }) async => _registrationOutcome(
    id,
    await _call('decide_registration', {
      'p_registration_id': id.value,
      'p_confirm': false,
      'p_version': version ?? await _version(id),
      'p_reason': reason,
    }),
  );

  @override
  Future<RegistrationOutcome> returnForCorrection(
    RegistrationId id,
    String message,
  ) async => _registrationOutcome(
    id,
    await _call('return_registration_for_correction', {
      'p_registration_id': id.value,
      'p_version': await _version(id),
      'p_message': message,
    }),
  );

  @override
  Future<RegistrationOutcome> applyCorrection(RegistrationId id) async =>
      _registrationOutcome(
        id,
        await _call('apply_registration_correction', {
          'p_registration_id': id.value,
        }),
      );

  @override
  Future<void> allowAnotherSubmission(CenterId centerId) async {
    final pending = await _h._operator
        .from('retry_requests')
        .select('id')
        .eq('center_id', centerId.value)
        .eq('status', 'pending');
    for (final row in pending) {
      await _call('grant_submission_retry', {'p_retry_id': row['id']});
    }
  }

  @override
  Future<void> setRegistrationWindowOpen({required bool open}) => _h._service
      .schema('test_support')
      .rpc<void>(
        'set_window_open',
        params: {'p_center': _h._s('center_id'), 'p_open': open},
      );

  @override
  Future<BookingDecision> confirmBooking(BookingId id) async {
    final answer = await _call('decide_booking', {
      'p_booking_id': id.value,
      'p_confirm': true,
    });
    if (answer['outcome'] == 'decided') {
      final row =
          (await _h._operator
                  .from('bookings')
                  .select('*,booking_periods(offering_id)')
                  .eq('id', id.value))
              .single;
      final groupId = OfferingId(
        (row['booking_periods'] as Map<String, dynamic>)['offering_id']
            as String,
      );
      return BookingDecided(bookingFromRow(row, groupId));
    }
    return BookingDecisionRefused(
      confirmRefusalFromCode(answer['reason']! as String)!,
    );
  }

  @override
  Future<void> cancelBookingByCenter(BookingId id, String reason) => _call(
    'cancel_booking_by_center',
    {'p_booking_id': id.value, 'p_reason': reason},
  );

  @override
  Future<void> takeSeatsByOthers(PeriodId period, int count) => _h._service
      .schema('test_support')
      .rpc<void>(
        'take_seats',
        params: {'p_period': period.value, 'p_count': count},
      );

  @override
  Future<void> markQuotaStale(PeriodId period) => _h._service
      .schema('test_support')
      .rpc<void>(
        'set_quota_confirmed',
        params: {'p_period': period.value, 'p_days_ago': 20},
      );

  @override
  Future<void> confirmQuota(PeriodId period) => _h._service
      .schema('test_support')
      .rpc<void>(
        'set_quota_confirmed',
        params: {'p_period': period.value, 'p_days_ago': 0},
      );

  @override
  Future<void> advance(Duration by) async {
    await _h._service
        .schema('test_support')
        .rpc<dynamic>('advance', params: {'p_seconds': by.inSeconds});
    _h._clock.offset += Duration(seconds: by.inSeconds);
  }

  @override
  Future<int> runExpiryCleanup() async => await _h._service
      .schema('test_support')
      .rpc<int>('expire_holds_in', params: {'p_prefix': _h._s('prefix')});
}

void main() {
  registrationBookingContract(
    'Supabase repositories on the LOCAL test database',
    SupabaseContractHarness.create,
    skip: LocalRest.problem,
  );
}
