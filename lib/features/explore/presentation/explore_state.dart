import 'package:flutter/foundation.dart';

import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/study_fit.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/display/listing_card_data.dart';

// The value types of Explore (S05 §9). All are immutable and have value
// equality, so the ViewModel only notifies when something really changed.

/// The Teachers / Centers switch (S05 §4.2).
enum ExploreTab { teachers, centers }

/// Sort options (S05 §4.8). Teachers have all five; centers have no price sort.
/// No ratings, popularity or distance (E-3).
enum ExploreSort {
  mostRelevant,
  priceLowToHigh,
  priceHighToLow,
  recentlyVerified,
  nameAToZ;

  /// Whether the Centers tab offers this option.
  bool get existsForCenters =>
      this != ExploreSort.priceLowToHigh && this != ExploreSort.priceHighToLow;

  /// The options of a tab, in the order the sort sheet lists them.
  static List<ExploreSort> forTab(ExploreTab tab) => [
    for (final sort in values)
      if (tab == ExploreTab.teachers || sort.existsForCenters) sort,
  ];

  TeacherSort get teacherSort => switch (this) {
    ExploreSort.mostRelevant => TeacherSort.mostRelevant,
    ExploreSort.priceLowToHigh => TeacherSort.priceLowToHigh,
    ExploreSort.priceHighToLow => TeacherSort.priceHighToLow,
    ExploreSort.recentlyVerified => TeacherSort.recentlyVerified,
    ExploreSort.nameAToZ => TeacherSort.nameAToZ,
  };

  CenterSort get centerSort => switch (this) {
    ExploreSort.recentlyVerified => CenterSort.recentlyVerified,
    ExploreSort.nameAToZ => CenterSort.nameAToZ,
    _ => CenterSort.mostRelevant,
  };
}

/// The maximum prices the filter sheet offers (S05 E-2), in whole pounds.
const List<int> maxPriceChoices = [150, 250, 350];

/// The teaching modes the filter sheet offers.
const List<TeachingMode> modeChoices = [
  TeachingMode.inPerson,
  TeachingMode.online,
];

/// The filters of Explore (S05 §4.7). Values inside a group combine with OR,
/// groups with AND, evaluated per offering by the repository (§4.10).
///
/// [areaId] and [gradeId] are `null` for "All areas" / "All grades". The
/// student's own area and grade are the **defaults**; they are not chips until
/// the student changes them (E-1).
@immutable
final class ExploreFilters {
  ExploreFilters({
    Set<SubjectId> subjects = const {},
    this.gradeId,
    this.areaId,
    Set<TeachingMode> modes = const {},
    this.maxPrice,
    Set<Weekday> days = const {},
    this.studiesOnly = false,
  }) : subjects = Set.unmodifiable(subjects),
       modes = Set.unmodifiable(modes),
       days = Set.unmodifiable(days);

  final Set<SubjectId> subjects;
  final GradeId? gradeId;
  final AreaId? areaId;

  /// Teachers only. Empty = both.
  final Set<TeachingMode> modes;

  /// Teachers only: per-session prices at or below this (R-1).
  final Money? maxPrice;
  final Set<Weekday> days;

  /// "Classes for my studies": hides classes classified for another system,
  /// grade or track (Phase 7A).
  final bool studiesOnly;

  ExploreFilters withSubjects(Set<SubjectId> value) => ExploreFilters(
    subjects: value,
    gradeId: gradeId,
    areaId: areaId,
    modes: modes,
    maxPrice: maxPrice,
    days: days,
    studiesOnly: studiesOnly,
  );

  ExploreFilters withGrade(GradeId? value) => ExploreFilters(
    subjects: subjects,
    gradeId: value,
    areaId: areaId,
    modes: modes,
    maxPrice: maxPrice,
    days: days,
    studiesOnly: studiesOnly,
  );

  ExploreFilters withArea(AreaId? value) => ExploreFilters(
    subjects: subjects,
    gradeId: gradeId,
    areaId: value,
    modes: modes,
    maxPrice: maxPrice,
    days: days,
    studiesOnly: studiesOnly,
  );

  ExploreFilters withModes(Set<TeachingMode> value) => ExploreFilters(
    subjects: subjects,
    gradeId: gradeId,
    areaId: areaId,
    modes: value,
    maxPrice: maxPrice,
    days: days,
    studiesOnly: studiesOnly,
  );

  ExploreFilters withMaxPrice(Money? value) => ExploreFilters(
    subjects: subjects,
    gradeId: gradeId,
    areaId: areaId,
    modes: modes,
    maxPrice: value,
    days: days,
    studiesOnly: studiesOnly,
  );

  ExploreFilters withDays(Set<Weekday> value) => ExploreFilters(
    subjects: subjects,
    gradeId: gradeId,
    areaId: areaId,
    modes: modes,
    maxPrice: maxPrice,
    days: value,
    studiesOnly: studiesOnly,
  );

  ExploreFilters withStudiesOnly(bool value) => ExploreFilters(
    subjects: subjects,
    gradeId: gradeId,
    areaId: areaId,
    modes: modes,
    maxPrice: maxPrice,
    days: days,
    studiesOnly: value,
  );

