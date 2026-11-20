import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_draft.dart';

// The onboarding form's rules (S03 §6, §7): what is offered, what is cleared when
// an answer changes, what is kept, and that nothing is ever chosen for the
// student.

const _ta = DecidedSystem(thanaweyaAmma);
const _eb = DecidedSystem(egyptianBaccalaureate);
const _undecided = UndecidedSystem();

StudentPreferences _draft({
  GradeId? grade,
  SystemChoice? system,
  AcademicTrackId? track,
  AreaId? area,
}) => StudentPreferences(
  gradeId: grade,
  systemChoice: system,
  trackId: track,
  areaId: area,
);

void main() {
  final catalog = bundledStudyCatalog;

  group('what the student can choose', () {
    test('"Not decided yet" is offered only in Secondary 1', () {
      for (final (grade, offered) in [
        (secondary1, true),
        (secondary2, false),
        (secondary3, false),
        (null, false),
      ]) {
        final choices = systemChoicesFor(catalog, grade);
        expect(choices.contains(_undecided), offered, reason: '$grade');
        expect(choices.contains(_ta), isTrue);
        expect(choices.contains(_eb), isTrue);
      }
    });

    test('the tracks follow the system and the grade, in display order', () {
      List<String> tracks(SystemChoice? system, GradeId? grade) => [
        for (final t in trackOptionsFor(
          catalog,
          _draft(grade: grade, system: system),
        ))
          t.id.value,
      ];
      expect(tracks(_ta, secondary2), ['ta-scientific', 'ta-literary']);
      expect(tracks(_ta, secondary3), [
        'ta-science',
        'ta-mathematics',
        'ta-literary',
      ]);
      expect(tracks(_eb, secondary2), hasLength(4));
      expect(tracks(_eb, secondary3), hasLength(4));
      expect(tracks(_ta, secondary1), isEmpty);
      expect(tracks(_eb, secondary1), isEmpty);
      expect(tracks(_undecided, secondary1), isEmpty);
      expect(tracks(null, secondary3), isEmpty);
      expect(tracks(_ta, null), isEmpty);
    });
  });

  group('choosing a grade', () {
    test('keeps a valid track that both grades offer (Literary, 2 to 3)', () {
      final change = selectGrade(
        catalog,
        _draft(grade: secondary2, system: _ta, track: taLiterary),
        secondary3,
      );
      expect(change.draft.trackId, taLiterary);
      expect(change.hint, StudyHint.none);
    });

    test('keeps a Baccalaureate track from Secondary 2 to 3', () {
      final change = selectGrade(
        catalog,
        _draft(grade: secondary2, system: _eb, track: ebBusiness),
        secondary3,
      );
      expect(change.draft.trackId, ebBusiness);
      expect(change.hint, StudyHint.none);
    });

    test('clears a track the new grade does not offer, and says so', () {
      final change = selectGrade(
        catalog,
        _draft(grade: secondary3, system: _ta, track: taScience),
        secondary2,
      );
      expect(change.draft.trackId, isNull);
      expect(change.draft.systemChoice, _ta, reason: 'the system is kept');
      expect(change.hint, StudyHint.trackOptionsChanged);
    });

    test('never picks a track for the student', () {
      final change = selectGrade(
        catalog,
        _draft(grade: secondary3, system: _ta, track: taMathematics),
        secondary2,
      );
      expect(change.draft.trackId, isNull, reason: 'no mapping, no guess');
    });

    test('Secondary 1 removes the track without asking for another', () {
      final change = selectGrade(
        catalog,
        _draft(grade: secondary3, system: _ta, track: taScience),
        secondary1,
      );
      expect(change.draft.trackId, isNull);
      expect(
        change.hint,
        StudyHint.none,
        reason: 'there is no track to choose',
      );
    });

    test('clears "Not decided yet" outside Secondary 1 and says so', () {
      final change = selectGrade(
        catalog,
        _draft(grade: secondary1, system: _undecided),
        secondary2,
      );
      expect(change.draft.systemChoice, isNull);
      expect(change.hint, StudyHint.systemCleared);
    });

    test('keeps a decided system and the area', () {
      final change = selectGrade(
        catalog,
        _draft(grade: secondary1, system: _eb, area: shoubraArea),
        secondary3,
      );
      expect(change.draft.systemChoice, _eb);
      expect(change.draft.areaId, shoubraArea);
    });

    test('the same grade, or an unknown one, changes nothing', () {
      final draft = _draft(grade: secondary3, system: _ta, track: taScience);
      expect(selectGrade(catalog, draft, secondary3).draft, draft);
      expect(
        selectGrade(catalog, draft, const GradeId('secondary-9')).draft,
        draft,
      );
    });
  });

  group('choosing an education system', () {
    test('changing system always clears the track (no track is shared)', () {
      final change = selectSystem(
        catalog,
        _draft(grade: secondary3, system: _ta, track: taLiterary),
        _eb,
      );
      expect(change.draft.systemChoice, _eb);
      expect(change.draft.trackId, isNull);
      expect(change.hint, StudyHint.trackOptionsChanged);
    });

    test('there is no hint when the new pair has no track (Secondary 1)', () {
      final change = selectSystem(
        catalog,
        _draft(grade: secondary1, system: _ta),
        _eb,
      );
      expect(change.hint, StudyHint.none);
    });

    test('"Not decided yet" is accepted only in Secondary 1', () {
      final s1 = selectSystem(catalog, _draft(grade: secondary1), _undecided);
      expect(s1.draft.systemChoice, _undecided);
      final s2 = selectSystem(catalog, _draft(grade: secondary2), _undecided);
      expect(s2.draft.systemChoice, isNull);
      final none = selectSystem(catalog, _draft(), _undecided);
      expect(none.draft.systemChoice, isNull);
    });

    test('an unknown system is refused', () {
      final change = selectSystem(
        catalog,
        _draft(grade: secondary3),
        const DecidedSystem(EducationSystemId('other')),
      );
      expect(change.draft.systemChoice, isNull);
    });
  });

  group('choosing a track or an area', () {
    test('only a track the form offers is accepted', () {
      final draft = _draft(grade: secondary3, system: _ta);
      expect(selectTrack(catalog, draft, taScience).trackId, taScience);
      expect(selectTrack(catalog, draft, ebBusiness).trackId, isNull);
      expect(
        selectTrack(
          catalog,
          _draft(grade: secondary1, system: _ta),
          taScience,
        ).trackId,
        isNull,
      );
    });

    test('only a catalog area is accepted', () {
      expect(selectArea(catalog, _draft(), ainShamsArea).areaId, ainShamsArea);
      expect(
        selectArea(catalog, _draft(), const AreaId('maadi')).areaId,
        isNull,
      );
    });
  });

  group('what is missing, in screen order', () {
    List<StudyField> missing(StudentPreferences d) =>
        missingStudyFields(catalog, d);

    test('an empty form misses grade, system and area (no track yet)', () {
      expect(missing(_draft()), [
        StudyField.grade,
        StudyField.system,
        StudyField.area,
      ]);
    });

    test('a track is missing only once its section applies', () {
      expect(
        missing(_draft(grade: secondary3, system: _ta, area: shoubraArea)),
        [StudyField.track],
      );
      expect(
        missing(_draft(grade: secondary1, system: _ta, area: shoubraArea)),
        isEmpty,
        reason: 'Secondary 1 has no track',
      );
      expect(
        missing(
          _draft(grade: secondary1, system: _undecided, area: shoubraArea),
        ),
        isEmpty,
        reason: '"Not decided yet" is complete in Secondary 1',
      );
    });

    test('a complete draft misses nothing', () {
      expect(
        missing(
          _draft(
            grade: secondary3,
            system: _ta,
            track: taScience,
            area: shoubraArea,
          ),
        ),
        isEmpty,
      );
    });

    test('an invalid combination counts as missing, never as complete', () {
      // "Not decided yet" in Secondary 2 is not a valid answer.
      expect(
        missing(
          _draft(grade: secondary2, system: _undecided, area: shoubraArea),
        ),
        contains(StudyField.system),
      );
    });
  });
}
