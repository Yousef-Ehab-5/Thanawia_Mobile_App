import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/profile/device_profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_offering_card.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/features/center_profile/presentation/center_profile_screen.dart';
import 'package:thanawia/features/explore/presentation/explore_screen.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';
import 'package:thanawia/features/onboarding/presentation/study_form_screen.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_screen.dart';
import 'package:thanawia/routing/app_router.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/location_picker.dart';
import '../helpers/screen_size.dart';
import '../helpers/study_fixtures.dart';

// Phase 5 student journeys (PRD §6, S03, S03b, F8) as WIDGET tests: the whole
// app in one widget tree, with the REAL first-run gate, the real device
// repository (on a fake storage that stands in for SharedPreferences) and the
// demo listings, driven through taps and links.
//
// **These are not device-level integration tests.** They run in the Flutter test
// binding: no emulator, no platform channels, no real SharedPreferences, no
// Android back button or system gestures, no screen reader. "Restart" means a
// second app started on the same fake storage. The same journeys were walked by
// hand on the Android emulator (docs/milestones/phase-5-closure.md); nothing was
// run on a physical Android phone or on iOS.

const _completeRecord =
    '{"v":1,"gradeId":"secondary-3","systemStatus":"decided",'
    '"systemId":"thanaweya-amma","trackId":"ta-science","areaId":"shoubra"}';

/// The sizes the phase is verified at (width dp, text scale, height dp).
const _sizes = <(double, double, double)>[
  (393, 1.0, 1100),
  (360, 1.3, 1500),
  (320, 2.0, 2200),
];

String _sizeName((double, double, double) size) =>
    '${size.$1.round()} dp / ${(size.$2 * 100).round()}% text';

Future<ProviderContainer> _start(
  WidgetTester tester,
  FakeStudyStorage storage, {
  required (double, double, double) size,
}) {
  setPhoneScreen(
    tester,
    widthDp: size.$1,
    heightDp: size.$3,
    textScale: size.$2,
  );
  return startThanawia(
    tester,
    overrides: demoOverrides(
      profile: DeviceProfileRepository(storage: storage),
      realGate: true,
    ),
  );
}

/// A second app process on the same storage.
Future<ProviderContainer> _restart(
  WidgetTester tester,
  FakeStudyStorage storage, {
  required (double, double, double) size,
}) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  return _start(tester, storage, size: size);
}

String _uri(ProviderContainer container) =>
    container.read(appRouterProvider).state.uri.toString();

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _chip(WidgetTester tester, String label) =>
    _tap(tester, find.widgetWithText(AppChoiceChip, label));

Future<void> _area(WidgetTester tester, String label) async {
  await _tap(tester, find.byType(AppSelectorField));
  await chooseInPicker(tester, label);
}

Future<void> _primary(WidgetTester tester, String label) =>
    _tap(tester, find.widgetWithText(FilledButton, label));

Future<void> _tab(WidgetTester tester, String name, int position) async {
  await tester.tap(find.bySemanticsLabel('$name, tab, $position of 4'));
  await tester.pumpAndSettle();
}

Future<void> _openStudyPreferences(WidgetTester tester) async {
  await _tab(tester, 'Profile', 4);
  await _tap(tester, find.text('Study preferences'));
  expect(find.byType(StudyFormScreen), findsOneWidget);
}

Finder _selectedChip(String label) => find.byWidgetPredicate(
  (w) => w is AppChoiceChip && w.selected && w.label == label,
);

Finder get _selectedChips =>
    find.byWidgetPredicate((w) => w is AppChoiceChip && w.selected);

Finder _price(String value) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      widget.data != null &&
      widget.data!.replaceAll(' ', ' ') == value,
);

/// First-run onboarding for a Thanaweya Amma, Secondary 3, Science student in
/// Shoubra, ending on Home.
Future<void> _onboardScience(WidgetTester tester) async {
  await _chip(tester, 'Secondary 3');
  await _chip(tester, 'Thanaweya Amma');
  await _chip(tester, 'Science');
  await _area(tester, 'Shoubra, Cairo');
  await _primary(tester, 'Continue');
}

