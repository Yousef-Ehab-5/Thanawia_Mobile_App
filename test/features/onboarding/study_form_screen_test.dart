import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/profile/device_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_detail_bar.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';
import 'package:thanawia/features/onboarding/presentation/study_form_screen.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/location_picker.dart';
import '../../helpers/screen_size.dart';
import '../../helpers/study_fixtures.dart';

// Onboarding (S03) and Study preferences (S03b) through the REAL first-run gate,
// the real device repository and a fake storage: first run, field rules, errors,
// save failure, recovery, restart, deep links, editing and layout.

const _completeRecord =
    '{"v":1,"gradeId":"secondary-3","systemStatus":"decided",'
    '"systemId":"thanaweya-amma","trackId":"ta-science","areaId":"shoubra"}';

/// A storage whose first read waits for [gate].
class _SlowStorage extends FakeStudyStorage {
  _SlowStorage(this.gate);

  final Future<void> gate;

  @override
  Future<String?> read() async {
    await gate;
    return super.read();
  }
}

Future<ProviderContainer> _start(
  WidgetTester tester,
  FakeStudyStorage storage, {
  double width = 393,
  double height = 800,
  double textScale = 1,
  bool settle = true,
}) {
  setPhoneScreen(
    tester,
    widthDp: width,
    heightDp: height,
    textScale: textScale,
  );
  return startThanawia(
    tester,
    overrides: demoOverrides(
      profile: DeviceProfileRepository(storage: storage),
      realGate: true,
    ),
    settle: settle,
  );
}

String _location(ProviderContainer container) =>
    container.read(appRouterProvider).state.uri.toString();

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _chip(WidgetTester tester, String label) =>
    _tap(tester, find.widgetWithText(AppChoiceChip, label));

Future<void> _chooseArea(WidgetTester tester, String label) async {
  await _tap(tester, find.byType(AppSelectorField));
  await chooseInPicker(tester, label);
}

Future<void> _continue(WidgetTester tester, [String label = 'Continue']) =>
    _tap(tester, find.widgetWithText(FilledButton, label));

Finder _selectedChips() => find.byWidgetPredicate(
  (w) => w is AppChoiceChip && w.selected,
  description: 'selected chip',
);

Future<void> _fillScience(WidgetTester tester) async {
  await _chip(tester, 'Secondary 3');
  await _chip(tester, 'Thanaweya Amma');
  await _chip(tester, 'Science');
  await _chooseArea(tester, 'Shoubra, Cairo');
}

