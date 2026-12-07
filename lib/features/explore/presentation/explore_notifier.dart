import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/explore_link.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/catalog/subject_scope.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/display/listing_card_data.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';

/// How many results one page holds (S05 E-6). Tests override it to exercise
/// paging with the small demo data.
final explorePageSizeProvider = Provider<int>(
  (ref) => PageRequest.defaultLimit,
);

/// How long typing must pause before the search runs (S05 E-5).
final exploreSearchDebounceProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 300),
);

/// Explore's ViewModel (ADR-001, S05 §9): owns the tab, search, filters, sort
/// and results, and talks only to the repositories. Display strings come from
/// `exploreViewProvider`, not from here.
///
/// - **Matching** is done by the repository, per offering (S05 §4.10).
/// - **Search** applies from 2 characters, 300 ms after typing pauses.
/// - **Links** from Home start a fresh search ([applyLink]).
/// - **Defaults:** the student's area and grade; changing them on Home moves
///   an Explore that still uses them.
/// - **No cache exists**, so "offline" always means nothing saved (S05 §6).
final exploreNotifierProvider =
    NotifierProvider.autoDispose<ExploreNotifier, ExploreState>(
      ExploreNotifier.new,
    );

class ExploreNotifier extends Notifier<ExploreState> {
  /// Counts reloads: an answer that arrives after a newer request started is
  /// ignored.
  int _generation = 0;
  Timer? _debounce;
  Future<Result<ExploreReference>>? _referenceLoad;
  bool _preferencesApplied = false;

  @override
  ExploreState build() {
    ref.onDispose(() => _debounce?.cancel());
    ref.listen(studentPreferencesProvider, (previous, next) {
      if (next case AsyncData(:final value)) _onPreferences(_discovery(value));
    });
    // Browsing another area on Home moves Explore's default area with it.
    ref.listen(browsingAreaProvider, (previous, next) {
      final saved = ref.read(studentPreferencesProvider).value;
      if (saved != null) _onPreferences(_discovery(saved));
    });
    // A new or renamed area reaches the filter without restarting the app: when
    // the list of areas changes, the reference lists are built again.
    ref.listen(studyCatalogProvider.select((c) => Object.hashAll(c.areas)), (
      previous,
      next,
    ) {
      if (previous == null || state.reference == null) return;
      _referenceLoad = null;
      unawaited(_loadReference());
    });
    // The same for subjects and their track lists.
    ref.listen(subjectCatalogKeyProvider.select((a) => a.value), (
      before,
      after,
    ) {
      if (before == null || after == null || before == after) return;
      if (state.reference == null) return;
      _referenceLoad = null;
      unawaited(_loadReference());
    });
    final preferences = ref.read(studentPreferencesProvider);
    var initial = ExploreState(
      tab: ExploreTab.teachers,
      query: '',
      activeQuery: '',
      filters: ExploreFilters(),
      defaultAreaId: null,
      defaultGradeId: null,
      sort: ExploreSort.mostRelevant,
      results: const ResultsLoading(),
    );
    switch (preferences) {
      case AsyncData(:final value):
        _preferencesApplied = true;
        initial = _withDefaults(
          initial,
          _discovery(value),
          followDefaults: false,
        );
        scheduleMicrotask(_reload);
      case AsyncError():
        _preferencesApplied = true;
        scheduleMicrotask(_reload);
      case AsyncLoading():
        break;
    }
    return initial;
  }

  bool _current(int generation) => ref.mounted && generation == _generation;

  /// The saved details, in the area being browsed when there is one.
  StudentPreferences _discovery(StudentPreferences saved) =>
      discoveryPreferences(saved, ref.read(browsingAreaProvider));

  // --- defaults and links ----------------------------------------------------

  /// A copy of [from] with the student's area and grade as the defaults. A
  /// filter that still equals the old default follows the new one.
  ExploreState _withDefaults(
    ExploreState from,
    StudentPreferences preferences, {
    required bool followDefaults,
  }) {
    var filters = from.filters;
    if (!followDefaults || filters.areaId == from.defaultAreaId) {
      filters = filters.withArea(preferences.areaId);
    }
    if (!followDefaults || filters.gradeId == from.defaultGradeId) {
      filters = filters.withGrade(preferences.gradeId);
    }
    return ExploreState(
      tab: from.tab,
      query: from.query,
      activeQuery: from.activeQuery,
      filters: filters,
      defaultAreaId: preferences.areaId,
      defaultGradeId: preferences.gradeId,
      sort: from.sort,
      results: from.results,
      reference: from.reference,
      searchFocusRequest: from.searchFocusRequest,
      study: studyProfileOf(preferences),
    );
  }