  @override
  bool operator ==(Object other) =>
      other is ExploreFilters &&
      setsEqual(other.subjects, subjects) &&
      other.gradeId == gradeId &&
      other.areaId == areaId &&
      setsEqual(other.modes, modes) &&
      other.maxPrice == maxPrice &&
      setsEqual(other.days, days) &&
      other.studiesOnly == studiesOnly;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(subjects),
    gradeId,
    areaId,
    Object.hashAllUnordered(modes),
    maxPrice,
    Object.hashAllUnordered(days),
    studiesOnly,
  );
}

/// The kinds of active-filter chips (S05 §4.5).
enum FilterKind { subject, grade, area, mode, maxPrice, day, studies }

/// Names one removable filter value, e.g. (subject, "physics").
@immutable
final class FilterKey {
  const FilterKey(this.kind, [this.id = '']);

  final FilterKind kind;

  /// The subject ID, the mode name, the weekday name; empty for grade, area and
  /// max price, which have a single value.
  final String id;

  @override
  bool operator ==(Object other) =>
      other is FilterKey && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => 'FilterKey($kind, $id)';
}

/// One choice of a filter group: a subject, grade or area.
@immutable
final class ChoiceOption<T> {
  const ChoiceOption({
    required this.value,
    required this.name,
    required this.label,
    this.searchText,
  });

  final T value;

  /// Extra words a search over the options matches (an area's Arabic names).
  final String? searchText;

  /// The plain name ("Shoubra"), used in the results line.
  final String name;

  /// The full label ("Shoubra, Cairo"), used on chips and in sheets.
  final String label;

  @override
  bool operator ==(Object other) =>
      other is ChoiceOption<T> &&
      other.value == value &&
      other.name == name &&
      other.label == label;

  @override
  int get hashCode => Object.hash(value, name, label);
}

/// The subjects, grades and areas the filter sheet and the chips are built
/// from, loaded from the repository.
@immutable
final class ExploreReference {
  ExploreReference({
    required Iterable<ChoiceOption<SubjectId>> subjects,
    required Iterable<ChoiceOption<GradeId>> grades,
    required Iterable<ChoiceOption<AreaId>> areas,
    this.trackSubjects,
  }) : subjects = List.unmodifiable(subjects),
       grades = List.unmodifiable(grades),
       areas = List.unmodifiable(areas);

  final List<ChoiceOption<SubjectId>> subjects;

  /// Each track's subjects from the catalog; `null` when not known.
  final Map<AcademicTrackId, Set<SubjectId>>? trackSubjects;
  final List<ChoiceOption<GradeId>> grades;
  final List<ChoiceOption<AreaId>> areas;

  ChoiceOption<SubjectId>? subject(SubjectId id) =>
      subjects.where((o) => o.value == id).firstOrNull;
  ChoiceOption<GradeId>? grade(GradeId id) =>
      grades.where((o) => o.value == id).firstOrNull;
  ChoiceOption<AreaId>? area(AreaId id) =>
      areas.where((o) => o.value == id).firstOrNull;

  @override
  bool operator ==(Object other) =>
      other is ExploreReference &&
      listsEqual(other.subjects, subjects) &&
      other.trackSubjects.toString() == trackSubjects.toString() &&
      listsEqual(other.grades, grades) &&
      listsEqual(other.areas, areas);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(subjects),
    Object.hashAll(grades),
    Object.hashAll(areas),
  );
}

/// A result card: a teacher or a center, already formatted.
sealed class ExploreItem {
  const ExploreItem();
}

final class TeacherItem extends ExploreItem {
  const TeacherItem(this.card);

  final TeacherCardData card;

  @override
  bool operator ==(Object other) => other is TeacherItem && other.card == card;

  @override
  int get hashCode => card.hashCode;
}

final class CenterItem extends ExploreItem {
  const CenterItem(this.card);

  final CenterCardData card;

  @override
  bool operator ==(Object other) => other is CenterItem && other.card == card;

  @override
  int get hashCode => card.hashCode;
}

/// Why a search came back empty (S05 §6).
enum EmptyKind {
  /// The search text matched nothing, though listings exist without it.
  noResultsSearch,

  /// The filters matched nothing, though listings exist in the area and grade.
  noResultsFilters,

  /// No listings at all in the chosen area and grade.
  emptyArea,

  /// Nobody is listed for the chosen subject anywhere yet.
  noSubjectListings,

  /// The chosen subject is taught, but not in the chosen area.
  noSubjectInArea,
}

/// The results area of Explore (S05 §6).
sealed class ExploreResults {
  const ExploreResults();
}

/// First load, or after a change of tab, search, filters or sort.
final class ResultsLoading extends ExploreResults {
  const ResultsLoading();

  @override
  bool operator ==(Object other) => other is ResultsLoading;

  @override
  int get hashCode => (ResultsLoading).hashCode;
}

/// The request failed; [failure] tells offline from other errors. Nothing is
/// saved on the device, so offline always means "nothing saved" (S05 §6).
final class ResultsFailed extends ExploreResults {
  const ResultsFailed(this.failure);

