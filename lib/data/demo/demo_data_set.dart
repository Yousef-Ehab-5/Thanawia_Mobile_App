import 'package:thanawia/data/catalog/catalog_snapshot.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/models/teacher.dart';

/// A complete, self-consistent set of fictional records for the demo
/// repositories.
///
/// The constructor checks the demo-safety rules and every relationship, so an
/// inconsistent data set can't be loaded:
/// - every teacher, center and branch is marked `isDemo` (and so has no
///   contact channels, enforced by the models);
/// - no offering authorizes a center to handle inquiries (no contact
///   metadata in demo data);
/// - images, if any, are bundled demo assets, never web links;
/// - IDs are unique, and every reference (center, area, subject, grade,
///   teacher, branch) points to an existing record.
final class DemoDataSet {
  DemoDataSet({
    required Iterable<Subject> subjects,
    required Iterable<Grade> grades,
    required Iterable<Area> areas,
    required Iterable<EducationCenter> centers,
    required Iterable<Branch> branches,
    required Iterable<Teacher> teachers,
    required Iterable<Offering> offerings,
  }) : subjects = List.unmodifiable(subjects),
       grades = List.unmodifiable(grades),
       areas = List.unmodifiable(areas),
       centers = List.unmodifiable(centers),
       branches = List.unmodifiable(branches),
       teachers = List.unmodifiable(teachers),
       offerings = List.unmodifiable(offerings) {
    _validate();
  }

  /// Where demo images may come from once authorized synthetic photos are
  /// supplied (decision D6).
  static const String demoAssetFolder = 'assets/demo/';

  final List<Subject> subjects;
  final List<Grade> grades;
  final List<Area> areas;
  final List<EducationCenter> centers;
  final List<Branch> branches;
  final List<Teacher> teachers;
  final List<Offering> offerings;

  /// A copy with some lists replaced. Tests use it to build variants such as
  /// an unlisted branch or an expired slot.
  DemoDataSet copyWith({
    Iterable<Subject>? subjects,
    Iterable<Grade>? grades,
    Iterable<Area>? areas,
    Iterable<EducationCenter>? centers,
    Iterable<Branch>? branches,
    Iterable<Teacher>? teachers,
    Iterable<Offering>? offerings,
  }) => DemoDataSet(
    subjects: subjects ?? this.subjects,
    grades: grades ?? this.grades,
    areas: areas ?? this.areas,
    centers: centers ?? this.centers,
    branches: branches ?? this.branches,
    teachers: teachers ?? this.teachers,
    offerings: offerings ?? this.offerings,
  );

  /// The same records as a neutral [CatalogSnapshot] (what the listings
  /// repositories read).
  CatalogSnapshot toSnapshot() => CatalogSnapshot(
    subjects: subjects,
    grades: grades,
    areas: areas,
    centers: centers,
    branches: branches,
    teachers: teachers,
    offerings: offerings,
  );

  void _validate() {
    final subjectIds = _uniqueIds(subjects.map((s) => s.id), 'subject');
    final gradeIds = _uniqueIds(grades.map((g) => g.id), 'grade');
    final areaIds = _uniqueIds(areas.map((a) => a.id), 'area');
    final centerIds = _uniqueIds(centers.map((c) => c.id), 'center');
    final branchIds = _uniqueIds(branches.map((b) => b.id), 'branch');
    final teacherIds = _uniqueIds(teachers.map((t) => t.id), 'teacher');
    _uniqueIds(offerings.map((o) => o.id), 'offering');

    for (final center in centers) {
      _requireDemo(center.isDemo, center);
      _requireDemoImage(center.coverUrl, center);
      _requireDemoImage(center.logoUrl, center);
    }
    for (final branch in branches) {
      _requireDemo(branch.isDemo, branch);
      _requireReference(centerIds, branch.centerId, branch);
      _requireReference(areaIds, branch.areaId, branch);
    }
    for (final teacher in teachers) {
      _requireDemo(teacher.isDemo, teacher);
      _requireDemoImage(teacher.photoUrl, teacher);
      _requireReference(subjectIds, teacher.mainSubjectId, teacher);
    }
    for (final offering in offerings) {
      if (offering.centerHandlesInquiries) {
        throw ArgumentError(
          '$offering: demo data must not contain contact authorizations',
        );
      }
      _requireReference(teacherIds, offering.teacherId, offering);
      _requireReference(subjectIds, offering.subjectId, offering);
      for (final gradeId in offering.gradeIds) {
        _requireReference(gradeIds, gradeId, offering);
      }
      if (offering.location case BranchLocation(:final branchId)) {
        _requireReference(branchIds, branchId, offering);
      }
    }
  }

  static Set<T> _uniqueIds<T>(Iterable<T> ids, String kind) {
    final seen = <T>{};
    for (final id in ids) {
      if (!seen.add(id)) {
        throw ArgumentError('Duplicate $kind ID in demo data: $id');
      }
    }
    return seen;
  }

  static void _requireReference<T>(Set<T> known, T id, Object record) {
    if (!known.contains(id)) {
      throw ArgumentError('$record refers to an unknown record: $id');
    }
  }

  static void _requireDemo(bool isDemo, Object record) {
    if (!isDemo) {
      throw ArgumentError('Demo data may only contain demo records: $record');
    }
  }

  static void _requireDemoImage(String? path, Object record) {
    if (path != null && !path.startsWith(demoAssetFolder)) {
      throw ArgumentError(
        '$record: demo images must be bundled under $demoAssetFolder, '
        'never links ($path)',
      );
    }
  }
}
