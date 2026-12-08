import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/models/schedule_slot.dart';

import '../../helpers/booking_fixtures.dart';

// The booking rules (plan §4.2, §5, §5A): holds and expiry at read time, seat
// availability for the Thanawia quota, freshness, deadlines, overlaps, requests,
// confirmations, sessions, renewals and the Schedule.

void main() {
  final now = fixtureNow;
  final today = fixtureToday;

  group('holds and expiry (RB-3: released at read time)', () {
    test('a pending booking holds a seat until its hold ends, not after', () {
      final booking = bookingFixture(holdHours: 48);
      expect(holdsSeat(booking, now), isTrue);
      expect(
        holdsSeat(booking, now.add(const Duration(hours: 47, minutes: 59))),
        isTrue,
      );
      expect(holdsSeat(booking, now.add(const Duration(hours: 48))), isFalse);
      expect(holdsSeat(booking, now.add(const Duration(days: 5))), isFalse);
    });

    test('confirmed holds a seat; rejected and canceled never do', () {
      expect(
        holdsSeat(bookingFixture(status: BookingStatus.confirmed), now),
        isTrue,
      );
      expect(
        holdsSeat(bookingFixture(status: BookingStatus.rejected), now),
        isFalse,
      );
      expect(
        holdsSeat(bookingFixture(status: BookingStatus.canceled), now),
        isFalse,
      );
    });

    test(
      'an expired pending hold is excluded from the count with no cleanup',
      () {
        final bookings = [
          bookingFixture(id: 'live'),
          bookingFixture(
            id: 'old',
            requestedAt: now.subtract(const Duration(days: 3)),
          ),
          bookingFixture(id: 'sure', status: BookingStatus.confirmed),
          bookingFixture(id: 'no', status: BookingStatus.rejected),
        ];
        expect(seatsConsumed(bookings, now), 2);
      },
    );

    test(
      'the hold ends at the earlier of the hours and the joining deadline',
      () {
        final period = periodFixture(); // first session: 1 Dec, 6 PM Cairo
        final early = holdEnd(requestedAt: now, holdHours: 48, period: period);
        expect(early, now.add(const Duration(hours: 48)));
        final late = DateTime.utc(
          2026,
          11,
          30,
          12,
        ); // 1 day before the deadline
        expect(
          holdEnd(requestedAt: late, holdHours: 48, period: period),
          period.effectiveJoinDeadline,
        );
      },
    );

    test('the view of a booking: expired is never awaiting', () {
      final period = periodFixture();
      final pending = bookingFixture();
      expect(bookingView(pending, period, now), BookingView.awaiting);
      expect(
        bookingView(pending, period, now.add(const Duration(hours: 49))),
        BookingView.expired,
      );
      expect(
        bookingView(
          bookingFixture(status: BookingStatus.confirmed),
          period,
          now,
        ),
        BookingView.confirmed,
      );
      expect(
        bookingView(
          bookingFixture(status: BookingStatus.confirmed),
          period,
          period.endsAt,
        ),
        BookingView.completed,
      );
      expect(
        bookingView(
          bookingFixture(status: BookingStatus.rejected),
          period,
          now,
        ),
        BookingView.rejected,
      );
      expect(
        bookingView(
          bookingFixture(status: BookingStatus.canceled),
          period,
          now,
        ),
        BookingView.canceled,
      );
    });
  });

  group(
    'a hold recorded as expired by the cleanup job still reads Expired',
    () {
      test(
        'canceled by the system with the expiry flag is expired, not canceled',
        () {
          final period = periodFixture();
          final recorded =
              bookingFixture(
                requestedAt: now.subtract(const Duration(days: 4)),
              ).copyWith(
                status: BookingStatus.canceled,
                endedBy: EndedBy.system,
                expiredHold: true,
              );
          expect(bookingView(recorded, period, now), BookingView.expired);
          expect(holdsSeat(recorded, now), isFalse);
          final plain = recorded.copyWith(expiredHold: false);
          expect(bookingView(plain, period, now), BookingView.canceled);
        },
      );
    },
  );

  group('seat availability (the Thanawia quota, plan §5.2)', () {
    SeatAvailability availability({
      BookingPeriod? period,
      GroupBookingConfig? config,
      List<Booking> bookings = const [],
      DateTime? at,
      CalendarDate? onDay,
    }) => periodAvailability(
      period: period ?? periodFixture(),
      config: config ?? configFixture(),
      periodBookings: bookings,
      today: onDay ?? today,
      now: at ?? now,
    );

    test('seats available = quota minus confirmed and live holds', () {
      expect(availability(), const SeatsAvailable(8));
      expect(
        availability(
          bookings: [
            bookingFixture(id: 'a'),
            bookingFixture(id: 'b', status: BookingStatus.confirmed),
          ],
        ),
        const SeatsAvailable(6),
      );
    });

    test('expired holds free their seats before any cleanup', () {
      final bookings = [
        bookingFixture(
          id: 'a',
          requestedAt: now.subtract(const Duration(days: 3)),
        ),
        bookingFixture(
          id: 'b',
          requestedAt: now.subtract(const Duration(days: 9)),
        ),
      ];
      expect(availability(bookings: bookings), const SeatsAvailable(8));
    });

    test('the last seat, then none: "no seats left through Thanawia"', () {
      final period = periodFixture(quota: 1);
      expect(availability(period: period), const SeatsAvailable(1));
      expect(
        availability(period: period, bookings: [bookingFixture()]),
        const NoSeatsLeft(),
      );
      expect(
        availability(period: periodFixture(quota: 0)),
        const NoSeatsLeft(),
      );
    });

    test(
      'a quota confirmation older than 14 days is not fresh; 14 days is',
      () {
        final fresh = periodFixture(quotaConfirmedOn: today.addDays(-14));
        final stale = periodFixture(quotaConfirmedOn: today.addDays(-15));
        expect(availability(period: fresh), const SeatsAvailable(8));
        expect(availability(period: stale), const AvailabilityNotConfirmed());
        expect(
          availability(period: periodFixture(unconfirmed: true)),
          const AvailabilityNotConfirmed(),
        );
      },
    );

    test('closed, ended, not open yet and not enabled each say why', () {
      expect(
        availability(period: periodFixture(bookingsOpen: false)),
        const BookingClosed(ClosedReason.closedByCenter),
      );
      expect(
        availability(
          at: DateTime.utc(2026, 12, 1, 16), // first session starts
        ),
        const BookingClosed(ClosedReason.joiningClosed),
      );
      final period = periodFixture();
      expect(
        availability(period: period, at: period.endsAt),
        const BookingClosed(ClosedReason.ended),
      );
      expect(
        availability(period: periodFixture(opensOn: CalendarDate(2026, 12, 1))),
        NotOpenYet(CalendarDate(2026, 12, 1)),
      );
      expect(
        availability(config: configFixture(enabled: false)),
        const BookingNotEnabled(),
      );
      expect(
        availability(config: configFixture(confirmingParty: false)),
        const BookingNotEnabled(),
      );
    });

    test(
      'a later joining deadline keeps booking open after the first session',
      () {
        final period = periodFixture(
          joinDeadline: DateTime.utc(2026, 12, 8, 12),
        );
        expect(
          availability(period: period, at: DateTime.utc(2026, 12, 2, 12)),
          const SeatsAvailable(8),
        );
        expect(
          availability(period: period, at: DateTime.utc(2026, 12, 8, 12)),
          const BookingClosed(ClosedReason.joiningClosed),
        );
      },
    );
  });

  group('cancellation deadline (RB-4, plan §5A.4)', () {
    final period = periodFixture(); // first session 1 Dec 18:00 Cairo = 16:00Z
    final deadline = DateTime.utc(2026, 11, 30, 16);

    test('the deadline is the first session minus 24 hours (or more)', () {
      expect(cancellationDeadline(period, 24), deadline);
      expect(cancellationDeadline(period, 48), DateTime.utc(2026, 11, 29, 16));
      // A first lecture moved earlier keeps the promised time; one moved later
      // gives more.
      final promised = period.firstSessionStartsAt.add(const Duration(days: 7));
      expect(
        cancellationDeadline(period, 24, promisedFirstStart: promised),
        promised.subtract(const Duration(hours: 24)),
      );
      expect(
        cancellationDeadline(
          period,
          24,
          promisedFirstStart: period.firstSessionStartsAt.subtract(
            const Duration(days: 7),
          ),
        ),
        deadline,
      );
    });

    test('a live pending request can always be canceled', () {
      expect(
        cancellationDecision(bookingFixture(), period, now, 24),
        const CancelAllowed(),
      );
    });

    test('an expired request has nothing to cancel', () {
      final expired = bookingFixture(
        requestedAt: now.subtract(const Duration(days: 4)),
      );
      expect(
        cancellationDecision(expired, period, now, 24),
        const NotCancelable(),
      );
    });

    test(
      'a confirmed booking: allowed up to the deadline, then contact the center',
      () {
        final confirmed = bookingFixture(status: BookingStatus.confirmed);
        expect(
          cancellationDecision(confirmed, period, deadline, 24),
          const CancelAllowed(),
        );
        expect(
          cancellationDecision(
            confirmed,
            period,
            deadline.add(const Duration(minutes: 1)),
            24,
          ),
          const ContactCenterToCancel(ContactReason.deadlinePassed),
        );
      },
    );

    test('once the period has started it cannot be canceled in the app', () {
      final confirmed = bookingFixture(status: BookingStatus.confirmed);
      expect(
        cancellationDecision(
          confirmed,
          period,
          DateTime.utc(2026, 12, 1, 16),
          24,
        ),
        const ContactCenterToCancel(ContactReason.periodStarted),
      );
      expect(
        cancellationDecision(confirmed, period, DateTime.utc(2026, 12, 20), 24),
        const ContactCenterToCancel(ContactReason.periodStarted),
      );
    });

    test(
      'a course already started: no cancellation; before the start: 24 hours',
      () {
        final course = periodFixture(
          id: 'course',
          kind: PeriodKind.course,
          startsOn: CalendarDate(2026, 12, 6),
          endsOn: CalendarDate(2027, 2, 28),
          opensOn: CalendarDate(2026, 11, 1),
        );
        final confirmed = bookingFixture(
          status: BookingStatus.confirmed,
          period: 'course',
        );
        expect(
          cancellationDecision(
            confirmed,
            course,
            DateTime.utc(2026, 12, 4),
            24,
          ),
          const CancelAllowed(),
        );
        expect(
          cancellationDecision(
            confirmed,
            course,
            DateTime.utc(2027, 1, 10),
            24,
          ),
          const ContactCenterToCancel(ContactReason.periodStarted),
        );
      },
    );

    test(
      'rejected, canceled and completed bookings have nothing to cancel',
      () {
        for (final status in [BookingStatus.rejected, BookingStatus.canceled]) {
          expect(
            cancellationDecision(
              bookingFixture(status: status),
              period,
              now,
              24,
            ),
            const NotCancelable(),
          );
        }
        expect(
          cancellationDecision(
            bookingFixture(status: BookingStatus.confirmed),
            period,
            period.endsAt,
            24,
          ),
          const NotCancelable(),
        );
      },
    );

    test(
      'each month is separate: canceling December leaves November alone',
      () {
        final november = periodFixture(
          id: 'nov',
          startsOn: CalendarDate(2026, 11, 1),
          label: 'November 2026',
          opensOn: CalendarDate(2026, 10, 18),
        );
        // Mid-November: November has started (not cancelable), December can be.
        final mid = DateTime.utc(2026, 11, 20, 10);
        final inNovember = bookingFixture(
          id: 'n',
          status: BookingStatus.confirmed,
          period: 'nov',
        );
        final inDecember = bookingFixture(
          id: 'd',
          status: BookingStatus.confirmed,
        );
        expect(
          cancellationDecision(inNovember, november, mid, 24),
          const ContactCenterToCancel(ContactReason.periodStarted),
        );
        expect(
          cancellationDecision(inDecember, periodFixture(), mid, 24),
          const CancelAllowed(),
        );
      },
    );
  });

  group('overlap (plan §5A.3)', () {
    test('periods of the same group that share a date overlap', () {
      final month = periodFixture();
      final course = periodFixture(
        id: 'course',
        kind: PeriodKind.course,
        startsOn: CalendarDate(2026, 12, 20),
        endsOn: CalendarDate(2027, 2, 20),
      );
      expect(periodsOverlap(month, course), isTrue);
      expect(periodsOverlap(course, month), isTrue);
    });

    test('consecutive months do not overlap', () {
      final dec = periodFixture();
      final jan = periodFixture(id: 'jan', startsOn: CalendarDate(2027, 1, 1));
      expect(periodsOverlap(dec, jan), isFalse);
    });

    test('periods of different groups never overlap', () {
      final other = periodFixture(groupId: const OfferingId('other'));
      expect(periodsOverlap(periodFixture(), other), isFalse);
    });
  });

  group('requesting a booking', () {
    BookingRefusal? check({
      GroupBookingConfig? config,
      BookingPeriod? period,
      SeatAvailability availability = const SeatsAvailable(5),
      RegistrationGate gate = RegistrationGate.confirmed,
      List<(Booking, BookingPeriod)> mine = const [],
      DateTime? at,
    }) => checkBookingRequest(
      config: config ?? configFixture(),
      period: period ?? periodFixture(),
      availability: availability,
      gate: gate,
      studentBookings: mine,
      now: at ?? now,
    );

    test('allowed when everything is in order', () {
      expect(check(), isNull);
    });

    test(
      'real bookings are refused where they are not enabled (D1, RB-16)',
      () {
        expect(
          check(config: configFixture(enabled: false)),
          BookingRefusal.notEnabled,
        );
        expect(
          check(config: configFixture(confirmingParty: false)),
          BookingRefusal.notEnabled,
        );
      },
    );

    test(
      'registration: none or canceled needs it; rejected blocks; pending waits',
      () {
        expect(
          check(gate: RegistrationGate.none),
          BookingRefusal.registrationRequired,
        );
        expect(
          check(gate: RegistrationGate.canceled),
          BookingRefusal.registrationRequired,
        );
        expect(
          check(gate: RegistrationGate.rejected),
          BookingRefusal.registrationNotApproved,
        );
        expect(check(gate: RegistrationGate.pending), isNull);
        expect(check(gate: RegistrationGate.notRequired), isNull);
      },
    );

    test('a student cannot book the same period twice', () {
      final period = periodFixture();
      expect(
        check(mine: [(bookingFixture(), period)]),
        BookingRefusal.alreadyBooked,
      );
      expect(
        check(
          mine: [(bookingFixture(status: BookingStatus.confirmed), period)],
        ),
        BookingRefusal.alreadyBooked,
      );
    });

    test(
      'an expired hold, a rejected or a canceled booking never blocks a new one',
      () {
        final period = periodFixture();
        final expired = bookingFixture(
          requestedAt: now.subtract(const Duration(days: 4)),
        );
        expect(check(mine: [(expired, period)]), isNull);
        expect(
          check(
            mine: [(bookingFixture(status: BookingStatus.rejected), period)],
          ),
          isNull,
        );
        expect(
          check(
            mine: [(bookingFixture(status: BookingStatus.canceled), period)],
          ),
          isNull,
        );
      },
    );

    test('overlapping periods of the same group are refused', () {
      final course = periodFixture(
        id: 'course',
        kind: PeriodKind.course,
        startsOn: CalendarDate(2026, 12, 20),
        endsOn: CalendarDate(2027, 2, 20),
      );
      expect(
        check(
          mine: [
            (
              bookingFixture(
                id: 'c',
                period: 'course',
                status: BookingStatus.confirmed,
              ),
              course,
            ),
          ],
        ),
        BookingRefusal.overlapping,
      );
    });

    test('consecutive months can both be booked', () {
      final jan = periodFixture(id: 'jan', startsOn: CalendarDate(2027, 1, 1));
      expect(
        check(
          period: jan,
          mine: [
            (bookingFixture(status: BookingStatus.confirmed), periodFixture()),
          ],
        ),
        isNull,
      );
    });

    test('each availability state maps to its refusal', () {
      expect(check(availability: const NoSeatsLeft()), BookingRefusal.noSeats);
      expect(
        check(availability: const AvailabilityNotConfirmed()),
        BookingRefusal.availabilityNotConfirmed,
      );
      expect(
        check(availability: NotOpenYet(CalendarDate(2026, 12, 1))),
        BookingRefusal.notOpenYet,
      );
      expect(
        check(availability: const BookingClosed(ClosedReason.joiningClosed)),
        BookingRefusal.joiningClosed,
      );
      expect(
        check(availability: const BookingClosed(ClosedReason.ended)),
        BookingRefusal.periodEnded,
      );
      expect(
        check(availability: const BookingClosed(ClosedReason.closedByCenter)),
        BookingRefusal.closedByCenter,
      );
    });

    test(
      'the duplicate message wins over "no seats" when the student holds the last seat',
      () {
        final period = periodFixture(quota: 1);
        expect(
          check(
            period: period,
            availability: const NoSeatsLeft(),
            mine: [(bookingFixture(), period)],
          ),
          BookingRefusal.alreadyBooked,
        );
      },
    );
  });

  group('staff decisions on a booking', () {
    final period = periodFixture();

    test('confirm fixes the period sessions on the booking', () {
      final result = confirmBooking(
        bookingFixture(),
        period,
        gate: RegistrationGate.confirmed,
        now: now,
      );
      final booking = (result as BookingDecided).booking;
      expect(booking.status, BookingStatus.confirmed);
      expect(booking.sessions, period.sessions);
      expect(booking.decidedAt, now);
    });

    test(
      'an expired hold cannot be confirmed or rejected, before cleanup too',
      () {
        final expired = bookingFixture(
          requestedAt: now.subtract(const Duration(days: 4)),
        );
        expect(
          confirmBooking(
            expired,
            period,
            gate: RegistrationGate.confirmed,
            now: now,
          ),
          const BookingDecisionRefused(ConfirmRefusal.expired),
        );
        expect(
          rejectBooking(expired, reason: 'No', now: now),
          const BookingDecisionRefused(ConfirmRefusal.expired),
        );
      },
    );

    test('only a pending booking can be decided', () {
      for (final status in BookingStatus.values.where(
        (s) => s != BookingStatus.pending,
      )) {
        expect(
          confirmBooking(
            bookingFixture(status: status),
            period,
            gate: RegistrationGate.confirmed,
            now: now,
          ),
          const BookingDecisionRefused(ConfirmRefusal.notPending),
        );
      }
    });

    test(
      'a booking needing a registration cannot be confirmed before it is',
      () {
        for (final gate in [
          RegistrationGate.pending,
          RegistrationGate.none,
          RegistrationGate.rejected,
          RegistrationGate.canceled,
        ]) {
          expect(
            confirmBooking(bookingFixture(), period, gate: gate, now: now),
            const BookingDecisionRefused(
              ConfirmRefusal.registrationNotConfirmed,
            ),
          );
        }
        expect(
          confirmBooking(
            bookingFixture(),
            period,
            gate: RegistrationGate.notRequired,
            now: now,
          ),
          isA<BookingDecided>(),
        );
      },
    );

    test('reject records the reason; cancel records who and why', () {
      final rejected =
          (rejectBooking(bookingFixture(), reason: ' Full ', now: now)
                  as BookingDecided)
              .booking;
      expect(rejected.status, BookingStatus.rejected);
      expect(rejected.reason, 'Full');
      final canceled = canceledBooking(
        bookingFixture(status: BookingStatus.confirmed),
        by: EndedBy.center,
        now: now,
        reason: 'Group closed',
      );
      expect(canceled.status, BookingStatus.canceled);
      expect(canceled.endedBy, EndedBy.center);
      expect(canceled.reason, 'Group closed');
    });
  });

  group('sessions of a period (plan §5A.2)', () {
    List<String> days(List<PeriodSession> s) => [
      for (final x in s) '${x.date.day}',
    ];

    test('December 2026 on Sunday and Tuesday has nine sessions', () {
      final sessions = generateSessions(
        slots: fixtureSlots,
        startsOn: CalendarDate(2026, 12, 1),
        endsOn: CalendarDate(2026, 12, 31),
      );
      expect(days(sessions), [
        '1',
        '6',
        '8',
        '13',
        '15',
        '20',
        '22',
        '27',
        '29',
      ]);
      expect(sessions.first.start, ClockTime(18));
      expect(sessions.first.end, ClockTime(19, 30));
    });

    test(
      'holidays are removed and make-up sessions added, sorted, no duplicates',
      () {
        final makeUp = PeriodSession(
          date: CalendarDate(2026, 12, 10),
          start: ClockTime(17),
          end: ClockTime(18, 30),
        );
        final sessions = generateSessions(
          slots: fixtureSlots,
          startsOn: CalendarDate(2026, 12, 1),
          endsOn: CalendarDate(2026, 12, 31),
          removedDates: {CalendarDate(2026, 12, 8)},
          added: [makeUp, makeUp],
        );
        expect(days(sessions), [
          '1',
          '6',
          '10',
          '13',
          '15',
          '20',
          '22',
          '27',
          '29',
        ]);
      },
    );

    test('a slot is used only on the days it is current', () {
      final slots = [
        ScheduleSlot(
          day: Weekday.sunday,
          start: ClockTime(18),
          end: ClockTime(19),
          validFrom: CalendarDate(2026, 12, 10),
          validUntil: CalendarDate(2026, 12, 20),
        ),
      ];
      final sessions = generateSessions(
        slots: slots,
        startsOn: CalendarDate(2026, 12, 1),
        endsOn: CalendarDate(2026, 12, 31),
      );
      expect(days(sessions), ['13', '20']);
    });

    test('a range with no matching day gives no sessions', () {
      expect(
        generateSessions(
          slots: fixtureSlots,
          startsOn: CalendarDate(2026, 12, 2),
          endsOn: CalendarDate(2026, 12, 5),
        ),
        isEmpty,
      );
    });
  });

  group('renewal (no automatic renewal, no priority)', () {
    final dec = periodFixture();
    final jan = periodFixture(
      id: 'jan',
      startsOn: CalendarDate(2027, 1, 1),
      label: 'January 2027',
    );

    test(
      'the next month is offered once its booking has opened (14 days ahead)',
      () {
        expect(
          renewalPeriod(
            current: dec,
            groupPeriods: [dec, jan],
            today: CalendarDate(2026, 12, 18),
          ),
          jan,
        );
        expect(
          renewalPeriod(
            current: dec,
            groupPeriods: [dec, jan],
            today: CalendarDate(2026, 12, 17),
          ),
          isNull,
        );
      },
    );

    test(
      'nothing is offered for a course, another group or no later month',
      () {
        final course = periodFixture(id: 'course', kind: PeriodKind.course);
        expect(
          renewalPeriod(
            current: course,
            groupPeriods: [course, jan],
            today: CalendarDate(2027, 1, 5),
          ),
          isNull,
        );
        expect(
          renewalPeriod(
            current: dec,
            groupPeriods: [dec],
            today: CalendarDate(2026, 12, 25),
          ),
          isNull,
        );
        final other = periodFixture(
          id: 'x',
          groupId: const OfferingId('other'),
          startsOn: CalendarDate(2027, 1, 1),
        );
        expect(
          renewalPeriod(
            current: dec,
            groupPeriods: [dec, other],
            today: CalendarDate(2027, 1, 2),
          ),
          isNull,
        );
      },
    );
  });

  group('the Schedule (RB-14)', () {
    test('confirmed sessions are listed by time; past ones apart', () {
      final period = periodFixture();
      final confirmed = bookingFixture(
        status: BookingStatus.confirmed,
        sessions: period.sessions,
      );
      final at = DateTime.utc(2026, 12, 7, 12);
      final schedule = buildSchedule(
        bookings: [detailsFixture(confirmed, period, now: at)],
        registrations: const [],
        now: at,
      );
      expect(schedule.past.map((s) => s.session.date.day), [6, 1]);
      expect(schedule.upcoming.map((s) => s.session.date.day), [
        8,
        13,
        15,
        20,
        22,
        27,
        29,
      ]);
    });

    test('pending requests wait separately and are never sessions', () {
      final period = periodFixture();
      final schedule = buildSchedule(
        bookings: [detailsFixture(bookingFixture(), period)],
        registrations: const [],
        now: now,
      );
      expect(schedule.awaiting, hasLength(1));
      expect(schedule.upcoming, isEmpty);
    });

    test('an expired hold is shown as expired, never awaiting', () {
      final period = periodFixture();
      final expired = bookingFixture(
        requestedAt: now.subtract(const Duration(days: 4)),
      );
      final schedule = buildSchedule(
        bookings: [detailsFixture(expired, period)],
        registrations: const [],
        now: now,
      );
      expect(schedule.awaiting, isEmpty);
      expect(schedule.pastAndCanceled.single.view, BookingView.expired);
    });

    test('rejected and canceled bookings go to past and canceled', () {
      final period = periodFixture();
      final schedule = buildSchedule(
        bookings: [
          detailsFixture(
            bookingFixture(id: 'r', status: BookingStatus.rejected),
            period,
          ),
          detailsFixture(
            bookingFixture(id: 'c', status: BookingStatus.canceled),
            period,
          ),
        ],
        registrations: const [],
        now: now,
      );
      expect(schedule.pastAndCanceled, hasLength(2));
      expect(schedule.upcoming, isEmpty);
    });

    test(
      'an expired quota confirmation never hides a confirmed booking or its sessions',
      () {
        final stale = periodFixture(quotaConfirmedOn: today.addDays(-60));
        final confirmed = bookingFixture(
          status: BookingStatus.confirmed,
          sessions: stale.sessions,
        );
        // New bookings are blocked...
        expect(
          periodAvailability(
            period: stale,
            config: configFixture(),
            periodBookings: [confirmed],
            today: today,
            now: now,
          ),
          const AvailabilityNotConfirmed(),
        );
        // ...but the confirmed booking and its sessions stay in the Schedule.
        final schedule = buildSchedule(
          bookings: [detailsFixture(confirmed, stale)],
          registrations: const [],
          now: now,
        );
        expect(schedule.upcoming, hasLength(9));
        expect(schedule.pastAndCanceled, isEmpty);
      },
    );

    test(
      'registrations: pending waits; rejected and "correction requested" need attention',
      () {
        final schedule = buildSchedule(
          bookings: const [],
          registrations: [
            registrationFixture(id: 'p'),
            registrationFixture(id: 'x', status: RegistrationStatus.rejected),
            registrationFixture(id: 'c', correction: 'Please fix the phone'),
            registrationFixture(id: 'ok', status: RegistrationStatus.confirmed),
          ],
          now: now,
        );
        expect(schedule.awaitingRegistrations.map((r) => r.id.value), ['p']);
        expect(schedule.needsAttention.map((r) => r.id.value), ['x', 'c']);
      },
    );

    test('an empty schedule is empty', () {
      expect(
        buildSchedule(
          bookings: const [],
          registrations: const [],
          now: now,
        ).isEmpty,
        isTrue,
      );
    });
  });
}
