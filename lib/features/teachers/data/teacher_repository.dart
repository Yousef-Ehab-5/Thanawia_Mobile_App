import '../../../core/models/grade.dart';
import '../../../core/models/subject.dart';
import '../../../core/models/teacher.dart';

/// Search criteria for teachers. All fields are optional filters.
class TeacherQuery {
  const TeacherQuery({this.text = '', this.subjectId, this.grade});

  final String text;
  final String? subjectId;
  final Grade? grade;

  bool get isEmpty => text.trim().isEmpty && subjectId == null && grade == null;

  TeacherQuery copyWith({
    String? text,
    String? Function()? subjectId,
    Grade? Function()? grade,
  }) {
    return TeacherQuery(
      text: text ?? this.text,
      subjectId: subjectId == null ? this.subjectId : subjectId(),
      grade: grade == null ? this.grade : grade(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TeacherQuery &&
      other.text == text &&
      other.subjectId == subjectId &&
      other.grade == grade;

  @override
  int get hashCode => Object.hash(text, subjectId, grade);
}

/// Read access to teacher listings and subjects.
abstract interface class TeacherRepository {
  Future<List<Subject>> getSubjects();

  /// Returns teachers matching [query], sorted by full name then id so results
  /// are deterministic.
  Future<List<Teacher>> searchTeachers(TeacherQuery query);

  Future<Teacher?> getTeacher(String id);

  Future<List<Teacher>> getTeachers(Iterable<String> ids);
}
