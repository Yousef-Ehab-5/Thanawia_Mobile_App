import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/collection_equality.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/section_state.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/catalog/subject_scope.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/display/listing_card_data.dart';

/// How many teachers and centers Home shows (S04 H-1, H-5).
const int homeTeacherCount = 2;
const int homeCenterCount = 2;

/// A subject shortcut tile.
@immutable
final class SubjectTileData {
  const SubjectTileData({
    required this.id,
    required this.name,
    this.nameAr,
    this.iconKey,
  });

  final SubjectId id;
  final String name;

  /// The Arabic name, shown and searched in "View all".
  final String? nameAr;

  /// From the repository's subject record; picks the tile icon.
  final String? iconKey;

  @override
  bool operator ==(Object other) =>
      other is SubjectTileData &&
      other.id == id &&
      other.name == name &&
      other.nameAr == nameAr &&
      other.iconKey == iconKey;

  @override
  int get hashCode => Object.hash(id, name, nameAr, iconKey);
}

/// Everything Home shows, display-ready (S04 §9). The View only renders it.
@immutable
final class HomeState {
  const HomeState({
    required this.showDemoCaption,
    required this.needsArea,
    required this.subjects,
    required this.teachers,
    required this.centers,
    this.areaId,
    this.areaLabel,
    this.areaName,
    this.otherSubjects = const [],
  });

  /// Subjects outside the student's track: listed in "View all" only.
  final List<SubjectTileData> otherSubjects;

  /// Demo builds show "Demo content" under the brand bar.
  final bool showDemoCaption;

  /// No area is chosen: teachers and centers are replaced by a prompt.
  final bool needsArea;

  final AreaId? areaId;

  /// "Shoubra, Cairo", or `null` while unknown ("Choose area").
  final String? areaLabel;

  /// "Shoubra": used in the empty-state titles.
  final String? areaName;

  final SectionState<List<SubjectTileData>> subjects;
  final SectionState<List<TeacherCardData>> teachers;
  final SectionState<List<CenterCardData>> centers;

  /// There is nothing to refresh against: the next request is a first one.
  bool get isLoading =>
      subjects is SectionLoading ||
      teachers is SectionLoading ||
      centers is SectionLoading;

  /// Teachers and centers both failed (the page-level error cases, S04 §6.6).
  bool get contentFailed =>
      !needsArea && teachers is SectionError && centers is SectionError;

  /// Teachers and centers both failed because there is no connection. Nothing
  /// is saved on the device, so this is always the "nothing saved" case.
  bool get contentOffline =>
      contentFailed &&
      (teachers as SectionError).isOffline &&
      (centers as SectionError).isOffline;

  /// Teachers and centers are both empty in the area (S04 §6.3).
  bool get contentEmpty =>
      !needsArea && teachers is SectionEmpty && centers is SectionEmpty;

  HomeState copyWith({
    bool? needsArea,
    SectionState<List<SubjectTileData>>? subjects,
    SectionState<List<TeacherCardData>>? teachers,
    SectionState<List<CenterCardData>>? centers,
    AreaId? areaId,
    String? areaLabel,
    String? areaName,
    List<SubjectTileData>? otherSubjects,
  }) => HomeState(
    showDemoCaption: showDemoCaption,
    needsArea: needsArea ?? this.needsArea,
    subjects: subjects ?? this.subjects,
    teachers: teachers ?? this.teachers,
    centers: centers ?? this.centers,
    areaId: areaId ?? this.areaId,
    areaLabel: areaLabel ?? this.areaLabel,
    areaName: areaName ?? this.areaName,
    otherSubjects: otherSubjects ?? this.otherSubjects,
  );

  @override
  bool operator ==(Object other) =>
      other is HomeState &&
      other.showDemoCaption == showDemoCaption &&
      other.needsArea == needsArea &&
      other.areaId == areaId &&
      other.areaLabel == areaLabel &&
      other.areaName == areaName &&
      other.subjects == subjects &&
      listsEqual(other.otherSubjects, otherSubjects) &&
      other.teachers == teachers &&
      other.centers == centers;

  @override
  int get hashCode => Object.hash(
    showDemoCaption,
    needsArea,
    areaId,
    areaLabel,
    areaName,
    subjects,
    Object.hashAll(otherSubjects),
    teachers,
    centers,
  );
}

/// Home's ViewModel (ADR-001): owns the state above and talks only to
/// repositories. Each section loads on its own, so one failure never blanks the
/// page (S04 §6).
///
/// **Selection (S04 H-2):**
/// - *Teachers:* in-person offerings at a branch in the student's area, for the
///   student's grade, most recently verified first then by name, the first two.
///   Online-only teachers are not shown on Home. The price is the lowest
///   per-session price in that area ("From …" only if prices differ).
/// - *Centers:* centers with a published branch in the area, most recently
///   verified first then by name, the first two.
/// - *Subjects:* the active subjects of the student's track, from the catalog's
///   track lists, in their configured order; every subject when the student has
///   no track or the track has no list (`subjectsOfTrack`). "View all" also
///   lists the others.
final homeNotifierProvider =
    NotifierProvider.autoDispose<HomeNotifier, HomeState>(HomeNotifier.new);

