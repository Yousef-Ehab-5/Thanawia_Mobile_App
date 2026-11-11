import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/demo_data/demo_subjects.dart';
import 'package:thanawia/core/models/grade.dart';
import 'package:thanawia/features/teachers/data/demo_teacher_repository.dart';
import 'package:thanawia/features/teachers/data/teacher_repository.dart';

void main() {
  final repo = DemoTeacherRepository();

  group('DemoTeacherRepository.searchTeachers', () {
    test('empty query returns every teacher sorted by name', () async {
      final all = await repo.searchTeachers(const TeacherQuery());
      expect(all, hasLength(12));
      final names = all.map((t) => t.fullName).toList();
      expect(names, equals([...names]..sort()));
    });

    test('subject filter returns only that subject', () async {
      final physics = await repo.searchTeachers(
        const TeacherQuery(subjectId: SubjectIds.physics),
      );
      expect(physics, isNotEmpty);
      expect(physics.every((t) => t.teaches(SubjectIds.physics)), isTrue);
      expect(physics.any((t) => t.teaches(SubjectIds.chemistry)), isFalse);
    });

    test('text matches subject names case-insensitively', () async {
      final byText = await repo.searchTeachers(
        const TeacherQuery(text: 'chem'),
      );
      final bySubject = await repo.searchTeachers(
        const TeacherQuery(subjectId: SubjectIds.chemistry),
      );
      expect(byText, equals(bySubject));
    });

    test('text matches partial teacher names', () async {
      final results = await repo.searchTeachers(
        const TeacherQuery(text: 'hossam'),
      );
      expect(results.map((t) => t.id), ['t01']);
    });

    test('grade filter excludes teachers without that grade', () async {
      final secondary1 = await repo.searchTeachers(
        const TeacherQuery(grade: Grade.secondary1),
      );
      expect(secondary1.map((t) => t.id), ['t12']);
    });

    test('combined filters intersect', () async {
      final results = await repo.searchTeachers(
        const TeacherQuery(text: 'physics', subjectId: SubjectIds.chemistry),
      );
      expect(results, isEmpty);
    });

    test('unknown text returns empty, never throws', () async {
      final results = await repo.searchTeachers(
        const TeacherQuery(text: 'zzz-no-such-teacher'),
      );
      expect(results, isEmpty);
    });
  });

  test('getTeachers keeps only known ids', () async {
    final found = await repo.getTeachers(['t01', 'missing', 't03']);
    expect(found.map((t) => t.id), unorderedEquals(['t01', 't03']));
  });
}
