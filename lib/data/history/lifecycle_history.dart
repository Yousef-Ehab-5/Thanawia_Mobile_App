import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/value_equality.dart';

/// The append-only history of one registration or booking (Phase 7B,
/// `supabase/migrations/…000022_lifecycle_history.sql`). The server writes it
/// in the same transaction as each change; the app only reads it.
abstract interface class LifecycleHistoryRepository {
  /// The signed-in student's own record's history (`NotFoundFailure` for any
  /// other record).
  Future<Result<LifecycleHistory>> history(HistoryEntity entity, String id);
}

enum HistoryEntity { registration, booking }

/// Who made a change, as a student may see it (never an account).
enum HistoryActor { student, center, thanawia, system, other }

/// The kinds of change the server records.
enum HistoryEventKind {
  registrationRequested('registration_requested'),
  registrationDetailsUpdated('registration_details_updated'),
  registrationCorrectionRequested('registration_correction_requested'),
  registrationResubmitted('registration_resubmitted'),
  registrationConfirmed('registration_confirmed'),
  registrationRejected('registration_rejected'),
  registrationCanceled('registration_canceled'),
  registrationFeeStatusChanged('registration_fee_status_changed'),
  registrationChangeRequested('registration_change_requested'),
  registrationChangeApplied('registration_change_applied'),
  bookingRequested('booking_requested'),
  bookingConfirmed('booking_confirmed'),
  bookingRejected('booking_rejected'),
  bookingCanceled('booking_canceled'),
  bookingHoldExpired('booking_hold_expired'),
  bookingPaymentStatusChanged('booking_payment_status_changed'),
  unknown('unknown');

  const HistoryEventKind(this.wire);

  final String wire;

  static HistoryEventKind fromWire(String? value) =>
      values.firstWhere((k) => k.wire == value, orElse: () => unknown);
}

final class HistoryEvent with ValueEquality {
  const HistoryEvent({
    required this.kind,
    required this.at,
    required this.actor,
    this.reason,
  });

  final HistoryEventKind kind;
  final DateTime at;
  final HistoryActor actor;

  /// The reason given with a rejection, cancellation or correction request.
  final String? reason;

  @override
  List<Object?> get props => [kind, at, actor, reason];
}

final class LifecycleHistory with ValueEquality {
  const LifecycleHistory({
    required this.events,
    required this.complete,
    this.confirmedAt,
  }) : kept = true;

  /// The data source keeps no history (the labelled local simulation): the
  /// app shows no history section rather than an invented one.
  const LifecycleHistory.notKept()
    : events = const [],
      complete = false,
      confirmedAt = null,
      kept = false;

  /// Oldest first.
  final List<HistoryEvent> events;

  /// False for a record created before the history was kept: the events
  /// shown are only the ones recorded since (nothing is invented).
  final bool complete;

  /// When the record was first confirmed; kept after a later cancellation.
  final DateTime? confirmedAt;

  final bool kept;

  @override
  List<Object?> get props => [events, complete, confirmedAt, kept];
}

/// Maps the answer of `my_lifecycle_history` (outcome "history").
LifecycleHistory lifecycleHistoryFromJson(Map<String, Object?> json) {
  HistoryActor actor(Object? value) => switch (value) {
    'student' => HistoryActor.student,
    'center' => HistoryActor.center,
    'thanawia' => HistoryActor.thanawia,
    'system' => HistoryActor.system,
    _ => HistoryActor.other,
  };
  final confirmed = json['confirmed_at'];
  return LifecycleHistory(
    complete: json['complete'] == true,
    confirmedAt: confirmed is String ? DateTime.parse(confirmed).toUtc() : null,
    events: [
      for (final e in (json['events'] as List<Object?>? ?? const []))
        if (e case final Map<String, Object?> row)
          HistoryEvent(
            kind: HistoryEventKind.fromWire(row['event'] as String?),
            at: DateTime.parse(row['at']! as String).toUtc(),
            actor: actor(row['actor']),
            reason: row['reason'] as String?,
          ),
    ],
  );
}

/// The simulation keeps no server history.
final class NoLifecycleHistoryRepository implements LifecycleHistoryRepository {
  const NoLifecycleHistoryRepository();

  @override
  Future<Result<LifecycleHistory>> history(
    HistoryEntity entity,
    String id,
  ) async => const Ok(LifecycleHistory.notKept());
}

/// The history repository. Throws until overridden (ADR-001).
final lifecycleHistoryRepositoryProvider = Provider<LifecycleHistoryRepository>(
  (ref) => throw UnimplementedError(
    'lifecycleHistoryRepositoryProvider must be overridden in bootstrap.dart '
    'or in the test.',
  ),
);
