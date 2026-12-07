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
import 'package:thanawia/data/models/area.dart';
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
  const SubjectTileData({required this.id, required this.name, this.iconKey});

  final SubjectId id;
  final String name;

  /// From the repository's subject record; picks the tile icon.
  final String? iconKey;

  @override
  bool operator ==(Object other) =>
      other is SubjectTileData &&
      other.id == id &&
      other.name == name &&
      other.iconKey == iconKey;

  @override
  int get hashCode => Object.hash(id, name, iconKey);
}

/// A row of the area picker.
@immutable
final class AreaOption {
  const AreaOption({required this.id, required this.label, this.searchText});

  /// Extra words the area search matches (the Arabic names).
  final String? searchText;

  final AreaId id;

  /// "Shoubra, Cairo".
  final String label;

  @override
  bool operator ==(Object other) =>
      other is AreaOption &&
      other.id == id &&
      other.label == label &&
      other.searchText == searchText;

  @override
  int get hashCode => Object.hash(id, label);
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
    this.areas = const [],
  });

  /// Demo builds show "Demo content" under the brand bar.
  final bool showDemoCaption;

  /// No area is chosen: teachers and centers are replaced by a prompt.
  final bool needsArea;

  final AreaId? areaId;

  /// "Shoubra, Cairo", or `null` while unknown ("Choose area").
  final String? areaLabel;

  /// "Shoubra": used in the empty-state titles.
  final String? areaName;

  /// The area picker's rows.
  final List<AreaOption> areas;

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
    List<AreaOption>? areas,
  }) => HomeState(
    showDemoCaption: showDemoCaption,
    needsArea: needsArea ?? this.needsArea,
    subjects: subjects ?? this.subjects,
    teachers: teachers ?? this.teachers,
    centers: centers ?? this.centers,
    areaId: areaId ?? this.areaId,
    areaLabel: areaLabel ?? this.areaLabel,
    areaName: areaName ?? this.areaName,
    areas: areas ?? this.areas,
  );

  @override
  bool operator ==(Object other) =>
      other is HomeState &&
      other.showDemoCaption == showDemoCaption &&
      other.needsArea == needsArea &&
      other.areaId == areaId &&
      other.areaLabel == areaLabel &&
      other.areaName == areaName &&
      listsEqual(other.areas, areas) &&
      other.subjects == subjects &&
      other.teachers == teachers &&
      other.centers == centers;

  @override
  int get hashCode => Object.hash(
    showDemoCaption,
    needsArea,
    areaId,
    areaLabel,
    areaName,
    Object.hashAll(areas),
    subjects,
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
/// - *Subjects:* the subjects of the student's branch in curriculum order
///   (`subject_scope.dart`, a first draft until decision D8); every subject
///   when the student has no branch.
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
    final preferences = ref.watch(studentPreferencesProvider);
    // The areas are the database's: when the list arrives (first start, no copy
    // on the device yet) or an administrator changes it, Home reads it again so
    // the area pill names the student's area. A repeat read with the same
    // content does not rebuild (the key is a hash of the areas).
    ref.watch(studyCatalogProvider.select((c) => Object.hashAll(c.areas)));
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

  Future<Result<(List<Area>, List<Subject>)>> _fetchReference(
    ListingsRepository listings,
    DisplayFormatters formatters,
  ) async {
    // The same list as onboarding and Explore: the study catalog's, whose areas
    // are the database's (or the copy on the device). Areas switched off are
    // left out, except the student's own.
    final Result<List<Area>> areas = Ok(
      ref.read(studyCatalogProvider).selectableAreas(_preferences.areaId),
    );
    final subjects = await listings.subjects();
    // Which subjects a track sees comes from the catalog tables when the
    // source has them (Phase 7A); a failure here only drops the narrowing.
    _trackSubjects = switch (await listings.trackSubjects()) {
      Ok(:final value) => value,
      Err() => null,
    };
    return switch ((areas, subjects)) {
      (Ok(value: final a), Ok(value: final s)) => Ok((
        a,
        // A subject no longer offered gets no tile; its classes stay findable.
        [
          for (final subject in s)
            if (subject.active) subject,
        ],
      )),
      (Err(:final failure), _) => Err(failure),
      (_, Err(:final failure)) => Err(failure),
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

  /// Whether the student's branch includes [subject] (every subject when the
  /// student has no branch, or the narrowing is off).
  bool _inScope(SubjectId subject) {
    if (!ref.read(subjectScopeProvider)) return true;
    final track = _preferences.trackId;
    if (track == null) return true;
    final fromCatalog = _trackSubjects;
    final scope = fromCatalog != null
        ? fromCatalog[track]
        : subjectsFor(_preferences);
    return scope == null || scope.contains(subject);
  }

  void _applyReference(Result<(List<Area>, List<Subject>)> result) {
    switch (result) {
      case Ok(value: (final areas, final subjects)):
        final formatters = ref.read(displayFormattersProvider);
        final options = [
          for (final area in areas)
            AreaOption(
              id: area.id,
              label: formatters.areaPickerLabel(area),
              searchText: formatters.areaSearchText(area),
            ),
        ];
        final chosen = areas.where((a) => a.id == _preferences.areaId);
        state = state.copyWith(
          areas: options,
          areaLabel: chosen.isEmpty ? null : formatters.areaLabel(chosen.first),
          areaName: chosen.isEmpty ? null : chosen.first.name,
          // A saved area that no longer exists counts as "not chosen".
          needsArea: _preferences.areaId == null || chosen.isEmpty,
          subjects: SectionState.fromResult(
            Ok([
              for (final subject in subjects)
                if (_inScope(subject.id))
                  SubjectTileData(
                    id: subject.id,
                    name: subject.name,
                    iconKey: subject.iconKey,
                  ),
            ]),
          ),
        );
      case Err(:final failure):
        // The area pill still names the student's area when the subjects cannot
        // be loaded (found offline on the emulator: it read "Choose area"): the
        // study catalog keeps the last list of areas on the device.
        final areas = ref
            .read(studyCatalogProvider)
            .selectableAreas(_preferences.areaId);
        final formatters = ref.read(displayFormattersProvider);
        final chosen = areas.where((a) => a.id == _preferences.areaId);
        state = state.copyWith(
          areas: [
            for (final area in areas)
              AreaOption(
                id: area.id,
                label: formatters.areaPickerLabel(area),
                searchText: formatters.areaSearchText(area),
              ),
          ],
          areaLabel: chosen.isEmpty ? null : formatters.areaLabel(chosen.first),
          areaName: chosen.isEmpty ? null : chosen.first.name,
          subjects: SectionError(failure),
        );
    }
  }

  void _applyTeachers(Result<List<TeacherCardData>> result) {
    state = state.copyWith(teachers: SectionState.fromResult(result));
  }

  void _applyCenters(Result<List<CenterCardData>> result) {
    state = state.copyWith(centers: SectionState.fromResult(result));
  }

  // --- intents -------------------------------------------------------------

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

  /// Changes the student's area; Home reloads for it. Returns the failure if it
  /// could not be saved (the area then stays as it was).
  Future<Failure?> changeArea(AreaId areaId) =>
      ref.read(studentPreferencesProvider.notifier).changeArea(areaId);
}