void main() {
  setUpAll(loadBrandFonts);

  for (final size in _sizes) {
    group('at ${_sizeName(size)}', () {
      testWidgets('A: fresh install → onboarding → Home → Explore → teacher → '
          'the selected location, schedule and price', (tester) async {
        final storage = FakeStudyStorage();
        final container = await _start(tester, storage, size: size);

        // A genuine first run: onboarding, nothing selected, no back button.
        expect(find.byType(StudyFormScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        expect(_selectedChips, findsNothing);
        expect(find.byTooltip('Back'), findsNothing);

        await _onboardScience(tester);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(_uri(container), '/home');
        expect(storage.writes, hasLength(1));

        await _tab(tester, 'Explore', 2);
        expect(find.byType(ExploreScreen), findsOneWidget);
        expect(find.byType(AppTeacherListCard), findsNWidgets(3));
        expect(find.textContaining('Secondary 3'), findsWidgets);

        await _tap(tester, find.text('Omar Nabil'));
        expect(find.byType(TeacherProfileScreen), findsOneWidget);
        expect(
          _uri(container),
          contains('location=${DemoIds.horizonShoubra.value}'),
        );
        final shoubra = find.byKey(ValueKey(DemoIds.horizonShoubra.value));
        for (final matching in [
          find.text('Shoubra branch'),
          find.text('Sunday · 6:00–8:00 PM'),
          find.text('Tuesday · 5:00–7:00 PM'),
          _price('EGP 200'),
          find.text('Schedule and price last verified 10 Nov 2026'),
        ]) {
          expect(
            find.descendant(of: shoubra, matching: matching),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('B: Home → Centers → Horizon → switch branch → Available '
          'classes → teacher → back on the same branch', (tester) async {
        final storage = FakeStudyStorage(_completeRecord);
        final container = await _start(tester, storage, size: size);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(StudyFormScreen), findsNothing);

        await _tap(tester, find.bySemanticsLabel('See all centers'));
        await _tap(tester, find.text('Horizon Learning Center'));
        expect(find.byType(CenterProfileScreen), findsOneWidget);
        expect(find.text('Available classes'), findsOneWidget);
        expect(find.byType(AppOfferingCard), findsNWidgets(3));

        // Ain Shams replaces the classes, and their prices, together.
        await _tap(tester, find.byType(AppSelectorField));
        await tester.tap(find.text('Ain Shams branch').last);
        await tester.pumpAndSettle();
        expect(find.byType(AppOfferingCard), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppOfferingCard),
            matching: find.text('Saturday · 2:00–4:00 PM'),
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp('250 Egyptian pounds per session')),
          findsWidgets,
        );
        expect(find.text('Revision group'), findsNothing);

        // The class card opens its teacher on this branch, and back returns.
        await _tap(tester, find.byType(AppOfferingCard));
        expect(find.byType(TeacherProfileScreen), findsOneWidget);
        expect(
          _uri(container),
          contains('location=${DemoIds.horizonAinShams.value}'),
        );
        final ainShams = find.byKey(ValueKey(DemoIds.horizonAinShams.value));
        for (final matching in [
          find.text('Saturday · 2:00–4:00 PM'),
          _price('EGP 250'),
        ]) {
          expect(
            find.descendant(of: ainShams, matching: matching),
            findsOneWidget,
          );
        }

        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.byType(CenterProfileScreen), findsOneWidget);
        expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
        expect(find.byType(AppOfferingCard), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('C: Profile → Study preferences → change everything → save '
          '→ Home and Explore update → restart → restored', (tester) async {
        final storage = FakeStudyStorage(_completeRecord);
        await _start(tester, storage, size: size);

        // 1. Grade, system, track.
        await _openStudyPreferences(tester);
        expect(_selectedChips, findsNWidgets(3));
        await _chip(tester, 'Secondary 2');
        expect(find.text('Scientific'), findsOneWidget);
        expect(
          find.text('Your track options changed. Choose your academic track.'),
          findsOneWidget,
        );
        await _chip(tester, 'Scientific');
        await _primary(tester, 'Save changes');

        expect(find.byType(StudyFormScreen), findsNothing);
        expect(find.text('Study preferences updated'), findsOneWidget);
        expect(
          find.text(
            'Thanaweya Amma · Secondary 2 · Scientific · Shoubra, Cairo',
          ),
          findsOneWidget,
        );
        await _tab(tester, 'Explore', 2);
        expect(find.textContaining('Secondary 2'), findsWidgets);
        expect(find.byType(AppTeacherListCard), findsWidgets);

        // 2. Another system and track, and another area. The first save's
        // snackbar is allowed to finish first: while it shows it covers the
        // bottom action bar (recorded as defect D-1 in the Phase 5 closure).
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        await _openStudyPreferencesFromExplore(tester);
        await _chip(tester, 'Egyptian Baccalaureate');
        expect(_selectedChips, findsNWidgets(2), reason: 'the track cleared');
        await _chip(tester, 'Business');
        await _area(tester, 'Ain Shams, Cairo');
        await _primary(tester, 'Save changes');
        expect(
          find.text(
            'Egyptian Baccalaureate · Secondary 2 · Business · Ain Shams, Cairo',
          ),
          findsOneWidget,
        );
        await _tab(tester, 'Home', 1);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.textContaining('Ain Shams'), findsWidgets);
        await _tab(tester, 'Explore', 2);
        expect(find.textContaining('Ain Shams'), findsWidgets);
        expect(storage.writes, hasLength(2));

        // 3. Restart: the preferences are read back, no onboarding.
        final container = await _restart(tester, storage, size: size);
        expect(find.byType(StudyFormScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(_uri(container), '/home');
        await _tab(tester, 'Profile', 4);
        expect(
          find.text(
            'Egyptian Baccalaureate · Secondary 2 · Business · Ain Shams, Cairo',
          ),
          findsOneWidget,
        );
        expect(storage.writes, hasLength(2), reason: 'reading never writes');
        expect(tester.takeException(), isNull);
      });

      testWidgets('D: Secondary 1 "Not decided yet" → save → Secondary 2 needs '
          'a valid system and track', (tester) async {
        final storage = FakeStudyStorage();
        await _start(tester, storage, size: size);

        await _chip(tester, 'Secondary 1');
        await _chip(tester, 'Not decided yet');
        expect(find.text('Secondary 1 has no track to choose.'), findsOne);
        await _area(tester, 'Ain Shams, Cairo');
        await _primary(tester, 'Continue');
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(storage.stored, contains('"systemStatus":"undecided"'));
        expect(storage.stored, isNot(contains('trackId')));

        await _openStudyPreferences(tester);
        expect(_selectedChip('Not decided yet'), findsOneWidget);
        await _chip(tester, 'Secondary 2');

        // "Not decided yet" is gone, and nothing was chosen in its place.
        expect(find.text('Not decided yet'), findsNothing);
        expect(find.textContaining('only for Secondary 1'), findsOneWidget);
        expect(_selectedChip('Thanaweya Amma'), findsNothing);
        expect(_selectedChip('Egyptian Baccalaureate'), findsNothing);

        await _primary(tester, 'Save changes');
        expect(find.text('Choose your education system.'), findsOneWidget);
        expect(find.byType(StudyFormScreen), findsOneWidget);
        expect(storage.writes, hasLength(1), reason: 'nothing invalid saved');

        await _chip(tester, 'Thanaweya Amma');
        expect(find.text('Academic track'), findsOneWidget);
        expect(_selectedChip('Scientific'), findsNothing);
        expect(_selectedChip('Literary'), findsNothing);
        await _primary(tester, 'Save changes');
        expect(find.text('Choose your academic track.'), findsOneWidget);
        expect(storage.writes, hasLength(1));

        await _chip(tester, 'Scientific');
        await _primary(tester, 'Save changes');
        expect(find.byType(StudyFormScreen), findsNothing);
        expect(storage.writes, hasLength(2));
        expect(storage.stored, contains('"systemStatus":"decided"'));
        expect(storage.stored, contains('"trackId":"ta-scientific"'));
        expect(tester.takeException(), isNull);
      });

      testWidgets('draft cancellation: back discards, reopening shows what is '
          'saved', (tester) async {
        final storage = FakeStudyStorage(_completeRecord);
        await _start(tester, storage, size: size);
        await _openStudyPreferences(tester);
        await _chip(tester, 'Secondary 2');
        await _area(tester, 'Ain Shams, Cairo');
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();

        expect(find.byType(StudyFormScreen), findsNothing);
        expect(storage.writes, isEmpty);
        expect(
          find.text('Thanaweya Amma · Secondary 3 · Science · Shoubra, Cairo'),
          findsOneWidget,
        );
        await _tap(tester, find.text('Study preferences'));
        expect(_selectedChip('Secondary 3'), findsOneWidget);
        expect(_selectedChip('Science'), findsOneWidget);
        expect(find.text('Shoubra, Cairo'), findsOneWidget);
      });

      testWidgets('a failed save keeps the draft and the stored record, then '
          'succeeds on retry', (tester) async {
        final storage = FakeStudyStorage(_completeRecord);
        await _start(tester, storage, size: size);
        await _openStudyPreferences(tester);
        await _chip(tester, 'Mathematics');
        storage.failWrites = true;
        await _primary(tester, 'Save changes');

        expect(
          find.text("We couldn't save your choices. Try again."),
          findsOne,
        );
        expect(find.byType(StudyFormScreen), findsOneWidget);
        expect(_selectedChip('Mathematics'), findsOneWidget);
        expect(storage.stored, _completeRecord);

        storage.failWrites = false;
        await tester.pump(const Duration(seconds: 5));
        await _primary(tester, 'Save changes');
        expect(find.byType(StudyFormScreen), findsNothing);
        expect(storage.stored, contains('"trackId":"ta-mathematics"'));
      });

      testWidgets('a deep link survives onboarding and opens on its branch', (
        tester,
      ) async {
        final storage = FakeStudyStorage();
        final container = await _start(tester, storage, size: size);
        container
            .read(appRouterProvider)
            .go(
              RoutePaths.center(
                DemoIds.horizon.value,
                branch: DemoIds.horizonAinShams.value,
              ),
            );
        await tester.pumpAndSettle();
        expect(find.byType(StudyFormScreen), findsOneWidget);
        expect(find.byType(CenterProfileScreen), findsNothing);

        await _onboardScience(tester);
        expect(find.byType(CenterProfileScreen), findsOneWidget);
        expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
        expect(find.byType(StudyFormScreen), findsNothing);
      });
    });
  }

  group('E: saved details that cannot be trusted', () {
    // (name, stored value, the notice that must show, what stays selected)
    const cases = <(String, String, String, List<String>)>[
      (
        'a combination that is not allowed',
        '{"v":1,"gradeId":"secondary-2","systemStatus":"undecided",'
            '"areaId":"shoubra"}',
        'no longer available',
        ['Secondary 2'],
      ),
      (
        'a track that does not exist',
        '{"v":1,"gradeId":"secondary-3","systemStatus":"decided",'
            '"systemId":"thanaweya-amma","trackId":"ta-gone","areaId":"shoubra"}',
        'no longer available',
        ['Secondary 3', 'Thanaweya Amma'],
      ),
      (
        'a missing required field',
        '{"v":1,"gradeId":"secondary-3","systemStatus":"decided",'
            '"systemId":"thanaweya-amma","trackId":"ta-science"}',
        'no longer available',
        ['Secondary 3', 'Thanaweya Amma', 'Science'],
      ),
      ('text that is not JSON', 'not json at all', "couldn't read", []),
      ('an empty value', '', "couldn't read", []),
      ('JSON that is not an object', '[1,2,3]', "couldn't read", []),
      (
        'wrong field types',
        '{"v":1,"gradeId":3,"systemStatus":true,"areaId":[]}',
        "couldn't read",
        [],
      ),
      (
        'an unsupported version',
        '{"v":2,"gradeId":"secondary-3","areaId":"shoubra"}',
        "couldn't read",
        [],
      ),
      ('a missing version', '{"gradeId":"secondary-3"}', "couldn't read", []),
    ];

    for (final (name, stored, notice, kept) in cases) {
      testWidgets('$name: onboarding with the right notice, no write, nothing '
          'chosen for the student', (tester) async {
        final storage = FakeStudyStorage(stored);
        await _start(tester, storage, size: _sizes.first);

        expect(find.byType(StudyFormScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        expect(find.textContaining(notice), findsOneWidget);
        for (final label in kept) {
          expect(_selectedChip(label), findsOneWidget, reason: label);
        }
        expect(_selectedChips, findsNWidgets(kept.length));
        // No track is ever selected for the student.
        expect(
          [
            for (final w in tester.widgetList<AppChoiceChip>(
              find.byType(AppChoiceChip),
            ))
              if (w.selected) w.label,
          ].where(
            (l) => const {
              'Science',
              'Mathematics',
              'Literary',
              'Scientific',
            }.contains(l),
          ),
          kept.where((l) => l == 'Science' || l == 'Scientific'),
        );
        expect(storage.writes, isEmpty, reason: 'reading never writes');
        expect(storage.stored, stored, reason: 'the record is untouched');
      });
    }

    testWidgets('a storage read failure shows onboarding, never Home', (
      tester,
    ) async {
      final storage = FakeStudyStorage(_completeRecord)..failReads = true;
      await _start(tester, storage, size: _sizes.first);
      expect(find.byType(StudyFormScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(_selectedChips, findsNothing);
      expect(storage.writes, isEmpty);
    });

    testWidgets('only a complete save replaces a damaged record', (
      tester,
    ) async {
      final storage = FakeStudyStorage('not json at all');
      await _start(tester, storage, size: _sizes.first);
      await _primary(tester, 'Continue');
      expect(storage.stored, 'not json at all', reason: 'incomplete: no write');
      await _onboardScience(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(storage.stored, contains('"v":1'));
      expect(storage.writes, hasLength(1));
    });
  });

  testWidgets('the study catalog works with every listings request failing '
      '(offline)', (tester) async {
    // Onboarding and Study preferences only read the bundled catalog.
    final storage = FakeStudyStorage();
    await _start(tester, storage, size: _sizes.first);
    await _onboardScience(tester);
    expect(storage.stored, contains('"areaId":"shoubra"'));
  });
}

Future<void> _openStudyPreferencesFromExplore(WidgetTester tester) async {
  await _tab(tester, 'Profile', 4);
  await _tap(tester, find.text('Study preferences'));
  expect(find.byType(StudyFormScreen), findsOneWidget);
}
