import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_providers.dart';
import '../../../core/models/center.dart';
import '../../../core/models/center_branch.dart';
import '../../../core/models/schedule_entry.dart';
import '../../../core/models/teacher.dart';
import '../../../core/models/teacher_branch_assignment.dart';
import '../../schedules/application/schedule_providers.dart';
import '../../teachers/application/teacher_providers.dart';
import '../data/center_repository.dart';
import '../data/demo_center_repository.dart';

/// Composition root for center data. Swap the implementation here when the
/// live backend arrives.
final centerRepositoryProvider = Provider<CenterRepository>(
  (ref) => DemoCenterRepository(),
);

final centerProvider = FutureProvider.family<Center?, String>(
  (ref, id) => ref.watch(centerRepositoryProvider).getCenter(id),
);

final branchProvider = FutureProvider.family<CenterBranch?, String>(
  (ref, id) => ref.watch(centerRepositoryProvider).getBranch(id),
);

/// A branch together with its center, for list cards.
class BranchListing {
  const BranchListing({required this.branch, required this.center});

  final CenterBranch branch;
  final Center center;

  String get title => '${center.name} - ${branch.name}';
}

/// All branches with their centers, sorted by center then branch name.
final branchListingsProvider = FutureProvider<List<BranchListing>>((ref) async {
  final repo = ref.watch(centerRepositoryProvider);
  final branches = await repo.getAllBranches();
  final centers = await repo.getCenters();
  final centerById = {for (final c in centers) c.id: c};
  final listings = [
    for (final b in branches)
      if (centerById[b.centerId] case final center?)
        BranchListing(branch: b, center: center),
  ];
  listings.sort((a, b) {
    final byCenter = a.center.name.compareTo(b.center.name);
    return byCenter != 0 ? byCenter : a.branch.name.compareTo(b.branch.name);
  });
  return listings;
});

/// One teacher's group at a branch, with its current schedule.
class BranchTeacherRow {
  const BranchTeacherRow({
    required this.assignment,
    required this.teacher,
    required this.entries,
  });

  final TeacherBranchAssignment assignment;
  final Teacher teacher;
  final List<ScheduleEntry> entries;
}

/// Everything the branch detail screen needs.
class BranchDetail {
  const BranchDetail({
    required this.branch,
    required this.center,
    required this.otherBranches,
    required this.rows,
  });

  final CenterBranch branch;
  final Center center;
  final List<CenterBranch> otherBranches;
  final List<BranchTeacherRow> rows;
}

final branchDetailProvider = FutureProvider.family<BranchDetail?, String>((
  ref,
  branchId,
) async {
  final centers = ref.watch(centerRepositoryProvider);
  final branch = await centers.getBranch(branchId);
  if (branch == null) {
    return null;
  }
  final center = await centers.getCenter(branch.centerId);
  if (center == null) {
    return null;
  }
  final siblings = await centers.getBranchesForCenter(center.id);
  final schedules = ref.watch(scheduleRepositoryProvider);
  final now = ref.watch(clockProvider)();
  final assignments = await schedules.getAssignmentsForBranch(branchId);
  final teachers = await ref
      .watch(teacherRepositoryProvider)
      .getTeachers(assignments.map((a) => a.teacherId));
  final teacherById = {for (final t in teachers) t.id: t};
  final entries = await schedules.getCurrentEntries(
    assignments.map((a) => a.id),
    asOf: now,
  );

  final rows = [
    for (final a in assignments)
      if (teacherById[a.teacherId] case final teacher?)
        BranchTeacherRow(
          assignment: a,
          teacher: teacher,
          entries: entries.where((e) => e.assignmentId == a.id).toList(),
        ),
  ];
  rows.sort((a, b) {
    final bySubject = a.assignment.subjectId.compareTo(b.assignment.subjectId);
    if (bySubject != 0) {
      return bySubject;
    }
    final byName = a.teacher.fullName.compareTo(b.teacher.fullName);
    return byName != 0 ? byName : a.assignment.id.compareTo(b.assignment.id);
  });

  return BranchDetail(
    branch: branch,
    center: center,
    otherBranches: siblings.where((b) => b.id != branchId).toList(),
    rows: rows,
  );
});
