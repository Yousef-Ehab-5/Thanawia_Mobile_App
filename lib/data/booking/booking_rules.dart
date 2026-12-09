import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/models/schedule_slot.dart';

// The booking rules as pure functions (R2, R4, R5, plan §4.2, §5, §5A). The
// server enforces the same rules under a lock and is authoritative; these let
// the app and the demo behave identically and be tested without any I/O.
//
// The most important rule: **an expired hold counts for nothing, at read time**,
// whether or not any cleanup job has run (RB-3, owner decision 24 Nov 2026). Every
// function that counts seats, checks duplicates or decides goes through
// [holdsSeat], so expiry is applied consistently.

/// How long a seat-quota confirmation stays fresh (RB-11).
const int quotaFreshnessDays = 14;

/// A month's booking opens this many days before it starts (RB-22).
const int monthOpensDaysBefore = 14;

/// Why a booking request was refused. Refusals are **normal outcomes**, not
/// failures (ADR-001 amendment A1.3).
enum BookingRefusal {
  groupNotFound,
  periodNotFound,

  /// Bookings are not enabled for this group (no agreement, no confirming
  /// party, or switched off): real bookings stay disabled until D1 and a written
  /// agreement exist.
  notEnabled,

  /// The group needs the student's registration at the center first.
  registrationRequired,

  /// The registration was rejected: the booking cannot proceed.
  registrationNotApproved,
  notOpenYet,
  joiningClosed,
  periodEnded,
  closedByCenter,

  /// The seat-quota confirmation is missing or older than 14 days: new bookings
  /// are blocked (existing confirmed bookings are never affected).
  availabilityNotConfirmed,

  /// No seats are left **through Thanawia** (the center may have places through
  /// other channels).
  noSeats,

  /// The student already holds a booking of this period.
  alreadyBooked,

  /// The student already holds a booking of the same group whose dates overlap.
  overlapping,

  /// A session of this period overlaps in time with a session of another class
  /// the student already holds (a different teacher, the same hours).
  timeConflict,

  /// The price or the lectures changed after the student reviewed them. Nothing
  /// was booked: the student reviews the updated package and asks again.
  termsChanged,
}

/// The result of requesting a booking.
sealed class BookingOutcome with ValueEquality {
  const BookingOutcome();
}

/// The request was accepted and is **pending**.
final class BookingRequested extends BookingOutcome {
  const BookingRequested(this.booking);

  final Booking booking;

  @override
  List<Object?> get props => [booking];
}

/// The request was refused for [reason]; nothing was created.
final class BookingRefused extends BookingOutcome {
  const BookingRefused(this.reason);

  final BookingRefusal reason;

  @override
  List<Object?> get props => [reason];
}

/// What the student's registration allows a booking to do.
enum RegistrationGate {
  notRequired,
  none,
  pending,
  confirmed,
  rejected,
  canceled,
}

/// Why staff cannot confirm a booking.
enum ConfirmRefusal {
  notPending,
  expired,
  registrationNotConfirmed,
  notFound,

  /// The seat re-check at confirmation failed (the quota was lowered or filled
  /// since the request): the server's last line against overbooking.
  noSeats,

  /// A rejection needs a reason for the student.
  reasonRequired,
}

/// The result of a staff decision on a booking.
sealed class BookingDecision with ValueEquality {
  const BookingDecision();
}

final class BookingDecided extends BookingDecision {
  const BookingDecided(this.booking);

  final Booking booking;

  @override
  List<Object?> get props => [booking];
}

final class BookingDecisionRefused extends BookingDecision {
  const BookingDecisionRefused(this.reason);

  final ConfirmRefusal reason;

  @override
  List<Object?> get props => [reason];
}

/// Why a booking cannot be canceled in the app.
enum ContactReason { periodStarted, deadlinePassed }

/// Whether the student can cancel a booking in the app (plan §5A.4).
sealed class CancelDecision with ValueEquality {
  const CancelDecision();
}

/// Cancel now.
final class CancelAllowed extends CancelDecision {
  const CancelAllowed();

