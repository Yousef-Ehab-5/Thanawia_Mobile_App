import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestClient;
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/supabase/supabase_booking_repositories.dart';
import 'package:thanawia/data/supabase/supabase_student_records.dart';

// MOCKED / NO SERVER: the row mapping of the Supabase registration and booking
// repositories, and what a network failure becomes. The behaviour against a
// real database is the shared contract in
// test/supabase_integration/local_registration_booking_contract_test.dart.

RegistrationForm _form() => const RegistrationForm(
  studentName: 'Mariam Adel Hassan',
  gradeId: secondary3,
  systemChoice: DecidedSystem(thanaweyaAmma),
  trackId: taScience,
  areaId: shoubraArea,
  guardianName: 'Adel Hassan',
  guardianPhone: '01012345678',
  school: 'Shoubra Secondary',
);

void main() {
  group('row mapping', () {
    test('a form survives the trip to the database and back', () {
      final form = _form();
      expect(formFromJson(formToJson(form)), form);
      const undecided = RegistrationForm(
        studentName: 'A B C',
        gradeId: secondary1,
        systemChoice: UndecidedSystem(),
        areaId: shoubraArea,
        guardianName: 'G',
        guardianPhone: '01012345678',
      );
      expect(formFromJson(formToJson(undecided)), undecided);
    });

    test('a registration row with its versions', () {
      final reg = registrationFromRow({
        'id': 'r1',
        'student_id': 's1',
        'center_id': 'c1',
        'academic_year_id': '2026-2027',
        'status': 'pending',
        'fee_status': 'due',
        'fee_piasters': 15000,
        'version': 2,
        'form': formToJson(_form()),
        'consent_at': '2026-11-26T10:00:00+00:00',
        'consent_text_version': 'v1',
        'submitted_at': '2026-11-26T10:00:00+00:00',
        'correction_message': 'Fix the phone',
        'previous_id': 'r0',
        'is_demo': true,
        'registration_versions': [
          {
            'version': 2,
            'form': formToJson(_form()),
            'saved_at': '2026-11-26T11:00:00+00:00',
          },
          {
            'version': 1,
            'form': formToJson(_form()),
            'saved_at': '2026-11-26T10:00:00+00:00',
          },
        ],
      });
      expect(reg.versionNumber, 2);
      expect(reg.versions.first.number, 1, reason: 'versions in order');
      expect(reg.status, RegistrationStatus.pending);
      expect(reg.feeStatus, FeeStatus.due);
      expect(reg.feeAmount?.piasters, 15000);
      expect(reg.correctionRequested, isTrue);
      expect(reg.previousId, const RegistrationId('r0'));
      expect(reg.consent.textVersion, 'v1');
      expect(reg.isDemo, isTrue);
    });

    test('a period row with its sessions, and a booking row', () {
      final period = periodFromRow({
        'id': 'p1',
        'offering_id': 'g1',
        'kind': 'month',
        'label': 'December 2026',
        'starts_on': '2026-12-01',
        'ends_on': '2026-12-31',
        'opens_on': '2026-11-17',
        'price_piasters': 80000,
        'quota': 8,
        'quota_confirmed_on': '2026-11-26',
        'join_deadline': null,
        'bookings_open': true,
        'is_demo': true,
        'period_sessions': [
          {
            'session_date': '2026-12-08',
            'start_time': '18:00:00',
            'end_time': '19:30:00',
          },
          {
            'session_date': '2026-12-01',
            'start_time': '18:00:00',
            'end_time': '19:30:00',
          },
        ],
      });
      expect(period.sessions.first.date.day, 1, reason: 'sessions in order');
      expect(period.price.piasters, 80000);
      final booking = bookingFromRow({
        'id': 'b1',
        'student_id': 's1',
        'period_id': 'p1',
        'status': 'canceled',
        'requested_at': '2026-11-26T10:00:00+00:00',
        'hold_ends_at': '2026-11-28T10:00:00+00:00',
        'idempotency_key': 'key-12345678',
        'ended_by': 'system',
        'expired_hold': true,
        'is_demo': true,
      }, period.groupId);
      expect(booking.status, BookingStatus.canceled);
      expect(booking.expiredHold, isTrue);
    });

    test('every availability code becomes the right seat state', () {
      expect(
        availabilityFromCode('available', 3, null),
        const SeatsAvailable(3),
      );
      expect(availabilityFromCode('no_seats', 0, null), const NoSeatsLeft());
      expect(
        availabilityFromCode('availability_not_confirmed', null, null),
        const AvailabilityNotConfirmed(),
      );
      expect(
        availabilityFromCode('joining_closed', null, null),
        const BookingClosed(ClosedReason.joiningClosed),
      );
      expect(
        availabilityFromCode('not_enabled', null, null),
        const BookingNotEnabled(),
      );
      expect(
        availabilityFromCode('something new', null, null),
        const BookingNotEnabled(),
      );
    });
  });

  group('overlapping identical reads share one request', () {
    late _CountingApi api;
    var student = '00000000-0000-4000-8000-0000000000a1';
    StudentRecords records() => StudentRecords(
      rest: PostgrestClient('https://example.test/rest/v1', httpClient: api),
      clock: const SystemClock(),
      studentId: () => student,
    );

    setUp(() => api = _CountingApi());

    test('at the same time: one request, the same answer', () async {
      final r = records();
      final answers = await Future.wait([
        r.myBookingRows(),
        r.myBookingRows(),
        r.myBookingRows(),
      ]);
      expect(api.requests['bookings'], 1);
      expect(answers, everyElement(isEmpty));
      await Future.wait([r.currentPolicy('c1'), r.currentPolicy('c1')]);
      expect(api.requests['registration_policies'], 1);
    });

    test(
      'one after the other: a fresh request each time (nothing kept)',
      () async {
        final r = records();
        await r.myBookingRows();
        await r.myBookingRows();
        expect(api.requests['bookings'], 2);
      },
    );

    test('another student never shares an answer', () async {
      final r = records();
      final first = r.myRegistrations();
      student = '00000000-0000-4000-8000-0000000000b2';
      final second = r.myRegistrations();
      await Future.wait([first, second]);
      expect(api.requests['registrations'], 2);
    });
  });

  group('network failures', () {
    // A port nothing listens on: every request fails at the connection.
    SupabaseBookingRepository unreachable() => SupabaseBookingRepository(
      StudentRecords(
        rest: PostgrestClient('http://127.0.0.1:9'),
        clock: const SystemClock(),
        studentId: () => '00000000-0000-4000-8000-000000000001',
      ),
    );

    test('reads become an offline failure (Retry), never a crash', () async {
      final result = await unreachable().mine();
      expect((result as Err).failure, isA<OfflineFailure>());
    });

    test('a group read with its calls in parallel is still an offline '
        'failure, not an unexpected one', () async {
      final result = await unreachable().group(const OfferingId('g1'));
      expect((result as Err).failure, isA<OfflineFailure>());
    });

    test('a request that could not be sent says so (and can be retried '
        'safely: the idempotency key makes a repeat harmless)', () async {
      final result = await unreachable().request(
        const BookingRequest(
          groupId: OfferingId('g1'),
          periodId: PeriodId('p1'),
          idempotencyKey: 'retry-safe-key-1',
        ),
      );
      expect((result as Err).failure, isA<OfflineFailure>());
    });

    test('signed out: nothing is read for nobody', () async {
      final repo = SupabaseRegistrationRepository(
        StudentRecords(
          rest: PostgrestClient('http://127.0.0.1:9'),
          clock: const SystemClock(),
          studentId: () => null,
        ),
      );
      expect(await repo.mine(), isA<Err<List<Registration>>>());
      expect(
        await repo.overview(const CenterId('c1')),
        isA<Err<RegistrationOverview>>(),
      );
    });
  });
}

/// Answers every table with an empty list after a short delay, counting the
/// requests per table.
class _CountingApi extends http.BaseClient {
  final Map<String, int> requests = {};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final table = request.url.pathSegments.last;
    requests[table] = (requests[table] ?? 0) + 1;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return http.StreamedResponse(
      Stream.value(utf8.encode('[]')),
      200,
      request: request,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}
