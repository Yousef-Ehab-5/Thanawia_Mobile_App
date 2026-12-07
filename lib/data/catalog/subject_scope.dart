import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';

// Which subjects a student sees, by track.
//
// The real lists are managed data (Admin Dashboard: Catalog, Track subjects).
// The table below is only the fictional-fixtures world's copy of the first six
// subjects; no build with a backend reads it.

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

/// The subjects a student of [track] looks for, from the catalog's [lists], or
/// `null` for every subject. This is the server's own rule for classes
/// (migration 21): a track with a subject list takes only the listed ones, a
/// track without one takes any, and so does a student with no track.
Set<SubjectId>? subjectsOfTrack(
  AcademicTrackId? track,
  Map<AcademicTrackId, Set<SubjectId>>? lists,
) => track == null ? null : lists?[track];

/// Whether Home and Explore narrow the subjects to the student's track. On in
/// the app; tests of the approved screens turn it off so they keep checking the
/// full subject list.
final subjectScopeProvider = Provider<bool>((ref) => true);

/// A fingerprint of the subjects and the track lists, read again whenever the
/// places are (every few minutes), so open screens notice an administrator's
/// change. `null` without a backend.
final subjectCatalogKeyProvider = FutureProvider<String?>((ref) async {
  if (!ref.watch(dynamicAreasProvider)) return null;
  await ref.watch(liveAreasProvider.future);
  final listings = ref.watch(listingsRepositoryProvider);
  final subjects = await listings.subjects();
  final lists = await listings.trackSubjects();
  if (subjects case Ok(value: final all)) {
    if (lists case Ok(value: final byTrack)) {
      final links = [
        for (final e in (byTrack ?? const {}).entries)
          '${e.key}:${e.value.map((id) => id.value).toList()..sort()}',
      ]..sort();
      return [
        for (final x in all)
          [x.id, x.name, x.nameAr, x.iconKey, x.active, x.curriculumOrder],
        links,
      ].toString();
    }
  }
  return null;
});