  @override
  List<Object?> get props => const [];
}

/// Not in the app: "Contact the center to cancel".
final class ContactCenterToCancel extends CancelDecision {
  const ContactCenterToCancel(this.reason);

  final ContactReason reason;

  @override
  List<Object?> get props => [reason];
}

/// Nothing to cancel (already rejected, canceled, expired or completed).
final class NotCancelable extends CancelDecision {
  const NotCancelable();

  @override
  List<Object?> get props => const [];
}

/// The result of canceling a booking.
sealed class CancelOutcome with ValueEquality {
  const CancelOutcome();
}

final class BookingCanceled extends CancelOutcome {
  const BookingCanceled(this.booking);

  final Booking booking;

  @override
  List<Object?> get props => [booking];
}

final class CancelRefused extends CancelOutcome {
  const CancelRefused(this.decision);

  /// Never [CancelAllowed].
  final CancelDecision decision;

  @override
  List<Object?> get props => [decision];
}

// ---------------------------------------------------------------- seats

/// Whether [booking] holds a seat at [now]: a confirmed booking, or a pending
/// one **whose hold has not ended**. An expired hold holds nothing, even before
/// any cleanup job has recorded it.
bool holdsSeat(Booking booking, DateTime now) => switch (booking.status) {
  BookingStatus.confirmed => true,
  BookingStatus.pending => now.isBefore(booking.holdEndsAt),
  BookingStatus.rejected || BookingStatus.canceled => false,
};

/// The seats consumed in one period at [now] (confirmed bookings and live
/// holds).
int seatsConsumed(Iterable<Booking> periodBookings, DateTime now) =>
    periodBookings.where((b) => holdsSeat(b, now)).length;

/// What the student sees for [booking] at [now] (derived, never stored): a
/// pending booking whose hold has ended is **expired**, never "awaiting".
BookingView bookingView(Booking booking, BookingPeriod period, DateTime now) =>
    switch (booking.status) {
      BookingStatus.pending =>
        now.isBefore(booking.holdEndsAt)
            ? BookingView.awaiting
            : BookingView.expired,
      BookingStatus.confirmed =>
        !now.isBefore(period.endsAt)
            ? BookingView.completed
            : BookingView.confirmed,
      BookingStatus.rejected => BookingView.rejected,
      BookingStatus.canceled =>
        booking.expiredHold ? BookingView.expired : BookingView.canceled,
    };

/// When a new pending booking stops holding its seat: the earlier of the
/// center's hold and the period's joining deadline (R2 §6).
DateTime holdEnd({
  required DateTime requestedAt,
  required int holdHours,
  required BookingPeriod period,
}) {
  final byHours = requestedAt.add(Duration(hours: holdHours));
  final deadline = period.effectiveJoinDeadline;
  return byHours.isBefore(deadline) ? byHours : deadline;
}

/// What the student may be told about [period]'s seats at [now] (plan §5.2).
///
/// A count exists only while the center's quota confirmation is fresh; a stale
/// or missing confirmation **blocks new bookings and nothing else**: it never
/// hides a confirmed booking (those do not use this function).
SeatAvailability periodAvailability({
  required BookingPeriod period,
  required GroupBookingConfig config,
  required Iterable<Booking> periodBookings,
  required CalendarDate today,
  required DateTime now,
}) {
  if (!config.bookable) return const BookingNotEnabled();
  if (!period.bookingsOpen) {
    return const BookingClosed(ClosedReason.closedByCenter);
  }
  if (!now.isBefore(period.endsAt)) {
    return const BookingClosed(ClosedReason.ended);
  }
  if (today.isBefore(period.opensOn)) return NotOpenYet(period.opensOn);
  if (!now.isBefore(period.effectiveJoinDeadline)) {
    return const BookingClosed(ClosedReason.joiningClosed);
  }
  final confirmed = period.quotaConfirmedOn;
  if (confirmed == null || confirmed.daysUntil(today) > quotaFreshnessDays) {
    return const AvailabilityNotConfirmed();
  }
  final left = period.quota - seatsConsumed(periodBookings, now);
  return left > 0 ? SeatsAvailable(left) : const NoSeatsLeft();
}

