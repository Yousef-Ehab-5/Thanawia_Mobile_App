import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/booking_repository.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/registration/registration_rules.dart';

import 'booking_fixtures.dart';

// The CONTRACT of the registration, booking and Schedule repositories
// (ADR-001 amendment A1.3): one suite that every implementation must pass. The
// Demo implementation runs it now; the Supabase implementations (step B7) must
// pass it unchanged, which is what keeps the demo experience and the real one
// the same.
//
// Staff decisions and the passing of time are not part of the student's
// repositories, so the suite reaches them through [ContractStaff]: the demo
// implements it with its simulated controls, the real implementation will use
// the staff functions of the test database.

/// The ids of a prepared scenario (a center with periods in several states).
final class ContractScenario {
  const ContractScenario({
    required this.centerId,
    required this.group,
    required this.openPeriod,
    required this.startedPeriod,
    required this.notYetOpenPeriod,
    required this.lastSeatGroup,
    required this.lastSeatPeriod,
    required this.staleQuotaGroup,
    required this.staleQuotaPeriod,
    required this.notEnabledGroup,
    required this.notEnabledPeriod,
    required this.noRegistrationGroup,
    required this.noRegistrationPeriod,
  });

  /// A center that takes registrations.
  final CenterId centerId;

  /// A group of that center with an open period (several seats, fresh quota), a
  /// period that has already started, and the next month, which opens 14 days
  /// before it starts (after the suite has moved time forward).
  final OfferingId group;
  final PeriodId openPeriod;
  final PeriodId startedPeriod;
  final PeriodId notYetOpenPeriod;

  /// A group whose open period has exactly one seat.
  final OfferingId lastSeatGroup;
  final PeriodId lastSeatPeriod;

  /// A group whose seat-quota confirmation is older than 14 days.
  final OfferingId staleQuotaGroup;
  final PeriodId staleQuotaPeriod;

  /// A group that takes no bookings (no confirming party).
  final OfferingId notEnabledGroup;
  final PeriodId notEnabledPeriod;

  /// An online group with a confirming party and no center, so no registration.
  final OfferingId noRegistrationGroup;
  final PeriodId noRegistrationPeriod;
}

/// What an implementation provides to the suite.
abstract interface class ContractHarness {
  ContractScenario get scenario;
  RegistrationRepository get registrations;
  BookingRepository get bookings;
  ScheduleRepository get schedule;
  ContractStaff get staff;

  /// The implementation's own notion of "now" (the demo's moves with the demo
  /// clock).
  Clock get clock;
}

/// Staff decisions and passing time, outside the student's repositories.
abstract interface class ContractStaff {
  Future<RegistrationOutcome> confirmRegistration(
    RegistrationId id, {
    int? version,
  });
  Future<RegistrationOutcome> rejectRegistration(
    RegistrationId id,
    String reason, {
    int? version,
  });
  Future<RegistrationOutcome> returnForCorrection(
    RegistrationId id,
    String message,
  );
  Future<RegistrationOutcome> applyCorrection(RegistrationId id);
  Future<void> allowAnotherSubmission(CenterId centerId);
  Future<void> setRegistrationWindowOpen({required bool open});
  Future<BookingDecision> confirmBooking(BookingId id);
  Future<void> cancelBookingByCenter(BookingId id, String reason);

  /// Other students take [count] confirmed seats of [period].
  Future<void> takeSeatsByOthers(PeriodId period, int count);
  Future<void> markQuotaStale(PeriodId period);
  Future<void> confirmQuota(PeriodId period);
  Future<void> advance(Duration by);

  /// The cleanup job: records expired holds. Nothing may depend on it.
  Future<int> runExpiryCleanup();
}

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => fail('Expected Ok, got $failure'),
};

Registration _registered(RegistrationOutcome outcome) => switch (outcome) {
  RegistrationAccepted(:final registration) => registration,
  RegistrationRefused(:final reason) => fail('Refused: $reason'),
};

