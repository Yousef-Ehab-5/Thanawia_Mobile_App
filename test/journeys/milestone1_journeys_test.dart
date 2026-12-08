import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/features/center_profile/presentation/center_profile_screen.dart';
import 'package:thanawia/features/explore/presentation/explore_screen.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_screen.dart';
import 'package:thanawia/routing/app_router.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/location_picker.dart';
import '../helpers/screen_size.dart';

// Milestone 1 journeys (PRD §6, journeys A and B) as WIDGET tests: the whole
// app, in one widget tree, on the demo data, driven through taps and links. They
// cross Home, Explore, the Teacher profile and the Center profile, and check
// that the branch the student is looking at stays the same one everywhere
// (FR-1) and that a branch or location that cannot be shown is never replaced
// by another (C-5).
//
// These are not device-level end-to-end tests. They run in the Flutter test
// binding with no emulator, platform channels or real navigation gestures (the
// Android back button and system gestures are not exercised). The emulator
// smoke checks are recorded separately in docs/milestones/.

const _student = StudentPreferences(
  areaId: DemoIds.shoubra,
  gradeId: DemoIds.secondary3,
);

/// The sizes the milestone is verified at (width dp, text scale, height dp).
/// The height is generous so that lazily built lists have their content built.
const _sizes = <(double, double, double)>[
  (393, 1.0, 1100),
  (360, 1.3, 1500),
  (320, 2.0, 2200),
];

String _sizeName((double, double, double) size) =>
    '${size.$1.round()} dp / ${(size.$2 * 100).round()}% text';

Future<ProviderContainer> _start(
  WidgetTester tester, {
  required (double, double, double) size,
  StudentPreferences preferences = _student,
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
      profile: DemoProfileRepository(initial: preferences),
    ),
  );
}

String _uri(ProviderContainer container) =>
    container.read(appRouterProvider).state.uri.toString();

Finder get _selector => find.byType(AppSelectorField);
Finder get _bar => find.byType(AppActionBar);
Finder get _back => find.byTooltip('Back');
Finder get _teacherCards => find.byType(AppTeacherListCard);
Finder get _centerCards => find.byType(AppCenterListCard);
Finder get _teacherRows => find.byType(AppTeacherRowCard);
Finder get _slotTiles => find.byType(AppScheduleTile);

/// Inside the Teachers rows / Weekly schedule tiles only: "Available classes"
/// repeats the teacher names and slots (F8 §5).
Finder _inTeacherRows(Finder matching) =>
    find.descendant(of: _teacherRows, matching: matching);
Finder _inSlotTiles(Finder matching) =>
    find.descendant(of: _slotTiles, matching: matching);

/// The text of a price part, whether glued with non-breaking spaces or not.
Finder _price(String value) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      widget.data != null &&
      widget.data!.replaceAll(' ', ' ') == value,
);

/// One venue of a teacher profile: a branch ID or `online`.
Finder _venue(String id) => find.byKey(ValueKey(id));
Finder _inVenue(String id, Finder matching) =>
    find.descendant(of: _venue(id), matching: matching);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _goBack(WidgetTester tester) async {
  await tester.tap(_back);
  await tester.pumpAndSettle();
}