class HomeNotifier extends Notifier<HomeState> {
  int _generation = 0;
  StudentPreferences _preferences = const StudentPreferences();

  /// Each track's subjects from the catalog source (null: not known, then the
  /// bundled table is used).
  Map<AcademicTrackId, Set<SubjectId>>? _trackSubjects;

  @override
  HomeState build() {
    final demo = ref.watch(demoDataActiveProvider);
    // The saved details, in the area being browsed when there is one.
    final browsing = ref.watch(browsingAreaProvider);
    final preferences = ref
        .watch(studentPreferencesProvider)
        .whenData((saved) => discoveryPreferences(saved, browsing));
    // The areas are the database's: when the list arrives (first start, no copy
    // on the device yet) or an administrator changes it, Home reads it again so
    // the area pill names the student's area. A repeat read with the same
    // content does not rebuild (the key is a hash of the areas).
    ref.watch(studyCatalogProvider.select((c) => Object.hashAll(c.areas)));
    // A subject added, renamed, switched off or linked to a track while the app
    // is open: read the subjects again, without redrawing the rest.
    ref.listen(subjectCatalogKeyProvider.select((a) => a.value), (
      before,
      after,
    ) {
      if (before != null && after != null && before != after) {
        unawaited(_loadSubjects());
      }
    });
    final generation = ++_generation;
    final initial = HomeState(
      showDemoCaption: demo,
      needsArea: false,
      subjects: const SectionLoading(),
      teachers: const SectionLoading(),
      centers: const SectionLoading(),
    );
    switch (preferences) {
      case AsyncData(:final value):
        _preferences = value;
        scheduleMicrotask(() => _load(value, generation));
        final noArea = value.areaId == null;
        return initial.copyWith(
          needsArea: noArea,
          areaId: value.areaId,
          teachers: noArea ? const SectionEmpty() : null,
          centers: noArea ? const SectionEmpty() : null,
        );
      case AsyncError(:final error):
        final failure = UnexpectedFailure(error);
        return initial.copyWith(
          subjects: SectionError(failure),
          teachers: SectionError(failure),
          centers: SectionError(failure),
        );
      case AsyncLoading():
        return initial;
    }
  }

  bool _current(int generation) => ref.mounted && generation == _generation;

  // --- loading -------------------------------------------------------------

  void _load(StudentPreferences preferences, int generation) {
    final listings = ref.read(listingsRepositoryProvider);
    final formatters = ref.read(displayFormattersProvider);
    unawaited(
      _fetchReference(listings, formatters).then((result) {
        if (_current(generation)) _applyReference(result);
      }),
    );
    if (preferences.areaId == null) return;
    unawaited(
      _fetchTeachers(listings, formatters, preferences).then((result) {
        if (_current(generation)) _applyTeachers(result);
      }),
    );
    unawaited(
      _fetchCenters(listings, formatters, preferences).then((result) {
        if (_current(generation)) _applyCenters(result);
      }),
    );
  }

  Future<Result<List<Subject>>> _fetchReference(
    ListingsRepository listings,
    DisplayFormatters formatters,
  ) async {
    final subjects = await listings.subjects();
    // Which subjects a track sees comes from the catalog tables when the
    // source has them (Phase 7A); a failure here only drops the narrowing.
    _trackSubjects = switch (await listings.trackSubjects()) {
      Ok(:final value) => value,
      Err() => null,
    };
    return switch (subjects) {
      Ok(value: final s) => Ok(
        // A subject no longer offered gets no tile; its classes stay findable.
        [
          for (final subject in s)
            if (subject.active) subject,
        ],
      ),
      Err(:final failure) => Err(failure),
    };
  }

  Future<Result<List<TeacherCardData>>> _fetchTeachers(
    ListingsRepository listings,
    DisplayFormatters formatters,
    StudentPreferences preferences,
  ) async {
    final result = await listings.searchTeachers(
      TeacherSearch(
        filters: ListingFilters(
          areaId: preferences.areaId,
          gradeId: preferences.gradeId,
          study: studyProfileOf(preferences),
        ),
        modes: {TeachingMode.inPerson},
        sort: TeacherSort.recentlyVerified,
        page: PageRequest(limit: homeTeacherCount),
      ),
    );
    return switch (result) {
      Ok(:final value) => Ok([
        for (final teacher in value.items)
          buildTeacherCard(
            teacher,
            formatters,
            activeAreaId: preferences.areaId,
            compact: true,
          ),
      ]),
      Err(:final failure) => Err(failure),
    };
  }

  Future<Result<List<CenterCardData>>> _fetchCenters(
    ListingsRepository listings,
    DisplayFormatters formatters,
    StudentPreferences preferences,
  ) async {
    final result = await listings.searchCenters(
      CenterSearch(
        filters: ListingFilters(
          areaId: preferences.areaId,
          study: studyProfileOf(preferences),
        ),
        sort: CenterSort.recentlyVerified,
        page: PageRequest(limit: homeCenterCount),
      ),
    );
    return switch (result) {
      Ok(:final value) => Ok([
        for (final center in value.items)
          buildCenterCard(center, formatters, compact: true),
      ]),
      Err(:final failure) => Err(failure),
    };
  }

