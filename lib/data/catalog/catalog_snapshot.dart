import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/models/teacher.dart';

/// A complete, self-consistent copy of the catalog: subjects, grades, areas,
/// centers, branches, teachers and offerings (with their grades and schedule).
///
/// It is the input of the listings engine. It comes from the demo data set or
/// from the database. Unlike the demo data set it does **not** require records
/// to be demo records. The constructor checks the relationships only: IDs are
/// unique, and every reference (center, area, subject, grade, teacher, branch)
/// points to an existing record, so a half-loaded or inconsistent catalog can
/// never be searched.
final class CatalogSnapshot {
  CatalogSnapshot({
    required Iterable<Subject> subjects,
    required Iterable<Grade> grades,
    required Iterable<Area> areas,
    required Iterable<EducationCenter> centers,
    required Iterable<Branch> branches,
    required Iterable<Teacher> teachers,
    required Iterable<Offering> offerings,
    Map<AcademicTrackId, Set<SubjectId>>? trackSubjects,
  }) : trackSubjects = trackSubjects == null
           ? null
           : Map.unmodifiable({
               for (final e in trackSubjects.entries)
                 e.key: Set<SubjectId>.unmodifiable(e.value),
             }),
       subjects = List.unmodifiable(subjects),
       grades = List.unmodifiable(grades),
       areas = List.unmodifiable(areas),
       centers = List.unmodifiable(centers),
       branches = List.unmodifiable(branches),
       teachers = List.unmodifiable(teachers),
       offerings = List.unmodifiable(offerings) {
    _validate();
  }

  final List<Subject> subjects;
  final List<Grade> grades;
  final List<Area> areas;
  final List<EducationCenter> centers;
  final List<Branch> branches;
  final List<Teacher> teachers;
  final List<Offering> offerings;

  /// Each track's subject list, from the catalog tables; null when the source
  /// has none (the demo world). A track missing here has no list: every
  /// subject.
  final Map<AcademicTrackId, Set<SubjectId>>? trackSubjects;

  void _validate() {
    final subjectIds = _unique(subjects.map((s) => s.id), 'subject');
    final gradeIds = _unique(grades.map((g) => g.id), 'grade');
    final areaIds = _unique(areas.map((a) => a.id), 'area');
    final centerIds = _unique(centers.map((c) => c.id), 'center');
    final branchIds = _unique(branches.map((b) => b.id), 'branch');
    final teacherIds = _unique(teachers.map((t) => t.id), 'teacher');
    _unique(offerings.map((o) => o.id), 'offering');

    for (final branch in branches) {
      _require(centerIds, branch.centerId, branch);
      _require(areaIds, branch.areaId, branch);
    }
    for (final teacher in teachers) {
      _require(subjectIds, teacher.mainSubjectId, teacher);
    }
    for (final offering in offerings) {
      _require(teacherIds, offering.teacherId, offering);
      _require(subjectIds, offering.subjectId, offering);
      for (final gradeId in offering.gradeIds) {
        _require(gradeIds, gradeId, offering);
      }
      if (offering.location case BranchLocation(:final branchId)) {
        _require(branchIds, branchId, offering);
      }
      if (offering.location case PrivateGroupLocation(:final areaId?)) {
        _require(areaIds, areaId, offering);
      }
    }
  }

  static Set<T> _unique<T>(Iterable<T> ids, String kind) {
    final seen = <T>{};
    for (final id in ids) {
      if (!seen.add(id)) {
        throw ArgumentError('Duplicate $kind ID in the catalog: $id');
      }
    }
    return seen;
  }

  static void _require<T>(Set<T> known, T id, Object record) {
    if (!known.contains(id)) {
      throw ArgumentError('$record refers to an unknown record: $id');
    }
  }
}
