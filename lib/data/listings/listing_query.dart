import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/listings/study_fit.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';

/// Filters shared by the Teachers and Centers tabs of Explore (S05 §4.7).
///
/// Values inside a group combine with OR; groups combine with AND, evaluated
/// **per offering** (S05 §4.10). An empty set or `null` means "any".
final class ListingFilters {
  ListingFilters({
    this.query = '',
    Set<SubjectId> subjectIds = const {},
    this.gradeId,
    this.areaId,
    Set<Weekday> days = const {},
    this.study,
    this.studiesOnly = false,
  }) : subjectIds = Set.unmodifiable(subjectIds),
       days = Set.unmodifiable(days);

  /// Search text as typed; normalized before matching (R-3).
  final String query;
  final Set<SubjectId> subjectIds;

  /// `null` = all grades.
  final GradeId? gradeId;

  /// `null` = all areas. Online offerings count in every area (R-4).
  final AreaId? areaId;

  /// Matches offerings with a current slot on any of these days.
  final Set<Weekday> days;

  /// The student's studies (Phase 7A). When set, classes that fit come first
  /// in the "most relevant" and "recently verified" orders; other orders are
  /// the student's explicit choice and stay as they are.
  final StudyProfile? study;

  /// Keeps out classes classified for another system, grade or track
  /// ("Classes for my studies"). Unclassified classes stay: they may fit.
  final bool studiesOnly;

  @override
  bool operator ==(Object other) =>
      other is ListingFilters &&
      other.query == query &&
      setsEqual(other.subjectIds, subjectIds) &&
      other.gradeId == gradeId &&
      other.areaId == areaId &&
      setsEqual(other.days, days) &&
      other.study == study &&
      other.studiesOnly == studiesOnly;

  @override
  int get hashCode => Object.hash(
    query,
    Object.hashAllUnordered(subjectIds),
    gradeId,
    areaId,
    Object.hashAllUnordered(days),
    study,
    studiesOnly,
  );
}

/// Sort options for teachers (S05 §4.8). No ratings, popularity or distance.
enum TeacherSort {
  /// With a search: names starting with it first; then most recently verified;
  /// then name.
  mostRelevant,
  priceLowToHigh,
  priceHighToLow,
  recentlyVerified,
  nameAToZ,
}

/// Sort options for centers (S05 §4.8).
enum CenterSort { mostRelevant, recentlyVerified, nameAToZ }

/// Which page of results to return (20 per page, E-6).
final class PageRequest {
  PageRequest({this.offset = 0, this.limit = defaultLimit}) {
    if (offset < 0) {
      throw ArgumentError.value(offset, 'offset', 'must not be negative');
    }
    if (limit < 1 || limit > maxLimit) {
      throw ArgumentError.value(limit, 'limit', 'must be 1-$maxLimit');
    }
  }

  static const int defaultLimit = 20;
  static const int maxLimit = 100;

  final int offset;
  final int limit;

  @override
  bool operator ==(Object other) =>
      other is PageRequest && other.offset == offset && other.limit == limit;

  @override
  int get hashCode => Object.hash(offset, limit);
}

/// One page of results plus the total number of matches (for "3 teachers in
/// Shoubra" and the filter sheet's "Show {n} teachers").
final class ListingPage<T> {
  ListingPage({
    required Iterable<T> items,
    required this.totalCount,
    required this.offset,
  }) : items = List.unmodifiable(items);

  final List<T> items;
  final int totalCount;
  final int offset;

  bool get hasMore => offset + items.length < totalCount;
}

/// A teacher search: shared filters plus the teacher-only ones (E-4).
final class TeacherSearch {
  TeacherSearch({
    ListingFilters? filters,
    Set<TeachingMode> modes = const {},
    this.maxPricePerSession,
    this.sort = TeacherSort.mostRelevant,
    PageRequest? page,
  }) : filters = filters ?? ListingFilters(),
       modes = Set.unmodifiable(modes),
       page = page ?? PageRequest();

  final ListingFilters filters;

  /// In-person and/or Online; empty = both. Home uses in-person only.
  final Set<TeachingMode> modes;

  /// Keeps only offerings with a verified **per-session** price at or below
  /// this amount; monthly-priced offerings are excluded while it is set (R-1).
  final Money? maxPricePerSession;

  final TeacherSort sort;
  final PageRequest page;

  @override
  bool operator ==(Object other) =>
      other is TeacherSearch &&
      other.filters == filters &&
      setsEqual(other.modes, modes) &&
      other.maxPricePerSession == maxPricePerSession &&
      other.sort == sort &&
      other.page == page;

  @override
  int get hashCode => Object.hash(
    filters,
    Object.hashAllUnordered(modes),
    maxPricePerSession,
    sort,
    page,
  );
}

/// A center search (no mode or price filters, E-4).
final class CenterSearch {
  CenterSearch({
    ListingFilters? filters,
    this.sort = CenterSort.mostRelevant,
    PageRequest? page,
  }) : filters = filters ?? ListingFilters(),
       page = page ?? PageRequest();

  final ListingFilters filters;
  final CenterSort sort;
  final PageRequest page;

  @override
  bool operator ==(Object other) =>
      other is CenterSearch &&
      other.filters == filters &&
      other.sort == sort &&
      other.page == page;

  @override
  int get hashCode => Object.hash(filters, sort, page);
}

/// Normalizes search text (R-3): trims, collapses repeated whitespace and
/// ignores case. Arabic is matched the way people type it: short vowels and
/// the tatweel are ignored, the alef forms count as one letter, and ta
/// marbuta and alef maqsura match ha and ya (the same rule as the server's
/// `normalize_search_text`, which also drops titles for duplicate checks).
String normalizeSearchText(String text) => text
    .trim()
    .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
    .replaceAll(RegExp('[\u0623\u0625\u0622\u0671]'), '\u0627')
    .replaceAll('\u0629', '\u0647')
    .replaceAll('\u0649', '\u064A')
    .replaceAll(RegExp(r'\s+'), ' ')
    .toLowerCase();
