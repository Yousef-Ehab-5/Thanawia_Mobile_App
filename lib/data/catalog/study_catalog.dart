import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/area_cache.dart';
import 'package:thanawia/data/catalog/study_reference.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';

/// The reference data a student chooses from when describing their studies
/// (S03 §3, S3-18): the education systems, the grades, the academic tracks that
/// apply to each (system, grade) pair, and the pilot areas.
///
/// All of it is managed data (Admin Dashboard: Geography and Catalog), so in a
/// build with a backend it comes from the database, with the last copy kept on
/// the device (see [studyCatalogProvider]). The bundled systems, grades and
/// tracks (the owner's approved mapping, S03 §3.1) are used until the first
/// read; the three bundled areas exist only for tests and the
/// fictional-fixtures configuration. Onboarding, Study preferences, sign-up,
/// the Home area picker and Explore all use the same catalog.
///
/// The IDs are permanent (they are stored on the device): never rename one.
final class StudyCatalog {
  StudyCatalog({
    required Iterable<EducationSystem> systems,
    required Iterable<Grade> grades,
    required Iterable<AcademicTrack> tracks,
    required Iterable<Area> areas,
    required Map<(EducationSystemId, GradeId), List<AcademicTrackId>>
    tracksByPair,
    this.areasKnown = true,
    this.referenceKnown = true,
    Set<(EducationSystemId, GradeId, AcademicTrackId)> inactiveOptions =
        const {},
  }) : inactiveOptions = Set.unmodifiable(inactiveOptions),
       systems = List.unmodifiable(systems),
       grades = List.unmodifiable(
         grades.toList()..sort((a, b) => a.level.compareTo(b.level)),
       ),
       tracks = List.unmodifiable(tracks),
       areas = List.unmodifiable(
         areas.toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
       ),
       _tracksByPair = {
         for (final entry in tracksByPair.entries)
           entry.key: List.unmodifiable(entry.value),
       } {
    _requireUnique(this.systems.map((s) => s.id), 'systems');
    _requireUnique(this.grades.map((g) => g.id), 'grades');
    _requireUnique(this.tracks.map((t) => t.id), 'tracks');
    _requireUnique(this.areas.map((a) => a.id), 'areas');
    if (this.systems.isEmpty || this.grades.isEmpty) {
      throw ArgumentError('the catalog needs systems and grades');
    }
    if (areasKnown && this.areas.isEmpty) {
      throw ArgumentError('a catalog with known areas needs at least one');
    }
    for (final track in this.tracks) {
      if (system(track.systemId) == null) {
        throw ArgumentError('track ${track.id} names an unknown system');
      }
    }
    for (final entry in _tracksByPair.entries) {
      final (systemId, gradeId) = entry.key;
      if (system(systemId) == null || grade(gradeId) == null) {
        throw ArgumentError('the track table names an unknown system or grade');
      }
      for (final id in entry.value) {
        final track = this.track(id);
        if (track == null || track.systemId != systemId) {
          throw ArgumentError('$id is not a track of $systemId');
        }
      }
    }
  }

  final List<EducationSystem> systems;

  /// Ordered by level: Secondary 1, 2, 3.
  final List<Grade> grades;
  final List<AcademicTrack> tracks;

  /// Ordered by [Area.sortOrder]. Every area, including those no longer offered
  /// (students and branches that already use one keep it); pickers show
  /// [selectableAreas].
  final List<Area> areas;

  /// False while [areas] is not what the database says now (nothing loaded yet,
  /// or only the copy on the device). Then a stored area that is not in the
  /// list is **not** judged invalid: it simply cannot be checked yet.
  final bool areasKnown;

  /// The same for the systems, grades and tracks.
  final bool referenceKnown;

  /// Grade-to-track choices an administrator no longer offers (the track itself
  /// may still be offered in another grade).
  final Set<(EducationSystemId, GradeId, AcademicTrackId)> inactiveOptions;

  /// A copy with another list of [areas] (same systems, grades and tracks).
  /// [authoritative] is false for a saved copy that may be out of date.
  StudyCatalog withAreas(Iterable<Area> areas, {bool authoritative = true}) =>
      StudyCatalog(
        systems: systems,
        grades: grades,
        tracks: tracks,
        areas: areas,
        tracksByPair: _tracksByPair,
        areasKnown: authoritative && areas.isNotEmpty,
        referenceKnown: referenceKnown,
        inactiveOptions: inactiveOptions,
      );

  /// A copy with the systems, grades and tracks of [reference] (same areas).
  StudyCatalog withReference(
    StudyReference reference, {
    bool authoritative = true,
  }) => StudyCatalog(
    systems: reference.systems,
    grades: reference.grades,
    tracks: reference.tracks,
    areas: areas,
    tracksByPair: reference.tracksByPair,
    areasKnown: areasKnown,
    referenceKnown: authoritative,
    inactiveOptions: reference.inactiveOptions,
  );

