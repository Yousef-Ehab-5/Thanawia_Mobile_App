import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// The outcome of checking study details against the [StudyCatalog].
final class StudyCheck {
  const StudyCheck({
    required this.valid,
    required this.complete,
    required this.clearedAny,
  });

  /// Only the valid selections, kept in dependency order (grade, system choice,
  /// track, area). A selection that is not valid is empty, and so is everything
  /// that depends on it. **Nothing is substituted or guessed.**
  final StudentPreferences valid;

  /// Every required selection is present and valid: a grade; a system choice
  /// valid for that grade; a track when (system, grade) has tracks and none
  /// otherwise; an area.
  final bool complete;

  /// At least one selection that was given had to be dropped.
  final bool clearedAny;
}

/// Whether every chosen system, grade and track is one [catalog] lists.
bool _recognises(StudyCatalog catalog, StudentPreferences details) {
  final grade = details.gradeId;
  final choice = details.systemChoice;
  final track = details.trackId;
  if (grade != null && catalog.grade(grade) == null) return false;
  if (choice is DecidedSystem && catalog.system(choice.id) == null) {
    return false;
  }
  if (track == null) return true;
  if (grade == null || choice is! DecidedSystem) return true;
  return catalog
      .tracksFor(choice.id, grade, current: track)
      .any((t) => t.id == track);
}

/// Checks [details] against [catalog] (S03 §6.1, §7). One pure function, used by
/// the gate, by reading saved details, by saving, and by the onboarding screens,
/// so they cannot disagree.
///
/// Dependency order, with these rules:
/// - **grade** must exist in the catalog;
/// - **system choice**: a [DecidedSystem] must exist (any grade); an
///   [UndecidedSystem] is valid **only in Secondary 1**;
/// - **track**: needs a decided system and a grade; it must be one of that
///   pair's tracks; when the pair has **no** tracks, a stored track is invalid;
/// - **area** must exist (it depends on nothing else), unless no list of areas
///   is available yet (see below).
StudyCheck checkStudy(StudyCatalog catalog, StudentPreferences details) {
  var cleared = false;

  // The systems, grades and tracks are the database's. While they are not what
  // it says now (not read yet, or only the copy on the device), a choice the
  // list does not know is kept as it is, for the same reason as an area below.
  if (!catalog.referenceKnown && !_recognises(catalog, details)) {
    final areaId = details.areaId;
    final keptArea = !catalog.areasKnown || areaId == null
        ? areaId
        : catalog.area(areaId)?.id;
    return StudyCheck(
      valid: StudentPreferences(
        gradeId: details.gradeId,
        systemChoice: details.systemChoice,
        trackId: details.trackId,
        areaId: keptArea,
      ),
      complete:
          details.gradeId != null &&
          details.systemChoice != null &&
          keptArea != null,
      clearedAny: keptArea != areaId,
    );
  }

  final gradeId = details.gradeId;
  final grade = gradeId == null ? null : catalog.grade(gradeId);
  if (gradeId != null && grade == null) cleared = true;

  SystemChoice? choice;
  switch (details.systemChoice) {
    case null:
      break;
    case DecidedSystem(:final id):
      if (catalog.system(id) == null) {
        cleared = true;
      } else {
        choice = details.systemChoice;
      }
    case UndecidedSystem():
      if (grade != null && catalog.allowsUndecided(grade.id)) {
        choice = details.systemChoice;
      } else {
        cleared = true;
      }
  }

  AcademicTrackId? track;
  final trackId = details.trackId;
  var options = const <AcademicTrack>[];
  if (grade != null && choice is DecidedSystem) {
    options = catalog.tracksFor(choice.id, grade.id, current: trackId);
  }
  if (trackId != null) {
    if (options.any((t) => t.id == trackId)) {
      track = trackId;
    } else {
      cleared = true;
    }
  }

  // The areas are the database's. While no list of areas is available (nothing
  // loaded yet, no copy on the device) a stored area cannot be checked, so it is
  // kept as it is rather than dropped: dropping it would send a signed-in
  // student back to onboarding just because they are offline.
  final areaId = details.areaId;
  final area = areaId == null ? null : catalog.area(areaId);
  final areaUnchecked = areaId != null && area == null && !catalog.areasKnown;
  if (areaId != null && area == null && !areaUnchecked) cleared = true;
  final keptAreaId = areaUnchecked ? areaId : area?.id;

  final valid = StudentPreferences(
    gradeId: grade?.id,
    systemChoice: choice,
    trackId: track,
    areaId: keptAreaId,
  );
  final trackSatisfied = options.isEmpty || track != null;
  final complete =
      grade != null && choice != null && trackSatisfied && keptAreaId != null;
  return StudyCheck(valid: valid, complete: complete, clearedAny: cleared);
}
