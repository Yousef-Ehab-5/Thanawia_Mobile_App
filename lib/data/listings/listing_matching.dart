import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/study_fit.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/models/teacher.dart';

// Search matching and sorting for Explore and Home (S05 §4.6–§4.10), as pure
// functions over read models. The demo repository uses them now; the Supabase
// repository (Phase 7) implements the same rules in a query, and the shared
// repository tests keep both in step.
//
// Matching is done PER OFFERING: a teacher or center matches only if at least
// one offering in scope satisfies every active filter group at the same time
// (e.g. "Physics" + "Saturday" never matches Physics on Monday plus Math on
// Saturday).

/// The teacher's entry in the results, or `null` if no offering matches.
TeacherSummary? matchTeacher({
  required Teacher teacher,
  required Subject mainSubject,
  required List<OfferingInfo> offerings,
  required TeacherSearch search,
}) {
  final query = normalizeSearchText(search.filters.query);
  final matching = [
    for (final offering in offerings)
      if (_teacherOfferingMatches(teacher, offering, search, query)) offering,
  ];
  if (matching.isEmpty) return null;
  return TeacherSummary(
    teacher: teacher,
    mainSubject: mainSubject,
    offerings: offerings,
    matchingOfferings: matching,
  );
}

bool _teacherOfferingMatches(
  Teacher teacher,
  OfferingInfo offering,
  TeacherSearch search,
  String query,
) {
  final filters = search.filters;
  if (!_matchesOfferingGroups(offering, filters)) return false;

  // Area applies to in-person attendance; online counts in every area (R-4).
  // A hybrid class elsewhere still counts, unless only in-person was asked.
  final branch = offering.branch;
  final area = offering.area;
  final modes = search.modes.isEmpty
      ? offering.modes
      : offering.modes.intersection(search.modes);
  if (modes.isEmpty) return false;
  if (filters.areaId != null &&
      area != null &&
      area.id != filters.areaId &&
      !modes.contains(TeachingMode.online)) {
    return false;
  }

  // Max price: verified per-session prices only; monthly prices are excluded
  // while it is set (R-1).
  final maxPrice = search.maxPricePerSession;
  if (maxPrice != null) {
    final price = offering.price;
    if (price == null ||
        price.unit != PriceUnit.perSession ||
        price.amount > maxPrice) {
      return false;
    }
  }

  // Teachers tab search (R-3): teacher name, the offering's subject, title and
  // private group, and its center and area.
  return query.isEmpty ||
      _contains(teacher.name, query) ||
      _contains(teacher.nameAr, query) ||
      _contains(offering.subject.name, query) ||
      _contains(offering.subject.nameAr, query) ||
      _contains(branch?.center.name, query) ||
      _contains(branch?.center.nameAr, query) ||
      _contains(offering.offering.details?.title, query) ||
      _contains(offering.offering.details?.groupName, query) ||
      _contains(area?.name, query) ||
      _contains(area?.nameAr, query) ||
      _contains(area?.governorate, query) ||
      _contains(area?.governorateAr, query);
}

/// The center's entry in the results, or `null` if it does not match.
///
/// [branches] are the center's published branches in its order, and
/// [offeringsAt] gives the published offerings held at a branch.
///
/// A branch is in scope when it lies in the selected area. Subject, grade and
/// day filters are evaluated on the offerings at in-scope branches, never
/// center-wide (R-2). When none of them is active, an in-scope branch matches by
/// itself, so a branch without classes yet is still listed.
CenterSummary? matchCenter({
  required EducationCenter center,
  required List<BranchInfo> branches,
  required List<OfferingInfo> Function(BranchId) offeringsAt,
  required ListingFilters filters,
}) {
  final query = normalizeSearchText(filters.query);
  final offeringFiltersActive =
      filters.subjectIds.isNotEmpty ||
      filters.gradeId != null ||
      filters.days.isNotEmpty;

  final matchingBranches = <BranchInfo>[];
  final matchingOfferings = <OfferingInfo>[];
  for (final branch in branches) {
    if (filters.areaId != null && branch.area.id != filters.areaId) continue;

    // Centers tab search (R-3): center name, branch area, offering subjects.
    final placeMatchesQuery =
        query.isEmpty ||
        _contains(center.name, query) ||
        _contains(center.nameAr, query) ||
        _contains(branch.area.name, query) ||
        _contains(branch.area.nameAr, query) ||
        _contains(branch.area.governorate, query) ||
        _contains(branch.area.governorateAr, query);
    final offerings = [
      for (final offering in offeringsAt(branch.branch.id))
        if (_matchesOfferingGroups(offering, filters) &&
            (placeMatchesQuery ||
                _contains(offering.subject.name, query) ||
                _contains(offering.subject.nameAr, query)))
          offering,
    ];
    if (offerings.isNotEmpty || (!offeringFiltersActive && placeMatchesQuery)) {
      matchingBranches.add(branch);
      matchingOfferings.addAll(offerings);
    }
  }
  if (matchingBranches.isEmpty) return null;
  return CenterSummary(
    center: center,
    branches: branches,
    matchingBranches: matchingBranches,
    matchingOfferings: matchingOfferings,
  );
}

/// Subject, grade and day groups, shared by both tabs.
bool _matchesOfferingGroups(OfferingInfo offering, ListingFilters filters) {
  if (filters.subjectIds.isNotEmpty &&
      !filters.subjectIds.contains(offering.subject.id)) {
    return false;
  }
  final gradeId = filters.gradeId;
  if (gradeId != null && !offering.grades.any((g) => g.id == gradeId)) {
    return false;
  }
  if (filters.days.isNotEmpty &&
      !offering.currentSlots.any((slot) => filters.days.contains(slot.day))) {
    return false;
  }
  final study = filters.study;
  if (filters.studiesOnly &&
      study != null &&
      studyFit(offering.offering, study) == StudyFit.other) {
    return false;
  }
  return true;
}