  /// The systems a picker offers: those still offered, plus [current].
  List<EducationSystem> selectableSystems([EducationSystemId? current]) => [
    for (final s in systems)
      if (s.active || s.id == current) s,
  ];

  /// The grades a picker offers: those still offered, plus [current].
  List<Grade> selectableGrades([GradeId? current]) => [
    for (final g in grades)
      if (g.active || g.id == current) g,
  ];

  /// The areas a picker offers: those still offered, plus [current] when the
  /// student or branch already has it and it has since been switched off.
  List<Area> selectableAreas([AreaId? current]) => [
    for (final a in areas)
      if (a.active || a.id == current) a,
  ];
  final Map<(EducationSystemId, GradeId), List<AcademicTrackId>> _tracksByPair;

  /// Every grade-to-track row, offered or not.
  Map<(EducationSystemId, GradeId), List<AcademicTrackId>> get tracksByPair =>
      Map.unmodifiable(_tracksByPair);

  static void _requireUnique(Iterable<Object> ids, String what) {
    final list = ids.toList();
    if (list.toSet().length != list.length) {
      throw ArgumentError('duplicate IDs in $what');
    }
  }

  EducationSystem? system(EducationSystemId id) =>
      systems.where((s) => s.id == id).firstOrNull;

  Grade? grade(GradeId id) => grades.where((g) => g.id == id).firstOrNull;

  AcademicTrack? track(AcademicTrackId id) =>
      tracks.where((t) => t.id == id).firstOrNull;

  Area? area(AreaId id) => areas.where((a) => a.id == id).firstOrNull;

  /// The tracks a student of [systemId] in [gradeId] chooses from, in display
  /// order: those still offered, plus [current] when the student already has it.
  /// **Empty when the pair has no tracks** (Secondary 1 of either system): then
  /// no track is asked for and none may be stored.
  List<AcademicTrack> tracksFor(
    EducationSystemId systemId,
    GradeId gradeId, {
    AcademicTrackId? current,
  }) => [
    for (final id
        in _tracksByPair[(systemId, gradeId)] ?? const <AcademicTrackId>[])
      if (id == current ||
          (track(id)!.active &&
              !inactiveOptions.contains((systemId, gradeId, id))))
        track(id)!,
  ];

  /// Whether "Not decided yet" can be chosen in [gradeId]: Secondary 1 only
  /// (S3-13). It is not a system, so the catalog does not list it.
  bool allowsUndecided(GradeId gradeId) => grade(gradeId)?.level == 1;
}

// --- The bundled catalog -------------------------------------------------------

const thanaweyaAmma = EducationSystemId('thanaweya-amma');
const egyptianBaccalaureate = EducationSystemId('egyptian-baccalaureate');

const secondary1 = GradeId('secondary-1');
const secondary2 = GradeId('secondary-2');
const secondary3 = GradeId('secondary-3');

const taScientific = AcademicTrackId('ta-scientific');
const taLiterary = AcademicTrackId('ta-literary');
const taScience = AcademicTrackId('ta-science');
const taMathematics = AcademicTrackId('ta-mathematics');
const ebMedicineLifeSciences = AcademicTrackId('eb-medicine-life-sciences');
const ebEngineeringComputerScience = AcademicTrackId(
  'eb-engineering-computer-science',
);
const ebBusiness = AcademicTrackId('eb-business');
const ebArtsLiterature = AcademicTrackId('eb-arts-literature');

const shoubraArea = AreaId('shoubra');
const shoubraElKheimaArea = AreaId('shoubra-el-kheima');
const ainShamsArea = AreaId('ain-shams');

/// The approved catalog (S03 §3.1, §3.2; owner decisions S3-6, S3-14).
final StudyCatalog bundledStudyCatalog = _bundled();

