import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/catalog/subject_scope.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/features/home/presentation/widgets/home_sections.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/screen_size.dart';

// Home shows the subjects of the student's branch: a Scientific Mathematics
// student does not see Biology. The table is a first draft until decision D8.

StudentPreferences _student(
  EducationSystemId system,
  GradeId grade, [
  AcademicTrackId? track,
]) => StudentPreferences(
  areaId: shoubraArea,
  gradeId: grade,
  systemChoice: DecidedSystem(system),
  trackId: track,
);

Future<void> _openHome(WidgetTester tester, StudentPreferences student) async {
  setPhoneScreen(tester, widthDp: 1800, heightDp: 1400);
  await startThanawia(
    tester,
    overrides: demoOverrides(
      subjectScope: true,
      profile: DemoProfileRepository(initial: student),
    ),
  );
}

Finder _tile(String name) => find.descendant(
  of: find.byType(HomeSubjectTiles),
  matching: find.text(name, skipOffstage: false),
);

void main() {
  setUpAll(loadBrandFonts);

  test('a track narrows only when it has a subject list', () {
    expect(subjectsOfTrack(null, subjectsByTrack), isNull);
    expect(subjectsOfTrack(taMathematics, null), isNull);
    expect(subjectsOfTrack(taMathematics, const {}), isNull);
    expect(
      subjectsOfTrack(taMathematics, subjectsByTrack),
      isNot(contains(const SubjectId('biology'))),
    );
    expect(
      subjectsOfTrack(taScience, subjectsByTrack),
      isNot(contains(const SubjectId('math'))),
    );
  });

  testWidgets('Scientific Mathematics: no Biology', (tester) async {
    await _openHome(tester, _student(thanaweyaAmma, secondary3, taMathematics));
    expect(_tile('Math'), findsWidgets);
    expect(_tile('Physics'), findsWidgets);
    expect(_tile('Biology'), findsNothing);
  });

  testWidgets('Scientific Science: Biology, but no Math', (tester) async {
    await _openHome(tester, _student(thanaweyaAmma, secondary3, taScience));
    expect(_tile('Biology'), findsWidgets);
    expect(_tile('Math'), findsNothing);
  });

  testWidgets('Literary: only the subjects it studies', (tester) async {
    await _openHome(tester, _student(thanaweyaAmma, secondary3, taLiterary));
    expect(_tile('Arabic'), findsWidgets);
    expect(_tile('English'), findsWidgets);
    expect(_tile('Physics'), findsNothing);
    expect(_tile('Biology'), findsNothing);
  });

  testWidgets('Secondary 1 has no branch yet, so every subject shows', (
    tester,
  ) async {
    await _openHome(tester, _student(thanaweyaAmma, secondary1));
    for (final name in [
      'Physics',
      'Chemistry',
      'Math',
      'English',
      'Arabic',
      'Biology',
    ]) {
      expect(_tile(name), findsWidgets, reason: name);
    }
  });
}