/// The best fit of a result's matching classes for [study], as a rank (0 =
/// fits). A result with no matching class ranks with "unknown".
int _fitRank(Iterable<OfferingInfo> offerings, StudyProfile study) =>
    offerings.isEmpty
    ? StudyFit.unknown.index
    : bestFit(offerings.map((o) => studyFit(o.offering, study))).index;

bool _contains(String? text, String normalizedQuery) =>
    text != null && normalizeSearchText(text).contains(normalizedQuery);

/// Sorts teacher results (S05 §4.8). Ties always end in name, then ID, so the
/// order is stable across calls.
List<TeacherSummary> sortTeachers(
  Iterable<TeacherSummary> teachers,
  TeacherSort sort, {
  String query = '',
  StudyProfile? study,
}) {
  final normalizedQuery = normalizeSearchText(query);
  int byName(TeacherSummary a, TeacherSummary b) {
    final byName = compareNames(a.teacher.name, b.teacher.name);
    return byName != 0
        ? byName
        : a.teacher.id.value.compareTo(b.teacher.id.value);
  }

  int byRecency(TeacherSummary a, TeacherSummary b) {
    final byDate = compareMostRecentFirst(a.lastVerifiedOn, b.lastVerifiedOn);
    return byDate != 0 ? byDate : byName(a, b);
  }

  int byPrice(TeacherSummary a, TeacherSummary b, {required bool ascending}) {
    final pa = a.matchingPrice;
    final pb = b.matchingPrice;
    // Per-session prices first, then monthly, then teachers without a
    // verified price; amounts are compared only within the same unit.
    final byUnit = _priceRank(pa).compareTo(_priceRank(pb));
    if (byUnit != 0) return byUnit;
    if (pa != null && pb != null) {
      final byAmount = ascending
          ? pa.lowest.compareTo(pb.lowest)
          : pb.lowest.compareTo(pa.lowest);
      if (byAmount != 0) return byAmount;
    }
    return byName(a, b);
  }

  int byRelevance(TeacherSummary a, TeacherSummary b) {
    if (normalizedQuery.isNotEmpty) {
      final byStart = _startRank(
        a.teacher.name,
        normalizedQuery,
      ).compareTo(_startRank(b.teacher.name, normalizedQuery));
      if (byStart != 0) return byStart;
    }
    return byRecency(a, b);
  }

  final Comparator<TeacherSummary> compare = switch (sort) {
    TeacherSort.mostRelevant => byRelevance,
    TeacherSort.priceLowToHigh => (a, b) => byPrice(a, b, ascending: true),
    TeacherSort.priceHighToLow => (a, b) => byPrice(a, b, ascending: false),
    TeacherSort.recentlyVerified => byRecency,
    TeacherSort.nameAToZ => byName,
  };
  final fitFirst =
      study != null &&
      (sort == TeacherSort.mostRelevant ||
          sort == TeacherSort.recentlyVerified);
  if (!fitFirst) return teachers.toList()..sort(compare);
  final ranks = {
    for (final t in teachers) t: _fitRank(t.matchingOfferings, study),
  };
  return teachers.toList()..sort((a, b) {
    final byFit = ranks[a]!.compareTo(ranks[b]!);
    return byFit != 0 ? byFit : compare(a, b);
  });
}

/// Sorts center results (S05 §4.8).
List<CenterSummary> sortCenters(
  Iterable<CenterSummary> centers,
  CenterSort sort, {
  String query = '',
  StudyProfile? study,
}) {
  final normalizedQuery = normalizeSearchText(query);
  int byName(CenterSummary a, CenterSummary b) {
    final byName = compareNames(a.center.name, b.center.name);
    return byName != 0
        ? byName
        : a.center.id.value.compareTo(b.center.id.value);
  }

  int byRecency(CenterSummary a, CenterSummary b) {
    final byDate = compareMostRecentFirst(a.lastVerifiedOn, b.lastVerifiedOn);
    return byDate != 0 ? byDate : byName(a, b);
  }

  int byRelevance(CenterSummary a, CenterSummary b) {
    if (normalizedQuery.isNotEmpty) {
      final byStart = _startRank(
        a.center.name,
        normalizedQuery,
      ).compareTo(_startRank(b.center.name, normalizedQuery));
      if (byStart != 0) return byStart;
    }
    return byRecency(a, b);
  }

  final Comparator<CenterSummary> compare = switch (sort) {
    CenterSort.mostRelevant => byRelevance,
    CenterSort.recentlyVerified => byRecency,
    CenterSort.nameAToZ => byName,
  };
  final fitFirst =
      study != null &&
      (sort == CenterSort.mostRelevant || sort == CenterSort.recentlyVerified);
  if (!fitFirst) return centers.toList()..sort(compare);
  final ranks = {
    for (final c in centers) c: _fitRank(c.matchingOfferings, study),
  };
  return centers.toList()..sort((a, b) {
    final byFit = ranks[a]!.compareTo(ranks[b]!);
    return byFit != 0 ? byFit : compare(a, b);
  });
}

/// Case-insensitive name order (A–Z).
int compareNames(String a, String b) =>
    a.toLowerCase().compareTo(b.toLowerCase());

/// Newest date first; records without a date come last.
int compareMostRecentFirst(CalendarDate? a, CalendarDate? b) {
  if (a == b) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return b.compareTo(a);
}

int _priceRank(PriceSummary? price) =>
    price == null ? PriceUnit.values.length : price.unit.index;

int _startRank(String name, String normalizedQuery) =>
    normalizeSearchText(name).startsWith(normalizedQuery) ? 0 : 1;
