import '../../../core/demo_data/demo_assignments.dart';
import '../../../core/demo_data/demo_schedules.dart';
import '../../../core/models/schedule_entry.dart';
import '../../../core/models/teacher_branch_assignment.dart';
import 'schedule_repository.dart';

/// In-memory implementation backed by deterministic demo data.
class DemoScheduleRepository implements ScheduleRepository {
  DemoScheduleRepository({
    List<TeacherBranchAssignment>? assignments,
    List<ScheduleEntry>? entries,
  }) : _assignments = List.unmodifiable(assignments ?? demoAssignments),
       _entries = List.unmodifiable(entries ?? demoSchedules);

  final List<TeacherBranchAssignment> _assignments;
  final List<ScheduleEntry> _entries;

  @override
  Future<List<TeacherBranchAssignment>> getAssignmentsForTeacher(
    String teacherId,
  ) async => _assignments.where((a) => a.teacherId == teacherId).toList();

  @override
  Future<List<TeacherBranchAssignment>> getAssignmentsForBranch(
    String branchId,
  ) async => _assignments.where((a) => a.branchId == branchId).toList();

  @override
  Future<List<ScheduleEntry>> getCurrentEntries(
    Iterable<String> assignmentIds, {
    required DateTime asOf,
  }) async {
    final wanted = assignmentIds.toSet();
    final result = _entries
        .where((e) => wanted.contains(e.assignmentId) && e.isCurrentOn(asOf))
        .toList();
    result.sort((a, b) {
      final byDay = a.day.index.compareTo(b.day.index);
      if (byDay != 0) {
        return byDay;
      }
      final byTime = a.startTime.compareTo(b.startTime);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    return result;
  }
}