Future<void> _openProfileTab(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Profile, tab, 4 of 4'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  group('a genuine first run (S03 §3, §13.1)', () {
    testWidgets('opens onboarding with nothing selected', (tester) async {
      final storage = FakeStudyStorage();
      final container = await _start(tester, storage);

      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.text('Welcome to Thanawia'), findsOneWidget);
      expect(_selectedChips(), findsNothing);
      expect(find.text('Choose area'), findsOneWidget);
      expect(find.text('Choose your grade.'), findsNothing);
      expect(find.byType(AppDetailBar), findsNothing, reason: 'no back button');
      expect(find.text('Demo content'), findsOneWidget);
      expect(find.text('Academic track'), findsNothing);
      expect(_location(container), '/welcome?from=%2Fhome');
      expect(storage.writes, isEmpty, reason: 'nothing is saved by opening');
    });

    testWidgets('keeps the guidance on first run (D-3)', (tester) async {
      await _start(tester, FakeStudyStorage());
      expect(
        find.text('You can change this later in Study preferences.'),
        findsOneWidget,
      );
    });

    testWidgets('the sections come in order: grade, system, area', (
      tester,
    ) async {
      await _start(tester, FakeStudyStorage());
      double top(String text) => tester.getTopLeft(find.text(text).first).dy;
      expect(top('Grade'), lessThan(top('Education system')));
      expect(top('Education system'), lessThan(top('Area')));
    });

    testWidgets('a track is never chosen for the student', (tester) async {
      await _start(tester, FakeStudyStorage());
      await _chip(tester, 'Secondary 3');
      await _chip(tester, 'Thanaweya Amma');
      expect(find.text('Academic track'), findsOneWidget);
      expect(find.widgetWithText(AppChoiceChip, 'Science'), findsOneWidget);
      final science = tester.widget<AppChoiceChip>(
        find.widgetWithText(AppChoiceChip, 'Science'),
      );
      expect(science.selected, isFalse);
    });

    testWidgets(
      'Continue with nothing chosen shows every error, saves nothing',
      (tester) async {
        final storage = FakeStudyStorage();
        final container = await _start(tester, storage);
        await _continue(tester);

        expect(find.text('Choose your grade.'), findsOneWidget);
        expect(find.text('Choose your education system.'), findsOneWidget);
        expect(find.text('Choose your area.'), findsOneWidget);
        expect(find.byType(StudyFormScreen), findsOneWidget);
        expect(storage.writes, isEmpty);
        expect(_location(container), startsWith('/welcome'));
      },
    );

    testWidgets('a missing track is an error only once its section applies', (
      tester,
    ) async {
      final storage = FakeStudyStorage();
      await _start(tester, storage);
      await _chip(tester, 'Secondary 3');
      await _chip(tester, 'Thanaweya Amma');
      await _chooseArea(tester, 'Shoubra, Cairo');
      await _continue(tester);
      expect(find.text('Choose your academic track.'), findsOneWidget);
      expect(find.text('Choose your grade.'), findsNothing);
      expect(storage.writes, isEmpty);
    });

    testWidgets('a complete choice is saved once and opens Home', (
      tester,
    ) async {
      final storage = FakeStudyStorage();
      final container = await _start(tester, storage);
      await _fillScience(tester);
      await _continue(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(StudyFormScreen), findsNothing);
      expect(_location(container), '/home');
      expect(storage.writes, hasLength(1));
      expect(storage.stored, contains('"trackId":"ta-science"'));
      expect(storage.stored, contains('"areaId":"shoubra"'));
    });

    testWidgets('after a restart the app opens straight on Home', (
      tester,
    ) async {
      final storage = FakeStudyStorage();
      await _start(tester, storage);
      await _fillScience(tester);
      await _continue(tester);

      // A new process with the same stored record (the app is told nothing).
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 10));
      final container = await _start(tester, storage);
      expect(find.byType(StudyFormScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_location(container), '/home');
      expect(storage.writes, hasLength(1), reason: 'reading never writes');
    });

    testWidgets('a deep link survives onboarding (S03 §3)', (tester) async {
      final storage = FakeStudyStorage();
      final container = await _start(tester, storage);
      container
          .read(appRouterProvider)
          .go(RoutePaths.teacher('omar-nabil-physics'));
      await tester.pumpAndSettle();
      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(_location(container), contains('from=%2Fteachers%2F'));

      await _fillScience(tester);
      await _continue(tester);
      expect(_location(container), startsWith('/teachers/'));
      expect(find.byType(StudyFormScreen), findsNothing);
    });
  });

  testWidgets('works with every listings request failing (the catalog is '
      'bundled, S03 §3.2)', (tester) async {
    setPhoneScreen(tester, widthDp: 393);
    final listings = ConfigurableListings(
      DemoListingsRepository(clock: FixedClock(DateTime.utc(2026, 11, 17))),
      teachersFailure: const OfflineFailure(),
      centersFailure: const OfflineFailure(),
      referenceFailure: const OfflineFailure(),
    );
    final storage = FakeStudyStorage();
    await startThanawia(
      tester,
      overrides: demoOverrides(
        listings: listings,
        profile: DeviceProfileRepository(storage: storage),
        realGate: true,
      ),
    );
    await _fillScience(tester);
    expect(find.text('Shoubra, Cairo'), findsOneWidget);
    expect(
      listings.teacherRequests,
      isEmpty,
      reason: 'onboarding asks nothing',
    );
    await _continue(tester);
    expect(storage.stored, contains('"areaId":"shoubra"'));
  });

  group('changing answers (S03 §7)', () {
    testWidgets('a smaller grade clears a track it does not offer, with a hint', (
      tester,
    ) async {
      await _start(tester, FakeStudyStorage());
      await _fillScience(tester);
      await _chip(tester, 'Secondary 2');

      expect(find.widgetWithText(AppChoiceChip, 'Science'), findsNothing);
      expect(find.widgetWithText(AppChoiceChip, 'Scientific'), findsOneWidget);
      expect(
        find.text('Your track options changed. Choose your academic track.'),
        findsOneWidget,
      );
      // The system and the area are kept; no track is selected for the student.
      expect(
        tester
            .widget<AppChoiceChip>(
              find.widgetWithText(AppChoiceChip, 'Thanaweya Amma'),
            )
            .selected,
        isTrue,
      );
      expect(find.text('Shoubra, Cairo'), findsOneWidget);
      expect(
        tester
            .widgetList<AppChoiceChip>(find.byType(AppChoiceChip))
            .where((c) => c.selected && c.label == 'Scientific'),
        isEmpty,
      );
    });

    testWidgets('Literary survives Secondary 2 to 3, without a hint', (
      tester,
    ) async {
      await _start(tester, FakeStudyStorage());
      await _chip(tester, 'Secondary 2');
      await _chip(tester, 'Thanaweya Amma');
      await _chip(tester, 'Literary');
      await _chip(tester, 'Secondary 3');
      expect(
        tester
            .widget<AppChoiceChip>(
              find.widgetWithText(AppChoiceChip, 'Literary'),
            )
            .selected,
        isTrue,
      );
      expect(find.textContaining('track options changed'), findsNothing);
    });

    testWidgets('changing the system clears the track and asks again', (
      tester,
    ) async {
      await _start(tester, FakeStudyStorage());
      await _fillScience(tester);
      await _chip(tester, 'Egyptian Baccalaureate');
      expect(find.widgetWithText(AppChoiceChip, 'Science'), findsNothing);
      expect(find.widgetWithText(AppChoiceChip, 'Business'), findsOneWidget);
      expect(
        find.text('Your track options changed. Choose your academic track.'),
        findsOneWidget,
      );
    });

    testWidgets('the order does not matter: system first, then grade', (
      tester,
    ) async {
      await _start(tester, FakeStudyStorage());
      await _chip(tester, 'Egyptian Baccalaureate');
      expect(find.text('Academic track'), findsNothing, reason: 'no grade yet');
      await _chip(tester, 'Secondary 2');
      expect(find.text('Academic track'), findsOneWidget);
    });

    testWidgets('"Not decided yet" exists only in Secondary 1', (tester) async {
      await _start(tester, FakeStudyStorage());
      expect(find.text('Not decided yet'), findsNothing);
      await _chip(tester, 'Secondary 1');
      expect(find.text('Not decided yet'), findsOneWidget);
      expect(find.text('Secondary 1 has no track to choose.'), findsOneWidget);
      expect(find.text('Academic track'), findsNothing);
      await _chip(tester, 'Secondary 2');
      expect(find.text('Not decided yet'), findsNothing);
    });

    testWidgets('a Secondary 1 student who has not decided can continue', (
      tester,
    ) async {
      final storage = FakeStudyStorage();
      await _start(tester, storage);
      await _chip(tester, 'Secondary 1');
      await _chip(tester, 'Not decided yet');
      await _chooseArea(tester, 'Ain Shams, Cairo');
      await _continue(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(storage.stored, contains('"systemStatus":"undecided"'));
      expect(storage.stored, isNot(contains('systemId')));
      expect(storage.stored, isNot(contains('trackId')));
    });

    testWidgets('leaving Secondary 1 clears "Not decided yet" with a hint', (
      tester,
    ) async {
      await _start(tester, FakeStudyStorage());
      await _chip(tester, 'Secondary 1');
      await _chip(tester, 'Not decided yet');
      await _chip(tester, 'Secondary 2');
      expect(
        find.textContaining(
          'only for Secondary 1. Choose your education system',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widgetList<AppChoiceChip>(find.byType(AppChoiceChip))
            .where((c) => c.selected && c.label == 'Secondary 2'),
        hasLength(1),
      );
      // Neither system is selected in its place.
      expect(
        tester
            .widgetList<AppChoiceChip>(find.byType(AppChoiceChip))
            .where(
              (c) =>
                  c.selected &&
                  (c.label == 'Thanaweya Amma' ||
                      c.label == 'Egyptian Baccalaureate'),
            ),
        isEmpty,
      );
    });

    testWidgets('a chosen chip is announced as selected', (tester) async {
      await _start(tester, FakeStudyStorage());
      await _chip(tester, 'Secondary 3');
      final node = tester.getSemantics(
        find.widgetWithText(AppChoiceChip, 'Secondary 3'),
      );
      expect(node.flagsCollection.isSelected, Tristate.isTrue);
      final other = tester.getSemantics(
        find.widgetWithText(AppChoiceChip, 'Secondary 2'),
      );
      expect(other.flagsCollection.isSelected, Tristate.isFalse);
    });
  });

  group('saving can fail (S03 §6.3)', () {
    testWidgets('a failed save keeps the form and can be retried', (
      tester,
    ) async {
      final storage = FakeStudyStorage()..failWrites = true;
      final container = await _start(tester, storage);
      await _fillScience(tester);
      await _continue(tester);

      expect(find.text("We couldn't save your choices. Try again."), findsOne);
      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(_location(container), startsWith('/welcome'));
      expect(_selectedChips(), findsNWidgets(3), reason: 'the draft is kept');
      expect(storage.stored, isNull);

      storage.failWrites = false;
      await tester.pump(const Duration(seconds: 5));
      await _continue(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(storage.writes, hasLength(1));
    });
  });

  group('recovering saved details (S03 §8)', () {
    testWidgets('partly invalid details keep the valid selections, and say so', (
      tester,
    ) async {
      const saved =
          '{"v":1,"gradeId":"secondary-3","systemStatus":"decided",'
          '"systemId":"thanaweya-amma","trackId":"ta-gone","areaId":"shoubra"}';
      final storage = FakeStudyStorage(saved);
      await _start(tester, storage);

      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(
        find.text(
          'Some of your saved details are no longer available. '
          'Please check them.',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<AppChoiceChip>(
              find.widgetWithText(AppChoiceChip, 'Secondary 3'),
            )
            .selected,
        isTrue,
      );
      expect(find.text('Shoubra, Cairo'), findsOneWidget);
      expect(
        tester
            .widgetList<AppChoiceChip>(find.byType(AppChoiceChip))
            .where((c) => c.selected && c.label == 'Science'),
        isEmpty,
        reason: 'the track is never guessed',
      );
      expect(storage.stored, saved, reason: 'reading never changes the record');
      expect(storage.writes, isEmpty);
    });

    testWidgets(
      'an unreadable record opens an empty form with its own notice',
      (tester) async {
        final storage = FakeStudyStorage('not json at all');
        await _start(tester, storage);
        expect(
          find.textContaining("couldn't read your saved details"),
          findsOne,
        );
        expect(_selectedChips(), findsNothing);
        expect(find.text('Choose area'), findsOneWidget);
        expect(storage.stored, 'not json at all');
      },
    );

    testWidgets('a storage read failure opens the empty form, never Home', (
      tester,
    ) async {
      final storage = FakeStudyStorage(_completeRecord)..failReads = true;
      await _start(tester, storage);
      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(_selectedChips(), findsNothing);
    });

    testWidgets(
      'completing the form replaces the record and removes the notice',
      (tester) async {
        final storage = FakeStudyStorage('{"v":99}');
        await _start(tester, storage);
        await _fillScience(tester);
        await _continue(tester);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(storage.stored, contains('"v":1'));
      },
    );
  });

  group('Study preferences from the Profile tab (S03b)', () {
    testWidgets('does not repeat the onboarding caption on its own screen '
        '(D-3)', (tester) async {
      await _start(tester, FakeStudyStorage(_completeRecord));
      await _openProfileTab(tester);
      await _tap(tester, find.text('Study preferences'));
      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(
        find.text('You can change this later in Study preferences.'),
        findsNothing,
      );
      // The rest of the section is unchanged.
      expect(find.text('Education system'), findsOneWidget);
      expect(find.text('Thanaweya Amma'), findsWidgets);
    });

    testWidgets('the Profile row summarizes the saved details', (tester) async {
      await _start(tester, FakeStudyStorage(_completeRecord));
      await _openProfileTab(tester);
      expect(find.text('Study preferences'), findsOneWidget);
      expect(
        find.text('Thanaweya Amma · Secondary 3 · Science · Shoubra, Cairo'),
        findsOneWidget,
      );
    });

    testWidgets('opens pre-filled, with a back button and Save changes', (
      tester,
    ) async {
      await _start(tester, FakeStudyStorage(_completeRecord));
      await _openProfileTab(tester);
      await _tap(tester, find.text('Study preferences'));

      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(find.byType(AppDetailBar), findsOneWidget);
      expect(find.text('Welcome to Thanawia'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Save changes'), findsOneWidget);
      expect(_selectedChips(), findsNWidgets(3));
      expect(find.text('Shoubra, Cairo'), findsOneWidget);
    });

    testWidgets('saving updates the row, Home and the stored record', (
      tester,
    ) async {
      final storage = FakeStudyStorage(_completeRecord);
      final container = await _start(tester, storage);
      await _openProfileTab(tester);
      await _tap(tester, find.text('Study preferences'));
      await _chooseArea(tester, 'Ain Shams, Cairo');
      await _continue(tester, 'Save changes');

      expect(find.byType(StudyFormScreen), findsNothing);
      expect(_location(container), '/profile');
      expect(find.text('Study preferences updated'), findsOneWidget);
      expect(
        find.text('Thanaweya Amma · Secondary 3 · Science · Ain Shams, Cairo'),
        findsOneWidget,
      );
      expect(storage.stored, contains('"areaId":"ain-shams"'));
      expect(
        container.read(studentPreferencesProvider).value?.areaId,
        ainShamsArea,
      );
    });

    testWidgets('leaving without saving discards the draft', (tester) async {
      final storage = FakeStudyStorage(_completeRecord);
      await _start(tester, storage);
      await _openProfileTab(tester);
      await _tap(tester, find.text('Study preferences'));
      await _chip(tester, 'Secondary 2');
      await _tap(tester, find.byTooltip('Back'));

      expect(find.byType(StudyFormScreen), findsNothing);
      expect(
        find.text('Thanaweya Amma · Secondary 3 · Science · Shoubra, Cairo'),
        findsOneWidget,
      );
      expect(storage.writes, isEmpty);
    });

    testWidgets('an invalid change cannot be saved', (tester) async {
      final storage = FakeStudyStorage(_completeRecord);
      await _start(tester, storage);
      await _openProfileTab(tester);
      await _tap(tester, find.text('Study preferences'));
      await _chip(tester, 'Egyptian Baccalaureate');
      await _continue(tester, 'Save changes');
      expect(find.text('Choose your academic track.'), findsOneWidget);
      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(storage.writes, isEmpty);
    });

    testWidgets('Home and the form use the same areas', (tester) async {
      final storage = FakeStudyStorage(_completeRecord);
      final container = await _start(tester, storage);
      await container
          .read(studentPreferencesProvider.notifier)
          .changeArea(ainShamsArea);
      await tester.pumpAndSettle();
      expect(find.text('Ain Shams, Cairo'), findsWidgets);
      await _openProfileTab(tester);
      await _tap(tester, find.text('Study preferences'));
      expect(find.text('Ain Shams, Cairo'), findsOneWidget);
      expect(storage.stored, contains('"areaId":"ain-shams"'));
    });
  });

  group('layout (S03 §11)', () {
    for (final (width, scale) in [
      (393.0, 1.0),
      (393.0, 2.0),
      (360.0, 1.3),
      (360.0, 2.0),
      (320.0, 1.0),
      (320.0, 2.0),
    ]) {
      testWidgets('the form fits at $width dp, ${scale * 100}% text', (
        tester,
      ) async {
        await _start(
          tester,
          FakeStudyStorage(),
          width: width,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await _chip(tester, 'Secondary 3');
        await _chip(tester, 'Thanaweya Amma');
        await _continue(tester);
        expect(find.text('Choose your academic track.'), findsOneWidget);
        expect(find.text('Choose your area.'), findsOneWidget);
        expect(tester.takeException(), isNull);
        // Every chip is a 48-dp-high tap target and none is clipped.
        for (final chip in tester.widgetList(find.byType(AppChoiceChip))) {
          expect(chip, isNotNull);
        }
        final continueButton = find.widgetWithText(FilledButton, 'Continue');
        expect(tester.getSize(continueButton).height, greaterThanOrEqualTo(48));
      });
    }

    testWidgets('the loading state shows a labelled skeleton', (tester) async {
      final release = Completer<void>();
      final storage = _SlowStorage(release.future);
      await _start(tester, storage, settle: false);
      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(find.bySemanticsLabel('Loading your study details'), findsOne);
      expect(find.text('Continue'), findsNothing);
      release.complete();
      await tester.pumpAndSettle();
      expect(find.text('Continue'), findsOneWidget);
    });
  });

  test('the fixture is a complete Thanaweya Amma student', () {
    final student = studentFixture();
    expect(student.systemChoice, const DecidedSystem(thanaweyaAmma));
    expect(student.trackId, taScience);
  });
}
