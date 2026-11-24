import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/schedule_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';

/// The Schedule tab's states (R5, prototype).
sealed class ScheduleState {
  const ScheduleState({required this.showDemoBanner});

  final bool showDemoBanner;
}

final class ScheduleLoading extends ScheduleState {
  const ScheduleLoading({required super.showDemoBanner});
}

final class ScheduleFailed extends ScheduleState {
  const ScheduleFailed({required super.showDemoBanner, required this.offline});

  final bool offline;
}

final class ScheduleLoaded extends ScheduleState {
  const ScheduleLoaded({
    required super.showDemoBanner,
    required this.snapshot,
    required this.groups,
    required this.centerNames,
  });

  final ScheduleSnapshot snapshot;
  final Map<OfferingId, GroupSummary> groups;
  final Map<CenterId, String> centerNames;

  bool get isEmpty => snapshot.isEmpty;
}

final scheduleNotifierProvider =
    NotifierProvider.autoDispose<ScheduleNotifier, ScheduleState>(
      ScheduleNotifier.new,
    );

/// The Schedule's ViewModel: reads the snapshot built by the pure rules and the
/// names of the groups in it. Reloads whenever anything changes.
class ScheduleNotifier extends Notifier<ScheduleState> {
  @override
  ScheduleState build() {
    ref.watch(dataRevisionProvider);
    unawaited(_load());
    return ScheduleLoading(showDemoBanner: _demo);
  }

  bool get _demo => ref.read(demoDataActiveProvider);

  Future<void> retry() async {
    state = ScheduleLoading(showDemoBanner: _demo);
    await _load();
  }

  Future<void> _load() async {
    final result = await ref.read(scheduleRepositoryProvider).schedule();
    if (!ref.mounted) return;
    switch (result) {
      case Err(:final failure):
        state = ScheduleFailed(
          showDemoBanner: _demo,
          offline: failure is OfflineFailure,
        );
      case Ok(:final value):
        final ids = <OfferingId>{
          for (final s in value.upcoming) s.groupId,
          for (final s in value.past) s.groupId,
          for (final d in value.awaiting) d.booking.groupId,
          for (final d in value.pastAndCanceled) d.booking.groupId,
        };
        final directory = ref.read(groupDirectoryRepositoryProvider);
        final groups = await directory.summaries(ids);
        final names = await directory.centerNames();
        if (!ref.mounted) return;
        state = ScheduleLoaded(
          showDemoBanner: _demo,
          snapshot: value,
          groups: groups is Ok<Map<OfferingId, GroupSummary>>
              ? groups.value
              : const {},
          centerNames: names is Ok<Map<CenterId, String>>
              ? names.value
              : const {},
        );
    }
  }
}

/// The day of the week strip the student tapped, or `null` for the whole list.
final selectedDayProvider =
    NotifierProvider.autoDispose<SelectedDayNotifier, CalendarDate?>(
      SelectedDayNotifier.new,
    );

class SelectedDayNotifier extends Notifier<CalendarDate?> {
  @override
  CalendarDate? build() => null;

  /// Tapping the selected day again clears it.
  void toggle(CalendarDate day) => state = state == day ? null : day;

  void clear() => state = null;
}
