import '../models/grade.dart';
import '../models/teacher.dart';
import '../models/teaching_mode.dart';
import 'demo_subjects.dart';

/// Fictional teachers. Names, phone numbers and biographies are invented and
/// do not describe real people or businesses.
///
/// Phone numbers use the obviously fake `+20 10 0000 00xx` range.
final List<Teacher> demoTeachers = [
  _teacher(
    id: 't01',
    name: 'Hossam Farid',
    subjects: [SubjectIds.physics],
    modes: {TeachingMode.offline, TeachingMode.online},
    years: 12,
    bio:
        'Explains physics from first principles with weekly problem sheets. '
        'Covers the full Thanaweya Amma syllabus with a mid-year revision block.',
    n: 1,
  ),
  _teacher(
    id: 't02',
    name: 'Nermine Saad',
    subjects: [SubjectIds.physics],
    modes: {TeachingMode.offline},
    years: 8,
    bio: 'Small-group physics classes focused on exam-style questions.',
    n: 2,
  ),
  _teacher(
    id: 't03',
    name: 'Karim Abdelaziz',
    subjects: [SubjectIds.chemistry],
    modes: {TeachingMode.offline, TeachingMode.online},
    years: 10,
    bio: 'Organic and inorganic chemistry with recorded lesson summaries.',
    n: 3,
  ),
  _teacher(
    id: 't04',
    name: 'Dina Mostafa',
    subjects: [SubjectIds.chemistry],
    modes: {TeachingMode.offline},
    years: 6,
    bio: 'Chemistry classes with lab-style demonstrations where possible.',
    n: 4,
  ),
  _teacher(
    id: 't05',
    name: 'Tarek Younes',
    subjects: [SubjectIds.mathematics],
    modes: {TeachingMode.offline},
    years: 15,
    bio: 'Calculus, algebra and statics for the science and math tracks.',
    n: 5,
    tracks: {Track.science, Track.math},
  ),
  _teacher(
    id: 't06',
    name: 'Mona Elshamy',
    subjects: [SubjectIds.mathematics],
    modes: {TeachingMode.offline, TeachingMode.online},
    years: 9,
    bio: 'Mathematics with a strong focus on past-paper practice.',
    n: 6,
    tracks: {Track.math},
  ),
  _teacher(
    id: 't07',
    name: 'Sherif Gamal',
    subjects: [SubjectIds.biology],
    modes: {TeachingMode.offline},
    years: 7,
    bio: 'Biology with illustrated notes and weekly short quizzes.',
    n: 7,
    tracks: {Track.science},
  ),
  _teacher(
    id: 't08',
    name: 'Heba Rashad',
    subjects: [SubjectIds.biology],
    modes: {TeachingMode.online},
    years: 5,
    bio: 'Online-only biology groups with live question sessions.',
    n: 8,
    tracks: {Track.science},
  ),
  _teacher(
    id: 't09',
    name: 'Amr Soliman',
    subjects: [SubjectIds.arabic],
    modes: {TeachingMode.offline},
    years: 14,
    bio: 'Arabic grammar, literature and essay writing for all tracks.',
    n: 9,
  ),
  _teacher(
    id: 't10',
    name: 'Rania Fouad',
    subjects: [SubjectIds.english],
    modes: {TeachingMode.offline, TeachingMode.online},
    years: 11,
    bio: 'English language with weekly writing feedback.',
    n: 10,
    languages: const ['English'],
  ),
  _teacher(
    id: 't11',
    name: 'Yasser Hamdy',
    subjects: [SubjectIds.english],
    modes: {TeachingMode.offline},
    years: 4,
    bio: 'Exam-focused English classes in small groups.',
    n: 11,
    languages: const ['Arabic', 'English'],
  ),
  _teacher(
    id: 't12',
    name: 'Laila Kamel',
    subjects: [SubjectIds.physics],
    modes: {TeachingMode.offline},
    years: 6,
    bio: 'Physics foundations for Secondary 1 and Secondary 2 students.',
    n: 12,
    grades: {Grade.secondary1, Grade.secondary2},
  ),
];

Teacher _teacher({
  required String id,
  required String name,
  required List<String> subjects,
  required Set<TeachingMode> modes,
  required int years,
  required String bio,
  required int n,
  Set<Grade> grades = const {Grade.thanaweyaAmma},
  Set<Track> tracks = const {},
  List<String> languages = const ['Arabic'],
}) {
  final suffix = n.toString().padLeft(2, '0');
  return Teacher(
    id: id,
    fullName: name,
    subjectIds: subjects,
    grades: grades,
    tracks: tracks,
    teachingModes: modes,
    yearsOfExperience: years,
    languages: languages,
    bio: bio,
    contactPhone: '+20 10 0000 00$suffix',
    whatsappNumber: '+20 10 0000 00$suffix',
    lastUpdated: DateTime(2026, 11, 1 + (n % 7)),
  );
}
