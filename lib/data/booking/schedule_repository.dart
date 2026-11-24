import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/models/booking.dart';

/// The student's Schedule (R5): confirmed sessions by time, pending requests
/// apart, expired holds as Expired, rejected and canceled bookings in the past.
///
/// An interface with a `Demo…` and, later, a `Supabase…` implementation. The
/// sections are built by the pure `buildSchedule` rule, so every implementation
/// agrees. Confirmed bookings and their sessions are **never hidden** by a seat
/// quota that has expired.
abstract interface class ScheduleRepository {
  /// The Schedule at this instant.
  Future<Result<ScheduleSnapshot>> schedule();
}

/// The schedule repository. Throws until overridden (ADR-001).
final scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (ref) => throw UnimplementedError(
    'scheduleRepositoryProvider must be overridden in bootstrap.dart or in the '
    'test.',
  ),
);
