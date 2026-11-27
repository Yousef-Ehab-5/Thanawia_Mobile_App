import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/notification_rules.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_repositories.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_staff_repositories.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';

// A center's lecture change reaches the students with a place (or a request)
// in that period, and nobody else.

Future<(DemoBookingWorld, List<BookingDetails>)> _booked() async {
  final world = DemoBookingWorld(
    clock: FixedClock(DateTime.utc(2026, 11, 24, 10)),
  );
  final registrations = DemoRegistrationRepository(world);
  await registrations.submit(
    RegistrationSubmission(
      centerId: DemoIds.horizon,
      form: const RegistrationForm(
        studentName: 'Mariam Adel Hassan',
        gradeId: DemoIds.secondary3,
        systemChoice: DecidedSystem(thanaweyaAmma),
        trackId: taScience,
        areaId: shoubraArea,
        guardianName: 'Adel Hassan',
        guardianPhone: '01012345678',
      ),
      consent: ConsentRecord(
        textVersion: 'test',
        givenAt: DateTime.utc(2026, 11, 24, 10),
      ),
      idempotencyKey: 'change-test-registration',
    ),
  );
  final mine = await registrations.mine();
  final reg = (mine as Ok<List<Registration>>).value.single;
  await DemoStaffRepository(world).confirmRegistration(reg.id);
  final period = world.periodIds(DemoIds.omarShoubra)[1];
  await DemoBookingRepository(world).request(
    BookingRequest(
      groupId: DemoIds.omarShoubra,
      periodId: period,
      idempotencyKey: 'change-test-booking',
    ),
  );
  return (world, [for (final d in world.bookings()) d]);
}

void main() {
  test('a moved and a canceled lecture of a booked period', () async {
    final (world, bookings) = await _booked();
    final period = bookings.single.booking.periodId;
    final feed = buildNotifications(
      registrations: const [],
      bookings: bookings,
      groups: const {},
      centerNames: const {},
      now: world.clock.now(),
      lectureChanges: [
        LectureChange(
          periodId: period,
          fromDate: CalendarDate(2026, 12, 6),
          fromStart: ClockTime(18),
          toDate: CalendarDate(2026, 12, 7),
          toStart: ClockTime(16, 30),
          reason: 'Hall maintenance.',
          changedAt: DateTime.utc(2026, 11, 25, 9),
        ),
        LectureChange(
          periodId: period,
          fromDate: CalendarDate(2026, 12, 13),
          fromStart: ClockTime(18),
          toDate: null,
          toStart: null,
          reason: 'Teacher is ill.',
          changedAt: DateTime.utc(2026, 11, 25, 8),
        ),
        // Another period: not this student's.
        LectureChange(
          periodId: const PeriodId('someone-else'),
          fromDate: CalendarDate(2026, 12, 6),
          fromStart: ClockTime(18),
          toDate: null,
          toStart: null,
          reason: 'x',
          changedAt: DateTime.utc(2026, 11, 25, 7),
        ),
      ],
    );
    final changes = [
      for (final n in feed)
        if (n.kind == NotificationKind.lectureChanged) n,
    ];
    expect(changes, hasLength(2));
    expect(changes[0].title, 'Lecture moved');
    expect(
      changes[0].body,
      'Your class: the lecture of Sun 6 Dec, 18:00 moves to Mon 7 Dec, '
      '16:30. Hall maintenance.',
    );
    expect(changes[1].title, 'Lecture canceled');
    expect(
      changes[1].body,
      'Your class: the lecture of Sun 13 Dec, 18:00 is canceled. '
      'Teacher is ill.',
    );
    expect(changes.every((n) => n.bookingId != null), isTrue);
  });

  test('no notice once the booking is no longer active', () async {
    final (world, bookings) = await _booked();
    final period = bookings.single.booking.periodId;
    await DemoStaffRepository(
      world,
    ).rejectBooking(bookings.single.booking.id, 'Full');
    final feed = buildNotifications(
      registrations: const [],
      bookings: world.bookings(),
      groups: const {},
      centerNames: const {},
      now: world.clock.now(),
      lectureChanges: [
        LectureChange(
          periodId: period,
          fromDate: CalendarDate(2026, 12, 6),
          fromStart: ClockTime(18),
          toDate: null,
          toStart: null,
          reason: 'x',
          changedAt: DateTime.utc(2026, 11, 25, 9),
        ),
      ],
    );
    expect(
      feed.where((n) => n.kind == NotificationKind.lectureChanged),
      isEmpty,
    );
  });
}
