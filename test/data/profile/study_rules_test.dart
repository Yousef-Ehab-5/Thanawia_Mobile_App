import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_rules.dart';

// checkStudy against an independent copy of the approved table (S03 §3.1): every
// combination of grade, system choice and track, in the same way the gate, the
// reader and the saver use it.

const _unknownGrade = GradeId('secondary-9');
const _unknownSystem = EducationSystemId('other-system');
const _unknownTrack = AcademicTrackId('unknown-track');

const _s1 = GradeId('secondary-1');
const _s2 = GradeId('secondary-2');
const _s3 = GradeId('secondary-3');
const _ta = EducationSystemId('thanaweya-amma');
const _eb = EducationSystemId('egyptian-baccalaureate');

/// The approved table, written out independently of the catalog's code.
const _table = <(EducationSystemId, GradeId), List<String>>{
  (_ta, _s1): [],
  (_eb, _s1): [],
  (_ta, _s2): ['ta-scientific', 'ta-literary'],
  (_ta, _s3): ['ta-science', 'ta-mathematics', 'ta-literary'],
  (_eb, _s2): [
    'eb-medicine-life-sciences',
    'eb-engineering-computer-science',
    'eb-business',
    'eb-arts-literature',
  ],
  (_eb, _s3): [
    'eb-medicine-life-sciences',
    'eb-engineering-computer-science',
    'eb-business',
    'eb-arts-literature',
  ],
};

final _allTracks = [
  'ta-scientific',
  'ta-literary',
  'ta-science',
  'ta-mathematics',
  'eb-medicine-life-sciences',
  'eb-engineering-computer-science',
  'eb-business',
  'eb-arts-literature',
];

