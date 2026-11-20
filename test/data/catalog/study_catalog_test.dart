import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';

// The bundled study catalog (S03 §3.1, §3.2): reference data that ships in every
// build, independent of the demo listings.

List<String> _names(Iterable<AcademicTrack> tracks) => [
  for (final t in tracks) t.name,
];

List<String> _ids(Iterable<AcademicTrack> tracks) => [
  for (final t in tracks) t.id.value,
];

void main() {
  final catalog = bundledStudyCatalog;

  group('contents', () {
    test('two education systems, with permanent IDs', () {
      expect(
        [for (final s in catalog.systems) (s.id.value, s.name)],
        [
          ('thanaweya-amma', 'Thanaweya Amma'),
          ('egyptian-baccalaureate', 'Egyptian Baccalaureate'),
        ],
      );
    });

    test('three grades in order, with permanent IDs', () {
      expect(
        [for (final g in catalog.grades) (g.id.value, g.name, g.level)],
        [
          ('secondary-1', 'Secondary 1', 1),
          ('secondary-2', 'Secondary 2', 2),
          ('secondary-3', 'Secondary 3', 3),
        ],
      );
    });

    test('the three approved pilot areas, in order (S3-6)', () {
      expect(
        [for (final a in catalog.areas) (a.id.value, a.name, a.governorate)],
        [
          ('shoubra', 'Shoubra', 'Cairo'),
          ('shoubra-el-kheima', 'Shoubra El Kheima', 'Qalyubia'),
          ('ain-shams', 'Ain Shams', 'Cairo'),
        ],
      );
    });

    test(
      'eight tracks, each belonging to one system, IDs prefixed by system',
      () {
        expect(catalog.tracks, hasLength(8));
        for (final track in catalog.tracks) {
          final prefix = track.systemId == thanaweyaAmma ? 'ta-' : 'eb-';
          expect(track.id.value, startsWith(prefix), reason: '${track.id}');
        }
        expect(
          {for (final t in catalog.tracks) t.id.value}.length,
          catalog.tracks.length,
          reason: 'no two tracks share an ID',
        );
      },
    );

    test('the fourth Baccalaureate track is "Arts and Literature" (S3-14)', () {
      final track = catalog.track(ebArtsLiterature)!;
      expect(track.name, 'Arts and Literature');
      expect(track.id.value, 'eb-arts-literature');
      expect(
        catalog.track(const AcademicTrackId('eb-arts-humanities')),
        isNull,
      );
    });

    test('"Not decided yet" is not a system and has no catalog entry', () {
      expect(catalog.systems, hasLength(2));
      expect(
        catalog.systems.map((s) => s.id.value),
        isNot(contains('undecided')),
      );
    });
  });

  group('the grade-to-track table (S03 §3.1)', () {
    test('Secondary 1 has no track in either system', () {
      expect(catalog.tracksFor(thanaweyaAmma, secondary1), isEmpty);
      expect(catalog.tracksFor(egyptianBaccalaureate, secondary1), isEmpty);
    });

    test('Thanaweya Amma, Secondary 2: Scientific, Literary', () {
      final tracks = catalog.tracksFor(thanaweyaAmma, secondary2);
      expect(_names(tracks), ['Scientific', 'Literary']);
      expect(_ids(tracks), ['ta-scientific', 'ta-literary']);
    });

    test('Thanaweya Amma, Secondary 3: Science, Mathematics, Literary', () {
      final tracks = catalog.tracksFor(thanaweyaAmma, secondary3);
      expect(_names(tracks), ['Science', 'Mathematics', 'Literary']);
      expect(_ids(tracks), ['ta-science', 'ta-mathematics', 'ta-literary']);
    });

    for (final grade in [secondary2, secondary3]) {
      test('Baccalaureate, ${grade.value}: the four tracks', () {
        final tracks = catalog.tracksFor(egyptianBaccalaureate, grade);
        expect(_names(tracks), [
          'Medicine and Life Sciences',
          'Engineering and Computer Science',
          'Business',
          'Arts and Literature',
        ]);
        expect(_ids(tracks), [
          'eb-medicine-life-sciences',
          'eb-engineering-computer-science',
          'eb-business',
          'eb-arts-literature',
        ]);
      });
    }

    test('ta-literary is valid in both Secondary 2 and 3; the other '
        'Thanaweya Amma tracks in one grade only', () {
      bool offered(AcademicTrackId id, GradeId grade) =>
          catalog.tracksFor(thanaweyaAmma, grade).any((t) => t.id == id);
      expect(offered(taLiterary, secondary2), isTrue);
      expect(offered(taLiterary, secondary3), isTrue);
      expect(offered(taScientific, secondary2), isTrue);
      expect(offered(taScientific, secondary3), isFalse);
      expect(offered(taScience, secondary3), isTrue);
      expect(offered(taScience, secondary2), isFalse);
      expect(offered(taMathematics, secondary2), isFalse);
    });

    test('a pair with tracks always offers at least two (never a lone '
        'option to preselect)', () {
      for (final system in catalog.systems) {
        for (final grade in catalog.grades) {
          final tracks = catalog.tracksFor(system.id, grade.id);
          expect(tracks.isEmpty || tracks.length >= 2, isTrue);
        }
      }
    });

    test('no track of one system is offered in the other', () {
      for (final grade in catalog.grades) {
        for (final track in catalog.tracksFor(thanaweyaAmma, grade.id)) {
          expect(track.systemId, thanaweyaAmma);
        }
        for (final track in catalog.tracksFor(
          egyptianBaccalaureate,
          grade.id,
        )) {
          expect(track.systemId, egyptianBaccalaureate);
        }
      }
    });

    test('"Not decided yet" is allowed in Secondary 1 only', () {
      expect(catalog.allowsUndecided(secondary1), isTrue);
      expect(catalog.allowsUndecided(secondary2), isFalse);
      expect(catalog.allowsUndecided(secondary3), isFalse);
      expect(catalog.allowsUndecided(const GradeId('nope')), isFalse);
    });

    test('lookups of unknown IDs are null, not guesses', () {
      expect(catalog.system(const EducationSystemId('x')), isNull);
      expect(catalog.grade(const GradeId('x')), isNull);
      expect(catalog.area(const AreaId('x')), isNull);
      expect(catalog.track(const AcademicTrackId('x')), isNull);
      expect(
        catalog.tracksFor(const EducationSystemId('x'), secondary3),
        isEmpty,
      );
    });
  });

  group('the catalog validates itself', () {
    StudyCatalog build({
      List<EducationSystem>? systems,
      List<Grade>? grades,
      List<AcademicTrack>? tracks,
      List<Area>? areas,
      Map<(EducationSystemId, GradeId), List<AcademicTrackId>>? table,
    }) => StudyCatalog(
      systems: systems ?? [EducationSystem(id: thanaweyaAmma, name: 'A')],
      grades: grades ?? [Grade(id: secondary1, name: 'S1', level: 1)],
      tracks: tracks ?? const [],
      areas:
          areas ??
          [
            Area(
              id: shoubraArea,
              name: 'Shoubra',
              governorate: 'Cairo',
              sortOrder: 1,
            ),
          ],
      tracksByPair: table ?? const {},
    );

    test('a minimal catalog is fine', () => expect(build, returnsNormally));

    test('duplicate IDs are refused', () {
      expect(
        () => build(
          areas: [
            Area(id: shoubraArea, name: 'A', governorate: 'G', sortOrder: 1),
            Area(id: shoubraArea, name: 'B', governorate: 'G', sortOrder: 2),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('empty systems, grades or areas are refused', () {
      expect(() => build(systems: const []), throwsArgumentError);
      expect(() => build(grades: const []), throwsArgumentError);
      expect(() => build(areas: const []), throwsArgumentError);
    });

    test(
      'a track of an unknown system, or in the wrong system, is refused',
      () {
        expect(
          () => build(
            tracks: [
              AcademicTrack(
                id: taScience,
                systemId: const EducationSystemId('x'),
                name: 'Science',
              ),
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => build(
            systems: [
              EducationSystem(id: thanaweyaAmma, name: 'A'),
              EducationSystem(id: egyptianBaccalaureate, name: 'B'),
            ],
            tracks: [
              AcademicTrack(
                id: taScience,
                systemId: thanaweyaAmma,
                name: 'Science',
              ),
            ],
            table: {
              (egyptianBaccalaureate, secondary1): [taScience],
            },
          ),
          throwsArgumentError,
        );
      },
    );
  });

  group('it is reference data, not demo data or listings', () {
    test('no catalog file mentions demo data, listings or an isDemo flag', () {
      final files = [
        'lib/data/catalog/study_catalog.dart',
        'lib/data/models/education_system.dart',
      ];
      for (final path in files) {
        final code = File(path)
            .readAsLinesSync()
            .where((line) => !line.trimLeft().startsWith('//'))
            .join(' ');
        expect(code.toLowerCase(), isNot(contains('isdemo')), reason: path);
        expect(code, isNot(contains('DemoListings')), reason: path);
        expect(code, isNot(contains('ListingsRepository')), reason: path);
      }
    });

    test('it is available with no network or repository at all', () {
      // A bare provider read: nothing is overridden, nothing is awaited.
      expect(bundledStudyCatalog.areas, hasLength(3));
    });
  });
}