  void _onPreferences(StudentPreferences preferences) {
    final first = !_preferencesApplied;
    _preferencesApplied = true;
    final before = state;
    state = _withDefaults(before, preferences, followDefaults: !first);
    if (first || state.filters != before.filters) unawaited(_reload());
  }

  /// Opens Explore the way a link from Home asks (S04 §5, S05 §5): the Teachers
  /// or Centers tab, a subject preselected, all areas, the search focused. A
  /// link starts a fresh search: filters, search text and sort go back to the
  /// defaults first. A link with no parameters changes nothing.
  Future<void> applyLink(ExploreLink link) async {
    if (link.isNone) return;
    _debounce?.cancel();
    StudentPreferences preferences;
    try {
      preferences = _discovery(
        await ref.read(studentPreferencesProvider.future),
      );
    } on Object {
      preferences = const StudentPreferences();
    }
    if (!ref.mounted) return;
    _preferencesApplied = true;
    var filters = ExploreFilters(
      areaId: link.allAreas ? null : preferences.areaId,
      gradeId: preferences.gradeId,
    );
    final subject = link.subjectId;
    if (subject != null) {
      final id = SubjectId(subject);
      final known = state.reference;
      // Unknown subjects are ignored; before the subjects have loaded the ID is
      // kept and checked when they arrive.
      if (known == null || known.subject(id) != null) {
        filters = filters.withSubjects({id});
      }
    }
    state = ExploreState(
      tab: link.centers ? ExploreTab.centers : ExploreTab.teachers,
      query: '',
      activeQuery: '',
      filters: filters,
      defaultAreaId: preferences.areaId,
      defaultGradeId: preferences.gradeId,
      sort: ExploreSort.mostRelevant,
      results: const ResultsLoading(),
      reference: state.reference,
      searchFocusRequest: link.focusSearch
          ? state.searchFocusRequest + 1
          : state.searchFocusRequest,
      study: studyProfileOf(preferences),
    );
    await _reload();
  }

  // --- reference data --------------------------------------------------------

  Future<Result<ExploreReference>> _loadReference() =>
      _referenceLoad ??= _fetchReference();

  Future<Result<ExploreReference>> _fetchReference() async {
    final listings = ref.read(listingsRepositoryProvider);
    final formatters = ref.read(displayFormattersProvider);
    // The same area list as onboarding and Home: the study catalog's (the
    // database's areas, or the copy on the device). Areas switched off are left
    // out, except the one the student's search already uses.
    final Result<List<Area>> areas = Ok(
      ref
          .read(studyCatalogProvider)
          .selectableAreas(state.filters.areaId ?? state.defaultAreaId),
    );
    final subjects = await listings.subjects();
    final grades = await listings.grades();
    // A failure here only means the filters do not narrow to the track.
    final trackSubjects = switch (await listings.trackSubjects()) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (!ref.mounted) return const Err(UnexpectedFailure('disposed'));
    switch ((subjects, grades, areas)) {
      case (Ok(value: final s), Ok(value: final g), Ok(value: final a)):
        final reference = ExploreReference(
          trackSubjects: trackSubjects,
          subjects: [
            // Subjects and grades an administrator stopped offering are left
            // out, except one the current search already uses.
            for (final subject in s)
              if (subject.active || state.filters.subjects.contains(subject.id))
                ChoiceOption(
                  value: subject.id,
                  name: subject.name,
                  label: subject.name,
                ),
          ],
          grades: [
            for (final grade in g)
              if (grade.active || grade.id == state.filters.gradeId)
                ChoiceOption(
                  value: grade.id,
                  name: grade.name,
                  label: grade.name,
                ),
          ],
          areas: [
            for (final area in a)
              ChoiceOption(
                value: area.id,
                name: area.name,
                label: formatters.areaPickerLabel(area),
                searchText: formatters.areaSearchText(area),
              ),
          ],
        );
        _applyReference(reference);
        return Ok(reference);
      case (Err(:final failure), _, _):
        _referenceLoad = null; // so that "Try again" asks again
        return Err(failure);
      case (_, Err(:final failure), _):
        _referenceLoad = null;
        return Err(failure);
      case (_, _, Err(:final failure)):
        _referenceLoad = null;
        return Err(failure);
    }
  }