  final Failure failure;

  bool get isOffline => failure is OfflineFailure;

  @override
  bool operator ==(Object other) =>
      other is ResultsFailed && other.failure == failure;

  @override
  int get hashCode => Object.hash(ResultsFailed, failure);
}

/// Nothing matched. [kind] picks the wording and the action.
final class ResultsEmpty extends ExploreResults {
  const ResultsEmpty(this.kind);

  final EmptyKind kind;

  @override
  bool operator ==(Object other) => other is ResultsEmpty && other.kind == kind;

  @override
  int get hashCode => Object.hash(ResultsEmpty, kind);
}

/// At least one result. [total] counts every match, [items] only the pages
/// loaded so far.
final class ResultsPage extends ExploreResults {
  ResultsPage({
    required Iterable<ExploreItem> items,
    required this.total,
    this.loadingMore = false,
    this.moreFailed = false,
  }) : items = List.unmodifiable(items);

  final List<ExploreItem> items;
  final int total;

  /// The next page is loading: one skeleton card at the end.
  final bool loadingMore;

  /// The next page failed: "Couldn't load more results." with "Try again".
  final bool moreFailed;

  bool get hasMore => items.length < total;

  ResultsPage copyWith({
    List<ExploreItem>? items,
    int? total,
    bool? loadingMore,
    bool? moreFailed,
  }) => ResultsPage(
    items: items ?? this.items,
    total: total ?? this.total,
    loadingMore: loadingMore ?? this.loadingMore,
    moreFailed: moreFailed ?? this.moreFailed,
  );

  @override
  bool operator ==(Object other) =>
      other is ResultsPage &&
      other.total == total &&
      other.loadingMore == loadingMore &&
      other.moreFailed == moreFailed &&
      listsEqual(other.items, items);

  @override
  int get hashCode =>
      Object.hash(total, loadingMore, moreFailed, Object.hashAll(items));
}

/// Everything Explore's View needs, apart from the display strings built from
/// it (see `ExploreView`).
@immutable
final class ExploreState {
  const ExploreState({
    required this.tab,
    required this.query,
    required this.activeQuery,
    required this.filters,
    required this.defaultAreaId,
    required this.defaultGradeId,
    required this.sort,
    required this.results,
    this.reference,
    this.searchFocusRequest = 0,
    this.study,
  });

  final ExploreTab tab;

  /// The student's studies (null while the system or grade is not chosen).
  final StudyProfile? study;

  /// The text in the search field, as typed.
  final String query;

  /// The search that is applied: the trimmed text once it has 2 characters, else
  /// empty (S05 §4.3). It follows [query] 300 ms after typing pauses.
  final String activeQuery;

  final ExploreFilters filters;

  /// The student's own area and grade (E-1).
  final AreaId? defaultAreaId;
  final GradeId? defaultGradeId;

  final ExploreSort sort;
  final ExploreResults results;

  /// `null` until the subjects, grades and areas have loaded.
  final ExploreReference? reference;

  /// Counts up when a link asks for the search field to be focused.
  final int searchFocusRequest;

  bool get isTeachers => tab == ExploreTab.teachers;

  /// The filters at their defaults: the student's area and grade, nothing else.
  ExploreFilters get defaultFilters =>
      ExploreFilters(areaId: defaultAreaId, gradeId: defaultGradeId);

  ExploreState copyWith({
    ExploreTab? tab,
    String? query,
    String? activeQuery,
    ExploreFilters? filters,
    AreaId? defaultAreaId,
    GradeId? defaultGradeId,
    bool clearDefaultArea = false,
    bool clearDefaultGrade = false,
    ExploreSort? sort,
    ExploreResults? results,
    ExploreReference? reference,
    int? searchFocusRequest,
  }) => ExploreState(
    study: study,
    tab: tab ?? this.tab,
    query: query ?? this.query,
    activeQuery: activeQuery ?? this.activeQuery,
    filters: filters ?? this.filters,
    defaultAreaId: clearDefaultArea
        ? null
        : (defaultAreaId ?? this.defaultAreaId),
    defaultGradeId: clearDefaultGrade
        ? null
        : (defaultGradeId ?? this.defaultGradeId),
    sort: sort ?? this.sort,
    results: results ?? this.results,
    reference: reference ?? this.reference,
    searchFocusRequest: searchFocusRequest ?? this.searchFocusRequest,
  );

  @override
  bool operator ==(Object other) =>
      other is ExploreState &&
      other.tab == tab &&
      other.query == query &&
      other.activeQuery == activeQuery &&
      other.filters == filters &&
      other.defaultAreaId == defaultAreaId &&
      other.defaultGradeId == defaultGradeId &&
      other.sort == sort &&
      other.results == results &&
      other.reference == reference &&
      other.searchFocusRequest == searchFocusRequest &&
      other.study == study;

  @override
  int get hashCode => Object.hash(
    tab,
    query,
    activeQuery,
    filters,
    defaultAreaId,
    defaultGradeId,
    sort,
    results,
    reference,
    searchFocusRequest,
    study,
  );
}
