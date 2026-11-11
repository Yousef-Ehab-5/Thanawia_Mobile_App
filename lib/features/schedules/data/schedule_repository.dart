import '../../../core/models/schedule_entry.dart';
import '../../../core/models/teacher_branch_assignment.dart';

/// Read access to teacher-branch assignments and their weekly schedules.
///
/// Implementations must only return schedule entries that are current on the
/// date supplied by the caller (see [ScheduleEntry.isCurrentOn]).
abstract interface class ScheduleRepository {
  Future<List<TeacherBranchAssignment>> getAssignmentsForTeacher(
    String teacherId,
  );

  Future<List<TeacherBranchAssignment>> getAssignmentsForBranch(
    String branchId,
  );

  /// Current schedule entries for [assignmentIds] on [asOf], sorted by day
  /// then start time.
  Future<List<ScheduleEntry>> getCurrentEntries(
    Iterable<String> assignmentIds, {
    required DateTime asOf,
  });
}