  /// Stores the reference data and drops filters that name something that no
  /// longer exists (a stale link or saved area).
  void _applyReference(ExploreReference reference) {
    final filters = state.filters;
    final subjects = {
      for (final id in filters.subjects)
        if (reference.subject(id) != null) id,
    };
    final area = filters.areaId;
    final grade = filters.gradeId;
    final defaultArea = state.defaultAreaId;
    final defaultGrade = state.defaultGradeId;
    final knownArea = area != null && reference.area(area) != null;
    final knownGrade = grade != null && reference.grade(grade) != null;
    final sanitized = ExploreFilters(
      subjects: subjects,
      gradeId: knownGrade ? grade : null,
      areaId: knownArea ? area : null,
      modes: filters.modes,
      maxPrice: filters.maxPrice,
      days: filters.days,
      studiesOnly: filters.studiesOnly,
    );
    state = ExploreState(
      tab: state.tab,
      query: state.query,
      activeQuery: state.activeQuery,
      filters: sanitized,
      defaultAreaId: defaultArea != null && reference.area(defaultArea) != null
          ? defaultArea
          : null,
      defaultGradeId:
          defaultGrade != null && reference.grade(defaultGrade) != null
          ? defaultGrade
          : null,
      sort: state.sort,
      results: state.results,
      reference: reference,
      searchFocusRequest: state.searchFocusRequest,
      study: state.study,
    );
  }

  // --- loading results -------------------------------------------------------

  /// Runs the search for the current tab, filters, search text and sort, from
  /// the first page (S05 §6 "Loading").
  Future<void> _reload() async {
    final generation = ++_generation;
    state = state.copyWith(results: const ResultsLoading());
    final reference = await _loadReference();
    if (!_current(generation)) return;
    if (reference case Err(:final failure)) {
      state = state.copyWith(results: ResultsFailed(failure));
      return;
    }
    final results = await _firstPage();
    if (!_current(generation)) return;
    state = state.copyWith(results: results);
  }

  /// The first page as results state; classifies an empty answer.
  Future<ExploreResults> _firstPage() async {
    final first = await _run(
      tab: state.tab,
      filters: state.filters,
      query: state.activeQuery,
      sort: state.sort,
    );
    switch (first) {
      case Err(:final failure):
        return ResultsFailed(failure);
      case Ok(value: (final items, final total)):
        if (total > 0) return ResultsPage(items: items, total: total);
        return ResultsEmpty(await _classifyEmpty());
    }
  }

  /// Searches and builds display-ready cards. [limit] defaults to the page
  /// size; counting passes 1.
  Future<Result<(List<ExploreItem>, int)>> _run({
    required ExploreTab tab,
    required ExploreFilters filters,
    required String query,
    required ExploreSort sort,
    int offset = 0,
    int? limit,
  }) async {
    final listings = ref.read(listingsRepositoryProvider);
    final formatters = ref.read(displayFormattersProvider);
    final page = PageRequest(
      offset: offset,
      limit: limit ?? ref.read(explorePageSizeProvider),
    );
    final shared = ListingFilters(
      query: query,
      subjectIds: filters.subjects,
      gradeId: filters.gradeId,
      areaId: filters.areaId,
      days: filters.days,
      study: state.study,
      studiesOnly: filters.studiesOnly,
    );
    switch (tab) {
      case ExploreTab.teachers:
        final result = await listings.searchTeachers(
          TeacherSearch(
            filters: shared,
            modes: filters.modes,
            maxPricePerSession: filters.maxPrice,
            sort: sort.teacherSort,
            page: page,
          ),
        );
        return _cards(result, (summary) {
          return TeacherItem(
            buildTeacherCard(summary, formatters, activeAreaId: filters.areaId),
          );
        });
      case ExploreTab.centers:
        final result = await listings.searchCenters(
          CenterSearch(filters: shared, sort: sort.centerSort, page: page),
        );
        return _cards(
          result,
          (summary) => CenterItem(buildCenterCard(summary, formatters)),
        );
    }
  }

  Result<(List<ExploreItem>, int)> _cards<T>(
    Result<ListingPage<T>> result,
    ExploreItem Function(T summary) build,
  ) => switch (result) {
    Ok(:final value) => Ok((
      [for (final item in value.items) build(item)],
      value.totalCount,
    )),
    Err(:final failure) => Err(failure),
  };