// ---------------------------------------------------------------- deadlines

/// The last instant the student can cancel in the app (plan §5A.4): the first
/// session's start minus [noticeHours] (at least 24). A first lecture moved
/// earlier after the seat was requested does not shorten it: the later of the
/// current start and [promisedFirstStart] counts.
DateTime cancellationDeadline(
  BookingPeriod period,
  int noticeHours, {
  DateTime? promisedFirstStart,
}) {
  var first = period.firstSessionStartsAt;
  if (promisedFirstStart != null && promisedFirstStart.isAfter(first)) {
    first = promisedFirstStart;
  }
  return first.subtract(Duration(hours: noticeHours));
}

/// Whether a booking can be canceled in the app now (plan §5A.4):
/// - a pending request: any time while it is live;
/// - a confirmed booking: until the deadline; **never once the period has
///   started** (monthly renewals and courses already started included);
/// - anything else: nothing to cancel.
CancelDecision cancellationDecision(
  Booking booking,
  BookingPeriod period,
  DateTime now,
  int noticeHours,
) {
  switch (bookingView(booking, period, now)) {
    case BookingView.awaiting:
      return const CancelAllowed();
    case BookingView.confirmed:
      if (!now.isBefore(period.firstSessionStartsAt)) {
        return const ContactCenterToCancel(ContactReason.periodStarted);
      }
      if (now.isAfter(cancellationDeadline(period, noticeHours))) {
        return const ContactCenterToCancel(ContactReason.deadlinePassed);
      }
      return const CancelAllowed();
    case BookingView.rejected ||
        BookingView.canceled ||
        BookingView.expired ||
        BookingView.completed:
      return const NotCancelable();
  }
}

// ---------------------------------------------------------------- requests

/// Whether two periods of the same group share a date (plan §5A.3).
bool periodsOverlap(BookingPeriod a, BookingPeriod b) =>
    a.groupId == b.groupId &&
    a.startsOn.isOnOrBefore(b.endsOn) &&
    b.startsOn.isOnOrBefore(a.endsOn);

/// The registration gate for a booking: what the student's registration at the
/// center allows. [registration] is the student's active registration for the
/// year, or else the latest one.
RegistrationGate registrationGate({
  required GroupBookingConfig config,
  required Registration? registration,
}) {
  if (!config.requiresRegistration) return RegistrationGate.notRequired;
  if (registration == null) return RegistrationGate.none;
  return switch (registration.status) {
    RegistrationStatus.pending => RegistrationGate.pending,
    RegistrationStatus.confirmed => RegistrationGate.confirmed,
    RegistrationStatus.rejected => RegistrationGate.rejected,
    RegistrationStatus.canceled => RegistrationGate.canceled,
  };
}

/// Why a booking request must be refused; `null` = allowed. The order is the
/// order a student should be told: enabled, registration, duplicate, overlap,
/// then the period's availability.
///
/// [studentBookings] are the student's bookings of the same group with their
/// periods; **expired holds are ignored**, so an expired request never blocks a
/// new one.
BookingRefusal? checkBookingRequest({
  required GroupBookingConfig config,
  required BookingPeriod period,
  required SeatAvailability availability,
  required RegistrationGate gate,
  required Iterable<(Booking, BookingPeriod)> studentBookings,
  required DateTime now,
}) {
  if (!config.bookable) return BookingRefusal.notEnabled;
  switch (gate) {
    case RegistrationGate.none || RegistrationGate.canceled:
      return BookingRefusal.registrationRequired;
    case RegistrationGate.rejected:
      return BookingRefusal.registrationNotApproved;
    case RegistrationGate.notRequired ||
        RegistrationGate.pending ||
        RegistrationGate.confirmed:
      break;
  }
  for (final (booking, other) in studentBookings) {
    if (!holdsSeat(booking, now)) continue;
    if (other.id == period.id) return BookingRefusal.alreadyBooked;
  }
  for (final (booking, other) in studentBookings) {
    if (!holdsSeat(booking, now)) continue;
    if (other.id != period.id && periodsOverlap(other, period)) {
      return BookingRefusal.overlapping;
    }
  }
  return switch (availability) {
    SeatsAvailable() => null,
    NoSeatsLeft() => BookingRefusal.noSeats,
    AvailabilityNotConfirmed() => BookingRefusal.availabilityNotConfirmed,
    NotOpenYet() => BookingRefusal.notOpenYet,
    BookingNotEnabled() => BookingRefusal.notEnabled,
    BookingClosed(:final reason) => switch (reason) {
      ClosedReason.joiningClosed => BookingRefusal.joiningClosed,
      ClosedReason.ended => BookingRefusal.periodEnded,
      ClosedReason.closedByCenter => BookingRefusal.closedByCenter,
    },
  };
}

