import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/kpi_logger.dart';
import '../../../core/app_providers.dart';
import '../../../core/models/center.dart';
import '../../../core/models/center_branch.dart';
import '../../../core/models/schedule_entry.dart';
import '../../../core/models/subject.dart';
import '../../../core/models/teacher.dart';
import '../../../core/models/teacher_branch_assignment.dart';
import '../../centers/application/center_providers.dart';
import '../../schedules/application/schedule_providers.dart';
import '../data/demo_teacher_repository.dart';
import '../data/teacher_repository.dart';

/// Composition root for teacher data. Swap the implementation here when the
/// live backend arrives.
final teacherRepositoryProvider = Provider<TeacherRepository>(
  (ref) => DemoTeacherRepository(),
);

final subjectsProvider = FutureProvider<List<Subject>>(
  (ref) => ref.watch(teacherRepositoryProvider).getSubjects(),
);

/// Subject lookup by id, for labels.
final subjectByIdProvider = FutureProvider<Map<String, Subject>>((ref) async {
  final subjects = await ref.watch(subjectsProvider.future);
  return {for (final s in subjects) s.id: s};
});

/// Holds the current search criteria typed by the student.
class TeacherSearchController extends Notifier<TeacherQuery> {
  @override
  TeacherQuery build() => const TeacherQuery();

  void setText(String text) => state = state.copyWith(text: text);

  void setSubject(String? subjectId) =>
      state = state.copyWith(subjectId: () => subjectId);

  void clear() => state = const TeacherQuery();
}

final teacherSearchControllerProvider =
    NotifierProvider<TeacherSearchController, TeacherQuery>(
      TeacherSearchController.new,
    );

/// Teachers matching the current search criteria.
final teacherSearchResultsProvider = FutureProvider<List<Teacher>>((ref) async {
  final query = ref.watch(teacherSearchControllerProvider);
  final results = await ref
      .watch(teacherRepositoryProvider)
      .searchTeachers(query);
  if (!query.isEmpty) {
    ref
        .read(kpiLoggerProvider)
        .log(SearchPerformed(query: query.text, resultCount: results.length));
  }
  return results;
});

/// Teachers shown on the home screen (unfiltered, deterministic order).
final homeTeachersProvider = FutureProvider<List<Teacher>>(
  (ref) =>
      ref.watch(teacherRepositoryProvider).searchTeachers(const TeacherQuery()),
);

final teacherProvider = FutureProvider.family<Teacher?, String>(
  (ref, id) => ref.watch(teacherRepositoryProvider).getTeacher(id),
);

/// One place where a teacher teaches, with its current schedule.
class TeacherLocation {
  const TeacherLocation({
    required this.assignment,
    required this.branch,
    required this.center,
    required this.entries,
  });

  final TeacherBranchAssignment assignment;
  final CenterBranch branch;
  final Center center;
  final List<ScheduleEntry> entries;
}

/// Everything the teacher profile screen needs.
class TeacherProfile {
  const TeacherProfile({required this.teacher, required this.locations});

  final Teacher teacher;
  final List<TeacherLocation> locations;
}

final teacherProfileProvider = FutureProvider.family<TeacherProfile?, String>((
  ref,
  teacherId,
) async {
  final teacher = await ref.watch(teacherProvider(teacherId).future);
  if (teacher == null) {
    return null;
  }
  final schedules = ref.watch(scheduleRepositoryProvider);
  final centers = ref.watch(centerRepositoryProvider);
  final now = ref.watch(clockProvider)();

  final assignments = await schedules.getAssignmentsForTeacher(teacherId);
  final branches = await centers.getBranches(
    assignments.map((a) => a.branchId),
  );
  final branchById = {for (final b in branches) b.id: b};
  final centerList = await centers.getCentersByIds(
    branches.map((b) => b.centerId),
  );
  final centerById = {for (final c in centerList) c.id: c};
  final entries = await schedules.getCurrentEntries(
    assignments.map((a) => a.id),
    asOf: now,
  );

  final locations = <TeacherLocation>[];
  for (final assignment in assignments) {
    final branch = branchById[assignment.branchId];
    final center = branch == null ? null : centerById[branch.centerId];
    if (branch == null || center == null) {
      continue;
    }
    locations.add(
      TeacherLocation(
        assignment: assignment,
        branch: branch,
        center: center,
        entries: entries.where((e) => e.assignmentId == assignment.id).toList(),
      ),
    );
  }
  locations.sort((a, b) {
    final byCenter = a.center.name.compareTo(b.center.name);
    if (byCenter != 0) {
      return byCenter;
    }
    final byBranch = a.branch.name.compareTo(b.branch.name);
    return byBranch != 0
        ? byBranch
        : a.assignment.id.compareTo(b.assignment.id);
  });
  return TeacherProfile(teacher: teacher, locations: locations);
});