  /// Why nothing matched (S05 §6): the search text, the filters, or no
  /// listings at all in the chosen area and grade.
  Future<EmptyKind> _classifyEmpty() async {
    final s = state;
    if (s.activeQuery.isNotEmpty) {
      final withoutQuery = await _count(s.tab, s.filters, '');
      if (withoutQuery != null && withoutQuery > 0) {
        return EmptyKind.noResultsSearch;
      }
    }
    final bySubject = await _classifySubject();
    if (bySubject != null) return bySubject;
    final scope = ExploreFilters(
      areaId: s.filters.areaId,
      gradeId: s.filters.gradeId,
    );
    if (_narrowsBeyondScope(s.filters, s.tab)) {
      final inScope = await _count(s.tab, scope, '');
      // If the scope itself holds listings, the filters are what removed them.
      if (inScope == null || inScope > 0) return EmptyKind.noResultsFilters;
    }
    return s.filters.areaId != null
        ? EmptyKind.emptyArea
        : EmptyKind.noResultsFilters;
  }

  /// When one subject is the only thing narrowing the area and grade: does
  /// anyone teach it at all, or only elsewhere? `null` when neither says it.
  Future<EmptyKind?> _classifySubject() async {
    final s = state;
    final f = s.filters;
    final narrowedMore =
        s.activeQuery.isNotEmpty ||
        f.days.isNotEmpty ||
        f.studiesOnly ||
        (s.tab == ExploreTab.teachers &&
            (f.modes.isNotEmpty || f.maxPrice != null));
    if (f.subjects.length != 1 || narrowedMore) return null;
    final anywhere = await _count(
      s.tab,
      ExploreFilters(subjects: f.subjects),
      '',
    );
    if (anywhere == 0) return EmptyKind.noSubjectListings;
    if (f.areaId == null) return null;
    final elsewhere = await _count(
      s.tab,
      ExploreFilters(subjects: f.subjects, gradeId: f.gradeId),
      '',
    );
    return (elsewhere ?? 0) > 0 ? EmptyKind.noSubjectInArea : null;
  }

  /// Whether any filter other than the area and grade applies on [tab].
  static bool _narrowsBeyondScope(ExploreFilters f, ExploreTab tab) =>
      f.subjects.isNotEmpty ||
      f.days.isNotEmpty ||
      (tab == ExploreTab.teachers &&
          (f.modes.isNotEmpty || f.maxPrice != null));

  Future<int?> _count(
    ExploreTab tab,
    ExploreFilters filters,
    String query,
  ) async {
    final result = await _run(
      tab: tab,
      filters: filters,
      query: query,
      sort: ExploreSort.mostRelevant,
      limit: 1,
    );
    return switch (result) {
      Ok(value: (_, final total)) => total,
      Err() => null,
    };
  }

  /// How many results [filters] would give on the current tab and search; used
  /// by the filter sheet's "Show {n} teachers" (S05 §4.7).
  Future<Result<int>> countMatches(ExploreFilters filters) async {
    final result = await _run(
      tab: state.tab,
      filters: filters,
      query: state.activeQuery,
      sort: ExploreSort.mostRelevant,
      limit: 1,
    );
    return switch (result) {
      Ok(value: (_, final total)) => Ok(total),
      Err(:final failure) => Err(failure),
    };
  }

  // --- intents ---------------------------------------------------------------

  /// Switches tab (S05 §4.2): search and shared filters stay; a sort the new tab
  /// does not have goes back to "Most relevant".
  void setTab(ExploreTab tab) {
    if (tab == state.tab) return;
    final sort = tab == ExploreTab.centers && !state.sort.existsForCenters
        ? ExploreSort.mostRelevant
        : state.sort;
    state = state.copyWith(tab: tab, sort: sort);
    unawaited(_reload());
  }

  /// The search text changed. It applies 300 ms after typing pauses, and only
  /// from 2 characters (S05 §4.3).
  void setQuery(String text) {
    _debounce?.cancel();
    state = state.copyWith(query: text);
    final effective = _effectiveQuery(text);
    if (effective == state.activeQuery) return;
    _debounce = Timer(ref.read(exploreSearchDebounceProvider), () {
      if (!ref.mounted) return;
      state = state.copyWith(activeQuery: effective);
      unawaited(_reload());
    });
  }