RegistrationRefusal _refusedRegistration(RegistrationOutcome outcome) =>
    switch (outcome) {
      RegistrationRefused(:final reason) => reason,
      RegistrationAccepted() => fail('Expected a refusal'),
    };

Booking _requested(BookingOutcome outcome) => switch (outcome) {
  BookingRequested(:final booking) => booking,
  BookingRefused(:final reason) => fail('Refused: $reason'),
};

BookingRefusal _refusedBooking(BookingOutcome outcome) => switch (outcome) {
  BookingRefused(:final reason) => reason,
  BookingRequested() => fail('Expected a refusal'),
};

int _keys = 0;
String _key() => 'contract-key-${_keys++}';

/// Registers the whole suite for one implementation. [build] returns a fresh
/// harness for every test.
void registrationBookingContract(
  String implementation,
  FutureOr<ContractHarness> Function() build, {
  String? skip,
}) {
  group('registration and booking contract: $implementation', skip: skip, () {
    late ContractHarness h;
    late ContractScenario s;
    setUp(() async {
      h = await build();
      s = h.scenario;
    });

    Future<Registration> register({
      RegistrationForm? form,
      RegistrationId? previous,
    }) async => _registered(
      _ok(
        await h.registrations.submit(
          RegistrationSubmission(
            centerId: s.centerId,
            form: form ?? formFixture(),
            consent: ConsentRecord(
              textVersion: 'contract-1',
              givenAt: h.clock.now(),
            ),
            idempotencyKey: _key(),
            previousId: previous,
          ),
        ),
      ),
    );

    Future<Registration> registerAndConfirm() async {
      final reg = await register();
      return _registered(await h.staff.confirmRegistration(reg.id));
    }

    Future<Booking> book(
      PeriodId period, {
      OfferingId? group,
      String? key,
    }) async => _requested(
      _ok(
        await h.bookings.request(
          BookingRequest(
            groupId: group ?? s.group,
            periodId: period,
            idempotencyKey: key ?? _key(),
          ),
        ),
      ),
    );

    Future<BookingRefusal> bookRefused(
      PeriodId period, {
      OfferingId? group,
    }) async => _refusedBooking(
      _ok(
        await h.bookings.request(
          BookingRequest(
            groupId: group ?? s.group,
            periodId: period,
            idempotencyKey: _key(),
          ),
        ),
      ),
    );

    Future<BookingDetails> details(BookingId id) async =>
        _ok(await h.bookings.get(id));

    Future<PeriodOffer> offer(OfferingId group, PeriodId period) async {
      final info = _ok(await h.bookings.group(group));
      return info.offers.firstWhere((o) => o.period.id == period);
    }

    group('registration', () {
      test(
        'the student starts with nothing, the limit shown, the window open',
        () async {
          final overview = _ok(await h.registrations.overview(s.centerId));
          expect(overview.active, isNull);
          expect(overview.latest, isNull);
          expect(overview.allowance.used, 0);
          expect(overview.allowance.limit, greaterThanOrEqualTo(1));
          expect(overview.policy.enabled, isTrue);
          expect(_ok(await h.registrations.mine()), isEmpty);
        },
      );

      test(
        'a submission becomes pending, never confirmed, and is listed',
        () async {
          final reg = await register();
          expect(reg.status, RegistrationStatus.pending);
          expect(reg.versionNumber, 1);
          expect(_ok(await h.registrations.get(reg.id)).id, reg.id);
          expect(_ok(await h.registrations.mine()).single.id, reg.id);
          final overview = _ok(await h.registrations.overview(s.centerId));
          expect(overview.active?.id, reg.id);
          expect(overview.allowance.used, 1);
        },
      );

      test(
        'a retry with the same key returns the same registration; another key is a duplicate',
        () async {
          final submission = RegistrationSubmission(
            centerId: s.centerId,
            form: formFixture(),
            consent: ConsentRecord(
              textVersion: 'contract-1',
              givenAt: h.clock.now(),
            ),
            idempotencyKey: 'retry-key',
          );
          final first = _registered(
            _ok(await h.registrations.submit(submission)),
          );
          final again = _registered(
            _ok(await h.registrations.submit(submission)),
          );
          expect(again.id, first.id);
          expect(_ok(await h.registrations.mine()), hasLength(1));
          expect(
            _refusedRegistration(
              _ok(
                await h.registrations.submit(
                  RegistrationSubmission(
                    centerId: s.centerId,
                    form: formFixture(),
                    consent: ConsentRecord(
                      textVersion: 'contract-1',
                      givenAt: h.clock.now(),
                    ),
                    idempotencyKey: _key(),
                  ),
                ),
              ),
            ),
            RegistrationRefusal.alreadyActive,
          );
        },
      );

      test('an invalid form creates nothing and says which field', () async {
        final outcome = _ok(
          await h.registrations.submit(
            RegistrationSubmission(
              centerId: s.centerId,
              form: formFixture(guardianPhone: '123'),
              consent: ConsentRecord(
                textVersion: 'contract-1',
                givenAt: h.clock.now(),
              ),
              idempotencyKey: _key(),
            ),
          ),
        );
        expect(_refusedRegistration(outcome), RegistrationRefusal.invalidForm);
        expect(
          (outcome as RegistrationRefused).issues.single.field,
          FormField.guardianPhone,
        );
        expect(_ok(await h.registrations.mine()), isEmpty);
      });

      test('a closed window takes no registration', () async {
        await h.staff.setRegistrationWindowOpen(open: false);
        expect(
          _refusedRegistration(
            _ok(
              await h.registrations.submit(
                RegistrationSubmission(
                  centerId: s.centerId,
                  form: formFixture(),
                  consent: ConsentRecord(
                    textVersion: 'contract-1',
                    givenAt: h.clock.now(),
                  ),
                  idempotencyKey: _key(),
                ),
              ),
            ),
          ),
          RegistrationRefusal.windowClosed,
        );
      });

      test(
        'editing a pending application makes a new version; a decision on the old one is refused',
        () async {
          final reg = await register();
          final v2 = _registered(
            _ok(
              await h.registrations.edit(
                reg.id,
                formFixture(school: 'New school'),
              ),
            ),
          );
          expect(v2.versionNumber, 2);
          expect(v2.status, RegistrationStatus.pending);
          expect(v2.versions.first.form.school, isNull);
          expect(
            _refusedRegistration(
              await h.staff.confirmRegistration(reg.id, version: 1),
            ),
            RegistrationRefusal.versionConflict,
          );
          expect(
            _registered(
              await h.staff.confirmRegistration(reg.id, version: 2),
            ).status,
            RegistrationStatus.confirmed,
          );
        },
      );

      test(
        'return for correction blocks confirmation until the student resubmits',
        () async {
          final reg = await register();
          final returned = _registered(
            await h.staff.returnForCorrection(reg.id, 'Fix the phone'),
          );
          expect(returned.correctionRequested, isTrue);
          expect(returned.status, RegistrationStatus.pending);
          expect(
            _refusedRegistration(await h.staff.confirmRegistration(reg.id)),
            RegistrationRefusal.correctionPending,
          );
          final fixed = _registered(
            _ok(
              await h.registrations.resubmitForReview(
                reg.id,
                formFixture(guardianPhone: '01112345678'),
              ),
            ),
          );
          expect(fixed.correctionRequested, isFalse);
          expect(fixed.versionNumber, 2);
          expect(
            _registered(await h.staff.confirmRegistration(reg.id)).status,
            RegistrationStatus.confirmed,
          );
        },
      );

      test(
        'rejection is final; resubmission is a new linked application',
        () async {
          final reg = await register();
          final rejected = _registered(
            await h.staff.rejectRegistration(reg.id, 'Wrong grade'),
          );
          expect(rejected.status, RegistrationStatus.rejected);
          expect(rejected.decisionReason, 'Wrong grade');
          final again = await register(previous: reg.id, form: reg.form);
          expect(again.id, isNot(reg.id));
          expect(again.previousId, reg.id);
          expect(again.status, RegistrationStatus.pending);
          expect(_ok(await h.registrations.mine()), hasLength(2));
        },
      );

      test(
        'at the limit the student can ask for another submission, and staff can allow it',
        () async {
          final limit = _ok(
            await h.registrations.overview(s.centerId),
          ).allowance.limit;
          for (var i = 0; i < limit; i++) {
            final reg = await register();
            await h.staff.rejectRegistration(reg.id, 'Rejected $i');
          }
          final blocked = _ok(await h.registrations.overview(s.centerId));
          expect(blocked.allowance.exhausted, isTrue);
          expect(
            _refusedRegistration(
              _ok(
                await h.registrations.submit(
                  RegistrationSubmission(
                    centerId: s.centerId,
                    form: formFixture(),
                    consent: ConsentRecord(
                      textVersion: 'contract-1',
                      givenAt: h.clock.now(),
                    ),
                    idempotencyKey: _key(),
                  ),
                ),
              ),
            ),
            RegistrationRefusal.submissionLimitReached,
          );
          // Not a dead end: the student asks, staff allow, the student corrects.
          final asked = _ok(
            await h.registrations.requestRetry(
              s.centerId,
              message: 'Typo in the phone',
            ),
          );
          expect(asked, isA<RetryRequested>());
          expect(
            _ok(
              await h.registrations.overview(s.centerId),
            ).retryRequest?.isOpen,
            isTrue,
          );
          await h.staff.allowAnotherSubmission(s.centerId);
          final after = _ok(await h.registrations.overview(s.centerId));
          expect(after.allowance.exhausted, isFalse);
          expect(after.retryRequest, isNull);
          expect((await register()).status, RegistrationStatus.pending);
        },
      );

      test('a retry request is refused when it is not needed', () async {
        final outcome = _ok(await h.registrations.requestRetry(s.centerId));
        expect((outcome as RetryRefused).reason, RetryRefusal.notNeeded);
      });

      test(
        'the student can cancel a pending registration and register again',
        () async {
          final reg = await register();
          expect(
            _registered(_ok(await h.registrations.cancel(reg.id))).status,
            RegistrationStatus.canceled,
          );
          expect((await register()).status, RegistrationStatus.pending);
        },
      );

      test(
        'after confirmation contact details change directly; other fields by request',
        () async {
          final reg = await registerAndConfirm();
          final updated = _registered(
            _ok(
              await h.registrations.updateContact(
                reg.id,
                const ContactDetails(
                  guardianPhone: '01112345678',
                  school: 'Other school',
                ),
              ),
            ),
          );
          expect(updated.versionNumber, 2);
          expect(updated.form.guardianPhone, '01112345678');
          expect(updated.form.studentName, reg.form.studentName);

          final asked = _ok(
            await h.registrations.requestCorrection(
              reg.id,
              formFixture(name: 'Corrected Name'),
              'My name was misspelled',
            ),
          );
          expect(asked, isA<CorrectionRequested>());
          final applied = _registered(await h.staff.applyCorrection(reg.id));
          expect(applied.form.studentName, 'Corrected Name');
          expect(applied.versionNumber, 3);
          expect(applied.status, RegistrationStatus.confirmed);
        },
      );

      test('the fee never changes the status', () async {
        final reg = await register();
        expect(reg.feeStatus, anyOf(FeeStatus.due, FeeStatus.notApplicable));
        final confirmed = _registered(
          await h.staff.confirmRegistration(reg.id),
        );
        expect(confirmed.status, RegistrationStatus.confirmed);
        expect(confirmed.feeStatus, reg.feeStatus);
      });

      test('another center is unknown', () async {
        expect(
          await h.registrations.overview(const CenterId('no-such-center')),
          isA<Err<RegistrationOverview>>(),
        );
      });
    });

    group('booking', () {
      test(
        'a group lists its periods with availability, deadlines and the hold',
        () async {
          final info = _ok(await h.bookings.group(s.group));
          expect(info.config.bookable, isTrue);
          expect(info.registrationGate, RegistrationGate.none);
          final open = info.offers.firstWhere(
            (o) => o.period.id == s.openPeriod,
          );
          expect(open.availability, isA<SeatsAvailable>());
          expect(
            open.cancelDeadline,
            open.period.firstSessionStartsAt.subtract(
              const Duration(hours: 24),
            ),
          );
          expect(open.holdHours, greaterThanOrEqualTo(12));
          expect(open.period.sessions, isNotEmpty);
          expect(
            info.offers
                .firstWhere((o) => o.period.id == s.startedPeriod)
                .availability,
            const BookingClosed(ClosedReason.joiningClosed),
          );
          expect(
            info.offers
                .firstWhere((o) => o.period.id == s.notYetOpenPeriod)
                .availability,
            isA<NotOpenYet>(),
          );
        },
      );

      test(
        'a group that needs registration refuses a student who has none',
        () async {
          expect(
            await bookRefused(s.openPeriod),
            BookingRefusal.registrationRequired,
          );
        },
      );

      test(
        'with a pending registration the booking is accepted as pending and waits',
        () async {
          await register();
          final booking = await book(s.openPeriod);
          expect(booking.status, BookingStatus.pending);
          expect(booking.holdEndsAt.isAfter(h.clock.now()), isTrue);
          final d = await details(booking.id);
          expect(d.view, BookingView.awaiting);
          expect(d.awaitingRegistration, isTrue);
          // It holds a seat now.
          final after = await offer(s.group, s.openPeriod);
          expect(after.studentBookingId, booking.id);
        },
      );

      test(
        'staff cannot confirm before the registration is confirmed; after, the sessions are fixed',
        () async {
          final reg = await register();
          final booking = await book(s.openPeriod);
          expect(
            (await h.staff.confirmBooking(booking.id) as BookingDecisionRefused)
                .reason,
            ConfirmRefusal.registrationNotConfirmed,
          );
          await h.staff.confirmRegistration(reg.id);
          final decided =
              await h.staff.confirmBooking(booking.id) as BookingDecided;
          expect(decided.booking.status, BookingStatus.confirmed);
          final d = await details(booking.id);
          expect(d.view, BookingView.confirmed);
          expect(
            d.sessions,
            (await offer(s.group, s.openPeriod)).period.sessions,
          );
        },
      );

      test(
        'the same key is the same booking; another request for the same period is a duplicate',
        () async {
          await register();
          final first = await book(s.openPeriod, key: 'same-key');
          final again = await book(s.openPeriod, key: 'same-key');
          expect(again.id, first.id);
          expect(_ok(await h.bookings.mine()), hasLength(1));
          expect(await bookRefused(s.openPeriod), BookingRefusal.alreadyBooked);
        },
      );

      test(
        'consecutive months can both be booked once the next one opens',
        () async {
          await registerAndConfirm();
          final first = await book(s.openPeriod);
          await h.staff.confirmBooking(first.id);
          expect(
            await bookRefused(s.notYetOpenPeriod),
            BookingRefusal.notOpenYet,
          );
          // 14 days before the next month, its booking opens (RB-22).
          await h.staff.advance(const Duration(days: 25));
          await h.staff.confirmQuota(s.notYetOpenPeriod);
          final second = await book(s.notYetOpenPeriod);
          expect(second.status, BookingStatus.pending);
          expect(_ok(await h.bookings.mine()), hasLength(2));
        },
      );

      test(
        'a period that has started, or is not open yet, is refused',
        () async {
          await registerAndConfirm();
          expect(
            await bookRefused(s.startedPeriod),
            BookingRefusal.joiningClosed,
          );
          expect(
            await bookRefused(s.notYetOpenPeriod),
            BookingRefusal.notOpenYet,
          );
        },
      );

      test(
        'a group that takes no bookings refuses them (real bookings stay off until D1)',
        () async {
          await registerAndConfirm();
          expect(
            await bookRefused(s.notEnabledPeriod, group: s.notEnabledGroup),
            BookingRefusal.notEnabled,
          );
          expect(
            await h.bookings.group(const OfferingId('no-such-group')),
            isA<Err<GroupBookingInfo>>(),
          );
        },
      );

      test('an online group without a center needs no registration', () async {
        final booking = await book(
          s.noRegistrationPeriod,
          group: s.noRegistrationGroup,
        );
        expect(booking.status, BookingStatus.pending);
      });

      test(
        'the last seat goes to one student; then "no seats left through Thanawia"',
        () async {
          await registerAndConfirm();
          expect(
            (await offer(s.lastSeatGroup, s.lastSeatPeriod)).availability,
            const SeatsAvailable(1),
          );
          await h.staff.takeSeatsByOthers(s.lastSeatPeriod, 1);
          expect(
            (await offer(s.lastSeatGroup, s.lastSeatPeriod)).availability,
            const NoSeatsLeft(),
          );
          expect(
            await bookRefused(s.lastSeatPeriod, group: s.lastSeatGroup),
            BookingRefusal.noSeats,
          );
          expect(
            _ok(await h.bookings.mine()),
            isEmpty,
            reason: 'nothing half-created',
          );
        },
      );

      test('a stale quota confirmation blocks new bookings only', () async {
        await registerAndConfirm();
        final confirmed = await book(s.openPeriod);
        await h.staff.confirmBooking(confirmed.id);
        await h.staff.markQuotaStale(s.openPeriod);
        // New booking of the stale period by someone else would be refused:
        expect(
          (await offer(s.group, s.openPeriod)).availability,
          const AvailabilityNotConfirmed(),
        );
        expect(
          await bookRefused(s.staleQuotaPeriod, group: s.staleQuotaGroup),
          BookingRefusal.availabilityNotConfirmed,
        );
        // ...but the confirmed booking and its Schedule entries stay.
        expect((await details(confirmed.id)).view, BookingView.confirmed);
        final schedule = _ok(await h.schedule.schedule());
        expect(schedule.upcoming, isNotEmpty);
        expect(schedule.pastAndCanceled, isEmpty);
      });

      test(
        'an expired hold is released at read time, before any cleanup, and reads Expired',
        () async {
          await registerAndConfirm();
          final booking = await book(s.lastSeatPeriod, group: s.lastSeatGroup);
          expect(
            (await offer(s.lastSeatGroup, s.lastSeatPeriod)).availability,
            const NoSeatsLeft(),
          );
          expect((await details(booking.id)).view, BookingView.awaiting);

          await h.staff.advance(const Duration(hours: 49));

          // No cleanup has run, yet:
          expect((await details(booking.id)).view, BookingView.expired);
          expect(
            (await offer(s.lastSeatGroup, s.lastSeatPeriod)).availability,
            const SeatsAvailable(1),
            reason: 'the seat is free again',
          );
          expect(
            (await h.staff.confirmBooking(booking.id) as BookingDecisionRefused)
                .reason,
            ConfirmRefusal.expired,
          );
          final schedule = _ok(await h.schedule.schedule());
          expect(schedule.awaiting, isEmpty);
          expect(schedule.pastAndCanceled.single.view, BookingView.expired);

          // The cleanup only records it; the view stays Expired.
          expect(await h.staff.runExpiryCleanup(), 1);
          expect((await details(booking.id)).view, BookingView.expired);
          // The student can request again.
          expect(
            (await book(s.lastSeatPeriod, group: s.lastSeatGroup)).status,
            BookingStatus.pending,
          );
        },
      );

      test(
        'the hold end is shown and never later than the joining deadline',
        () async {
          await registerAndConfirm();
          final booking = await book(s.openPeriod);
          final period = (await offer(s.group, s.openPeriod)).period;
          expect(
            !booking.holdEndsAt.isAfter(period.effectiveJoinDeadline),
            isTrue,
          );
          expect(booking.holdEndsAt.isAfter(booking.requestedAt), isTrue);
        },
      );

      test(
        'cancel: a pending request any time; a confirmed booking until the deadline, then never in the app',
        () async {
          await registerAndConfirm();
          final pending = await book(s.openPeriod);
          expect(
            _ok(await h.bookings.cancel(pending.id)),
            isA<BookingCanceled>(),
          );
          expect((await details(pending.id)).view, BookingView.canceled);

          final confirmed = await book(s.openPeriod);
          await h.staff.confirmBooking(confirmed.id);
          final deadline = (await details(confirmed.id)).cancelDeadline;
          await h.staff.advance(
            deadline.add(const Duration(minutes: 1)).difference(h.clock.now()),
          );
          final refused =
              _ok(await h.bookings.cancel(confirmed.id)) as CancelRefused;
          expect(
            refused.decision,
            const ContactCenterToCancel(ContactReason.deadlinePassed),
          );
          expect((await details(confirmed.id)).view, BookingView.confirmed);
        },
      );

      test('canceling the registration cancels its bookings', () async {
        final reg = await registerAndConfirm();
        final booking = await book(s.openPeriod);
        await h.staff.confirmBooking(booking.id);
        await h.registrations.cancel(reg.id);
        expect((await details(booking.id)).view, BookingView.canceled);
      });

      test(
        'a rejected registration rejects the booking that waited on it',
        () async {
          final reg = await register();
          final booking = await book(s.openPeriod);
          await h.staff.rejectRegistration(reg.id, 'Not approved');
          expect((await details(booking.id)).view, BookingView.rejected);
        },
      );

      test('a center can cancel a confirmed booking with a reason', () async {
        await registerAndConfirm();
        final booking = await book(s.openPeriod);
        await h.staff.confirmBooking(booking.id);
        await h.staff.cancelBookingByCenter(booking.id, 'Group closed');
        final d = await details(booking.id);
        expect(d.view, BookingView.canceled);
        expect(d.booking.reason, 'Group closed');
        expect(d.booking.endedBy, EndedBy.center);
      });
    });

    group('the Schedule', () {
      test('it starts empty', () async {
        expect(_ok(await h.schedule.schedule()).isEmpty, isTrue);
      });

      test(
        'pending requests and registrations wait apart; confirmed sessions are scheduled',
        () async {
          final reg = await register();
          final booking = await book(s.openPeriod);
          var schedule = _ok(await h.schedule.schedule());
          expect(schedule.awaiting.single.booking.id, booking.id);
          expect(schedule.awaitingRegistrations.single.id, reg.id);
          expect(
            schedule.upcoming,
            isEmpty,
            reason: 'pending is never a session',
          );

          await h.staff.confirmRegistration(reg.id);
          await h.staff.confirmBooking(booking.id);
          schedule = _ok(await h.schedule.schedule());
          expect(schedule.awaiting, isEmpty);
          expect(schedule.upcoming, isNotEmpty);
          expect(
            schedule.upcoming.map((x) => x.session.startsAt),
            orderedEquals(
              [...schedule.upcoming.map((x) => x.session.startsAt)]..sort(),
            ),
          );
        },
      );

      test('a rejected registration needs attention', () async {
        final reg = await register();
        await h.staff.rejectRegistration(reg.id, 'No');
        final schedule = _ok(await h.schedule.schedule());
        expect(schedule.needsAttention.single.id, reg.id);
      });
    });
  });
}
