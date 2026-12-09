import 'package:thanawia/core/cairo_time.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';

// Booking a place in a group (R2, R4, plan §4.2, §5, §5A). A seat belongs to
// one booking period; every availability, duplicate and overlap check uses it.

/// What a booking period is (plan §5A.1; migration 55): a single lecture, a
/// month, a full academic term or a full academic year. [course] is the older
/// name of a fixed course and is shown like a term. A package is always an
/// explicit list of lectures: nothing is assumed from its name.
enum PeriodKind { month, course, lecture, term, year }

/// How a package's price was set. [calculated]: the session price times the
/// lectures it actually includes, worked out by the server. [fixed]: a total the
/// organizer chose, never inferred from the lectures.
enum PricingModel { calculated, fixed }

/// One session of a booking period, in Cairo time.
final class PeriodSession
    with ValueEquality
    implements Comparable<PeriodSession> {
  const PeriodSession({
    required this.date,
    required this.start,
    required this.end,
  });

  final CalendarDate date;
  final ClockTime start;
  final ClockTime end;

  /// When the session starts (UTC instant).
  DateTime get startsAt => cairoInstant(date, start);

  /// When the session ends (UTC instant).
  DateTime get endsAt => cairoInstant(date, end);

  @override
  int compareTo(PeriodSession other) {
    final byDate = date.compareTo(other.date);
    return byDate != 0 ? byDate : start.compareTo(other.start);
  }

  @override
  List<Object?> get props => [date, start, end];
}

/// A period a student can book: a calendar month or a course of one group, with
/// its exact session list, price and Thanawia seat quota.
final class BookingPeriod with ValueEquality {
  BookingPeriod({
    required this.id,
    required this.groupId,
    required this.kind,
    required this.label,
    required this.startsOn,
    required this.endsOn,
    required this.opensOn,
    required Iterable<PeriodSession> sessions,
    required this.price,
    required this.quota,
    this.pricingModel = PricingModel.fixed,
    this.sessionPrice,
    this.quotaConfirmedOn,
    this.joinDeadline,
    this.bookingsOpen = true,
    this.isDemo = false,
  }) : sessions = List.unmodifiable(sessions.toList()..sort()) {
    if (endsOn.isBefore(startsOn)) {
      throw ArgumentError('The period ends before it starts.');
    }
    if (quota < 0) {
      throw ArgumentError.value(quota, 'quota', 'must not be negative');
    }
    if (this.sessions.isEmpty) {
      throw ArgumentError('A booking period needs at least one session.');
    }
    for (final session in this.sessions) {
      if (session.date.isBefore(startsOn) || session.date.isAfter(endsOn)) {
        throw ArgumentError('Session ${session.date} is outside the period.');
      }
    }
  }

  final PeriodId id;

  /// The group (offering) this period belongs to.
  final OfferingId groupId;
  final PeriodKind kind;

  /// "December 2026" or the course name.
  final String label;
  final CalendarDate startsOn;
  final CalendarDate endsOn;

  /// When booking opens (RB-22: 14 days before a month starts by default).
  final CalendarDate opensOn;

  /// Every session the booking includes, sorted (plan §5A.2).
  final List<PeriodSession> sessions;

  /// The price of the whole package, as the server holds it.
  final Money price;

  /// How [price] was set (see [PricingModel]).
  final PricingModel pricingModel;

  /// The price of one lecture the package was built on; `null` when the
  /// organizer set only a total.
  final Money? sessionPrice;

  /// The seats the center allocates to Thanawia for this period (RB-20). The
  /// center's other enrollments are outside it and never counted.
  final int quota;

  /// When staff last confirmed [quota]; `null` = never confirmed. It must be
  /// fresh for new bookings (RB-11, 14 days).
  final CalendarDate? quotaConfirmedOn;

  /// After this instant new bookings are refused. `null` = the start of the
  /// first session (plan §5A.3).
  final DateTime? joinDeadline;

  /// Staff can close a period for new bookings.
  final bool bookingsOpen;
  final bool isDemo;

  /// How many lectures the package includes.
  int get sessionCount => sessions.length;

