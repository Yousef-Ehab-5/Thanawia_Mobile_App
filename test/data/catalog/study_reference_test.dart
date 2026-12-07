import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/catalog/study_reference.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_draft.dart';
import 'package:thanawia/data/profile/study_rules.dart';

/// Education systems, grades and tracks managed by an administrator. The names
/// here are placeholders for the test, not catalog data.
List<Map<String, dynamic>> _systems() => [
  {'id': 'sys-a', 'name': 'System A', 'active': true, 'name_ar': 'نظام'},
  {'id': 'sys-old', 'name': 'System Old', 'active': false},
];

List<Map<String, dynamic>> _grades() => [
  {'id': 'g1', 'name': 'Grade 1', 'level': 1},
  {'id': 'g2', 'name': 'Grade 2', 'level': 2},
  {'id': 'g-old', 'name': 'Grade Old', 'level': 9, 'active': false},
];

List<Map<String, dynamic>> _tracks() => [
  {'id': 't1', 'system_id': 'sys-a', 'name': 'Track 1'},
  {'id': 't2', 'system_id': 'sys-a', 'name': 'Track 2', 'active': false},
  {'id': 't3', 'system_id': 'sys-a', 'name': 'Track 3'},
  {'id': 'orphan', 'system_id': 'nowhere', 'name': 'Orphan'},
];

List<Map<String, dynamic>> _options() => [
  {'system_id': 'sys-a', 'grade_id': 'g2', 'track_id': 't1'},
  {'system_id': 'sys-a', 'grade_id': 'g2', 'track_id': 't2'},
  {'system_id': 'sys-a', 'grade_id': 'g2', 'track_id': 't3', 'active': false},
  // Rows that do not fit together are left out, not fatal.
  {'system_id': 'sys-old', 'grade_id': 'g2', 'track_id': 't1'},
  {'system_id': 'sys-a', 'grade_id': 'missing', 'track_id': 't1'},
  {'system_id': 'sys-a', 'grade_id': 'g2', 'track_id': 'orphan'},
];

StudyReference _reference() => studyReferenceFromRows(
  systems: _systems(),
  grades: _grades(),
  tracks: _tracks(),
  options: _options(),
)!;

const _sysA = EducationSystemId('sys-a');
const _g2 = GradeId('g2');

StudentPreferences _student({
  String system = 'sys-a',
  String grade = 'g2',
  String? track = 't1',
}) => StudentPreferences(
  gradeId: GradeId(grade),
  systemChoice: DecidedSystem(EducationSystemId(system)),
  trackId: track == null ? null : AcademicTrackId(track),
  areaId: shoubraArea,
);

final class _Source implements StudyReferenceRepository {
  _Source(this.result);

  Result<StudyReference> result;

  @override
  Future<Result<StudyReference>> load() async => result;
}

void main() {
  final catalog = bundledStudyCatalog.withReference(_reference());

  group('rows from the database', () {
    test('are read with their Arabic names and active flags', () {
      expect(catalog.system(_sysA)!.nameAr, 'نظام');
      expect(catalog.systems, hasLength(2));
      expect(catalog.track(const AcademicTrackId('orphan')), isNull);
    });

    test('no system or no grade is not a usable list', () {
      expect(
        studyReferenceFromRows(
          systems: const [],
          grades: _grades(),
          tracks: const [],
          options: const [],
        ),
        isNull,
      );
    });

    test('a row of the wrong shape gives nothing, never an error', () {
      expect(
        studyReferenceFromRows(
          systems: const [
            {'id': 1},
          ],
          grades: _grades(),
          tracks: const [],
          options: const [],
        ),
        isNull,
      );
    });

    test('the saved copy reads back the same', () {
      final again = decodeStudyReference(encodeStudyReference(_reference()))!;
      expect(again.systems, _reference().systems);
      expect(again.grades, _reference().grades);
      expect(again.tracks, _reference().tracks);
      expect(again.tracksByPair.keys, _reference().tracksByPair.keys);
      expect(again.inactiveOptions, _reference().inactiveOptions);
      expect(decodeStudyReference('not json'), isNull);
    });
  });

  group('items an administrator turned off', () {
    test('are not offered to a new choice', () {
      expect(catalog.selectableSystems().map((s) => s.id.value), ['sys-a']);
      expect(catalog.selectableGrades().map((g) => g.id.value), ['g1', 'g2']);
      // t2 is off, and t3 is off for this grade only.
      expect(catalog.tracksFor(_sysA, _g2).map((t) => t.id.value), ['t1']);
    });

    test('stay for a student who already has them', () {
      for (final track in ['t2', 't3']) {
        final check = checkStudy(catalog, _student(track: track));
        expect(check.complete, isTrue, reason: track);
        expect(check.clearedAny, isFalse, reason: track);
      }
      final old = checkStudy(
        catalog,
        _student(system: 'sys-old', grade: 'g-old', track: null),
      );
      expect(old.complete, isTrue);
      expect(
        systemChoicesFor(
          catalog,
          _g2,
          current: const DecidedSystem(EducationSystemId('sys-old')),
        ),
        hasLength(2),
      );
    });
  });

  group('a choice the list does not know', () {
    final student = _student(system: 'sys-new', grade: 'g-new', track: 't-new');

    test('is kept while the list may be out of date', () {
      final check = checkStudy(
        bundledStudyCatalog.withReference(_reference(), authoritative: false),
        student,
      );
      expect(check.complete, isTrue);
      expect(check.clearedAny, isFalse);
      expect(check.valid, student);
    });

    test('is dropped when the database list does not have it', () {
      final check = checkStudy(catalog, student);
      expect(check.complete, isFalse);
      expect(check.clearedAny, isTrue);
      expect(check.valid.gradeId, isNull);
    });
  });

  group('the catalog in use', () {
    ProviderContainer container(_Source source, {StudyReference? cached}) {
      final c = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          studyReferenceRepositoryProvider.overrideWithValue(source),
          cachedStudyReferenceProvider.overrideWithValue(cached),
          areasRefreshProvider.overrideWithValue(null),
        ],
      );
      c.listen(studyCatalogProvider, (_, _) {});
      return c;
    }

    test('is the database list once it is read', () async {
      final c = container(_Source(Ok(_reference())));
      expect(c.read(studyCatalogProvider).referenceKnown, isFalse);
      expect(c.read(studyCatalogProvider).grade(secondary3), isNotNull);

      await c.read(liveStudyReferenceProvider.future);
      final live = c.read(studyCatalogProvider);
      expect(live.referenceKnown, isTrue);
      expect(live.system(_sysA), isNotNull);
      expect(live.grade(secondary3), isNull);
      // The areas are untouched.
      expect(live.areas, bundledStudyCatalog.areas);
    });

    test('is the copy on the device when the read fails', () async {
      final c = container(
        _Source(const Err(UnexpectedFailure('offline'))),
        cached: _reference(),
      );
      await Future<void>.delayed(Duration.zero);
      final current = c.read(studyCatalogProvider);
      expect(current.system(_sysA), isNotNull);
      expect(current.referenceKnown, isFalse);
    });

    test('is the bundled list with no backend', () {
      final c = ProviderContainer.test();
      expect(c.read(studyCatalogProvider), same(bundledStudyCatalog));
    });
  });
}
