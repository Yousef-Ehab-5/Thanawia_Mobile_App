import 'grade.dart';
import 'money.dart';

/// The many-to-many link between a teacher and a center branch for one subject
/// and grade (the product vision calls this `TeacherCenter`).
///
/// Capacity and available seats are intentionally absent in version 1.
class TeacherBranchAssignment {
  const TeacherBranchAssignment({
    required this.id,
    required this.teacherId,
    required this.branchId,
    required this.subjectId,
    required this.grade,
    required this.groupLabel,
    required this.priceRegular,
    this.priceRevision,
    this.priceOnline,
  });

  final String id;
  final String teacherId;
  final String branchId;
  final String subjectId;
  final Grade grade;

  /// Group name shown to students, e.g. "Group A".
  final String groupLabel;
  final Money priceRegular;
  final Money? priceRevision;
  final Money? priceOnline;

  @override
  bool operator ==(Object other) =>
      other is TeacherBranchAssignment && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'TeacherBranchAssignment($id)';
}
