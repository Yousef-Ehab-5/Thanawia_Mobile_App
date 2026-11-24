import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

// Which subjects a student sees, by branch (track). The student's branch decides
// it: a Scientific Mathematics student does not see Biology.
//
// FIRST DRAFT, TO BE CONFIRMED BY THE OWNER (decision D8, the real grade and
// subject list). It is data, not logic: change this table, nothing else. A
// student with no branch (Secondary 1) sees every subject.

const _physics = SubjectId('physics');
const _chemistry = SubjectId('chemistry');
const _math = SubjectId('math');
const _english = SubjectId('english');
const _arabic = SubjectId('arabic');
const _biology = SubjectId('biology');

/// The subjects of each branch. A branch missing here sees every subject.
final Map<AcademicTrackId, Set<SubjectId>> subjectsByTrack = {
  // Thanaweya Amma, Secondary 3.
  taScience: {_physics, _chemistry, _biology, _english, _arabic},
  taMathematics: {_math, _physics, _chemistry, _english, _arabic},
  // Literary: no science or math subject in the app's catalog.
  taLiterary: {_english, _arabic},
  // Egyptian Baccalaureate.
  ebEngineeringComputerScience: {
    _math,
    _physics,
    _chemistry,
    _english,
    _arabic,
  },
  ebBusiness: {_math, _english, _arabic},
  ebArtsLiterature: {_english, _arabic},
};

/// The subjects [details] sees, or `null` for every subject.
Set<SubjectId>? subjectsFor(StudentPreferences details) {
  final track = details.trackId;
  return track == null ? null : subjectsByTrack[track];
}

/// Whether Home (and later Explore) narrow the subjects to the student's branch.
/// On in the app; tests of the approved screens turn it off so they keep
/// checking the full subject list.
final subjectScopeProvider = Provider<bool>((ref) => true);
