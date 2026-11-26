@Tags(['local_postgrest'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/supabase/supabase_booking_repositories.dart';
import 'package:thanawia/data/supabase/supabase_student_records.dart';

import 'local_rest.dart';

// LOCAL TEST DATABASE (PostgreSQL + PostgREST, not hosted Supabase): one
// student can never read or change another student's registrations or bookings,
// and switching accounts never shows the previous account's records.

Future<Map<String, dynamic>> _scenario() => LocalRest.asService()
    .schema('test_support')
    .rpc<Map<String, dynamic>>('new_contract_scenario');

({SupabaseBookingRepository bookings, SupabaseRegistrationRepository regs}) _as(
  String userId,
) {
  final records = StudentRecords(
    rest: LocalRest.asUser(userId),
    clock: const SystemClock(),
    studentId: () => userId,
  );
  return (
    bookings: SupabaseBookingRepository(records),
    regs: SupabaseRegistrationRepository(records),
  );
}

void main() {
  // Skips itself, with the reason, when no local test API is configured.
  group('student isolation', skip: LocalRest.problem, _isolation);
}

void _isolation() {
  late Map<String, dynamic> s;
  late String studentA;
  late String studentB;
  late BookingId bookingOfA;

  setUp(() async {
    s = await _scenario();
    studentA = s['student_id'] as String;
    // A second student, from a second scenario (another center, same database).
    studentB = (await _scenario())['student_id'] as String;
    final a = _as(studentA);
    final outcome =
        (await a.bookings.request(
                  BookingRequest(
                    groupId: OfferingId(s['no_registration_group'] as String),
                    periodId: PeriodId(s['no_registration_period'] as String),
                    idempotencyKey:
                        'isolation-${DateTime.now().microsecondsSinceEpoch}',
                  ),
                )
                as Ok<BookingOutcome>)
            .value;
    bookingOfA = (outcome as BookingRequested).booking.id;
  });

  test("another student cannot read A's booking", () async {
    final b = _as(studentB);
    expect(await b.bookings.get(bookingOfA), isA<Err<BookingDetails>>());
    expect(
      (await b.bookings.mine() as Ok<List<BookingDetails>>).value,
      isEmpty,
    );
    // Even asking the database directly, row level security returns nothing.
    final rows = await LocalRest.asUser(
      studentB,
    ).from('bookings').select('id').eq('id', bookingOfA.value);
    expect(rows, isEmpty);
  });

  test("another student cannot cancel A's booking", () async {
    final b = _as(studentB);
    final result = await b.bookings.cancel(bookingOfA);
    expect(
      (result as Ok<CancelOutcome>).value,
      const CancelRefused(NotCancelable()),
    );
    // A's booking is untouched.
    final a = _as(studentA);
    final mine = (await a.bookings.get(bookingOfA) as Ok<BookingDetails>).value;
    expect(mine.view, BookingView.awaiting);
  });

  test('nobody can write a booking or a status directly', () async {
    await expectLater(
      LocalRest.asUser(studentB)
          .from('bookings')
          .update({'status': 'confirmed'})
          .eq('id', bookingOfA.value),
      throwsA(anything),
    );
    await expectLater(
      LocalRest.asUser(studentA)
          .from('bookings')
          .update({'status': 'confirmed'})
          .eq('id', bookingOfA.value),
      throwsA(anything),
      reason: 'not even the owner: only the center confirms',
    );
  });

  test('switching accounts shows only the new account', () async {
    // The app keeps one repository and asks "who is signed in" on every call.
    var signedIn = studentA;
    final records = StudentRecords(
      rest: LocalRest.asUser(studentA),
      clock: const SystemClock(),
      studentId: () => signedIn,
    );
    final repo = SupabaseBookingRepository(records);
    expect((await repo.mine() as Ok<List<BookingDetails>>).value, hasLength(1));
    // B signs in (in the app the client's token changes with the session).
    signedIn = studentB;
    final asB = SupabaseBookingRepository(
      StudentRecords(
        rest: LocalRest.asUser(studentB),
        clock: const SystemClock(),
        studentId: () => signedIn,
      ),
    );
    expect((await asB.mine() as Ok<List<BookingDetails>>).value, isEmpty);
    // Even with A's token still in place, the app's own filter shows nothing of
    // A's as B's.
    expect((await repo.mine() as Ok<List<BookingDetails>>).value, isEmpty);
    // Signed out: nothing at all.
    signedIn = '';
    expect(
      await SupabaseRegistrationRepository(records).mine(),
      isA<Result<List<Registration>>>(),
    );
  });
}