  /// The clear (×) button and "Clear search": empties the search at once.
  void clearQuery() {
    _debounce?.cancel();
    final hadSearch = state.activeQuery.isNotEmpty;
    state = state.copyWith(query: '', activeQuery: '');
    if (hadSearch) unawaited(_reload());
  }

  static String _effectiveQuery(String text) {
    final collapsed = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    return collapsed.length >= 2 ? collapsed : '';
  }

  void setSort(ExploreSort sort) {
    if (sort == state.sort) return;
    if (state.tab == ExploreTab.centers && !sort.existsForCenters) return;
    state = state.copyWith(sort: sort);
    unawaited(_reload());
  }

  /// Applies the filter sheet's draft ("Show {n} teachers").
  void applyFilters(ExploreFilters draft) {
    if (draft == state.filters) return;
    state = state.copyWith(filters: draft);
    unawaited(_reload());
  }

  /// Removes one active filter (an active-filter chip's ×). Area and grade go
  /// back to the student's own.
  void removeFilter(FilterKey key) {
    final f = state.filters;
    final next = switch (key.kind) {
      FilterKind.subject => f.withSubjects({
        for (final id in f.subjects)
          if (id.value != key.id) id,
      }),
      FilterKind.grade => f.withGrade(state.defaultGradeId),
      FilterKind.area => f.withArea(state.defaultAreaId),
      FilterKind.mode => f.withModes({
        for (final mode in f.modes)
          if (mode.name != key.id) mode,
      }),
      FilterKind.maxPrice => f.withMaxPrice(null),
      FilterKind.day => f.withDays({
        for (final day in f.days)
          if (day.name != key.id) day,
      }),
      FilterKind.studies => f.withStudiesOnly(false),
    };
    applyFilters(next);
  }

  /// "Reset" and "Clear filters": every filter back to the defaults. The search
  /// text stays.
  void resetFilters() => applyFilters(state.defaultFilters);

  /// "Show all areas" on the empty-area state.
  void showAllAreas() => applyFilters(state.filters.withArea(null));

  /// Loads the next page (S05 E-6). After a failed page nothing loads by
  /// itself again: only the "Try again" button ([retry]) asks once more.
  Future<void> loadMore({bool retry = false}) async {
    final page = state.results;
    if (page is! ResultsPage || page.loadingMore || !page.hasMore) return;
    if (page.moreFailed && !retry) return;
    final generation = _generation;
    state = state.copyWith(
      results: page.copyWith(loadingMore: true, moreFailed: false),
    );
    final result = await _run(
      tab: state.tab,
      filters: state.filters,
      query: state.activeQuery,
      sort: state.sort,
      offset: page.items.length,
    );
    if (!_current(generation)) return;
    final current = state.results;
    if (current is! ResultsPage) return;
    state = state.copyWith(
      results: switch (result) {
        Ok(value: (final items, final total)) => current.copyWith(
          items: [...current.items, ...items],
          total: total,
          loadingMore: false,
        ),
        Err() => current.copyWith(loadingMore: false, moreFailed: true),
      },
    );
  }

  /// "Try again" on the full-page error: repeats the search.
  Future<void> retry() => _reload();

  /// Pull to refresh (S05 §6). Results stay visible while the first page is
  /// asked for again; if that fails they stay as they were. Returns `false` on
  /// failure, so the View can say "Couldn't refresh. Showing earlier results."
  Future<bool> refresh() async {
    final generation = _generation;
    // Pull to refresh reads the database again, not the kept copy.
    refreshListings(ref.read(listingsRepositoryProvider));
    ref.read(refreshPlacesProvider)();
    _referenceLoad = null;
    final reference = await _loadReference();
    if (reference is Err) {
      return false;
    }
    final result = await _run(
      tab: state.tab,
      filters: state.filters,
      query: state.activeQuery,
      sort: state.sort,
    );
    if (!_current(generation)) return true;
    switch (result) {
      case Err(:final failure):
        if (state.results is! ResultsPage) {
          state = state.copyWith(results: ResultsFailed(failure));
        }
        return false;
      case Ok(value: (final items, final total)):
        state = state.copyWith(
          results: total > 0
              ? ResultsPage(items: items, total: total)
              : ResultsEmpty(await _classifyEmpty()),
        );
        return true;
    }
  }
}
