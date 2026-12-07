import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_draft.dart';
import 'package:thanawia/display/study_form.dart';

import '../helpers/display.dart';

// The form as the View shows it (S03 §5, §7, §8) and the Profile row's summary
// (S03 §6.4): display-ready values built from one draft.

const _ta = DecidedSystem(thanaweyaAmma);

StudyFormData _form(
  StudentPreferences draft, {
  bool showErrors = false,
  StudyHint hint = StudyHint.none,
  StudyRecovery recovery = StudyRecovery.none,
}) => buildStudyForm(
  catalog: bundledStudyCatalog,
  draft: draft,
  l10n: testL10n,
  formatters: testFormatters,
  showErrors: showErrors,
  hint: hint,
  recovery: recovery,
);

List<String> _labels(List<StudyChoiceData> choices) => [
  for (final c in choices) c.label,
];

String? _selected(List<StudyChoiceData> choices) =>
    choices.where((c) => c.selected).map((c) => c.key).firstOrNull;

void main() {
  group('the empty form (a genuine first run)', () {
    final form = _form(const StudentPreferences());

    test('selects nothing and shows no error', () {
      expect(_selected(form.gradeChoices), isNull);
      expect(_selected(form.systemChoices), isNull);
      expect(_selected(form.areaChoices), isNull);
      expect(form.areaIsPlaceholder, isTrue);
      expect(form.areaValue, 'Choose area');
      expect(form.gradeError, isNull);
      expect(form.banner, isNull);
    });

    test('offers the three grades, the two systems and the pilot areas', () {
      expect(_labels(form.gradeChoices), [
        'Secondary 1',
        'Secondary 2',
        'Secondary 3',
      ]);
      expect(_labels(form.systemChoices), [
        'Thanaweya Amma',
        'Egyptian Baccalaureate',
      ]);
      expect(form.areaChoices, hasLength(3));
      expect(form.showTrackSection, isFalse);
    });
  });

  test('Secondary 1 adds "Not decided yet" and a note instead of tracks', () {
    final form = _form(const StudentPreferences(gradeId: secondary1));
    expect(_labels(form.systemChoices), contains('Not decided yet'));
    expect(form.systemChoices.last.key, studyUndecidedKey);
    expect(form.showTrackSection, isFalse);
    expect(form.noTrackNote, 'Secondary 1 has no track to choose.');
  });

  test('Secondary 3 with Thanaweya Amma shows its three tracks', () {
    final form = _form(
      const StudentPreferences(gradeId: secondary3, systemChoice: _ta),
    );
    expect(form.showTrackSection, isTrue);
    expect(_labels(form.trackChoices), ['Science', 'Mathematics', 'Literary']);
    expect(form.noTrackNote, isNull);
    expect(_selected(form.trackChoices), isNull, reason: 'never preselected');
  });

  test('a selected area shows its label and a "change" accessible name', () {
    final form = _form(const StudentPreferences(areaId: shoubraArea));
    expect(form.areaValue, 'Shoubra, Cairo');
    expect(form.areaIsPlaceholder, isFalse);
    expect(form.areaSemanticLabel, contains('Shoubra, Cairo'));
    expect(form.areaSemanticLabel, contains('change'));
  });

  group('errors (S03 §6.3)', () {
    test('none until a Continue fails', () {
      expect(_form(const StudentPreferences()).errorAnnouncement, isNull);
    });

    test('all missing fields, in screen order, in the announcement', () {
      final form = _form(const StudentPreferences(), showErrors: true);
      expect(form.gradeError, 'Choose your grade.');
      expect(form.systemError, 'Choose your education system.');
      expect(form.trackError, isNull, reason: 'no track section yet');
      expect(form.areaError, 'Choose your area.');
      expect(
        form.errorAnnouncement,
        'Choose your grade. Choose your education system. Choose your area.',
      );
    });

    test('a track error only where the track section applies', () {
      final form = _form(
        const StudentPreferences(
          gradeId: secondary3,
          systemChoice: _ta,
          areaId: shoubraArea,
        ),
        showErrors: true,
      );
      expect(form.trackError, 'Choose your academic track.');
      expect(form.gradeError, isNull);
      expect(form.areaError, isNull);
    });
  });

  group('hints and the recovery banner', () {
    test('the track hint shows only where there are tracks to choose', () {
      final withTracks = _form(
        const StudentPreferences(gradeId: secondary2, systemChoice: _ta),
        hint: StudyHint.trackOptionsChanged,
      );
      expect(
        withTracks.trackHint,
        'Your track options changed. Choose your academic track.',
      );
      final none = _form(
        const StudentPreferences(gradeId: secondary1, systemChoice: _ta),
        hint: StudyHint.trackOptionsChanged,
      );
      expect(none.trackHint, isNull);
    });

    test('the system hint', () {
      final form = _form(
        const StudentPreferences(gradeId: secondary2),
        hint: StudyHint.systemCleared,
      );
      expect(form.systemHint, contains('only for Secondary 1'));
    });

    test('each recovery state has its own notice, and none has none', () {
      expect(_form(const StudentPreferences()).banner, isNull);
      expect(
        _form(
          const StudentPreferences(),
          recovery: StudyRecovery.partlyInvalid,
        ).banner,
        contains('no longer available'),
      );
      expect(
        _form(
          const StudentPreferences(),
          recovery: StudyRecovery.unreadable,
        ).banner,
        contains('read your saved details'),
      );
    });

    test('announcements', () {
      final l10n = testL10n;
      expect(
        studyHintAnnouncement(StudyHint.trackOptionsChanged, l10n),
        'Track options changed. Choose your academic track.',
      );
      expect(
        studyHintAnnouncement(
          StudyHint.systemCleared,
          l10n,
          gradeName: 'Secondary 2',
        ),
        'Secondary 2 selected. “Not decided yet” is only for Secondary 1. '
        'Choose your education system.',
      );
      expect(
        studyHintAnnouncement(StudyHint.none, l10n, gradeName: 'Secondary 3'),
        'Secondary 3 selected.',
      );
      expect(studyHintAnnouncement(StudyHint.none, l10n), isNull);
    });
  });

  group('the Profile row summary (S03 §6.4)', () {
    String? summary(StudentPreferences d) =>
        studySummary(bundledStudyCatalog, d, testL10n, testFormatters);

    test('a complete student', () {
      expect(
        summary(
          const StudentPreferences(
            areaId: shoubraArea,
            gradeId: secondary3,
            systemChoice: _ta,
            trackId: taScience,
          ),
        ),
        'Thanaweya Amma · Secondary 3 · Science · Shoubra, Cairo',
      );
    });

    test('Secondary 1 has no track part', () {
      expect(
        summary(
          const StudentPreferences(
            areaId: ainShamsArea,
            gradeId: secondary1,
            systemChoice: DecidedSystem(egyptianBaccalaureate),
          ),
        ),
        'Egyptian Baccalaureate · Secondary 1 · Ain Shams, Cairo',
      );
    });

    test('"Not decided yet" says so and never names a system', () {
      expect(
        summary(
          const StudentPreferences(
            areaId: shoubraArea,
            gradeId: secondary1,
            systemChoice: UndecidedSystem(),
          ),
        ),
        'Education system not decided · Secondary 1 · Shoubra, Cairo',
      );
    });

    test('incomplete or invalid details show nothing (nothing is guessed)', () {
      expect(summary(const StudentPreferences()), isNull);
      expect(summary(const StudentPreferences(areaId: shoubraArea)), isNull);
      expect(
        summary(
          const StudentPreferences(
            areaId: shoubraArea,
            gradeId: secondary3,
            systemChoice: _ta,
          ),
        ),
        isNull,
        reason: 'the track is missing',
      );
    });
  });

  test('keys map back to IDs', () {
    expect(systemFromKey(studyUndecidedKey), isA<UndecidedSystem>());
    expect(systemFromKey('thanaweya-amma'), _ta);
    expect(gradeFromKey('secondary-2'), secondary2);
    expect(trackFromKey('ta-science'), taScience);
    expect(areaFromKey('shoubra'), shoubraArea);
  });

  test(
    'no string claims filtering, matching or recommendations (S03 §16.13)',
    () {
      final l10n = testL10n;
      final strings = [
        l10n.onboardingTitle,
        l10n.onboardingIntro,
        l10n.studyPreferencesTitle,
        l10n.systemChangeLaterCaption,
        l10n.noTrackForGrade('Secondary 1'),
        l10n.trackOptionsChangedHint,
        l10n.trackOptionsChangedAnnouncement,
        l10n.systemClearedHint,
        l10n.systemClearedAnnouncement('Secondary 2'),
        l10n.privacyOnDevice,
        l10n.privacyInAccount,
        l10n.savedDetailsInvalidBanner,
        l10n.savedDetailsUnreadableBanner,
        l10n.studyPreferencesUpdated,
      ];
      for (final text in strings) {
        expect(
          text.toLowerCase(),
          isNot(matches(RegExp('filter|match|recommend|personali'))),
          reason: text,
        );
      }
      // The intro names only what is used: grade and area.
      expect(l10n.onboardingIntro, contains('grade and area'));
    },
  );
}