  /// What the lectures would cost one by one, when a session price is known.
  Money? get listPrice => sessionPrice == null
      ? null
      : Money.piasters(sessionPrice!.piasters * sessionCount);

  /// How much cheaper the package is than its lectures one by one (zero when
  /// it is not).
  Money get discount {
    final list = listPrice;
    if (list == null || list <= price) return Money.piasters(0);
    return Money.piasters(list.piasters - price.piasters);
  }

  PeriodSession get firstSession => sessions.first;
  PeriodSession get lastSession => sessions.last;

  /// The instant the first session starts.
  DateTime get firstSessionStartsAt => firstSession.startsAt;

  /// The instant the last session ends.
  DateTime get endsAt => lastSession.endsAt;

  /// The last moment a new booking is accepted.
  DateTime get effectiveJoinDeadline => joinDeadline ?? firstSessionStartsAt;

  /// A copy with changes (used by the demo's simulated staff actions).
  BookingPeriod copyWith({
    Iterable<PeriodSession>? sessions,
    int? quota,
    CalendarDate? quotaConfirmedOn,
    bool? bookingsOpen,
    bool clearQuotaConfirmation = false,
  }) => BookingPeriod(
    id: id,
    groupId: groupId,
    kind: kind,
    label: label,
    startsOn: startsOn,
    endsOn: endsOn,
    opensOn: opensOn,
    sessions: sessions ?? this.sessions,
    price: price,
    pricingModel: pricingModel,
    sessionPrice: sessionPrice,
    quota: quota ?? this.quota,
    quotaConfirmedOn: clearQuotaConfirmation
        ? null
        : (quotaConfirmedOn ?? this.quotaConfirmedOn),
    joinDeadline: joinDeadline,
    bookingsOpen: bookingsOpen ?? this.bookingsOpen,
    isDemo: isDemo,
  );

  @override
  List<Object?> get props => [
    id,
    groupId,
    kind,
    label,
    startsOn,
    endsOn,
    opensOn,
    sessions,
    price,
    pricingModel,
    sessionPrice,
    quota,
    quotaConfirmedOn,
    joinDeadline,
    bookingsOpen,
    isDemo,
  ];
}

/// How a group takes bookings (set by the center and staff, never assumed).
final class GroupBookingConfig with ValueEquality {
  const GroupBookingConfig({
    required this.groupId,
    this.centerId,
    this.bookingsEnabled = false,
    this.requiresRegistration = true,
    this.hasConfirmingParty = false,
    this.isDemo = false,
  });

  final OfferingId groupId;

  /// The center that confirms; `null` for an online group without a center.
  final CenterId? centerId;

  /// **Off by default**: real bookings need D1 and a written agreement
  /// (RB-16). The demo switches it on for demo groups.
  final bool bookingsEnabled;

  /// Whether a booking needs the student's registration at [centerId].
  final bool requiresRegistration;

  /// Whether someone is designated to confirm bookings (center staff, or a
  /// representative for an online group without a center, RB-18).
  final bool hasConfirmingParty;
  final bool isDemo;

  /// Whether a student can request a booking at all.
  bool get bookable => bookingsEnabled && hasConfirmingParty;

  @override
  List<Object?> get props => [
    groupId,
    centerId,
    bookingsEnabled,
    requiresRegistration,
    hasConfirmingParty,
    isDemo,
  ];
}

/// Booking statuses (plan §4.2). An *expired* hold is derived at read time
/// ([BookingView.expired]); *completed* when the period has ended.
enum BookingStatus { pending, confirmed, rejected, canceled }

/// What the student sees (derived, never stored): a pending booking whose hold
/// has ended is **expired**, never "awaiting".
enum BookingView { awaiting, confirmed, rejected, canceled, expired, completed }

/// A student's booking of one period.
final class Booking with ValueEquality {
  Booking({
    required this.id,
    required this.studentId,
    required this.groupId,
    required this.periodId,
    required this.status,
    required this.requestedAt,
    required this.holdEndsAt,
    required this.idempotencyKey,
    Iterable<PeriodSession>? sessions,
    this.agreedPrice,
    this.agreedSessionCount,
    this.decidedAt,
    this.reason,
    this.endedBy,
    this.expiredHold = false,
    this.isDemo = false,
  }) : sessions = sessions == null ? null : List.unmodifiable(sessions);

