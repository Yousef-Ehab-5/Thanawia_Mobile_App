import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/booking.dart';

/// What the Schedule tab shows (R5). **Interim, step B2:** the tab loads the
/// student's schedule through [ScheduleRepository] and reports whether there is
/// anything in it; the grouped list of sessions is built in step B6 after its
/// spec is approved.
sealed class ScheduleState {
  const ScheduleState({required this.showDemoBanner});

  /// True in demo builds: the screen says that nothing is booked, scheduled or
  /// sent.
  final bool showDemoBanner;
}

/// The schedule is being read.
final class ScheduleLoading extends ScheduleState {
  const ScheduleLoading({required super.showDemoBanner});

  @override
  bool operator ==(Object other) =>
      other is ScheduleLoading && other.showDemoBanner == showDemoBanner;

  @override
  int get hashCode => Object.hash(ScheduleLoading, showDemoBanner);
}

/// The schedule could not be read. [offline] when the device has no connection;
/// nothing is saved on the device, so no earlier result is ever shown as current.
final class ScheduleFailed extends ScheduleState {
  const ScheduleFailed({required super.showDemoBanner, required this.offline});

  final bool offline;

  @override
  bool operator ==(Object other) =>
      other is ScheduleFailed &&
      other.showDemoBanner == showDemoBanner &&
      other.offline == offline;

  @override
  int get hashCode => Object.hash(ScheduleFailed, showDemoBanner, offline);
}

/// The schedule was read. [isEmpty] is the normal case until booking exists.
final class ScheduleLoaded extends ScheduleState {
  const ScheduleLoaded({
    required super.showDemoBanner,
    required this.upcomingCount,
    required this.awaitingCount,
    required this.pastCount,
  });

  /// Confirmed sessions that have not finished.
  final int upcomingCount;

  /// Bookings and registrations waiting for a center. An expired hold is not
  /// counted here: it is in [pastCount] (R5 §3).
  final int awaitingCount;

  /// Past sessions and rejected, canceled, expired or completed items.
  final int pastCount;

  bool get isEmpty => upcomingCount + awaitingCount + pastCount == 0;

  @override
  bool operator ==(Object other) =>
      other is ScheduleLoaded &&
      other.showDemoBanner == showDemoBanner &&
      other.upcomingCount == upcomingCount &&
      other.awaitingCount == awaitingCount &&
      other.pastCount == pastCount;

  @override
  int get hashCode => Object.hash(
    ScheduleLoaded,
    showDemoBanner,
    upcomingCount,
    awaitingCount,
    pastCount,
  );
}

/// ViewModel of the Schedule tab.
class ScheduleNotifier extends Notifier<ScheduleState> {
  bool get _demo => ref.read(demoDataActiveProvider);

  @override
  ScheduleState build() {
    unawaited(_load());
    return ScheduleLoading(showDemoBanner: _demo);
  }

  /// "Try again" after a failure.
  Future<void> retry() async {
    state = ScheduleLoading(showDemoBanner: _demo);
    await _load();
  }

  Future<void> _load() async {
    final result = await ref.read(scheduleRepositoryProvider).schedule();
    if (!ref.mounted) return;
    state = switch (result) {
      Ok(:final value) => _loaded(value),
      Err(:final failure) => ScheduleFailed(
        showDemoBanner: _demo,
        offline: failure is OfflineFailure,
      ),
    };
  }

  ScheduleLoaded _loaded(ScheduleSnapshot snapshot) => ScheduleLoaded(
    showDemoBanner: _demo,
    upcomingCount: snapshot.upcoming.length,
    awaitingCount:
        snapshot.awaiting.length +
        snapshot.awaitingRegistrations.length +
        snapshot.needsAttention.length,
    pastCount: snapshot.past.length + snapshot.pastAndCanceled.length,
  );
}

final scheduleNotifierProvider =
    NotifierProvider.autoDispose<ScheduleNotifier, ScheduleState>(
      ScheduleNotifier.new,
    );
