import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_rules.dart';

// The rules of the onboarding form as pure functions (S03 §6, §7): what the
// student can choose, and what is cleared when an earlier answer changes. The
// form is a draft (a StudentPreferences); nothing here saves anything.
//
// Rules that never bend: **a system or a track is selected only by the
// student's tap**, never by these functions. When a change makes an earlier
// selection invalid it is cleared, never substituted, and there is no mapping
// between systems or tracks.

/// The fields of the form, in screen order (S3-17).
enum StudyField { grade, system, track, area }

/// A message to show beside a field after a change cleared something (S03 §7.1).
enum StudyHint {
  none,

  /// The track was cleared because its options changed: "Your track options
  /// changed. Choose your academic track."
  trackOptionsChanged,

  /// "Not decided yet" was cleared because the grade changed to one where it is
  /// not offered: "“Not decided yet” is only for Secondary 1. Choose your
  /// education system."
  systemCleared,
}

/// A draft after one student change, and the hint to show.
final class DraftChange {
  const DraftChange(this.draft, [this.hint = StudyHint.none]);

  final StudentPreferences draft;
  final StudyHint hint;
}

/// The system choices offered for [gradeId]: the catalog's systems, plus
/// "Not decided yet" **only in Secondary 1** (S3-13). With no grade chosen, only
/// the real systems.
List<SystemChoice> systemChoicesFor(
  StudyCatalog catalog,
  GradeId? gradeId, {
  SystemChoice? current,
}) => [
  for (final system in catalog.selectableSystems(
    current is DecidedSystem ? current.id : null,
  ))
    DecidedSystem(system.id),
  if (gradeId != null && catalog.allowsUndecided(gradeId))
    const UndecidedSystem(),
];

/// The tracks offered for [draft]: those of its decided system and grade, in
/// display order; **empty** when there is no decided system or no grade, or when
/// the pair has no tracks (Secondary 1).
List<AcademicTrack> trackOptionsFor(
  StudyCatalog catalog,
  StudentPreferences draft,
) {
  final gradeId = draft.gradeId;
  final choice = draft.systemChoice;
  if (gradeId == null || choice is! DecidedSystem) return const [];
  return catalog.tracksFor(choice.id, gradeId, current: draft.trackId);
}

/// Whether the track section is shown: a decided system, a grade, and tracks to
/// choose from.
bool showsTrackSection(StudyCatalog catalog, StudentPreferences draft) =>
    trackOptionsFor(catalog, draft).isNotEmpty;

StudentPreferences _with(
  StudentPreferences d, {
  GradeId? grade,
  SystemChoice? system,
  AcademicTrackId? track,
  AreaId? area,
  bool clearSystem = false,
  bool clearTrack = false,
}) => StudentPreferences(
  gradeId: grade ?? d.gradeId,
  systemChoice: clearSystem ? null : (system ?? d.systemChoice),
  trackId: clearTrack ? null : (track ?? d.trackId),
  areaId: area ?? d.areaId,
);

/// The student chose [grade] (S03 §7).
///
/// - "Not decided yet" is **cleared** when the new grade is not Secondary 1
///   ([StudyHint.systemCleared]); nothing is chosen in its place.
/// - A track that is not one of the new pair's tracks is **cleared**
///   ([StudyHint.trackOptionsChanged]); `ta-literary` survives Secondary 2 ↔ 3,
///   the Baccalaureate tracks survive Secondary 2 ↔ 3.
/// - Everything else is kept.
DraftChange selectGrade(
  StudyCatalog catalog,
  StudentPreferences draft,
  GradeId grade,
) {
  if (catalog.grade(grade) == null || draft.gradeId == grade) {
    return DraftChange(draft);
  }
  var next = _with(draft, grade: grade);
  var hint = StudyHint.none;
  if (next.systemChoice is UndecidedSystem && !catalog.allowsUndecided(grade)) {
    next = _with(next, clearSystem: true);
    hint = StudyHint.systemCleared;
  }
  if (next.trackId != null &&
      !trackOptionsFor(catalog, next).any((t) => t.id == next.trackId)) {
    next = _with(next, clearTrack: true);
    // The hint asks the student to choose a track, so only where there is one
    // to choose (Secondary 1 has none: the section is simply gone).
    if (hint == StudyHint.none && showsTrackSection(catalog, next)) {
      hint = StudyHint.trackOptionsChanged;
    }
  }
  return DraftChange(next, hint);
}

/// The student chose [choice] for the education system (S03 §7).
///
/// A track that is not one of the new pair's tracks is **cleared**: always the
/// case after a change of system, because no track belongs to two systems
/// ([StudyHint.trackOptionsChanged]). "Not decided yet" is accepted only where
/// the catalog offers it; elsewhere nothing changes.
DraftChange selectSystem(
  StudyCatalog catalog,
  StudentPreferences draft,
  SystemChoice choice,
) {
  if (draft.systemChoice == choice) return DraftChange(draft);
  switch (choice) {
    case DecidedSystem(:final id):
      if (catalog.system(id) == null) return DraftChange(draft);
    case UndecidedSystem():
      final grade = draft.gradeId;
      if (grade == null || !catalog.allowsUndecided(grade)) {
        return DraftChange(draft);
      }
  }
  var next = _with(draft, system: choice);
  var hint = StudyHint.none;
  if (next.trackId != null &&
      !trackOptionsFor(catalog, next).any((t) => t.id == next.trackId)) {
    next = _with(next, clearTrack: true);
    if (showsTrackSection(catalog, next)) hint = StudyHint.trackOptionsChanged;
  }
  return DraftChange(next, hint);
}

/// The student chose [track]. Only a track the form offers is accepted; any
/// other leaves the draft as it is.
StudentPreferences selectTrack(
  StudyCatalog catalog,
  StudentPreferences draft,
  AcademicTrackId track,
) => trackOptionsFor(catalog, draft).any((t) => t.id == track)
    ? _with(draft, track: track)
    : draft;

/// The student chose [area]. Only a catalog area is accepted.
StudentPreferences selectArea(
  StudyCatalog catalog,
  StudentPreferences draft,
  AreaId area,
) => catalog.area(area) == null ? draft : _with(draft, area: area);

/// The fields still missing, **in screen order** (grade, system, track, area).
/// Empty when the draft is complete and valid. A track is missing only when its
/// section applies.
List<StudyField> missingStudyFields(
  StudyCatalog catalog,
  StudentPreferences draft,
) {
  final check = checkStudy(catalog, draft);
  final valid = check.valid;
  return [
    if (valid.gradeId == null) StudyField.grade,
    if (valid.systemChoice == null) StudyField.system,
    if (showsTrackSection(catalog, valid) && valid.trackId == null)
      StudyField.track,
    if (valid.areaId == null) StudyField.area,
  ];
}
