import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_draft.dart';
import 'package:thanawia/data/profile/study_rules.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// The key of the "Not decided yet" chip (it has no catalog ID: it is a status).
const studyUndecidedKey = 'undecided';

/// One choice of a chip group, display-ready.
final class StudyChoiceData with ValueEquality {
  const StudyChoiceData({
    required this.key,
    required this.label,
    required this.selected,
    this.searchText,
  });

  /// The grade, system, track or area ID (or [studyUndecidedKey]).
  final String key;
  final String label;
  final bool selected;

  /// Extra words a search over the choices matches (an area's Arabic names).
  final String? searchText;

  @override
  List<Object?> get props => [key, label, selected, searchText];
}

/// Everything the onboarding and Study preferences screens show (S03 §5, §7, §8),
/// built from one draft by [buildStudyForm]. The View formats nothing.
final class StudyFormData with ValueEquality {
  const StudyFormData({
    required this.gradeChoices,
    required this.systemChoices,
    required this.trackChoices,
    required this.showTrackSection,
    required this.areaChoices,
    required this.areaValue,
    required this.areaIsPlaceholder,
    required this.areaSemanticLabel,
    this.gradeError,
    this.systemError,
    this.trackError,
    this.areaError,
    this.systemHint,
    this.trackHint,
    this.noTrackNote,
    this.banner,
    this.errorAnnouncement,
  });

  final List<StudyChoiceData> gradeChoices;

  /// The real systems, plus "Not decided yet" only in Secondary 1.
  final List<StudyChoiceData> systemChoices;

  /// Empty unless [showTrackSection].
  final List<StudyChoiceData> trackChoices;
  final bool showTrackSection;
  final List<StudyChoiceData> areaChoices;

  /// "Choose area" or "Shoubra, Cairo".
  final String areaValue;
  final bool areaIsPlaceholder;
  final String areaSemanticLabel;

  /// Inline errors, only after a failed Continue / Save (S03 §6.3).
  final String? gradeError;
  final String? systemError;
  final String? trackError;
  final String? areaError;

  /// Shown after a change cleared the system or the track (S03 §7.1).
  final String? systemHint;
  final String? trackHint;

  /// "Secondary 1 has no track to choose." where the track would be.
  final String? noTrackNote;

  /// The recovery notice (S03 §8).
  final String? banner;

  /// All errors in screen order, for the screen reader (S03 §6.3).
  final String? errorAnnouncement;

  @override
  List<Object?> get props => [
    gradeChoices,
    systemChoices,
    trackChoices,
    showTrackSection,
    areaChoices,
    areaValue,
    areaIsPlaceholder,
    areaSemanticLabel,
    gradeError,
    systemError,
    trackError,
    areaError,
    systemHint,
    trackHint,
    noTrackNote,
    banner,
    errorAnnouncement,
  ];
}

