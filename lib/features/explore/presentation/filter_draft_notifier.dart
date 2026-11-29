import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/features/explore/presentation/explore_notifier.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';

/// How many results the draft would give (S05 §4.7 "Show {n} teachers").
sealed class DraftCount {
  const DraftCount();
}

/// Asking the repository.
final class DraftCountLoading extends DraftCount {
  const DraftCountLoading();

  @override
  bool operator ==(Object other) => other is DraftCountLoading;

  @override
  int get hashCode => (DraftCountLoading).hashCode;
}

/// The count; 0 disables the sheet's primary button.
final class DraftCountKnown extends DraftCount {
  const DraftCountKnown(this.count);

  final int count;

  @override
  bool operator ==(Object other) =>
      other is DraftCountKnown && other.count == count;

  @override
  int get hashCode => Object.hash(DraftCountKnown, count);
}

/// The count could not be loaded; the button still applies the draft.
final class DraftCountFailed extends DraftCount {
  const DraftCountFailed();

  @override
  bool operator ==(Object other) => other is DraftCountFailed;

  @override
  int get hashCode => (DraftCountFailed).hashCode;
}

/// The draft filters in the open filter sheet, with their live count.
final class FilterDraftState {
  const FilterDraftState({required this.draft, required this.count});

  final ExploreFilters draft;
  final DraftCount count;

  @override
  bool operator ==(Object other) =>
      other is FilterDraftState && other.draft == draft && other.count == count;

  @override
  int get hashCode => Object.hash(draft, count);
}

/// The filter sheet's ViewModel (S05 §4.7). The sheet edits a **draft**; nothing
/// changes in Explore until [apply]. Closing the sheet drops the draft (the
/// provider is auto-disposed).
final filterDraftProvider =
    NotifierProvider.autoDispose<FilterDraftNotifier, FilterDraftState>(
      FilterDraftNotifier.new,
    );

class FilterDraftNotifier extends Notifier<FilterDraftState> {
  int _generation = 0;

  @override
  FilterDraftState build() {
    final draft = ref.read(exploreNotifierProvider).filters;
    // The draft may already have changed by then, so count the current one.
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(_recount(state.draft));
    });
    return FilterDraftState(draft: draft, count: const DraftCountLoading());
  }

  void _change(ExploreFilters draft) {
    if (draft == state.draft) return;
    state = FilterDraftState(draft: draft, count: const DraftCountLoading());
    unawaited(_recount(draft));
  }

  Future<void> _recount(ExploreFilters draft) async {
    final generation = ++_generation;
    final result = await ref
        .read(exploreNotifierProvider.notifier)
        .countMatches(draft);
    if (!ref.mounted || generation != _generation) return;
    state = FilterDraftState(
      draft: state.draft,
      count: switch (result) {
        Ok(:final value) => DraftCountKnown(value),
        Err() => const DraftCountFailed(),
      },
    );
  }

  /// Multi-select: adds or removes a subject.
  void toggleSubject(SubjectId id) =>
      _change(state.draft.withSubjects(_toggled(state.draft.subjects, id)));

  /// Single-select; `null` = all grades.
  void selectGrade(GradeId? id) => _change(state.draft.withGrade(id));

  /// Single-select; `null` = all areas.
  void selectArea(AreaId? id) => _change(state.draft.withArea(id));

  void toggleMode(TeachingMode mode) =>
      _change(state.draft.withModes(_toggled(state.draft.modes, mode)));

  /// Single-select; `null` = any price.
  void selectMaxPrice(Money? price) => _change(state.draft.withMaxPrice(price));

  /// "Classes for my studies" on or off.
  void toggleStudiesOnly() =>
      _change(state.draft.withStudiesOnly(!state.draft.studiesOnly));

  void toggleDay(Weekday day) =>
      _change(state.draft.withDays(_toggled(state.draft.days, day)));

  /// "Reset": the draft goes back to the defaults (the student's area and grade,
  /// nothing else).
  void reset() => _change(ref.read(exploreNotifierProvider).defaultFilters);

  /// "Show {n} teachers": applies the draft to Explore.
  void apply() =>
      ref.read(exploreNotifierProvider.notifier).applyFilters(state.draft);

  static Set<T> _toggled<T>(Set<T> values, T value) => {
    for (final v in values)
      if (v != value) v,
    if (!values.contains(value)) value,
  };
}
