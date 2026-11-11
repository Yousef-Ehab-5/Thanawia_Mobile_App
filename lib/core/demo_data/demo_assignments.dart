import '../models/grade.dart';
import '../models/money.dart';
import '../models/teacher_branch_assignment.dart';
import 'demo_subjects.dart';

/// Which teacher teaches which subject at which branch, with prices.
/// Ids follow the pattern `a<teacher>-<branch>`.
final List<TeacherBranchAssignment> demoAssignments = [
  // Hossam Farid (physics): two branches.
  _a('t01', 'b01', SubjectIds.physics, 250, revision: 300, online: 180),
  _a('t01', 'b04', SubjectIds.physics, 250, revision: 300, online: 180),
  // Nermine Saad (physics).
  _a('t02', 'b05', SubjectIds.physics, 200, revision: 250),
  // Karim Abdelaziz (chemistry): two branches.
  _a('t03', 'b01', SubjectIds.chemistry, 220, revision: 280, online: 150),
  _a('t03', 'b06', SubjectIds.chemistry, 220, revision: 280, online: 150),
  // Dina Mostafa (chemistry).
  _a('t04', 'b02', SubjectIds.chemistry, 180),
  // Tarek Younes (mathematics): three branches.
  _a('t05', 'b03', SubjectIds.mathematics, 280, revision: 320),
  _a('t05', 'b05', SubjectIds.mathematics, 280, revision: 320),
  _a('t05', 'b07', SubjectIds.mathematics, 270, revision: 320),
  // Mona Elshamy (mathematics).
  _a('t06', 'b02', SubjectIds.mathematics, 230, online: 160),
  // Sherif Gamal (biology).
  _a('t07', 'b06', SubjectIds.biology, 200, revision: 240),
  // Heba Rashad (biology, online only): no branch assignment.
  // Amr Soliman (arabic): two branches.
  _a('t09', 'b01', SubjectIds.arabic, 150),
  _a('t09', 'b03', SubjectIds.arabic, 150),
  // Rania Fouad (english).
  _a('t10', 'b04', SubjectIds.english, 200, online: 140),
  // Yasser Hamdy (english).
  _a('t11', 'b07', SubjectIds.english, 160),
  // Laila Kamel (physics, Secondary 1 and 2).
  _a('t12', 'b05', SubjectIds.physics, 150, grade: Grade.secondary2),
  _a(
    't12',
    'b05',
    SubjectIds.physics,
    140,
    grade: Grade.secondary1,
    suffix: 's1',
  ),
];

TeacherBranchAssignment _a(
  String teacherId,
  String branchId,
  String subjectId,
  int regular, {
  int? revision,
  int? online,
  Grade grade = Grade.thanaweyaAmma,
  String suffix = '',
}) {
  return TeacherBranchAssignment(
    id: 'a$teacherId-$branchId${suffix.isEmpty ? '' : '-$suffix'}',
    teacherId: teacherId,
    branchId: branchId,
    subjectId: subjectId,
    grade: grade,
    groupLabel: 'Group A',
    priceRegular: Money.egp(regular),
    priceRevision: revision == null ? null : Money.egp(revision),
    priceOnline: online == null ? null : Money.egp(online),
  );
}