  final BookingId id;
  final StudentId studentId;
  final OfferingId groupId;
  final PeriodId periodId;
  final BookingStatus status;
  final DateTime requestedAt;

  /// When a pending booking stops holding its seat (shown to the student,
  /// RB-3). Set for every booking; only a pending one is affected.
  final DateTime holdEndsAt;
  final String idempotencyKey;

  /// The sessions fixed when the center confirmed (plan §5A.2); `null` until
  /// then (the period's own list is shown).
  final List<PeriodSession>? sessions;

  /// The price and number of lectures written down when the request was made.
  /// They never change afterwards, whatever the package or the class's rate
  /// becomes (migration 55). `null` only for a record made before they existed.
  final Money? agreedPrice;
  final int? agreedSessionCount;
  final DateTime? decidedAt;

  /// The center's reason when it rejected or canceled, or why it was canceled.
  final String? reason;
  final EndedBy? endedBy;

  /// Set when the cleanup job recorded the end of an unanswered hold: the
  /// booking is then canceled by the system but still reads **Expired** (never
  /// "awaiting", never "canceled by you").
  final bool expiredHold;
  final bool isDemo;

  /// A copy with changes.
  Booking copyWith({
    BookingStatus? status,
    Iterable<PeriodSession>? sessions,
    DateTime? decidedAt,
    String? reason,
    EndedBy? endedBy,
    bool? expiredHold,
  }) => Booking(
    id: id,
    studentId: studentId,
    groupId: groupId,
    periodId: periodId,
    status: status ?? this.status,
    requestedAt: requestedAt,
    holdEndsAt: holdEndsAt,
    idempotencyKey: idempotencyKey,
    sessions: sessions ?? this.sessions,
    agreedPrice: agreedPrice,
    agreedSessionCount: agreedSessionCount,
    decidedAt: decidedAt ?? this.decidedAt,
    reason: reason ?? this.reason,
    endedBy: endedBy ?? this.endedBy,
    expiredHold: expiredHold ?? this.expiredHold,
    isDemo: isDemo,
  );

  @override
  List<Object?> get props => [
    id,
    studentId,
    groupId,
    periodId,
    status,
    requestedAt,
    holdEndsAt,
    idempotencyKey,
    sessions,
    agreedPrice,
    agreedSessionCount,
    decidedAt,
    reason,
    endedBy,
    expiredHold,
    isDemo,
  ];
}

/// Why new bookings are closed for a period.
enum ClosedReason { joiningClosed, ended, closedByCenter }

/// What the student may be told about a period's seats (plan §5.2, R1 §5, R2).
/// A count exists only for a pool Thanawia can account for completely: the
/// center's seat quota for Thanawia (RB-20). The center's total is never shown.
sealed class SeatAvailability with ValueEquality {
  const SeatAvailability();
}

/// "{n} seats available through Thanawia".
final class SeatsAvailable extends SeatAvailability {
  const SeatsAvailable(this.count);

  final int count;

  @override
  List<Object?> get props => [count];
}

/// "No seats left through Thanawia" (the center may still have places through
/// other channels; the app does not say the class is full).
final class NoSeatsLeft extends SeatAvailability {
  const NoSeatsLeft();

  @override
  List<Object?> get props => const [];
}

/// "Seat availability not confirmed": the quota was never confirmed, or the
/// confirmation is older than 14 days. **Blocks new bookings only.**
final class AvailabilityNotConfirmed extends SeatAvailability {
  const AvailabilityNotConfirmed();

  @override
  List<Object?> get props => const [];
}

/// Booking opens later.
final class NotOpenYet extends SeatAvailability {
  const NotOpenYet(this.opensOn);

  final CalendarDate opensOn;

  @override
  List<Object?> get props => [opensOn];
}

/// New bookings are closed for [reason].
final class BookingClosed extends SeatAvailability {
  const BookingClosed(this.reason);

  final ClosedReason reason;

  @override
  List<Object?> get props => [reason];
}