/// Builds the form from [draft] (S03 §5). One function from one draft, so the
/// chip groups, the track section and the errors cannot disagree.
StudyFormData buildStudyForm({
  required StudyCatalog catalog,
  required StudentPreferences draft,
  required AppLocalizations l10n,
  required DisplayFormatters formatters,
  bool showErrors = false,
  StudyHint hint = StudyHint.none,
  StudyRecovery recovery = StudyRecovery.none,
}) {
  final grade = draft.gradeId == null ? null : catalog.grade(draft.gradeId!);
  final choice = draft.systemChoice;
  final tracks = trackOptionsFor(catalog, draft);
  final area = draft.areaId == null ? null : catalog.area(draft.areaId!);

  final missing = showErrors
      ? missingStudyFields(catalog, draft)
      : const <StudyField>[];
  String? error(StudyField field, String text) =>
      missing.contains(field) ? text : null;
  final gradeError = error(StudyField.grade, l10n.errorChooseGrade);
  final systemError = error(StudyField.system, l10n.errorChooseSystem);
  final trackError = error(StudyField.track, l10n.errorChooseTrack);
  final areaError = error(StudyField.area, l10n.errorChooseArea);

  return StudyFormData(
    gradeChoices: [
      for (final g in catalog.selectableGrades(draft.gradeId))
        StudyChoiceData(
          key: g.id.value,
          label: g.name,
          selected: g.id == draft.gradeId,
        ),
    ],
    systemChoices: [
      for (final option in systemChoicesFor(
        catalog,
        draft.gradeId,
        current: choice,
      ))
        switch (option) {
          DecidedSystem(:final id) => StudyChoiceData(
            key: id.value,
            label: catalog.system(id)!.name,
            selected: choice == option,
          ),
          UndecidedSystem() => StudyChoiceData(
            key: studyUndecidedKey,
            label: l10n.systemNotDecidedYet,
            selected: choice == option,
          ),
        },
    ],
    trackChoices: [
      for (final t in tracks)
        StudyChoiceData(
          key: t.id.value,
          label: t.name,
          selected: t.id == draft.trackId,
        ),
    ],
    showTrackSection: tracks.isNotEmpty,
    areaChoices: [
      for (final a in catalog.selectableAreas(draft.areaId))
        StudyChoiceData(
          key: a.id.value,
          label: formatters.areaPickerLabel(a),
          selected: a.id == draft.areaId,
          searchText: formatters.areaSearchText(a),
        ),
    ],
    areaValue: area == null ? l10n.homeAreaChoose : formatters.areaLabel(area),
    areaIsPlaceholder: area == null,
    areaSemanticLabel: area == null
        ? l10n.studyAreaA11yChoose
        : l10n.studyAreaA11yChange(formatters.areaLabel(area)),
    gradeError: gradeError,
    systemError: systemError,
    trackError: trackError,
    areaError: areaError,
    systemHint: hint == StudyHint.systemCleared ? l10n.systemClearedHint : null,
    trackHint: hint == StudyHint.trackOptionsChanged && tracks.isNotEmpty
        ? l10n.trackOptionsChangedHint
        : null,
    // Shown where the track would be when the grade has no track in any system
    // (Secondary 1): "Secondary 1 has no track to choose."
    noTrackNote:
        grade != null &&
            catalog.systems.every(
              (s) => catalog.tracksFor(s.id, grade.id).isEmpty,
            )
        ? l10n.noTrackForGrade(grade.name)
        : null,
    banner: switch (recovery) {
      StudyRecovery.none => null,
      StudyRecovery.partlyInvalid => l10n.savedDetailsInvalidBanner,
      StudyRecovery.unreadable => l10n.savedDetailsUnreadableBanner,
    },
    errorAnnouncement: missing.isEmpty
        ? null
        : [?gradeError, ?systemError, ?trackError, ?areaError].join(' '),
  );
}

/// The announcement for a hint (S03 §7.1), or for a plain grade change.
String? studyHintAnnouncement(
  StudyHint hint,
  AppLocalizations l10n, {
  String? gradeName,
}) => switch (hint) {
  StudyHint.trackOptionsChanged => l10n.trackOptionsChangedAnnouncement,
  StudyHint.systemCleared =>
    gradeName == null ? null : l10n.systemClearedAnnouncement(gradeName),
  StudyHint.none =>
    gradeName == null ? null : l10n.gradeSelectedAnnouncement(gradeName),
};

/// The Profile row's summary of complete details: "Thanaweya Amma · Secondary 3
/// · Science · Shoubra, Cairo" (S03 §6.4). `null` unless the details are
/// complete and valid (nothing is shown, guessed or completed otherwise).
String? studySummary(
  StudyCatalog catalog,
  StudentPreferences details,
  AppLocalizations l10n,
  DisplayFormatters formatters,
) {
  final check = checkStudy(catalog, details);
  if (!check.complete) return null;
  final valid = check.valid;
  final choice = valid.systemChoice;
  final systemText = switch (choice) {
    DecidedSystem(:final id) => catalog.system(id)!.name,
    UndecidedSystem() => l10n.profileRowUndecided,
    null => null,
  };
  final track = valid.trackId == null ? null : catalog.track(valid.trackId!);
  return [
    ?systemText,
    catalog.grade(valid.gradeId!)!.name,
    ?track?.name,
    formatters.areaLabel(catalog.area(valid.areaId!)!),
  ].join(' · ');
}

/// What a chip key stands for, for the ViewModel's intents.
GradeId gradeFromKey(String key) => GradeId(key);
AcademicTrackId trackFromKey(String key) => AcademicTrackId(key);
AreaId areaFromKey(String key) => AreaId(key);

SystemChoice systemFromKey(String key) => key == studyUndecidedKey
    ? const UndecidedSystem()
    : DecidedSystem(EducationSystemId(key));
