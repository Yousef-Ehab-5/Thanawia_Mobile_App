import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';

/// How two sessions of different classes clash.
enum ConflictKind {
  /// They overlap in time: the student cannot attend both, so a booking that
  /// causes this is refused.
  overlap,

  /// One starts soon after the other ends (at most [backToBackGap]): allowed,
  /// with a warning, because the student may not get there in time.
  backToBack,
}

/// The longest gap between two classes that still counts as "back to back".
const Duration backToBackGap = Duration(minutes: 60);

/// One clash between a session of the class being booked and a session of
/// something the student already holds.
final class SessionConflict with ValueEquality {
  const SessionConflict({
    required this.kind,
    required this.candidate,
    required this.other,
    required this.otherBookingId,
  });

  final ConflictKind kind;

  /// The session of the class being booked.
  final PeriodSession candidate;

  /// The session already in the student's schedule.
  final PeriodSession other;
  final BookingId otherBookingId;

  /// Whether [other] comes before [candidate].
  bool get otherIsFirst =>
      other.endsAt.isBefore(candidate.startsAt) ||
      other.endsAt == candidate.startsAt;

  @override
  List<Object?> get props => [kind, candidate, other, otherBookingId];
}

/// Every clash between [candidate] (the sessions of a period the student wants
/// to book) and the sessions of [held] (the student's other live bookings: their
/// pending requests whose hold has not ended and their confirmed bookings).
///
/// Times are compared as instants, so a session that ends exactly when another
/// begins is **back to back**, not an overlap. Overlaps come first.
List<SessionConflict> findConflicts({
  required List<PeriodSession> candidate,
  required Iterable<(BookingId, List<PeriodSession>)> held,
}) {
  final overlaps = <SessionConflict>[];
  final tight = <SessionConflict>[];
  for (final (bookingId, sessions) in held) {
    for (final mine in candidate) {
      for (final theirs in sessions) {
        final overlapping =
            mine.startsAt.isBefore(theirs.endsAt) &&
            theirs.startsAt.isBefore(mine.endsAt);
        if (overlapping) {
          overlaps.add(
            SessionConflict(
              kind: ConflictKind.overlap,
              candidate: mine,
              other: theirs,
              otherBookingId: bookingId,
            ),
          );
          continue;
        }
        final gap = mine.startsAt.isBefore(theirs.startsAt)
            ? theirs.startsAt.difference(mine.endsAt)
            : mine.startsAt.difference(theirs.endsAt);
        if (gap <= backToBackGap) {
          tight.add(
            SessionConflict(
              kind: ConflictKind.backToBack,
              candidate: mine,
              other: theirs,
              otherBookingId: bookingId,
            ),
          );
        }
      }
    }
  }
  return [...overlaps, ...tight];
}