/// Opens the selector and picks an option (the last match is the sheet's).
Future<void> _chooseFromSheet(WidgetTester tester, String option) async {
  await _tap(tester, _selector);
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> _openLink(
  WidgetTester tester,
  ProviderContainer container,
  String path, {
  bool push = true,
}) async {
  final router = container.read(appRouterProvider);
  if (push) {
    unawaited(router.push(path));
  } else {
    router.go(path);
  }
  await tester.pumpAndSettle();
}

/// Nothing about a specific branch or location is on screen.
void _expectNoBranchData() {
  expect(find.textContaining('PM'), findsNothing);
  expect(find.textContaining('EGP'), findsNothing);
  expect(find.textContaining('Demo address'), findsNothing);
  expect(find.textContaining('last verified'), findsNothing);
  expect(_bar, findsNothing, reason: 'no actions before a choice');
  expect(find.text('Shoubra branch'), findsNothing);
  expect(find.text('Ain Shams branch'), findsNothing);
  expect(_teacherRows, findsNothing);
  expect(_slotTiles, findsNothing);
}

void main() {
  setUpAll(loadBrandFonts);

  for (final size in _sizes) {
    group('at ${_sizeName(size)}', () {
      testWidgets(
        'A1: Home → Physics → Omar → his Shoubra schedule and price',
        (tester) async {
          final container = await _start(tester, size: size);
          expect(find.byType(HomeScreen), findsOneWidget);

          await _tap(tester, find.widgetWithText(InkWell, 'Physics'));
          expect(find.byType(ExploreScreen), findsOneWidget);
          expect(_teacherCards, findsOneWidget);

          await _tap(tester, find.text('Omar Nabil'));
          expect(find.byType(TeacherProfileScreen), findsOneWidget);
          expect(
            _uri(container),
            contains('location=${DemoIds.horizonShoubra.value}'),
          );
          final shoubra = DemoIds.horizonShoubra.value;
          for (final text in [
            'Shoubra branch',
            'Demo address · Shoubra, Cairo',
            'Sunday · 6:00–8:00 PM',
            'Tuesday · 5:00–7:00 PM',
            'Schedule and price last verified 10 Nov 2026',
          ]) {
            expect(_inVenue(shoubra, find.text(text)), findsOneWidget);
          }
          expect(_inVenue(shoubra, _price('EGP 200')), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('A2: Home → Math → filter to Ain Shams → Ahmed → that '
          'branch\'s schedule and price, then each other location', (
        tester,
      ) async {
        final container = await _start(tester, size: size);
        await _tap(tester, find.widgetWithText(InkWell, 'Math'));
        expect(find.text('Ahmed Hossam'), findsOneWidget);

        // Filter: the area becomes Ain Shams (the student's own is Shoubra).
        await _tap(tester, find.byType(AppFilterButton));
        await _tap(tester, find.byType(AppSelectorField));
        await chooseInPicker(tester, 'Ain Shams, Cairo');
        await _tap(tester, find.textContaining('Show '));
        expect(_teacherCards, findsOneWidget);
        expect(find.text('Ahmed Hossam'), findsOneWidget);

        // The card opens the branch it was listed on, listed first.
        await _tap(tester, find.text('Ahmed Hossam'));
        expect(find.byType(TeacherProfileScreen), findsOneWidget);
        final ainShams = DemoIds.horizonAinShams.value;
        final shoubra = DemoIds.horizonShoubra.value;
        expect(_uri(container), contains('location=$ainShams'));
        expect(
          tester.getTopLeft(_venue(ainShams)).dy,
          lessThan(tester.getTopLeft(_venue(shoubra)).dy),
        );

        // Every venue is listed, and each keeps only its own data.
        for (final (id, own, other) in [
          (ainShams, 'Saturday · 2:00–4:00 PM', 'Tuesday · 4:00–6:00 PM'),
          (shoubra, 'Tuesday · 4:00–6:00 PM', 'Saturday · 2:00–4:00 PM'),
        ]) {
          expect(_inVenue(id, find.text(own)), findsOneWidget);
          expect(_inVenue(id, find.text(other)), findsNothing);
          expect(_inVenue(id, _price('EGP 250')), findsOneWidget);
        }
        expect(
          _inVenue(ainShams, find.text('Demo address · Ain Shams, Cairo')),
          findsOneWidget,
        );
        expect(
          _inVenue(shoubra, find.text('Demo address · Shoubra, Cairo')),
          findsOneWidget,
        );
        expect(
          _inVenue('online', find.text('Saturday · 8:00–9:30 PM')),
          findsOneWidget,
        );
        expect(_inVenue('online', _price('EGP 900')), findsOneWidget);
        expect(_inVenue('online', _price('/ month')), findsOneWidget);
        expect(
          _inVenue('online', find.textContaining('Demo address')),
          findsNothing,
        );

        // The Online filter leaves nothing from a branch on screen.
        await _tap(tester, find.widgetWithText(ChoiceChip, 'Online'));
        expect(_venue(ainShams), findsNothing);
        expect(_venue(shoubra), findsNothing);
        expect(find.textContaining('Demo address'), findsNothing);
        expect(find.text('Saturday · 8:00–9:30 PM'), findsOneWidget);

        // Back to Explore: the filter is still applied.
        await _goBack(tester);
        expect(find.byType(ExploreScreen), findsOneWidget);
        expect(_teacherCards, findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('B1: Home → Explore (Centers) → Horizon → a branch → its '
          'teachers → a teacher on the same branch', (tester) async {
        final container = await _start(tester, size: size);
        await _tap(tester, find.bySemanticsLabel('See all centers'));
        expect(_centerCards, findsOneWidget);

        await _tap(tester, find.text('Horizon Learning Center'));
        expect(find.byType(CenterProfileScreen), findsOneWidget);
        expect(
          _uri(container),
          '/centers/${DemoIds.horizon.value}'
          '?branch=${DemoIds.horizonShoubra.value}',
        );
        // The Shoubra branch: three teachers, five slots.
        expect(find.text('Demo address · Shoubra, Cairo'), findsOneWidget);
        expect(_inTeacherRows(find.text('Omar Nabil')), findsOneWidget);
        expect(_inTeacherRows(find.text('Mariam Adel')), findsOneWidget);
        expect(
          _inSlotTiles(find.text('Sunday · 6:00–8:00 PM')),
          findsOneWidget,
        );

        // Ain Shams: only Ahmed, one slot, and nothing left from Shoubra.
        await _chooseFromSheet(tester, 'Ain Shams branch');
        expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
        expect(_teacherRows, findsOneWidget);
        expect(_inTeacherRows(find.text('Ahmed Hossam')), findsOneWidget);
        expect(_slotTiles, findsOneWidget);
        expect(
          _inSlotTiles(find.text('Saturday · 2:00–4:00 PM')),
          findsOneWidget,
        );
        expect(_inTeacherRows(find.text('Omar Nabil')), findsNothing);
        expect(_inSlotTiles(find.text('Sunday · 6:00–8:00 PM')), findsNothing);

        // Ahmed's profile opens on that same branch.
        await _tap(tester, _inTeacherRows(find.text('Ahmed Hossam')));
        expect(find.byType(TeacherProfileScreen), findsOneWidget);
        expect(
          _uri(container),
          contains('location=${DemoIds.horizonAinShams.value}'),
        );
        final ainShams = DemoIds.horizonAinShams.value;
        for (final text in [
          'Ain Shams branch',
          'Demo address · Ain Shams, Cairo',
          'Saturday · 2:00–4:00 PM',
        ]) {
          expect(_inVenue(ainShams, find.text(text)), findsOneWidget);
        }
        expect(_inVenue(ainShams, _price('EGP 250')), findsOneWidget);

        // Back to the center: still the same branch.
        await _goBack(tester);
        expect(find.byType(CenterProfileScreen), findsOneWidget);
        expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
        expect(_inTeacherRows(find.text('Ahmed Hossam')), findsOneWidget);
        expect(_inTeacherRows(find.text('Omar Nabil')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('B2: from a teacher\'s location card to the center on the '
          'same branch, and back', (tester) async {
        final container = await _start(tester, size: size);
        await _openLink(
          tester,
          container,
          RoutePaths.teacher(
            DemoIds.ahmed.value,
            location: DemoIds.horizonAinShams.value,
          ),
        );
        await _tap(tester, find.text('Horizon Learning Center'));
        expect(find.byType(CenterProfileScreen), findsOneWidget);
        expect(
          _uri(container),
          '/centers/${DemoIds.horizon.value}'
          '?branch=${DemoIds.horizonAinShams.value}',
        );
        expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
        expect(_inTeacherRows(find.text('Omar Nabil')), findsNothing);

        await _goBack(tester);
        expect(find.byType(TeacherProfileScreen), findsOneWidget);
        expect(find.text('Saturday · 2:00–4:00 PM'), findsOneWidget);
      });

      testWidgets('the student\'s own area decides the branch a center '
          'opens on', (tester) async {
        await _start(
          tester,
          size: size,
          preferences: const StudentPreferences(
            areaId: DemoIds.ainShams,
            gradeId: DemoIds.secondary3,
          ),
        );
        await _tap(tester, find.bySemanticsLabel('See all centers'));
        await _tap(tester, find.text('Horizon Learning Center'));
        expect(find.byType(CenterProfileScreen), findsOneWidget);
        expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
        expect(_inTeacherRows(find.text('Ahmed Hossam')), findsOneWidget);
        expect(_inTeacherRows(find.text('Omar Nabil')), findsNothing);
      });

      testWidgets('a location or branch that cannot be shown is never '
          'replaced by another', (tester) async {
        final container = await _start(tester, size: size);

        // A teacher at a branch where they do not teach (Omar is only at the
        // Shoubra branch and Online): the branch exists, but not for him.
        await _openLink(
          tester,
          container,
          RoutePaths.teacher(
            DemoIds.omar.value,
            location: DemoIds.horizonAinShams.value,
          ),
        );
        expect(
          find.textContaining('That location is no longer listed'),
          findsOneWidget,
        );
        // He is not shown at that branch: only where he really teaches.
        expect(_venue(DemoIds.horizonAinShams.value), findsNothing);
        expect(find.text('Demo address · Ain Shams, Cairo'), findsNothing);
        expect(_venue(DemoIds.horizonShoubra.value), findsOneWidget);
        expect(find.text('Omar Nabil'), findsOneWidget);
        await _goBack(tester);

        // An unknown location: the notice, then the current classes.
        await _openLink(
          tester,
          container,
          RoutePaths.teacher(DemoIds.ahmed.value, location: 'removed-branch'),
        );
        expect(
          find.textContaining('That location is no longer listed'),
          findsOneWidget,
        );
        expect(_venue('removed-branch'), findsNothing);
        expect(
          _inVenue(
            DemoIds.horizonAinShams.value,
            find.text('Saturday · 2:00–4:00 PM'),
          ),
          findsOneWidget,
        );
        await _goBack(tester);

        // An unknown branch on a center, then a choice.
        await _openLink(
          tester,
          container,
          RoutePaths.center(DemoIds.horizon.value, branch: 'removed-branch'),
        );
        expect(find.byType(CenterProfileScreen), findsOneWidget);
        expect(find.textContaining('no longer available'), findsOneWidget);
        expect(find.text('Horizon Learning Center'), findsOneWidget);
        _expectNoBranchData();
        await _chooseFromSheet(tester, 'Ain Shams branch');
        expect(find.textContaining('no longer available'), findsNothing);
        expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
        expect(_teacherRows, findsOneWidget);
        expect(_inTeacherRows(find.text('Ahmed Hossam')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  group('deep links and back navigation', () {
    const size = (393.0, 1.0, 1100.0);

    testWidgets('a teacher link into the app: the branch it names, and back '
        'goes Home', (tester) async {
      final container = await _start(tester, size: size);
      await _openLink(
        tester,
        container,
        RoutePaths.teacher(
          DemoIds.ahmed.value,
          location: DemoIds.horizonAinShams.value,
        ),
        push: false,
      );
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
      expect(find.text('Saturday · 2:00–4:00 PM'), findsOneWidget);
      expect(find.text('Ain Shams branch'), findsOneWidget);
      // Nothing is behind it: back falls back to Home.
      await _goBack(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_uri(container), RoutePaths.homePath);
    });

    testWidgets('a center link into the app: the branch it names, and back '
        'goes Home', (tester) async {
      final container = await _start(tester, size: size);
      await _openLink(
        tester,
        container,
        RoutePaths.center(
          DemoIds.horizon.value,
          branch: DemoIds.horizonAinShams.value,
        ),
        push: false,
      );
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
      expect(_inTeacherRows(find.text('Ahmed Hossam')), findsOneWidget);
      await _goBack(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('an unknown teacher or center says so and goes to Explore', (
      tester,
    ) async {
      final container = await _start(tester, size: size);
      await _openLink(tester, container, '/teachers/not-a-teacher');
      expect(find.text('This teacher is no longer listed'), findsOneWidget);
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
      await _tap(tester, find.text('Back to Explore'));
      expect(find.byType(ExploreScreen), findsOneWidget);

      await _openLink(tester, container, '/centers/not-a-center');
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      expect(find.text('Horizon Learning Center'), findsNothing);
      await _tap(tester, find.text('Back to Explore'));
      expect(find.byType(ExploreScreen), findsOneWidget);
    });

    testWidgets('back from a profile returns to Explore as it was, and the '
        'tabs keep working afterwards', (tester) async {
      final container = await _start(tester, size: size);
      await _tap(tester, find.widgetWithText(InkWell, 'Math'));
      await _tap(tester, find.text('Ahmed Hossam'));
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
      await _goBack(tester);
      expect(find.byType(ExploreScreen), findsOneWidget);
      expect(find.widgetWithText(AppActiveFilterChip, 'Math'), findsOneWidget);
      expect(_uri(container), startsWith('/explore'));

      // Home still works.
      await tester.tap(find.bySemanticsLabel('Home, tab, 1 of 4'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  group('demo safety across the journeys', () {
    const size = (393.0, 1.0, 1100.0);

    testWidgets('every profile reached is labelled Demo and offers no working '
        'contact or directions', (tester) async {
      final container = await _start(tester, size: size);
      for (final path in [
        RoutePaths.teacher(DemoIds.omar.value),
        RoutePaths.teacher(
          DemoIds.ahmed.value,
          location: DemoIds.horizonAinShams.value,
        ),
        RoutePaths.teacher(DemoIds.ahmed.value, location: 'online'),
        RoutePaths.center(DemoIds.horizon.value),
        RoutePaths.center(
          DemoIds.horizon.value,
          branch: DemoIds.horizonAinShams.value,
        ),
      ]) {
        await _openLink(tester, container, path);
        expect(find.text('Demo'), findsWidgets, reason: path);
        // One venue has the sticky bar; several have actions beside each.
        final buttons = tester.widgetList<ButtonStyleButton>(
          _bar.evaluate().isNotEmpty
              ? find.descendant(
                  of: _bar,
                  matching: find.bySubtype<ButtonStyleButton>(),
                )
              : find.bySubtype<OutlinedButton>(),
        );
        expect(buttons, isNotEmpty, reason: path);
        for (final button in buttons) {
          expect(button.onPressed, isNull, reason: '$path: action is disabled');
        }
        expect(find.textContaining('Demo listing'), findsWidgets);
        await _goBack(tester);
      }
    });
  });
}