/// A new pending booking.
Booking newBooking({
  required BookingId id,
  required StudentId studentId,
  required BookingPeriod period,
  required String idempotencyKey,
  required DateTime now,
  required int holdHours,
  bool isDemo = false,
}) => Booking(
  id: id,
  studentId: studentId,
  groupId: period.groupId,
  periodId: period.id,
  status: BookingStatus.pending,
  requestedAt: now,
  holdEndsAt: holdEnd(requestedAt: now, holdHours: holdHours, period: period),
  idempotencyKey: idempotencyKey,
  agreedPrice: period.price,
  agreedSessionCount: period.sessionCount,
  isDemo: isDemo,
);

/// Staff confirm a pending booking (R6). Refused when it is not pending, when
/// its hold **has expired** (even before cleanup ran), or when the registration
/// it needs is not confirmed. The period's sessions are fixed on the booking.
BookingDecision confirmBooking(
  Booking booking,
  BookingPeriod period, {
  required RegistrationGate gate,
  required DateTime now,
}) {
  if (booking.status != BookingStatus.pending) {
    return const BookingDecisionRefused(ConfirmRefusal.notPending);
  }
  if (!now.isBefore(booking.holdEndsAt)) {
    return const BookingDecisionRefused(ConfirmRefusal.expired);
  }
  if (gate != RegistrationGate.notRequired &&
      gate != RegistrationGate.confirmed) {
    return const BookingDecisionRefused(
      ConfirmRefusal.registrationNotConfirmed,
    );
  }
  return BookingDecided(
    booking.copyWith(
      status: BookingStatus.confirmed,
      sessions: period.sessions,
      decidedAt: now,
    ),
  );
}

/// Staff reject a pending booking with a reason the student sees. An expired
/// hold cannot be decided.
BookingDecision rejectBooking(
  Booking booking, {
  required String reason,
  required DateTime now,
}) {
  if (booking.status != BookingStatus.pending) {
    return const BookingDecisionRefused(ConfirmRefusal.notPending);
  }
  if (!now.isBefore(booking.holdEndsAt)) {
    return const BookingDecisionRefused(ConfirmRefusal.expired);
  }
  return BookingDecided(
    booking.copyWith(
      status: BookingStatus.rejected,
      reason: reason.trim(),
      endedBy: EndedBy.center,
      decidedAt: now,
    ),
  );
}

/// Cancels a booking (student, center or the system). Callers apply
/// [cancellationDecision] for the student's own cancellations.
Booking canceledBooking(
  Booking booking, {
  required EndedBy by,
  required DateTime now,
  String? reason,
}) => booking.copyWith(
  status: BookingStatus.canceled,
  endedBy: by,
  reason: reason?.trim(),
  decidedAt: now,
);

// ---------------------------------------------------------------- sessions

