import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/core/number_format.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/features/explore/presentation/explore_notifier.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// An active-filter chip, display-ready (S05 §4.5).
@immutable
final class ExploreChip {
  const ExploreChip({
    required this.key,
    required this.label,
    required this.removeA11y,
  });

  final FilterKey key;

  /// "Physics", "Online", "Up to EGP 250", "All areas".
  final String label;

  /// "Remove filter: Physics".
  final String removeA11y;

  @override
  bool operator ==(Object other) =>
      other is ExploreChip &&
      other.key == key &&
      other.label == label &&
      other.removeA11y == removeA11y;

  @override
  int get hashCode => Object.hash(key, label, removeA11y);
}

/// One row of the sort sheet.
@immutable
final class SortChoice {
  const SortChoice({required this.sort, required this.label});

  final ExploreSort sort;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is SortChoice && other.sort == sort && other.label == label;

  @override
  int get hashCode => Object.hash(sort, label);
}

/// The display strings of Explore (S05 §9 "display-ready values"), built from
/// [ExploreState] with the app's English strings. The View renders these and
/// never formats anything itself.
@immutable
final class ExploreView {
  const ExploreView({
    required this.showDemoCaption,
    required this.searchHint,
    required this.searchShortHint,
    required this.searchA11y,
    required this.filterLabel,
    required this.filterA11y,
    required this.sortLabel,
    required this.sortA11y,
    required this.sortChoices,
    required this.chips,
    required this.resultsLine,
    required this.areaName,
  });

  final bool showDemoCaption;
  final String searchHint;
  final String searchShortHint;
  final String searchA11y;

  /// "Filter" or "Filter · 3".
  final String filterLabel;

  /// "Filter" or "Filter, 3 active".
  final String filterA11y;

  /// "Sort: Most relevant".
  final String sortLabel;
  final String sortA11y;

  /// The sort options of the current tab, in order.
  final List<SortChoice> sortChoices;
  final List<ExploreChip> chips;

  /// "3 teachers in Shoubra · Secondary 3", with the search when there is one;
  /// `null` unless results are showing.
  final String? resultsLine;

  /// The chosen area's plain name, for the empty-area state; `null` for all
  /// areas.
  final String? areaName;

  @override
  bool operator ==(Object other) =>
      other is ExploreView &&
      other.showDemoCaption == showDemoCaption &&
      other.searchHint == searchHint &&
      other.searchShortHint == searchShortHint &&
      other.searchA11y == searchA11y &&
      other.filterLabel == filterLabel &&
      other.filterA11y == filterA11y &&
      other.sortLabel == sortLabel &&
      other.sortA11y == sortA11y &&
      listsEqual(other.sortChoices, sortChoices) &&
      listsEqual(other.chips, chips) &&
      other.resultsLine == resultsLine &&
      other.areaName == areaName;

  @override
  int get hashCode => Object.hash(
    showDemoCaption,
    searchHint,
    searchShortHint,
    searchA11y,
    filterLabel,
    filterA11y,
    sortLabel,
    sortA11y,
    Object.hashAll(sortChoices),
    Object.hashAll(chips),
    resultsLine,
    areaName,
  );
}

String sortName(AppLocalizations l10n, ExploreSort sort) => switch (sort) {
  ExploreSort.mostRelevant => l10n.sortRelevant,
  ExploreSort.priceLowToHigh => l10n.sortPriceAsc,
  ExploreSort.priceHighToLow => l10n.sortPriceDesc,
  ExploreSort.recentlyVerified => l10n.sortVerified,
  ExploreSort.nameAToZ => l10n.sortName,
};

