import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/catalog/subject_scope.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_subject.dart';
import 'package:thanawia/design_system/widgets/app_subject_grid.dart';
import 'package:thanawia/features/home/presentation/widgets/home_sections.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/mutable_areas_listings.dart';
import '../../helpers/screen_size.dart';

// Subjects an administrator adds after the app was built: the Home bar, "View
// all" and the Explore filters follow the database's names, order, track lists
// and active flag. The subjects below are fictional test fixtures.

const _german = SubjectId('german-test');
const _history = SubjectId('history-test');

Subject _subject(
  SubjectId id,
  String name,
  int order, {
  String? nameAr,
  bool active = true,
}) => Subject(
  id: id,
  name: name,
  nameAr: nameAr,
  curriculumOrder: order,
  active: active,
);

Future<T> _value<T>(Future<Result<T>> result) async => switch (await result) {
  Ok(:final value) => value,
  Err() => throw StateError('the demo catalog failed'),
};

Future<MutableAreasListings> _listings({
  List<Subject> added = const [],
  Set<SubjectId> linked = const {},
}) async {
  final base = DemoListingsRepository(
    clock: FixedClock(DateTime.utc(2026, 11, 17, 12)),
  );
  final listings = MutableAreasListings(base, await _value(base.areas()));
  final subjects = await _value(base.subjects());
  listings
    ..currentSubjects = [...subjects, ...added]
    ..currentTrackSubjects = {
      ...subjectsByTrack,
      taMathematics: {...subjectsByTrack[taMathematics]!, ...linked},
    };
  return listings;
}

Future<void> _open(WidgetTester tester, MutableAreasListings listings) async {
  setPhoneScreen(tester, widthDp: 1800, heightDp: 1400);
  await startThanawia(
    tester,
    overrides: demoOverrides(
      listings: listings,
      subjectScope: true,
      profile: DemoProfileRepository(
        initial: const StudentPreferences(
          areaId: shoubraArea,
          gradeId: secondary3,
          systemChoice: DecidedSystem(thanaweyaAmma),
          trackId: taMathematics,
        ),
      ),
    ),
  );
}

Finder _inBar(String name) => find.descendant(
  of: find.byType(HomeSubjectTiles),
  matching: find.text(name, skipOffstage: false),
);

Finder _inGrid(String name) => find.descendant(
  of: find.byType(AppSubjectGrid),
  matching: find.widgetWithText(AppSubjectTile, name),
);

Future<void> _viewAll(WidgetTester tester) async {
  await tester.tap(find.text('View all'));
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(AppSubjectGrid),
      matching: find.byType(TextField),
    ),
    text,
  );
  await tester.pumpAndSettle();
}

Future<void> _openExploreFilters(WidgetTester tester) async {
  await tester.tap(find.text('Explore').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Filter'));
  await tester.pumpAndSettle();
}

Finder _chip(String name) => find.widgetWithText(AppChoiceChip, name);

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a new subject on the student\'s track is in the bar, in order, '
      'and in the filters', (tester) async {
    await _open(
      tester,
      await _listings(
        added: [_subject(_german, 'German', 7)],
        linked: {_german},
      ),
    );
    expect(_inBar('German'), findsOneWidget);
    expect(
      tester.getTopLeft(_inBar('German')).dx,
      greaterThan(tester.getTopLeft(_inBar('Arabic')).dx),
    );
    await _openExploreFilters(tester);
    expect(_chip('German'), findsOneWidget);
  });

  testWidgets('a new subject on no track list is under "Other subjects" and '
      'one tap away in the filters', (tester) async {
    await _open(
      tester,
      await _listings(added: [_subject(_history, 'History', 8)]),
    );
    expect(_inBar('History'), findsNothing);
    await _viewAll(tester);
    expect(find.text('Other subjects'), findsOneWidget);
    expect(_inGrid('History'), findsOneWidget);
    await tester.tap(find.byTooltip('Close subjects'));
    await tester.pumpAndSettle();
    await _openExploreFilters(tester);
    expect(_chip('History'), findsNothing);
    await tester.ensureVisible(find.text('Show all subjects'));
    await tester.tap(find.text('Show all subjects'));
    await tester.pumpAndSettle();
    expect(_chip('History'), findsOneWidget);
    expect(find.text('Show my subjects only'), findsOneWidget);
  });

  testWidgets('a subject switched off is offered nowhere', (tester) async {
    await _open(
      tester,
      await _listings(
        added: [_subject(_german, 'German', 7, active: false)],
        linked: {_german},
      ),
    );
    expect(_inBar('German'), findsNothing);
    await _viewAll(tester);
    expect(_inGrid('German'), findsNothing);
    await tester.tap(find.byTooltip('Close subjects'));
    await tester.pumpAndSettle();
    await _openExploreFilters(tester);
    expect(_chip('German'), findsNothing);
    await tester.ensureVisible(find.text('Show all subjects'));
    await tester.tap(find.text('Show all subjects'));
    await tester.pumpAndSettle();
    expect(_chip('German'), findsNothing);
  });

  testWidgets('"View all" searches English and Arabic; a subject nobody '
      'teaches says so', (tester) async {
    await _open(
      tester,
      await _listings(
        added: [_subject(_german, 'German', 7, nameAr: 'اللغة الألمانية')],
        linked: {_german},
      ),
    );
    await _viewAll(tester);
    await _search(tester, 'germ');
    expect(_inGrid('German'), findsOneWidget);
    expect(_inGrid('Physics'), findsNothing);
    await _search(tester, 'الالمانيه');
    expect(_inGrid('German'), findsOneWidget);
    await _search(tester, 'zzzz');
    expect(find.text('No subject matches your search.'), findsOneWidget);
    await _search(tester, 'german');
    await tester.tap(_inGrid('German'));
    await tester.pumpAndSettle();
    expect(find.text('No German teachers yet'), findsOneWidget);
  });

  testWidgets('opening "View all" reads the subjects again', (tester) async {
    final listings = await _listings();
    await _open(tester, listings);
    expect(_inBar('German'), findsNothing);
    listings
      ..currentSubjects = [
        ...listings.currentSubjects!,
        _subject(_german, 'German', 7),
      ]
      ..currentTrackSubjects = {
        taMathematics: {...subjectsByTrack[taMathematics]!, _german},
      };
    await _viewAll(tester);
    expect(_inGrid('German'), findsOneWidget);
    await tester.tap(find.byTooltip('Close subjects'));
    await tester.pumpAndSettle();
    expect(_inBar('German'), findsOneWidget);
  });
}
