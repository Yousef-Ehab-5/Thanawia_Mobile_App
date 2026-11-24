import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';

/// One period with its seats, as the center sees it.
final class StaffPeriodRow with ValueEquality {
  const StaffPeriodRow({
    required this.group,
    required this.period,
    required this.availability,
  });

  final GroupSummary group;
  final BookingPeriod period;
  final SeatAvailability availability;

  @override
  List<Object?> get props => [group, period, availability];
}

/// What the minimal center-staff console shows (R6, prototype): the requests
/// waiting for a decision, the seats, and the demo clock.
final class StaffConsole with ValueEquality {
  const StaffConsole({
    required this.now,
    required this.registrations,
    required this.bookings,
    required this.groups,
    required this.centerNames,
    required this.periods,
  });

  /// The simulated "now" (the demo clock).
  final DateTime now;
  final List<Registration> registrations;
  final List<BookingDetails> bookings;
  final Map<OfferingId, GroupSummary> groups;
  final Map<CenterId, String> centerNames;
  final List<StaffPeriodRow> periods;

  @override
  List<Object?> get props => [
    now,
    registrations,
    bookings,
    groups,
    centerNames,
    periods,
  ];
}

/// What a staff action did, in words.
final class StaffResult with ValueEquality {
  const StaffResult({required this.ok, required this.message});

  final bool ok;
  final String message;

  @override
  List<Object?> get props => [ok, message];
}

/// The minimal center-staff workflow (R6) as a **prototype**: staff decide on
/// the student's requests so every status can be shown. Demo only; the real one
/// is server-side with staff accounts (step B7).
abstract interface class StaffRepository {
  Future<Result<StaffConsole>> console();

  Future<Result<StaffResult>> confirmRegistration(RegistrationId id);
  Future<Result<StaffResult>> rejectRegistration(
    RegistrationId id,
    String reason,
  );
  Future<Result<StaffResult>> returnForCorrection(
    RegistrationId id,
    String message,
  );
  Future<Result<StaffResult>> markFeeReceived(RegistrationId id);

  Future<Result<StaffResult>> confirmBooking(BookingId id);
  Future<Result<StaffResult>> rejectBooking(BookingId id, String reason);
  Future<Result<StaffResult>> cancelBooking(BookingId id, String reason);

  /// Changes the number of seats the center gives Thanawia for a period.
  Future<Result<StaffResult>> setQuota(PeriodId id, int quota);

  /// Moves the demo clock forward (to show holds expiring and reminders).
  Future<Result<StaffResult>> advanceClock(Duration by);

  /// Back to the freshly seeded demo world.
  Future<Result<StaffResult>> reset();
}

/// The staff repository. Throws until overridden (ADR-001).
final staffRepositoryProvider = Provider<StaffRepository>(
  (ref) => throw UnimplementedError(
    'staffRepositoryProvider must be overridden in bootstrap.dart or in the '
    'test.',
  ),
);

/// Bumped after anything changes in the (demo) world, so every screen that
/// reads bookings, registrations or the Schedule reloads. Writes persist first,
/// then this publishes (ADR-001).
final dataRevisionProvider = NotifierProvider<DataRevision, int>(
  DataRevision.new,
);

class DataRevision extends Notifier<int> {
  @override
  int build() => 0;

  /// Something changed: tell the screens.
  void changed() => state++;
}
