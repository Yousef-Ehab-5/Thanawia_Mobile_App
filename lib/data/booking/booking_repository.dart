import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';

/// Reads and changes **the signed-in student's own** bookings, and what can be
/// booked (R2, R4). An interface with a `Demo…` and, later, a `Supabase…`
/// implementation that must pass the same contract tests.
///
/// The server is authoritative for seats: a count is what it last returned, and
/// a request can still be refused because the seats ran out. That refusal is a
/// normal outcome inside `Ok`.
abstract interface class BookingRepository {
  /// What a group offers now: how it takes bookings, the student's registration
  /// standing, and every period with its seats, deadlines and hold. Availability
  /// is computed at this instant, so expired holds are already excluded.
  Future<Result<GroupBookingInfo>> group(OfferingId groupId);

  /// Requests a booking of one period. On success it is **pending**, never
  /// confirmed. The same idempotency key returns the same booking.
  Future<Result<BookingOutcome>> request(BookingRequest request);

  /// All of the student's bookings, newest first, with their derived view.
  Future<Result<List<BookingDetails>>> mine();

  /// One of the student's bookings (`NotFoundFailure` otherwise).
  Future<Result<BookingDetails>> get(BookingId id);

  /// Cancels a booking in the app where the rules allow it (pending any time;
  /// confirmed until the deadline, never once the period has started).
  Future<Result<CancelOutcome>> cancel(BookingId id);
}

/// What the student sends to book (R4).
final class BookingRequest with ValueEquality {
  const BookingRequest({
    required this.groupId,
    required this.periodId,
    required this.idempotencyKey,
    this.expectedPrice,
    this.expectedSessions,
  });

  final OfferingId groupId;
  final PeriodId periodId;

  /// The total and the number of lectures the student reviewed. The server
  /// checks them again when it takes the request: if the package changed in
  /// between, nothing is booked and the student reviews the new terms.
  final Money? expectedPrice;
  final int? expectedSessions;

  /// Makes a retry after a lost response safe: the same key never creates a
  /// second booking.
  final String idempotencyKey;

  @override
  List<Object?> get props => [
    groupId,
    periodId,
    idempotencyKey,
    expectedPrice,
    expectedSessions,
  ];
}

/// Everything R2 and R4 need about one group at one instant.
final class GroupBookingInfo with ValueEquality {
  const GroupBookingInfo({
    required this.config,
    required this.offers,
    required this.registrationGate,
    this.registration,
    this.registrationPolicy,
  });

  final GroupBookingConfig config;

  /// Every period of the group, soonest first, each with its availability.
  final List<PeriodOffer> offers;

  /// What the student's registration allows a booking to do.
  final RegistrationGate registrationGate;

  /// The student's active registration at the group's center, else the latest.
  final Registration? registration;

  /// The center's settings (hold, notice, fee), when the group has a center.
  final RegistrationPolicy? registrationPolicy;

  @override
  List<Object?> get props => [
    config,
    offers,
    registrationGate,
    registration,
    registrationPolicy,
  ];
}

/// The booking repository. Throws until overridden (ADR-001).
final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => throw UnimplementedError(
    'bookingRepositoryProvider must be overridden in bootstrap.dart or in the '
    'test.',
  ),
);
