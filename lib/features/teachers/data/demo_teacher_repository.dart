import '../../../core/demo_data/demo_subjects.dart';
import '../../../core/demo_data/demo_teachers.dart';
import '../../../core/models/subject.dart';
import '../../../core/models/teacher.dart';
import 'teacher_repository.dart';

/// In-memory implementation backed by deterministic demo data.
class DemoTeacherRepository implements TeacherRepository {
  DemoTeacherRepository({List<Teacher>? teachers, List<Subject>? subjects})
    : _teachers = List.unmodifiable(teachers ?? demoTeachers),
      _subjects = List.unmodifiable(subjects ?? demoSubjects);

  final List<Teacher> _teachers;
  final List<Subject> _subjects;

  @override
  Future<List<Subject>> getSubjects() async => _subjects;

  @override
  Future<List<Teacher>> searchTeachers(TeacherQuery query) async {
    final needle = query.text.trim().toLowerCase();
    final subjectNamesById = {
      for (final s in _subjects) s.id: s.name.toLowerCase(),
    };

    bool matchesText(Teacher t) {
      if (needle.isEmpty) {
        return true;
      }
      if (t.fullName.toLowerCase().contains(needle)) {
        return true;
      }
      return t.subjectIds.any(
        (id) => (subjectNamesById[id] ?? id).contains(needle),
      );
    }

    final results = _teachers.where((t) {
      if (query.subjectId != null && !t.teaches(query.subjectId!)) {
        return false;
      }
      if (query.grade != null && !t.grades.contains(query.grade)) {
        return false;
      }
      return matchesText(t);
    }).toList();

    results.sort((a, b) {
      final byName = a.fullName.compareTo(b.fullName);
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
    return results;
  }

  @override
  Future<Teacher?> getTeacher(String id) async {
    for (final t in _teachers) {
      if (t.id == id) {
        return t;
      }
    }
    return null;
  }

  @override
  Future<List<Teacher>> getTeachers(Iterable<String> ids) async {
    final wanted = ids.toSet();
    return _teachers.where((t) => wanted.contains(t.id)).toList();
  }
}
