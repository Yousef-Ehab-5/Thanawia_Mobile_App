import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_booking_world.dart';
import 'package:thanawia/data/demo/demo_guard.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_rules.dart';

import '../../helpers/booking_fixtures.dart';

// The demo simulation itself: fictional, labelled, isolated, refused in release
// builds, and its simulated staff controls (plan §10, FR-21).

DemoBookingWorld _world([DateTime? at]) =>
    DemoBookingWorld(clock: FixedClock(at ?? DateTime.utc(2026, 11, 24, 10)));

/// A registration at the demo center (the fixtures' own center is a different one).
RegistrationSubmission _submission() => RegistrationSubmission(
  centerId: DemoIds.horizon,
  form: formFixture(),
  consent: fixtureConsent,
  idempotencyKey: 'k-reg',
);

void main() {
  group('isolation', () {
    test('release builds refuse the demo simulation (DS-9)', () {
      expect(
        () => DemoBookingWorld(
          clock: FixedClock(DateTime.utc(2026, 11, 24, 10)),
          releaseBuild: true,
        ),
        throwsA(isA<DemoDataNotAllowedError>()),
      );
    });

    test('everything in it is flagged as demo', () {
      final world = _world();
      for (final group in [
        DemoIds.omarShoubra,
        DemoIds.mariamShoubraRegular,
        DemoIds.ahmedAinShams,
        DemoIds.omarOnline,
      ]) {
        final info = world.group(group)!;
        expect(info.config.isDemo, isTrue);
        for (final offer in info.offers) {
          expect(offer.period.isDemo, isTrue);
        }
      }
      expect(world.overview(DemoIds.horizon)!.policy.isDemo, isTrue);
    });

    test('the student is a labelled simulated student, not an account', () {
      expect(DemoStudent.name, 'Demo Student');
      expect(DemoStudent.id.value, 'demo-student');
    });

    test(
      'other (fictional) students\' bookings are never the student\'s own',
      () {
        final world = _world();
        final period = world.periodIds(DemoIds.omarShoubra)[1];
        world.takeSeatsByOthers(period, 3);
        expect(world.bookings(), isEmpty);
        expect(world.schedule().isEmpty, isTrue);
        expect(
          world
              .group(DemoIds.omarShoubra)!
              .offers
              .firstWhere((o) => o.period.id == period)
              .availability,
          const SeatsAvailable(5),
        );
      },
    );
  });

  group('the seeded world', () {
    test('periods cover the states a review needs', () {
      final world = _world();
      SeatAvailability of(OfferingId group, int index) {
        final info = world.group(group)!;
        return info.offers[index].availability;
      }

      expect(
        of(DemoIds.omarShoubra, 0),
        const BookingClosed(ClosedReason.joiningClosed),
      );
      expect(of(DemoIds.omarShoubra, 1), const SeatsAvailable(8));
      expect(of(DemoIds.omarShoubra, 2), isA<NotOpenYet>());
      expect(of(DemoIds.mariamShoubraRegular, 0), const SeatsAvailable(1));
      expect(of(DemoIds.mariamShoubraRevision, 0), const NoSeatsLeft());
      expect(of(DemoIds.ahmedShoubra, 0), const AvailabilityNotConfirmed());
      expect(of(DemoIds.ahmedAinShams, 0), const SeatsAvailable(10));
      expect(of(DemoIds.ahmedOnline, 0), const BookingNotEnabled());
    });

    test('the course has a defined session list and price unit', () {
      final period = _world()
          .group(DemoIds.ahmedAinShams)!
          .offers
          .single
          .period;
      expect(period.kind, PeriodKind.course);
      expect(period.sessions.length, greaterThan(6));
      expect(period.startsOn.day, 1);
      expect(period.price.piasters, 240000);
    });

    test('a month period includes exactly the sessions of its month', () {
      final world = _world();
      final period = world.group(DemoIds.omarShoubra)!.offers[1].period;
      expect(period.kind, PeriodKind.month);
      expect(period.startsOn, CalendarDate(2026, 12, 1));
      expect(period.endsOn, CalendarDate(2026, 12, 31));
      for (final s in period.sessions) {
        expect(s.date.month, 12);
      }
      expect(period.opensOn, CalendarDate(2026, 11, 17));
    });

    test('with an earlier "today" the next month is not open yet', () {
      final world = _world(DateTime.utc(2026, 11, 10, 10));
      expect(
        world.group(DemoIds.omarShoubra)!.offers[1].availability,
        NotOpenYet(CalendarDate(2026, 11, 17)),
      );
    });

    test('the registration window follows the academic year of "today"', () {
      final policy = _world().overview(DemoIds.horizon)!.policy;
      expect(policy.year.label, '2026–2027');
      expect(policy.isOpenOn(CalendarDate(2026, 11, 24)), isTrue);
      final spring = _world(
        DateTime.utc(2027, 3, 1, 10),
      ).overview(DemoIds.horizon)!.policy;
      expect(spring.year.label, '2026–2027');
    });
  });

  group('simulated staff controls', () {
    test('the demo clock advances and resets', () {
      final world = _world();
      final before = world.clock.now();
      world.advanceClock(const Duration(hours: 5));
      expect(world.clock.now(), before.add(const Duration(hours: 5)));
      world.reset();
      expect(world.clock.now(), before);
    });

    test('a quota cannot fall below the seats already consumed', () {
      final world = _world();
      final period = world.periodIds(DemoIds.omarShoubra)[1];
      world.takeSeatsByOthers(period, 3);
      expect(world.setQuota(period, 2), isFalse);
      expect(world.periodById(period)!.quota, 8);
      expect(world.setQuota(period, 3), isTrue);
      expect(world.periodById(period)!.quota, 3);
      expect(
        world.group(DemoIds.omarShoubra)!.offers[1].availability,
        const NoSeatsLeft(),
      );
    });

    test(
      'confirming the quota refreshes it; marking it stale blocks new bookings',
      () {
        final world = _world();
        final period = world.periodIds(DemoIds.ahmedShoubra).single;
        expect(
          world.group(DemoIds.ahmedShoubra)!.offers.single.availability,
          const AvailabilityNotConfirmed(),
        );
        world.confirmQuota(period);
        expect(
          world.group(DemoIds.ahmedShoubra)!.offers.single.availability,
          const SeatsAvailable(6),
        );
        world.markQuotaStale(period);
        expect(
          world.group(DemoIds.ahmedShoubra)!.offers.single.availability,
          const AvailabilityNotConfirmed(),
        );
      },
    );

    test('closing a period stops new bookings only', () {
      final world = _world();
      final period = world.periodIds(DemoIds.omarShoubra)[1];
      world.setBookingsOpen(period, open: false);
      expect(
        world.group(DemoIds.omarShoubra)!.offers[1].availability,
        const BookingClosed(ClosedReason.closedByCenter),
      );
      world.setBookingsOpen(period, open: true);
      expect(
        world.group(DemoIds.omarShoubra)!.offers[1].availability,
        const SeatsAvailable(8),
      );
    });

    test('a request made on stale terms books nothing; current terms book', () {
      final world = _world();
      final period = world.periodIds(DemoIds.omarShoubra)[1];
      final real = world.periodById(period)!;
      final registration =
          (world.submit(_submission()) as RegistrationAccepted).registration;
      world.confirmRegistration(registration.id);
      BookingOutcome ask(String key, {Money? price, int? sessions}) =>
          world.requestBooking(
            BookingRequest(
              groupId: DemoIds.omarShoubra,
              periodId: period,
              idempotencyKey: key,
              expectedPrice: price,
              expectedSessions: sessions,
            ),
          );

      expect(
        ask('stale-price', price: Money.piasters(real.price.piasters - 100)),
        const BookingRefused(BookingRefusal.termsChanged),
      );
      expect(
        ask('stale-count', sessions: real.sessionCount + 1),
        const BookingRefused(BookingRefusal.termsChanged),
      );
      expect(world.bookings(), isEmpty);
      final ok = ask('current', price: real.price, sessions: real.sessionCount);
      expect(ok, isA<BookingRequested>());
      final booking = (ok as BookingRequested).booking;
      expect(booking.agreedPrice, real.price);
      expect(booking.agreedSessionCount, real.sessionCount);
    });

    test(
      'a canceled session leaves the period and the confirmed booking; a make-up joins them',
      () {
        final world = _world();
        final period = world.periodIds(DemoIds.omarShoubra)[1];
        final first = world.periodById(period)!.sessions.first;
        // Register and book, then confirm both through the simulated staff.
        final registration =
            (world.submit(_submission()) as RegistrationAccepted).registration;
        world.confirmRegistration(registration.id);
        final booking =
            (world.requestBooking(
                      BookingRequest(
                        groupId: DemoIds.omarShoubra,
                        periodId: period,
                        idempotencyKey: 'k',
                      ),
                    )
                    as BookingRequested)
                .booking;
        world.confirmBookingByCenter(booking.id);
        final count = world.periodById(period)!.sessions.length;

        expect(world.cancelSession(period, first.date), isTrue);
        expect(world.periodById(period)!.sessions, hasLength(count - 1));
        expect(world.bookingById(booking.id)!.sessions, hasLength(count - 1));

        final makeUp = PeriodSession(
          date: first.date.addDays(2),
          start: ClockTime(17),
          end: ClockTime(18, 30),
        );
        expect(world.addSession(period, makeUp), isTrue);
        expect(world.bookingById(booking.id)!.sessions, contains(makeUp));
        expect(
          world.addSession(
            period,
            PeriodSession(
              date: CalendarDate(2030, 1, 1),
              start: ClockTime(9),
              end: ClockTime(10),
            ),
          ),
          isFalse,
        );
      },
    );

    test(
      'a window that is closed refuses registrations; a higher limit is configurable',
      () {
        final world = _world();
        world.setRegistrationWindowOpen(DemoIds.horizon, open: false);
        expect(
          world
              .overview(DemoIds.horizon)!
              .policy
              .isOpenOn(CalendarDate(2026, 11, 24)),
          isFalse,
        );
        world.setRegistrationWindowOpen(DemoIds.horizon, open: true);
        expect(
          world
              .overview(DemoIds.horizon)!
              .policy
              .isOpenOn(CalendarDate(2026, 11, 24)),
          isTrue,
        );
        world.setSubmissionLimit(DemoIds.horizon, 5);
        expect(world.overview(DemoIds.horizon)!.allowance.limit, 5);
      },
    );

    test(
      'reset returns to the seeded world and forgets every simulated record',
      () {
        final world = _world();
        world.submit(_submission());
        expect(world.registrations(), hasLength(1));
        world.reset();
        expect(world.registrations(), isEmpty);
        expect(world.bookings(), isEmpty);
      },
    );
  });
}