  // --- applying results ----------------------------------------------------

  /// The area pill's words, from the study catalog (the database's areas, or
  /// the copy on the device), so it names the area even when the subjects
  /// cannot be loaded.
  void _applyArea() {
    final formatters = ref.read(displayFormattersProvider);
    final id = _preferences.areaId;
    final chosen = id == null ? null : ref.read(studyCatalogProvider).area(id);
    state = state.copyWith(
      areaLabel: chosen == null ? null : formatters.areaLabel(chosen),
      areaName: chosen?.name,
    );
  }

  void _applyReference(Result<List<Subject>> result) {
    _applyArea();
    switch (result) {
      case Ok(value: final subjects):
        final id = _preferences.areaId;
        final scope = ref.read(subjectScopeProvider)
            ? subjectsOfTrack(_preferences.trackId, _trackSubjects)
            : null;
        SubjectTileData tile(Subject subject) => SubjectTileData(
          id: subject.id,
          name: subject.name,
          nameAr: subject.nameAr,
          iconKey: subject.iconKey,
        );
        state = state.copyWith(
          // A saved area that no longer exists counts as "not chosen".
          needsArea:
              id == null || ref.read(studyCatalogProvider).area(id) == null,
          subjects: SectionState.fromResult(
            Ok([
              for (final subject in subjects)
                if (scope == null || scope.contains(subject.id)) tile(subject),
            ]),
          ),
          otherSubjects: [
            for (final subject in subjects)
              if (scope != null && !scope.contains(subject.id)) tile(subject),
          ],
        );
      case Err(:final failure):
        state = state.copyWith(subjects: SectionError(failure));
    }
  }

  /// Reads the subjects again.
  Future<void> _loadSubjects() async {
    final generation = _generation;
    final result = await _fetchReference(
      ref.read(listingsRepositoryProvider),
      ref.read(displayFormattersProvider),
    );
    // A failed read keeps what is shown.
    if (_current(generation) && result is Ok) _applyReference(result);
  }

  void _applyTeachers(Result<List<TeacherCardData>> result) {
    state = state.copyWith(teachers: SectionState.fromResult(result));
  }

  void _applyCenters(Result<List<CenterCardData>> result) {
    state = state.copyWith(centers: SectionState.fromResult(result));
  }

  // --- intents -------------------------------------------------------------

  /// Opening "View all" reads the subjects from the database again.
  Future<void> reloadSubjects() {
    refreshListings(ref.read(listingsRepositoryProvider));
    return _loadSubjects();
  }

  /// Repeats everything (the full-page "Try again").
  void retryAll() => ref.invalidateSelf();

  /// Repeats the teachers section only.
  Future<void> retryTeachers() async {
    final generation = _generation;
    state = state.copyWith(teachers: const SectionLoading());
    final result = await _fetchTeachers(
      ref.read(listingsRepositoryProvider),
      ref.read(displayFormattersProvider),
      _preferences,
    );
    if (_current(generation)) _applyTeachers(result);
  }

  /// Repeats the centers section only.
  Future<void> retryCenters() async {
    final generation = _generation;
    state = state.copyWith(centers: const SectionLoading());
    final result = await _fetchCenters(
      ref.read(listingsRepositoryProvider),
      ref.read(displayFormattersProvider),
      _preferences,
    );
    if (_current(generation)) _applyCenters(result);
  }

  /// Pull to refresh (S04 §6.2). The page keeps showing what it has while the
  /// requests run. A section that fails keeps its earlier content. Returns
  /// `false` if anything failed, so the View can say "Couldn't refresh.
  /// Showing earlier results."
  Future<bool> refresh() async {
    final generation = _generation;
    final preferences = _preferences;
    final listings = ref.read(listingsRepositoryProvider);
    // Pull to refresh reads the database again, not the kept copy.
    refreshListings(listings);
    ref.read(refreshPlacesProvider)();
    final formatters = ref.read(displayFormattersProvider);
    final hasArea = preferences.areaId != null;
    final reference = await _fetchReference(listings, formatters);
    final teachers = hasArea
        ? await _fetchTeachers(listings, formatters, preferences)
        : null;
    final centers = hasArea
        ? await _fetchCenters(listings, formatters, preferences)
        : null;
    if (!_current(generation)) return true;

    var succeeded = true;
    if (reference is Ok) {
      _applyReference(reference);
    } else {
      succeeded = false;
      if (state.subjects is! SectionData) _applyReference(reference);
    }
    if (teachers != null) {
      if (teachers is Ok || state.teachers is! SectionData) {
        _applyTeachers(teachers);
      }
      succeeded = succeeded && teachers is Ok;
    }
    if (centers != null) {
      if (centers is Ok || state.centers is! SectionData) {
        _applyCenters(centers);
      }
      succeeded = succeeded && centers is Ok;
    }
    return succeeded;
  }

  /// Shows another area; Home reloads for it. The student's saved area is not
  /// changed.
  void browseArea(AreaId areaId) =>
      ref.read(browsingAreaProvider.notifier).show(areaId);
}