StudyCatalog _bundled() {
  AcademicTrack track(
    AcademicTrackId id,
    EducationSystemId system,
    String name,
  ) => AcademicTrack(id: id, systemId: system, name: name);
  final baccalaureateTracks = [
    ebMedicineLifeSciences,
    ebEngineeringComputerScience,
    ebBusiness,
    ebArtsLiterature,
  ];
  return StudyCatalog(
    systems: [
      EducationSystem(id: thanaweyaAmma, name: 'Thanaweya Amma'),
      EducationSystem(
        id: egyptianBaccalaureate,
        name: 'Egyptian Baccalaureate',
      ),
    ],
    grades: [
      Grade(id: secondary1, name: 'Secondary 1', level: 1),
      Grade(id: secondary2, name: 'Secondary 2', level: 2),
      Grade(id: secondary3, name: 'Secondary 3', level: 3),
    ],
    tracks: [
      track(taScientific, thanaweyaAmma, 'Scientific'),
      track(taLiterary, thanaweyaAmma, 'Literary'),
      track(taScience, thanaweyaAmma, 'Science'),
      track(taMathematics, thanaweyaAmma, 'Mathematics'),
      track(
        ebMedicineLifeSciences,
        egyptianBaccalaureate,
        'Medicine and Life Sciences',
      ),
      track(
        ebEngineeringComputerScience,
        egyptianBaccalaureate,
        'Engineering and Computer Science',
      ),
      track(ebBusiness, egyptianBaccalaureate, 'Business'),
      track(ebArtsLiterature, egyptianBaccalaureate, 'Arts and Literature'),
    ],
    areas: [
      Area(
        id: shoubraArea,
        name: 'Shoubra',
        governorate: 'Cairo',
        sortOrder: 1,
      ),
      Area(
        id: shoubraElKheimaArea,
        name: 'Shoubra El Kheima',
        governorate: 'Qalyubia',
        sortOrder: 2,
      ),
      Area(
        id: ainShamsArea,
        name: 'Ain Shams',
        governorate: 'Cairo',
        sortOrder: 3,
      ),
    ],
    tracksByPair: {
      // Secondary 1 has no track in either system.
      (thanaweyaAmma, secondary2): [taScientific, taLiterary],
      (thanaweyaAmma, secondary3): [taScience, taMathematics, taLiterary],
      (egyptianBaccalaureate, secondary2): baccalaureateTracks,
      (egyptianBaccalaureate, secondary3): baccalaureateTracks,
    },
  );
}

/// Whether the areas are read from the backend. `bootstrap.dart` turns it on in
/// every build that has a backend; tests and the fictional-fixtures world keep
/// the bundled areas.
final dynamicAreasProvider = Provider<bool>((ref) => false);

/// The last list of areas kept on the device (read at start-up). Empty when the
/// device has none yet.
final cachedAreasProvider = Provider<List<Area>>((ref) => const []);

/// Where the last list of areas is kept.
final areaCacheProvider = Provider<AreaCache>((ref) => const NoAreaCache());

/// How often the list of areas is read again while the app is open. A new area
/// added by an administrator reaches an open app within this time; a closed app
/// reads it at the next start. (The catalog itself is cached for five minutes.)
const Duration areasRefreshInterval = Duration(minutes: 5);

/// How often the areas are read again; `null` turns the repeat off (tests).
final areasRefreshProvider = Provider<Duration?>((ref) => areasRefreshInterval);

/// The areas could not be read; [failure] says whether it was the connection.
final class AreasUnavailable implements Exception {
  const AreasUnavailable(this.failure);

  final Failure failure;

  @override
  String toString() => 'The areas could not be read: $failure';
}

/// Reads the places again now (opening the location picker, "Try again").
final refreshPlacesProvider = Provider<void Function()>(
  (ref) => () {
    if (!ref.read(dynamicAreasProvider)) return;
    refreshListings(ref.read(listingsRepositoryProvider));
    ref.invalidate(liveAreasProvider);
  },
);

/// The areas as the database has them now. A failed read keeps the previous
/// list (or the copy on the device) and tries again at the next interval.
final liveAreasProvider = FutureProvider<List<Area>>((ref) async {
  final every = ref.watch(areasRefreshProvider);
  if (every != null) {
    final timer = Timer(every, () {
      refreshListings(ref.read(listingsRepositoryProvider));
      ref.invalidateSelf();
    });
    ref.onDispose(timer.cancel);
  }
  final result = await ref.watch(listingsRepositoryProvider).areas();
  switch (result) {
    case Ok(:final value):
      if (value.isNotEmpty) await ref.read(areaCacheProvider).save(value);
      return value;
    case Err(:final failure):
      throw AreasUnavailable(failure);
  }
});

/// The study catalog in use: the database's lists (live, else the copy on the
/// device) when the build has a backend, and the bundled ones otherwise. Only a
/// live list is authoritative enough to say a stored choice no longer exists.
final studyCatalogProvider = Provider<StudyCatalog>((ref) {
  var catalog = bundledStudyCatalog;
  if (ref.watch(studyReferenceRepositoryProvider) != null) {
    final StudyReference? live = ref.watch(liveStudyReferenceProvider).value;
    final StudyReference? known =
        live ?? ref.watch(cachedStudyReferenceProvider);
    catalog = known == null
        ? catalog.withReference(
            StudyReference.of(catalog),
            authoritative: false,
          )
        : catalog.withReference(known, authoritative: live != null);
  }
  if (!ref.watch(dynamicAreasProvider)) return catalog;
  final List<Area>? live = ref.watch(liveAreasProvider).value;
  final List<Area> areas = live ?? ref.watch(cachedAreasProvider);
  return catalog.withAreas(areas, authoritative: live != null);
});