/// The group does not take bookings (no agreement, no confirming party, or
/// switched off): booking is not available yet.
final class BookingNotEnabled extends SeatAvailability {
  const BookingNotEnabled();

  @override
  List<Object?> get props => const [];
}

/// Everything R2 and R4 show about one bookable period, computed at one
/// instant.
final class PeriodOffer with ValueEquality {
  const PeriodOffer({
    required this.period,
    required this.availability,
    required this.cancelDeadline,
    required this.holdHours,
    this.studentBookingId,
  });

  final BookingPeriod period;
  final SeatAvailability availability;

  /// The last instant the student can cancel in the app (plan §5A.4): the
  /// period's first session minus the notice. Shown **before** booking.
  final DateTime cancelDeadline;
  final int holdHours;

  /// The student's own active booking of this period, if any.
  final BookingId? studentBookingId;

  /// Whether a new request can be sent now.
  bool get canRequest =>
      availability is SeatsAvailable && studentBookingId == null;

  @override
  List<Object?> get props => [
    period,
    availability,
    cancelDeadline,
    holdHours,
    studentBookingId,
  ];
}

/// A booking with its period and the derived view, for details and Schedule.
final class BookingDetails with ValueEquality {
  const BookingDetails({
    required this.booking,
    required this.period,
    required this.view,
    required this.cancelDeadline,
    this.registrationStatus,
    this.awaitingRegistration = false,
    this.underReview = false,
  });

  final Booking booking;
  final BookingPeriod period;

  /// Derived at the time the details were built (expired holds read as
  /// [BookingView.expired], never awaiting).
  final BookingView view;
  final DateTime cancelDeadline;

  /// The student's registration status at the group's center, when the group
  /// needs one.
  final RegistrationStatus? registrationStatus;

  /// A pending booking waiting for the registration's approval.
  final bool awaitingRegistration;

  /// A waiting request on hold while Thanawia reviews the class, its teacher or
  /// its center; [Booking.holdEndsAt] says until when it is kept.
  final bool underReview;

  /// The sessions the booking includes: fixed at confirmation, else the
  /// period's list.
  List<PeriodSession> get sessions => booking.sessions ?? period.sessions;

  @override
  List<Object?> get props => [
    booking,
    period,
    view,
    cancelDeadline,
    registrationStatus,
    awaitingRegistration,
    underReview,
  ];
}

/// One scheduled session of a confirmed booking (R5).
final class ScheduledSession with ValueEquality {
  const ScheduledSession({
    required this.bookingId,
    required this.groupId,
    required this.periodLabel,
    required this.session,
  });

  final BookingId bookingId;
  final OfferingId groupId;
  final String periodLabel;
  final PeriodSession session;

  @override
  List<Object?> get props => [bookingId, groupId, periodLabel, session];
}

/// The Schedule tab's content, built at one instant (R5 §3).
final class ScheduleSnapshot with ValueEquality {
  const ScheduleSnapshot({
    required this.upcoming,
    required this.past,
    required this.awaiting,
    required this.awaitingRegistrations,
    required this.needsAttention,
    required this.pastAndCanceled,
  });

  /// Confirmed sessions not yet finished, soonest first.
  final List<ScheduledSession> upcoming;

  /// Confirmed sessions already finished, latest first.
  final List<ScheduledSession> past;

  /// Pending requests whose hold has **not** ended.
  final List<BookingDetails> awaiting;

  /// Pending registrations.
  final List<Registration> awaitingRegistrations;

  /// Rejected registrations and applications with a correction requested.
  final List<Registration> needsAttention;

  /// Rejected, canceled, **expired** and completed bookings.
  final List<BookingDetails> pastAndCanceled;

  bool get isEmpty =>
      upcoming.isEmpty &&
      past.isEmpty &&
      awaiting.isEmpty &&
      awaitingRegistrations.isEmpty &&
      needsAttention.isEmpty &&
      pastAndCanceled.isEmpty;

  @override
  List<Object?> get props => [
    upcoming,
    past,
    awaiting,
    awaitingRegistrations,
    needsAttention,
    pastAndCanceled,
  ];
}
