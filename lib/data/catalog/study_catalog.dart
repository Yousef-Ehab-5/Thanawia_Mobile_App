import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';

/// The reference data a student chooses from when describing their studies
/// (S03 §3, S3-18): the education systems, the grades, the academic tracks that
/// apply to each (system, grade) pair, and the pilot areas.
///
/// **It is reference data, not demo data and not listings.** It ships in every
/// build, is read with no network access, carries no `isDemo` flag, and is not
/// labelled "Demo". Onboarding, Study preferences, the Home area picker and
/// Explore's area filter all use the same [areas].
///
/// The table follows the owner's approved mapping (S03 §3.1). The IDs are
/// permanent (they are stored on the device): never rename one.
final class StudyCatalog {
  StudyCatalog({
    required Iterable<EducationSystem> systems,
    required Iterable<Grade> grades,
    required Iterable<AcademicTrack> tracks,
    required Iterable<Area> areas,
    required Map<(EducationSystemId, GradeId), List<AcademicTrackId>>
    tracksByPair,
  }) : systems = List.unmodifiable(systems),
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
    if (this.systems.isEmpty || this.grades.isEmpty || this.areas.isEmpty) {
      throw ArgumentError('the catalog needs systems, grades and areas');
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

  /// Ordered by [Area.sortOrder].
  final List<Area> areas;
  final Map<(EducationSystemId, GradeId), List<AcademicTrackId>> _tracksByPair;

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
  /// order. **Empty when the pair has no tracks** (Secondary 1 of either system):
  /// then no track is asked for and none may be stored.
  List<AcademicTrack> tracksFor(EducationSystemId systemId, GradeId gradeId) =>
      [
        for (final id
            in _tracksByPair[(systemId, gradeId)] ?? const <AcademicTrackId>[])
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

/// The study catalog in use: the bundled one, with no network involved. A test
/// can override it.
final studyCatalogProvider = Provider<StudyCatalog>(
  (ref) => bundledStudyCatalog,
);