void main() {
  final catalog = bundledStudyCatalog;

  group('every combination of grade, system choice and track', () {
    final grades = <GradeId?>[null, _s1, _s2, _s3, _unknownGrade];
    final choices = <SystemChoice?>[
      null,
      const DecidedSystem(_ta),
      const DecidedSystem(_eb),
      const DecidedSystem(_unknownSystem),
      const UndecidedSystem(),
    ];
    final tracks = <AcademicTrackId?>[
      null,
      for (final id in _allTracks) AcademicTrackId(id),
      _unknownTrack,
    ];

    test('${grades.length * choices.length * tracks.length} combinations match '
        'the approved table', () {
      var checked = 0;
      for (final grade in grades) {
        for (final choice in choices) {
          for (final track in tracks) {
            final input = StudentPreferences(
              gradeId: grade,
              systemChoice: choice,
              trackId: track,
              areaId: shoubraArea,
            );
            final check = checkStudy(catalog, input);
            final reason = '$grade / $choice / $track';

            final gradeOk = grade == _s1 || grade == _s2 || grade == _s3;
            final choiceOk = switch (choice) {
              DecidedSystem(:final id) => id == _ta || id == _eb,
              UndecidedSystem() => grade == _s1,
              null => false,
            };
            final allowed = gradeOk && choice is DecidedSystem && choiceOk
                ? _table[(choice.id, grade!)]!
                : const <String>[];
            final trackOk = track != null && allowed.contains(track.value);

            // What survives: only given selections that are valid, never a
            // substituted one.
            expect(check.valid.gradeId, gradeOk ? grade : null, reason: reason);
            expect(
              check.valid.systemChoice,
              choiceOk ? choice : null,
              reason: reason,
            );
            expect(check.valid.trackId, trackOk ? track : null, reason: reason);
            expect(check.valid.areaId, shoubraArea, reason: reason);

            // Complete: grade, a system choice valid for it, a track exactly
            // when the pair has tracks, an area.
            final complete =
                gradeOk && choiceOk && (allowed.isEmpty || trackOk);
            expect(check.complete, complete, reason: reason);

            // Something given was dropped.
            final dropped =
                (grade != null && !gradeOk) ||
                (choice != null && !choiceOk) ||
                (track != null && !trackOk);
            expect(check.clearedAny, dropped, reason: reason);
            checked++;
          }
        }
      }
      expect(checked, 5 * 5 * 10);
    });

    test('a valid result never contains a value the input did not have', () {
      for (final grade in grades) {
        for (final choice in choices) {
          for (final track in tracks) {
            final input = StudentPreferences(
              gradeId: grade,
              systemChoice: choice,
              trackId: track,
            );
            final valid = checkStudy(catalog, input).valid;
            expect(valid.gradeId == null || valid.gradeId == grade, isTrue);
            expect(
              valid.systemChoice == null || valid.systemChoice == choice,
              isTrue,
            );
            expect(valid.trackId == null || valid.trackId == track, isTrue);
          }
        }
      }
    });
  });

  group('named cases', () {
    StudentPreferences make({
      GradeId? grade = _s3,
      SystemChoice? choice = const DecidedSystem(_ta),
      AcademicTrackId? track = taScience,
      AreaId? area = shoubraArea,
    }) => StudentPreferences(
      gradeId: grade,
      systemChoice: choice,
      trackId: track,
      areaId: area,
    );

    test('a complete Thanaweya Amma Secondary 3 profile', () {
      final check = checkStudy(catalog, make());
      expect(check.complete, isTrue);
      expect(check.clearedAny, isFalse);
      expect(check.valid, make());
    });

    test('a complete Baccalaureate Secondary 2 profile', () {
      final details = make(
        grade: _s2,
        choice: const DecidedSystem(_eb),
        track: ebBusiness,
      );
      expect(checkStudy(catalog, details).complete, isTrue);
    });

    test('Secondary 1 with a decided system and no track is complete', () {
      for (final system in [_ta, _eb]) {
        final check = checkStudy(
          catalog,
          make(grade: _s1, choice: DecidedSystem(system), track: null),
        );
        expect(check.complete, isTrue, reason: '$system');
        expect(check.clearedAny, isFalse);
      }
    });

    test('Secondary 1 "Not decided yet" with no system ID and no track stays '
        'valid and complete', () {
      final details = make(
        grade: _s1,
        choice: const UndecidedSystem(),
        track: null,
      );
      final check = checkStudy(catalog, details);
      expect(check.complete, isTrue);
      expect(check.clearedAny, isFalse);
      expect(check.valid, details);
    });

    test('"Not decided yet" is not valid in Secondary 2 or 3', () {
      for (final grade in [_s2, _s3]) {
        final check = checkStudy(
          catalog,
          make(grade: grade, choice: const UndecidedSystem(), track: null),
        );
        expect(check.complete, isFalse, reason: '$grade');
        expect(check.valid.systemChoice, isNull);
        expect(check.clearedAny, isTrue);
      }
    });

    test('a track stored with "Not decided yet" is dropped, never kept', () {
      final check = checkStudy(
        catalog,
        make(grade: _s1, choice: const UndecidedSystem(), track: taScience),
      );
      expect(check.valid.trackId, isNull);
      expect(check.valid.systemChoice, const UndecidedSystem());
      expect(check.clearedAny, isTrue);
    });

    test('a track stored for Secondary 1 is dropped (no tracks there)', () {
      final check = checkStudy(
        catalog,
        make(grade: _s1, choice: const DecidedSystem(_ta), track: taScience),
      );
      expect(check.valid.trackId, isNull);
      expect(check.clearedAny, isTrue);
    });

    test('a missing required track makes it incomplete; none is chosen', () {
      final check = checkStudy(catalog, make(track: null));
      expect(check.complete, isFalse);
      expect(
        check.valid.trackId,
        isNull,
        reason: 'never chosen for the student',
      );
      expect(
        check.clearedAny,
        isFalse,
        reason: 'nothing was given and dropped',
      );
    });

    test('an unknown area is dropped, independent of everything else', () {
      final check = checkStudy(catalog, make(area: const AreaId('mars')));
      expect(check.valid.areaId, isNull);
      expect(check.complete, isFalse);
      expect(check.valid.gradeId, _s3);
      expect(check.valid.trackId, taScience);
    });

    test('a missing area makes it incomplete', () {
      expect(checkStudy(catalog, make(area: null)).complete, isFalse);
    });

    test('an empty profile is incomplete and has nothing to clear', () {
      final check = checkStudy(catalog, const StudentPreferences());
      expect(check.complete, isFalse);
      expect(check.clearedAny, isFalse);
      expect(check.valid, const StudentPreferences());
    });

    test('ta-literary survives Secondary 2 to 3; ta-scientific does not', () {
      expect(
        checkStudy(catalog, make(grade: _s3, track: taLiterary)).complete,
        isTrue,
      );
      expect(
        checkStudy(catalog, make(grade: _s2, track: taLiterary)).complete,
        isTrue,
      );
      expect(
        checkStudy(catalog, make(grade: _s3, track: taScientific)).complete,
        isFalse,
      );
    });

    test('a track of the other system is invalid, never mapped', () {
      final check = checkStudy(
        catalog,
        make(grade: _s2, choice: const DecidedSystem(_eb), track: taScientific),
      );
      expect(check.valid.trackId, isNull);
      expect(check.complete, isFalse);
    });
  });
}