/// The sessions of a period: the group's weekly [slots] on every date from
/// [startsOn] to [endsOn] on which a slot is current, minus [removedDates]
/// (holidays, canceled sessions) plus [added] make-up sessions (plan §5A.2).
/// Sorted, without duplicates.
List<PeriodSession> generateSessions({
  required Iterable<ScheduleSlot> slots,
  required CalendarDate startsOn,
  required CalendarDate endsOn,
  Set<CalendarDate> removedDates = const {},
  Iterable<PeriodSession> added = const [],
}) {
  final sessions = <PeriodSession>{...added};
  for (final date in datesFromTo(startsOn, endsOn)) {
    if (removedDates.contains(date)) continue;
    for (final slot in slots) {
      if (slot.day == date.weekday && slot.isCurrentOn(date)) {
        sessions.add(
          PeriodSession(date: date, start: slot.start, end: slot.end),
        );
      }
    }
  }
  return sessions.toList()..sort();
}

/// The period that follows [current] for a **Renew** shortcut: the next month of
/// the same group, once its booking has opened (plan §5A.3). `null` when there
/// is none or it is not open yet. There is no automatic renewal and no priority.
BookingPeriod? renewalPeriod({
  required BookingPeriod current,
  required Iterable<BookingPeriod> groupPeriods,
  required CalendarDate today,
}) {
  if (current.kind != PeriodKind.month) return null;
  BookingPeriod? next;
  for (final p in groupPeriods) {
    if (p.groupId != current.groupId ||
        p.kind != PeriodKind.month ||
        !p.startsOn.isAfter(current.endsOn)) {
      continue;
    }
    if (next == null || p.startsOn.isBefore(next.startsOn)) next = p;
  }
  if (next == null || today.isBefore(next.opensOn)) return null;
  return next;
}

// ---------------------------------------------------------------- schedule

/// The Schedule tab's content at [now] (R5 §3, RB-14): confirmed sessions by
/// time; pending requests (live holds only) separately; **expired holds under
/// "past and canceled", never awaiting**; confirmed bookings and their sessions
/// are never hidden by anything about seat availability.
ScheduleSnapshot buildSchedule({
  required Iterable<BookingDetails> bookings,
  required Iterable<Registration> registrations,
  required DateTime now,
}) {
  final upcoming = <ScheduledSession>[];
  final past = <ScheduledSession>[];
  final awaiting = <BookingDetails>[];
  final pastAndCanceled = <BookingDetails>[];

  for (final details in bookings) {
    switch (details.view) {
      case BookingView.confirmed || BookingView.completed:
        for (final session in details.sessions) {
          final scheduled = ScheduledSession(
            bookingId: details.booking.id,
            groupId: details.booking.groupId,
            periodLabel: details.period.label,
            session: session,
          );
          (session.endsAt.isAfter(now) ? upcoming : past).add(scheduled);
        }
      case BookingView.awaiting:
        awaiting.add(details);
      case BookingView.rejected || BookingView.canceled || BookingView.expired:
        pastAndCanceled.add(details);
    }
  }
  upcoming.sort((a, b) => a.session.startsAt.compareTo(b.session.startsAt));
  past.sort((a, b) => b.session.startsAt.compareTo(a.session.startsAt));
  awaiting.sort((a, b) => a.booking.holdEndsAt.compareTo(b.booking.holdEndsAt));
  pastAndCanceled.sort(
    (a, b) => b.booking.requestedAt.compareTo(a.booking.requestedAt),
  );

  final awaitingRegistrations = [
    for (final r in registrations)
      if (r.status == RegistrationStatus.pending && !r.correctionRequested) r,
  ];
  final needsAttention = [
    for (final r in registrations)
      if (r.status == RegistrationStatus.rejected ||
          (r.status == RegistrationStatus.pending && r.correctionRequested))
        r,
  ];

  return ScheduleSnapshot(
    upcoming: List.unmodifiable(upcoming),
    past: List.unmodifiable(past),
    awaiting: List.unmodifiable(awaiting),
    awaitingRegistrations: List.unmodifiable(awaitingRegistrations),
    needsAttention: List.unmodifiable(needsAttention),
    pastAndCanceled: List.unmodifiable(pastAndCanceled),
  );
}
