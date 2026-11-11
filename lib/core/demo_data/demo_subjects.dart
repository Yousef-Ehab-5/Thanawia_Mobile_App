import '../models/subject.dart';

/// Subject identifiers used across demo data.
abstract final class SubjectIds {
  static const physics = 'physics';
  static const chemistry = 'chemistry';
  static const mathematics = 'mathematics';
  static const biology = 'biology';
  static const arabic = 'arabic';
  static const english = 'english';
}

const List<Subject> demoSubjects = [
  Subject(id: SubjectIds.physics, name: 'Physics'),
  Subject(id: SubjectIds.chemistry, name: 'Chemistry'),
  Subject(id: SubjectIds.mathematics, name: 'Mathematics'),
  Subject(id: SubjectIds.biology, name: 'Biology'),
  Subject(id: SubjectIds.arabic, name: 'Arabic'),
  Subject(id: SubjectIds.english, name: 'English'),
];