/// The active-filter chips: exactly the non-default filters (S05 §4.5). Subjects
/// follow the curriculum order, then grade, area, teaching mode (Teachers tab
/// only), max price and days (Saturday first).
List<ExploreChip> buildChips(
  ExploreState state,
  AppLocalizations l10n,
  DisplayFormatters formatters,
) {
  final reference = state.reference;
  if (reference == null) return const [];
  final f = state.filters;
  ExploreChip chip(FilterKey key, String label) => ExploreChip(
    key: key,
    label: label,
    removeA11y: l10n.removeFilterA11y(label),
  );
  return [
    for (final option in reference.subjects)
      if (f.subjects.contains(option.value))
        chip(FilterKey(FilterKind.subject, option.value.value), option.label),
    if (f.gradeId != state.defaultGradeId)
      chip(
        const FilterKey(FilterKind.grade),
        f.gradeId == null
            ? l10n.allGrades
            : reference.grade(f.gradeId!)?.label ?? l10n.allGrades,
      ),
    if (f.areaId != state.defaultAreaId)
      chip(
        const FilterKey(FilterKind.area),
        f.areaId == null
            ? l10n.allAreas
            : reference.area(f.areaId!)?.label ?? l10n.allAreas,
      ),
    if (state.isTeachers) ...[
      for (final mode in modeChoices)
        if (f.modes.contains(mode))
          chip(
            FilterKey(FilterKind.mode, mode.name),
            formatters.modeLabel({mode}),
          ),
      if (f.maxPrice != null)
        chip(
          const FilterKey(FilterKind.maxPrice),
          l10n.maxPriceChip(formatPoundsAmount(f.maxPrice!)),
        ),
    ],
    for (final day in f.days.toList()..sort((a, b) => a.index - b.index))
      chip(FilterKey(FilterKind.day, day.name), formatters.weekday(day)),
    if (f.studiesOnly)
      chip(const FilterKey(FilterKind.studies), l10n.studiesOnlyChip),
  ];
}

ExploreView buildExploreView(
  ExploreState state,
  AppLocalizations l10n,
  DisplayFormatters formatters, {
  required bool demo,
}) {
  final chips = buildChips(state, l10n, formatters);
  final reference = state.reference;
  final areaId = state.filters.areaId;
  final gradeId = state.filters.gradeId;
  final areaName = areaId == null ? null : reference?.area(areaId)?.name;

  String? resultsLine;
  if (state.results case final ResultsPage page) {
    final area = areaName ?? l10n.allAreasLower;
    final grade = gradeId == null
        ? l10n.allGradesLower
        : reference?.grade(gradeId)?.name ?? l10n.allGradesLower;
    final line = state.isTeachers
        ? l10n.resultsTeachers(page.total, area, grade)
        : l10n.resultsCenters(page.total, area, grade);
    resultsLine = state.activeQuery.isEmpty
        ? line
        : l10n.resultsMatching(line, state.activeQuery);
  }

  return ExploreView(
    showDemoCaption: demo,
    searchHint: state.isTeachers
        ? l10n.searchPlaceholder
        : l10n.searchPlaceholderCenters,
    searchShortHint: l10n.searchPlaceholderShort,
    searchA11y: state.isTeachers ? l10n.searchA11y : l10n.searchA11yCenters,
    filterLabel: chips.isEmpty ? l10n.filter : l10n.filterCount(chips.length),
    filterA11y: chips.isEmpty
        ? l10n.filter
        : l10n.filterCountA11y(chips.length),
    sortLabel: l10n.sortLabel(sortName(l10n, state.sort)),
    sortA11y: l10n.sortA11y(sortName(l10n, state.sort)),
    sortChoices: [
      for (final sort in ExploreSort.forTab(state.tab))
        SortChoice(sort: sort, label: sortName(l10n, sort)),
    ],
    chips: chips,
    resultsLine: resultsLine,
    areaName: areaName,
  );
}

/// The display strings for the current Explore state.
final exploreViewProvider = Provider.autoDispose<ExploreView>(
  (ref) => buildExploreView(
    ref.watch(exploreNotifierProvider),
    ref.watch(appLocalizationsProvider),
    ref.watch(displayFormattersProvider),
    demo: ref.watch(demoDataActiveProvider),
  ),
);
