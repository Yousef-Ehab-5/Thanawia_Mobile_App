import 'dart:async';
import 'dart:ui' show CheckedState, ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_action_sheet.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/design_system/widgets/app_detail_bar.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_offering_card.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/features/center_profile/presentation/center_profile_screen.dart';
import 'package:thanawia/features/explore/presentation/explore_screen.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_screen.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/fake_external_launcher.dart';
import '../../helpers/profile_fixtures.dart';
import '../../helpers/screen_size.dart';

// The center profile against the approved spec S08: content, branch switching
// (FR-1), "See all", a requested branch that is gone (C-5), demo safety, every
// state, navigation, the action bar's placement (T-3) and layout at the
// approved sizes.

const _shoubra = StudentPreferences(
  areaId: DemoIds.shoubra,
  gradeId: DemoIds.secondary3,
);

/// Serves hand-built centers for the cases the demo data cannot hold.
class _CustomCenters extends ConfigurableListings {
  _CustomCenters(this.centers) : super(demoListings());

  final Map<CenterId, CenterProfile> centers;

  @override
  Future<Result<CenterProfile>> centerProfile(CenterId id) async {
    final profile = centers[id];
    return profile == null ? super.centerProfile(id) : Ok(profile);
  }
}

/// Starts the app and opens a center profile above the tabs.
Future<(ProviderContainer, ConfigurableListings)> openCenter(
  WidgetTester tester, {
  CenterId center = DemoIds.horizon,
  String? branch,
  double width = 393,
  double height = 1400,
  double textScale = 1,
  StudentPreferences preferences = _shoubra,
  ConfigurableListings? listings,
  Future<void>? hold,
  bool settle = true,
}) async {
  setPhoneScreen(
    tester,
    widthDp: width,
    heightDp: height,
    textScale: textScale,
  );
  final repository = listings ?? ConfigurableListings(demoListings());
  repository.hold ??= hold;
  final List<Override> overrides = demoOverrides(
    listings: repository,
    profile: DemoProfileRepository(initial: preferences),
  );
  final container = await startThanawia(
    tester,
    overrides: overrides,
    settle: settle,
  );
  unawaited(
    container
        .read(appRouterProvider)
        .push(RoutePaths.center(center.value, branch: branch)),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return (container, repository);
}

String _uri(ProviderContainer container) =>
    container.read(appRouterProvider).state.uri.toString();

Finder get _selector => find.byType(AppSelectorField);
Finder get _bar => find.byType(AppActionBar);
Finder get _rows => find.byType(AppTeacherRowCard);
Finder get _tiles => find.byType(AppScheduleTile);
Finder get _contact => find.widgetWithText(FilledButton, 'Contact center');
Finder get _directions => find.widgetWithText(OutlinedButton, 'Directions');

/// [matching] inside the Teachers rows only ("Available classes" repeats the
/// teacher names, F8 §5).
Finder _inRows(Finder matching) =>
    find.descendant(of: _rows, matching: matching);

/// [matching] inside the Weekly schedule tiles only.
Finder _inTiles(Finder matching) =>
    find.descendant(of: _tiles, matching: matching);

Finder _link(String label) => find.widgetWithText(TextButton, label);

/// The text of a price part, whether glued with non-breaking spaces or not.
Finder _text(String value) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      widget.data != null &&
      widget.data!.replaceAll(' ', ' ') == value,
);

/// Whether the action bar is fixed to the bottom (not part of the scrolling
/// content).
bool _barIsSticky() =>
    _bar.evaluate().isNotEmpty &&
    find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(AppActionBar),
        )
        .evaluate()
        .isEmpty;

Future<void> _openSelector(WidgetTester tester) async {
  await tester.ensureVisible(_selector);
  await tester.pumpAndSettle();
  await tester.tap(_selector);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _scrollToEnd(WidgetTester tester) async {
  await tester.fling(find.byType(ListView).first, const Offset(0, -8000), 9000);
  await tester.pumpAndSettle();
}

/// Collects what is announced to screen readers.
List<String> _captureAnnouncements(WidgetTester tester) {
  final messages = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
    SystemChannels.accessibility,
    (message) async {
      if (message is Map && message['type'] == 'announce') {
        final data = message['data'];
        if (data is Map) messages.add(data['message'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<dynamic>(
          SystemChannels.accessibility,
          null,
        ),
  );
  return messages;
}

/// A real one-branch center whose branch has the given teachers.
CenterProfile _oneBranch({
  List<BranchTeacher> teachers = const [],
  bool channel = false,
}) => centerProfileFixture(
  branches: [
    branchProfileFixture(
      // Verified, so Directions can be offered (it needs address and record).
      branch: branchFixture(
        channels: channel ? [channelFixture()] : const [],
        verification: verifiedNov10,
      ),
      teachers: teachers,
    ),
  ],
);

void main() {
  setUpAll(loadBrandFonts);

  group('content (S08 §3, §4)', () {
    testWidgets('title, cover, name, area, description, selector, address', (
      tester,
    ) async {
      await openCenter(tester);
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      expect(find.text('Center profile'), findsOneWidget);
      expect(find.text('Horizon Learning Center'), findsOneWidget);
      expect(find.text('Demo'), findsWidgets);
      expect(find.text('Shoubra, Cairo'), findsOneWidget);
      expect(find.textContaining('Subject specialists'), findsOneWidget);
      expect(find.text('Branch'), findsOneWidget);
      expect(find.text('Shoubra branch'), findsOneWidget);
      expect(find.text('Demo address · Shoubra, Cairo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('it opens above the tab bar, with a title and no bookmark', (
      tester,
    ) async {
      await openCenter(tester);
      expect(find.byType(AppBottomNavigation), findsNothing);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byIcon(Icons.bookmark_border), findsNothing);
      expect(find.byIcon(Icons.bookmark), findsNothing);
      expect(find.byIcon(Icons.bookmark_outline), findsNothing);
    });

    testWidgets('teachers: two rows, "See all (3)", prices at this branch', (
      tester,
    ) async {
      await openCenter(tester);
      expect(find.text('Teachers at this branch'), findsOneWidget);
      expect(_link('See all (3)'), findsOneWidget);
      expect(_rows, findsNWidgets(2));
      expect(_inRows(find.text('Omar Nabil')), findsOneWidget);
      expect(_inRows(find.text('Mariam Adel')), findsOneWidget);
      expect(_inRows(find.text('Ahmed Hossam')), findsNothing);
      // Inside the rows only: "Available classes" repeats prices and subjects.
      expect(find.descendant(of: _rows, matching: _text('EGP 200')), findsOne);
      expect(
        find.descendant(of: _rows, matching: _text('From EGP 200')),
        findsOne,
      );
      expect(_inRows(find.text('Physics')), findsOneWidget);
      expect(_inRows(find.text('English')), findsOneWidget);
    });

    testWidgets('weekly schedule: every current slot at the branch', (
      tester,
    ) async {
      await openCenter(tester);
      expect(find.text('Weekly schedule'), findsOneWidget);
      expect(_tiles, findsNWidgets(5));
      // Omar teaches on Sunday and on Tuesday, so his line appears twice.
      expect(find.text('Physics · Omar Nabil'), findsNWidgets(2));
      for (final text in [
        'Sunday · 6:00–8:00 PM',
        'Monday · 5:00–7:00 PM',
        'English · Mariam Adel · Regular group',
        'Tuesday · 4:00–6:00 PM',
        'Math · Ahmed Hossam',
        'Tuesday · 5:00–7:00 PM',
        'Wednesday · 6:00–8:00 PM',
        'English · Mariam Adel · Revision group',
      ]) {
        // The tiles only: "Available classes" repeats the slots (F8 §5).
        expect(_inTiles(find.text(text)), findsOneWidget, reason: text);
      }
      // Saturday first, then by time: Sunday before Monday ... top to bottom.
      final tops = [
        for (final day in ['Sunday', 'Monday', 'Wednesday'])
          tester.getRect(_inTiles(find.textContaining(day)).first).top,
      ];
      expect(tops, [...tops]..sort());
      expect(
        find.text('Branch information last verified 9 Nov 2026'),
        findsOneWidget,
      );
    });

    testWidgets('the Omar row: label, price, chevron and "Demo"', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openCenter(tester);
      expect(
        find.bySemanticsLabel(
          'Omar Nabil, Physics, 200 Egyptian pounds per session. '
          'Demo listing.',
        ),
        findsOneWidget,
      );
      expect(_inRows(find.byIcon(Icons.chevron_right)), findsNWidgets(2));
      handle.dispose();
    });

    testWidgets(
      'headings, photo and selector are labelled for screen readers',
      (tester) async {
        final handle = tester.ensureSemantics();
        await openCenter(tester);
        for (final heading in [
          'Horizon Learning Center',
          'Teachers at this branch',
          'Weekly schedule',
        ]) {
          expect(
            tester
                .getSemantics(find.text(heading))
                .getSemanticsData()
                .flagsCollection
                .isHeader,
            isTrue,
            reason: heading,
          );
        }
        expect(
          find.bySemanticsLabel('Photo of Horizon Learning Center'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            'Branch: Shoubra branch. Double-tap to change.',
          ),
          findsOneWidget,
        );
        handle.dispose();
      },
    );

    testWidgets('every item is its own screen-reader stop (S08 §9)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openCenter(tester);
      // Not merged into one long node: each line is announced on its own.
      for (final text in [
        'Shoubra, Cairo',
        'Demo address · Shoubra, Cairo',
        'Sunday · 6:00–8:00 PM',
        'Branch information last verified 9 Nov 2026',
      ]) {
        final finder = text.startsWith('Sunday')
            ? _inTiles(find.text(text))
            : find.text(text);
        expect(tester.getSemantics(finder).label, text, reason: text);
      }
      expect(
        tester.getSemantics(find.textContaining('Subject specialists')).label,
        startsWith('Subject specialists'),
      );
      expect(
        tester
            .getSemantics(
              find.text(
                'Subject specialists and small-group '
                'classes for secondary-school students.',
              ),
            )
            .label,
        isNot(contains('Shoubra')),
      );
      expect(
        find.bySemanticsLabel('See all 3 teachers at this branch'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('demo listings: no ratings, reviews or invented claims', (
      tester,
    ) async {
      await openCenter(tester);
      for (final word in [
        'rating',
        'review',
        'Verified',
        'enrolled',
        'seats',
      ]) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });
  });

  group('which branch opens (S08 §4.4, §6)', () {
    testWidgets('?branch=<branch> opens that branch', (tester) async {
      await openCenter(tester, branch: DemoIds.horizonAinShams.value);
      expect(find.text('Ain Shams branch'), findsOneWidget);
      expect(find.text('Ain Shams, Cairo'), findsOneWidget);
    });

    testWidgets("with no link, the branch in the student's area", (
      tester,
    ) async {
      await openCenter(
        tester,
        preferences: const StudentPreferences(
          areaId: DemoIds.ainShams,
          gradeId: DemoIds.secondary3,
        ),
      );
      expect(find.text('Ain Shams branch'), findsOneWidget);
    });

    testWidgets('from a teacher\'s location card: the branch the card showed', (
      tester,
    ) async {
      final (container, _) = await openCenter(tester); // placeholder route
      container
          .read(appRouterProvider)
          .go(
            RoutePaths.teacher(
              'demo-teacher-ahmed-hossam',
              location: DemoIds.horizonAinShams.value,
            ),
          );
      await tester.pumpAndSettle();
      // The named branch is listed first.
      await tester.tap(find.text('Horizon Learning Center').first);
      await tester.pumpAndSettle();
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      expect(find.text('Ain Shams branch'), findsOneWidget);
      expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
      expect(_inRows(find.text('Omar Nabil')), findsNothing);
    });

    testWidgets('from an Explore center card: the branch in the area', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1400);
      final container = await startThanawia(
        tester,
        overrides: demoOverrides(
          profile: DemoProfileRepository(
            initial: const StudentPreferences(
              areaId: DemoIds.ainShams,
              gradeId: DemoIds.secondary3,
            ),
          ),
        ),
      );
      container.read(appRouterProvider).go('/explore?tab=centers');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Horizon Learning Center'));
      await tester.pumpAndSettle();
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      expect(find.text('Ain Shams branch'), findsOneWidget);
    });
  });

  group('choosing a branch (S08 §4.4, §5, FR-1)', () {
    testWidgets('the sheet lists the branches with the current one checked', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openCenter(tester);
      await _openSelector(tester);
      expect(find.text('Choose a branch'), findsOneWidget);
      expect(find.text('Shoubra branch'), findsWidgets);
      expect(find.text('Ain Shams branch'), findsOneWidget);
      expect(find.text('Shoubra, Cairo'), findsWidgets);
      expect(find.text('Ain Shams, Cairo'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(RegExp('Shoubra branch')).last)
            .flagsCollection
            .isChecked,
        CheckedState.isTrue,
      );
      handle.dispose();
    });

    testWidgets('Ain Shams: the whole screen changes (the §5 example), and '
        'it is announced', (tester) async {
      final announcements = _captureAnnouncements(tester);
      await openCenter(tester);
      await _openSelector(tester);
      await _choose(tester, 'Ain Shams branch');

      expect(find.text('Choose a branch'), findsNothing);
      expect(find.text('Ain Shams branch'), findsOneWidget);
      expect(find.text('Ain Shams, Cairo'), findsOneWidget);
      expect(find.text('Demo address · Ain Shams, Cairo'), findsOneWidget);
      expect(_rows, findsOneWidget);
      expect(_inRows(find.text('Ahmed Hossam')), findsOneWidget);
      expect(
        find.descendant(of: _rows, matching: _text('EGP 250')),
        findsOneWidget,
      );
      expect(_link('See all (3)'), findsNothing);
      expect(_tiles, findsOneWidget);
      expect(_inTiles(find.text('Saturday · 2:00–4:00 PM')), findsOneWidget);
      expect(find.text('Math · Ahmed Hossam'), findsOneWidget);
      expect(
        find.text('Branch information last verified 5 Nov 2026'),
        findsOneWidget,
      );
      // Nothing from the Shoubra branch is left behind.
      for (final gone in [
        'Shoubra branch',
        'Shoubra, Cairo',
        'Demo address · Shoubra, Cairo',
        'Omar Nabil',
        'Mariam Adel',
        'Sunday · 6:00–8:00 PM',
        'Branch information last verified 9 Nov 2026',
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(announcements, [
        'Showing classes, teachers and schedule for Ain Shams branch',
      ]);
    });

    testWidgets('and back to Shoubra', (tester) async {
      await openCenter(tester, branch: DemoIds.horizonAinShams.value);
      await _openSelector(tester);
      await _choose(tester, 'Shoubra branch');
      expect(_inRows(find.text('Omar Nabil')), findsOneWidget);
      expect(_link('See all (3)'), findsOneWidget);
      expect(_tiles, findsNWidgets(5));
      expect(_inRows(find.text('Ahmed Hossam')), findsNothing);
    });

    testWidgets('closing the sheet keeps the current branch', (tester) async {
      final announcements = _captureAnnouncements(tester);
      await openCenter(tester);
      await _openSelector(tester);
      await tester.tap(find.byTooltip('Close branch options'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a branch'), findsNothing);
      expect(_inRows(find.text('Omar Nabil')), findsOneWidget);
      expect(announcements, isEmpty);
    });

    testWidgets('the scrim and Android back keep it too', (tester) async {
      await openCenter(tester, height: 900);
      await _openSelector(tester);
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(find.text('Choose a branch'), findsNothing);
      await _openSelector(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Choose a branch'), findsNothing);
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      expect(_inRows(find.text('Omar Nabil')), findsOneWidget);
    });

    testWidgets('choosing the branch already shown changes nothing', (
      tester,
    ) async {
      final announcements = _captureAnnouncements(tester);
      await openCenter(tester);
      await _openSelector(tester);
      await tester.tap(find.text('Shoubra branch').last);
      await tester.pumpAndSettle();
      expect(announcements, isEmpty);
    });

    testWidgets('the teacher list collapses again after a branch change', (
      tester,
    ) async {
      await openCenter(tester);
      await tester.tap(_link('See all (3)'));
      await tester.pumpAndSettle();
      expect(_rows, findsNWidgets(3));
      await _openSelector(tester);
      await _choose(tester, 'Ain Shams branch');
      await _openSelector(tester);
      await _choose(tester, 'Shoubra branch');
      expect(_rows, findsNWidgets(2), reason: 'collapsed again');
    });
  });

  group('"See all" (S08 §4.5, C-1)', () {
    testWidgets('expands the list in place and reads "Show fewer"', (
      tester,
    ) async {
      final (container, _) = await openCenter(tester);
      final uri = _uri(container);
      await tester.tap(_link('See all (3)'));
      await tester.pumpAndSettle();
      expect(_rows, findsNWidgets(3));
      expect(_inRows(find.text('Ahmed Hossam')), findsOneWidget);
      expect(_link('Show fewer'), findsOneWidget);
      expect(_link('See all (3)'), findsNothing);
      expect(_uri(container), uri, reason: 'no new page');

      await tester.tap(_link('Show fewer'));
      await tester.pumpAndSettle();
      expect(_rows, findsNWidgets(2));
      expect(_link('See all (3)'), findsOneWidget);
    });

    testWidgets('screen readers hear the count and the state', (tester) async {
      final handle = tester.ensureSemantics();
      await openCenter(tester);
      expect(
        find.bySemanticsLabel('See all 3 teachers at this branch'),
        findsOneWidget,
      );
      await tester.tap(_link('See all (3)'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Show fewer teachers'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a branch with two teachers or fewer has no link', (
      tester,
    ) async {
      await openCenter(tester, branch: DemoIds.horizonAinShams.value);
      expect(find.textContaining('See all'), findsNothing);
      expect(find.text('Show fewer'), findsNothing);
    });
  });

  group('opening a teacher (S08 §6)', () {
    testWidgets('a row opens the teacher on this branch', (tester) async {
      final (container, _) = await openCenter(tester);
      await tester.tap(_inRows(find.text('Omar Nabil')));
      await tester.pumpAndSettle();
      expect(
        _uri(container),
        '/teachers/${DemoIds.omar.value}'
        '?location=${DemoIds.horizonShoubra.value}',
      );
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
      expect(find.text('Shoubra branch'), findsWidgets);
      expect(find.text('Sunday · 6:00–8:00 PM'), findsOneWidget);
    });

    testWidgets('from Ain Shams, Ahmed opens with Ain Shams selected', (
      tester,
    ) async {
      final (container, _) = await openCenter(
        tester,
        branch: DemoIds.horizonAinShams.value,
      );
      await tester.tap(_inRows(find.text('Ahmed Hossam')));
      await tester.pumpAndSettle();
      expect(
        _uri(container),
        contains('location=${DemoIds.horizonAinShams.value}'),
      );
      expect(find.text('Ain Shams branch'), findsWidgets);
      expect(find.text('Saturday · 2:00–4:00 PM'), findsOneWidget);
    });

    testWidgets('an expanded row opens its teacher too', (tester) async {
      final (container, _) = await openCenter(tester);
      await tester.tap(_link('See all (3)'));
      await tester.pumpAndSettle();
      await tester.tap(_inRows(find.text('Ahmed Hossam')));
      await tester.pumpAndSettle();
      expect(_uri(container), contains(DemoIds.ahmed.value));
      expect(_uri(container), contains(DemoIds.horizonShoubra.value));
    });

    testWidgets('back from the teacher returns to the same center and branch', (
      tester,
    ) async {
      await openCenter(tester, branch: DemoIds.horizonAinShams.value);
      await tester.tap(_inRows(find.text('Ahmed Hossam')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      expect(find.text('Ain Shams branch'), findsOneWidget);
    });
  });

  group('a center with one branch (S08 §4.4)', () {
    const id = CenterId('c');

    testWidgets('the branch is a static row: no chevron, no sheet', (
      tester,
    ) async {
      await openCenter(
        tester,
        center: id,
        listings: _CustomCenters({id: _oneBranch()}),
      );
      expect(find.text('Main branch'), findsOneWidget);
      expect(find.byIcon(Icons.expand_more), findsNothing);
      await tester.tap(find.text('Main branch'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a branch'), findsNothing);
    });
  });

  group('a requested branch that is gone (C-5)', () {
    Future<void> openGone(
      WidgetTester tester, {
      double width = 393,
      double height = 1000,
      double textScale = 1,
      String branch = 'removed-branch',
    }) => openCenter(
      tester,
      branch: branch,
      width: width,
      height: height,
      textScale: textScale,
    );

    testWidgets('the notice and a "Choose a branch" selector, not another '
        'branch', (tester) async {
      await openGone(tester);
      expect(
        find.text(
          'This branch is no longer available. Please choose another branch.',
        ),
        findsOneWidget,
      );
      expect(_selector, findsOneWidget);
      expect(find.text('Choose a branch'), findsWidgets);
      // The center-level information stays.
      expect(find.text('Center profile'), findsOneWidget);
      expect(find.text('Horizon Learning Center'), findsOneWidget);
      expect(find.textContaining('Subject specialists'), findsOneWidget);
      // Nothing branch-specific is shown.
      for (final text in [
        'Shoubra, Cairo',
        'Ain Shams, Cairo',
        'Shoubra branch',
        'Ain Shams branch',
        'Teachers at this branch',
        'Weekly schedule',
        'Omar Nabil',
        'Ahmed Hossam',
      ]) {
        expect(find.text(text), findsNothing, reason: text);
      }
      expect(find.textContaining('Demo address'), findsNothing);
      expect(find.textContaining('last verified'), findsNothing);
      expect(find.textContaining('PM'), findsNothing);
      expect(find.textContaining('EGP'), findsNothing);
    });

    testWidgets('the notice never names the branch that was asked for', (
      tester,
    ) async {
      await openGone(tester, branch: 'secret-closed-branch');
      expect(find.textContaining('secret'), findsNothing);
      expect(find.textContaining('closed'), findsNothing);
    });

    testWidgets('there is no action bar until a branch is chosen', (
      tester,
    ) async {
      await openGone(tester);
      expect(_bar, findsNothing);
      expect(find.text('Contact center'), findsNothing);
      expect(find.text('Directions'), findsNothing);
      expect(find.textContaining('Demo listing'), findsNothing);
    });

    testWidgets('the student\'s area does not choose one either', (
      tester,
    ) async {
      await openCenter(
        tester,
        branch: 'removed-branch',
        preferences: const StudentPreferences(
          areaId: DemoIds.ainShams,
          gradeId: DemoIds.secondary3,
        ),
      );
      expect(find.text('Ain Shams branch'), findsNothing);
      expect(find.textContaining('no longer available'), findsOneWidget);
    });

    testWidgets('the selector is announced as "none selected"', (tester) async {
      final handle = tester.ensureSemantics();
      await openGone(tester);
      expect(
        find.bySemanticsLabel(
          'Branch: none selected. Double-tap to choose a branch.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('choosing from the selector shows that branch, announced', (
      tester,
    ) async {
      final announcements = _captureAnnouncements(tester);
      await openGone(tester);
      await _openSelector(tester);
      expect(find.byIcon(Icons.check), findsNothing, reason: 'none is checked');
      await _choose(tester, 'Ain Shams branch');
      expect(find.textContaining('no longer available'), findsNothing);
      expect(find.text('Ain Shams, Cairo'), findsOneWidget);
      expect(_inRows(find.text('Ahmed Hossam')), findsOneWidget);
      expect(_inTiles(find.text('Saturday · 2:00–4:00 PM')), findsOneWidget);
      expect(_contact, findsOneWidget);
      expect(announcements, [
        'Showing classes, teachers and schedule for Ain Shams branch',
      ]);
    });

    testWidgets("the notice's own button opens the same sheet", (tester) async {
      await openGone(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Choose a branch'));
      await tester.pumpAndSettle();
      expect(find.text('Ain Shams branch'), findsOneWidget);
    });

    testWidgets('pull to refresh does not pick another branch', (tester) async {
      final repository = ConfigurableListings(demoListings());
      await openCenter(
        tester,
        branch: 'removed-branch',
        height: 1000,
        listings: repository,
      );
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(repository.centerProfileRequests, 2);
      expect(find.textContaining('no longer available'), findsOneWidget);
      expect(find.text('Weekly schedule'), findsNothing);
    });

    for (final width in [393.0, 360.0, 320.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('no overflow at ${width.round()} dp, '
            '${(scale * 100).round()}% text', (tester) async {
          final handle = tester.ensureSemantics();
          await openGone(tester, width: width, height: 800, textScale: scale);
          expect(tester.takeException(), isNull);
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          await tester.fling(
            find.byType(ListView).first,
            const Offset(0, 8000),
            9000,
          );
          await tester.pumpAndSettle();
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      }
    }
  });

  group('missing information (S08 §4.5, §4.6, §7)', () {
    const id = CenterId('c');

    Future<void> openCustom(
      WidgetTester tester,
      CenterProfile profile, {
      double width = 393,
    }) => openCenter(
      tester,
      center: id,
      width: width,
      listings: _CustomCenters({id: profile}),
    );

    testWidgets('no teachers: the state card, "Schedule not available", the '
        'actions stay', (tester) async {
      await openCustom(tester, _oneBranch(channel: true));
      expect(
        find.text('No teachers listed at this branch yet'),
        findsOneWidget,
      );
      expect(
        find.text("We're adding verified teachers for this branch."),
        findsOneWidget,
      );
      expect(find.text('Schedule not available'), findsOneWidget);
      expect(
        find.text("The schedule for this branch hasn't been confirmed yet."),
        findsOneWidget,
      );
      expect(_rows, findsNothing);
      expect(_tiles, findsNothing);
      expect(
        find.widgetWithText(FilledButton, 'Contact center'),
        findsOneWidget,
      );
      expect(find.text('Directions'), findsOneWidget);
    });

    testWidgets('teachers but no schedule: the schedule state only', (
      tester,
    ) async {
      final profile = _oneBranch(
        teachers: [
          branchTeacherFixture(
            offerings: [
              // No slots: the offering stays, with no schedule and no price.
              offeringFixture(id: 'o', price: priceFixture(200), slots: []),
            ],
          ),
        ],
      );
      await openCustom(tester, profile);
      expect(_rows, findsOneWidget);
      // The schedule section's state and the class card's own line.
      expect(find.text('Schedule not available'), findsNWidgets(2));
      expect(find.textContaining('EGP'), findsNothing, reason: 'T-4: no price');
    });

    testWidgets('a price that is not verified is left out of the row', (
      tester,
    ) async {
      final profile = _oneBranch(
        teachers: [
          branchTeacherFixture(offerings: [offeringFixture(id: 'o')]),
        ],
      );
      await openCustom(tester, profile);
      expect(_inRows(find.text('Real Teacher')), findsOneWidget);
      expect(find.textContaining('EGP'), findsNothing);
      expect(_tiles, findsOneWidget);
    });

    testWidgets('no verified channel: the note, Directions alone', (
      tester,
    ) async {
      await openCustom(tester, _oneBranch());
      expect(
        find.text("Contact details for this branch aren't available yet."),
        findsOneWidget,
      );
      expect(find.text('Contact center'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Directions'), findsOneWidget);
    });

    testWidgets('a missing description and verification date are hidden', (
      tester,
    ) async {
      final profile = centerProfileFixture(
        center: realCenterFixture(description: null),
        branches: [
          branchProfileFixture(center: realCenterFixture(description: null)),
        ],
      );
      await openCustom(tester, profile);
      expect(find.text('A real center.'), findsNothing);
      expect(find.textContaining('last verified'), findsNothing);
    });

    testWidgets('a missing address hides the address line and Directions', (
      tester,
    ) async {
      final profile = centerProfileFixture(
        branches: [
          branchProfileFixture(
            branch: branchFixture(address: null, channels: [channelFixture()]),
          ),
        ],
      );
      await openCustom(tester, profile);
      expect(find.text('12 Example St'), findsNothing);
      expect(find.text('Directions'), findsNothing);
      expect(find.byIcon(Icons.map_outlined), findsNothing);
    });

    testWidgets('a center with no published branch is "no longer listed"', (
      tester,
    ) async {
      await openCustom(tester, centerProfileFixture(branches: const []));
      expect(find.text('This center is no longer listed'), findsOneWidget);
    });
  });

  group('demo listings: no contact, no directions (DS-1…DS-9)', () {
    testWidgets('both buttons are visible but disabled, with the note', (
      tester,
    ) async {
      await openCenter(tester);
      expect(_contact, findsOneWidget);
      expect(_directions, findsOneWidget);
      expect(tester.widget<FilledButton>(_contact).onPressed, isNull);
      expect(tester.widget<OutlinedButton>(_directions).onPressed, isNull);
      expect(
        find.text('Demo listing: contact and directions are disabled.'),
        findsOneWidget,
      );
    });

    testWidgets('they follow the branch, and tapping does nothing', (
      tester,
    ) async {
      final (container, _) = await openCenter(
        tester,
        branch: DemoIds.horizonAinShams.value,
      );
      final before = _uri(container);
      await tester.tap(_contact, warnIfMissed: false);
      await tester.tap(_directions, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(_uri(container), before);
      expect(tester.takeException(), isNull);
      expect(find.text('Call'), findsNothing);
      expect(find.text('WhatsApp'), findsNothing);
    });

    testWidgets('the spoken labels say dimmed, name the branch, and say why', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openCenter(tester);
      expect(
        find.bySemanticsLabel(
          'Contact center, Shoubra branch, dimmed. Demo listing: contact is '
          'disabled.',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Directions to Shoubra branch, dimmed. Demo listing: directions are '
          'disabled.',
        ),
        findsOneWidget,
      );
      await _openSelector(tester);
      await _choose(tester, 'Ain Shams branch');
      expect(
        find.bySemanticsLabel(
          'Contact center, Ain Shams branch, dimmed. Demo listing: contact is '
          'disabled.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('no action can look enabled while it does nothing', (
      tester,
    ) async {
      await openCenter(tester);
      final buttons = tester
          .widgetList<ButtonStyleButton>(
            find.descendant(
              of: _bar,
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            ),
          )
          .toList();
      expect(buttons, hasLength(2));
      for (final button in buttons) {
        expect(button.onPressed, isNull);
      }
    });

    testWidgets('a real, verified branch: Contact center and Directions are '
        'both enabled', (tester) async {
      const id = CenterId('c');
      await openCenter(
        tester,
        center: id,
        listings: _CustomCenters({id: _oneBranch(channel: true)}),
      );
      expect(find.text('Contact center'), findsOneWidget);
      expect(tester.widget<FilledButton>(_contact).onPressed, isNotNull);
      expect(tester.widget<OutlinedButton>(_directions).onPressed, isNotNull);
    });
  });

  group('the contact sheet (Step 5.1, S08 §4.7, addendum §2)', () {
    const id = CenterId('c');
    const call = '+12025550100';
    const whatsApp = '+12025550101';

    ContactChannel callChannel([String number = call]) =>
        channelFixture(kind: ContactChannelKind.call, number: number);
    ContactChannel whatsAppChannel([String number = whatsApp]) =>
        channelFixture(kind: ContactChannelKind.whatsApp, number: number);

    Future<(ProviderContainer, ConfigurableListings)> openReal(
      WidgetTester tester,
      CenterProfile profile, {
      String? branch,
      double width = 393,
      double textScale = 1,
      double height = 1400,
    }) => openCenter(
      tester,
      center: id,
      branch: branch,
      width: width,
      textScale: textScale,
      height: height,
      listings: _CustomCenters({id: profile}),
    );

    CenterProfile oneBranch({
      List<ContactChannel> branchChannels = const [],
      List<ContactChannel> centerChannels = const [],
    }) {
      final center = realCenterFixture(channels: centerChannels);
      return centerProfileFixture(
        center: center,
        branches: [
          branchProfileFixture(
            center: center,
            branch: branchFixture(channels: branchChannels),
          ),
        ],
      );
    }

    /// Two branches with different channels, to check the sheet follows the
    /// branch (FR-1).
    CenterProfile twoBranches() {
      final center = realCenterFixture();
      return centerProfileFixture(
        center: center,
        branches: [
          branchProfileFixture(
            center: center,
            branch: branchFixture(
              id: 'b1',
              name: 'North branch',
              channels: [callChannel('+12025550111')],
            ),
          ),
          branchProfileFixture(
            center: center,
            branch: branchFixture(
              id: 'b2',
              name: 'South branch',
              sortOrder: 2,
              channels: [
                callChannel('+12025550222'),
                whatsAppChannel('+12025550223'),
              ],
            ),
          ),
        ],
      );
    }

    Finder row(String label) => find.widgetWithText(AppSheetAction, label);

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(_contact);
      await tester.pumpAndSettle();
    }

    testWidgets('the branch\'s channels: titled with the center and the '
        'branch, a single channel still opens the sheet', (tester) async {
      await openReal(tester, oneBranch(branchChannels: [callChannel()]));
      await openSheet(tester);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Contact Real Center · Main branch'), findsOneWidget);
      expect(row('Call'), findsOneWidget);
      expect(row('WhatsApp'), findsNothing);
      expect(
        find.descendant(of: row('Call'), matching: find.text(call)),
        findsOneWidget,
      );
    });

    testWidgets("the center's main channels when the branch has none: titled "
        'with the center only', (tester) async {
      await openReal(
        tester,
        oneBranch(centerChannels: [callChannel('+12025550333')]),
      );
      await openSheet(tester);
      expect(find.text('Contact Real Center'), findsOneWidget);
      expect(
        find.textContaining('Main branch'),
        findsOneWidget,
        reason: 'only the selector and address mention the branch',
      );
      expect(find.text('Contact Real Center · Main branch'), findsNothing);
      expect(
        find.descendant(of: row('Call'), matching: find.text('+12025550333')),
        findsOneWidget,
      );
    });

    testWidgets('two channels: Call first, then WhatsApp, numbers exactly as '
        'stored', (tester) async {
      await openReal(
        tester,
        oneBranch(branchChannels: [whatsAppChannel(), callChannel()]),
      );
      await openSheet(tester);
      expect(
        tester.getTopLeft(row('Call')).dy,
        lessThan(tester.getTopLeft(row('WhatsApp')).dy),
      );
      expect(
        find.descendant(of: row('WhatsApp'), matching: find.text(whatsApp)),
        findsOneWidget,
      );
    });

    testWidgets('Call and WhatsApp hand the stored numbers over; navigation '
        'is untouched', (tester) async {
      final (container, _) = await openReal(
        tester,
        oneBranch(branchChannels: [callChannel(), whatsAppChannel()]),
      );
      final before = _uri(container);
      await openSheet(tester);
      await tester.tap(row('Call'));
      await tester.pumpAndSettle();
      await openSheet(tester);
      await tester.tap(row('WhatsApp'));
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [
        (FakeLaunch.dial, call),
        (FakeLaunch.whatsApp, whatsApp),
      ]);
      expect(_uri(container), before);
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a failed hand-off shows the approved message, then the sheet '
        'can be opened again', (tester) async {
      final (container, _) = await openReal(
        tester,
        oneBranch(branchChannels: [callChannel(), whatsAppChannel()]),
      );
      launcherOf(container).result = const Err(UnexpectedFailure('x'));
      await openSheet(tester);
      await tester.tap(row('WhatsApp'));
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't open WhatsApp. Try another option."),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await openSheet(tester);
      expect(row('Call'), findsOneWidget);
      expect(row('WhatsApp'), findsOneWidget);
    });

    testWidgets('closing the sheet launches nothing', (tester) async {
      final (container, _) = await openReal(
        tester,
        oneBranch(branchChannels: [callChannel()]),
      );
      await openSheet(tester);
      await tester.tap(find.byTooltip('Close contact options'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(launcherOf(container).calls, isEmpty);
    });

    testWidgets('a second tap while a launch is still starting is ignored', (
      tester,
    ) async {
      final (container, _) = await openReal(
        tester,
        oneBranch(branchChannels: [callChannel()]),
      );
      final gate = Completer<void>();
      launcherOf(container).hold = gate.future;
      await openSheet(tester);
      await tester.tap(row('Call'));
      await tester.pump();
      await openSheet(tester);
      await tester.tap(row('Call'));
      await tester.pump();
      expect(launcherOf(container).calls, hasLength(1));
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('switching branch changes who and which numbers the sheet '
        'offers (FR-1)', (tester) async {
      final (container, _) = await openReal(
        tester,
        twoBranches(),
        branch: 'b1',
      );
      await openSheet(tester);
      expect(find.text('Contact Real Center · North branch'), findsOneWidget);
      expect(row('Call'), findsOneWidget);
      expect(row('WhatsApp'), findsNothing);
      await tester.tap(find.byTooltip('Close contact options'));
      await tester.pumpAndSettle();

      await _openSelector(tester);
      await _choose(tester, 'South branch');
      await openSheet(tester);
      expect(find.text('Contact Real Center · South branch'), findsOneWidget);
      expect(find.text('Contact Real Center · North branch'), findsNothing);
      expect(
        find.descendant(of: row('Call'), matching: find.text('+12025550222')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row('WhatsApp'),
          matching: find.text('+12025550223'),
        ),
        findsOneWidget,
      );
      await tester.tap(row('Call'));
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [(FakeLaunch.dial, '+12025550222')]);
      // Nothing from the first branch was ever handed over.
      expect(
        launcherOf(container).calls.any((c) => c.$2 == '+12025550111'),
        isFalse,
      );
    });

    testWidgets('no contact information: no button and the note', (
      tester,
    ) async {
      final (container, _) = await openReal(tester, oneBranch());
      expect(_contact, findsNothing);
      expect(
        find.text("Contact details for this branch aren't available yet."),
        findsOneWidget,
      );
      expect(launcherOf(container).calls, isEmpty);
    });

    testWidgets('an unavailable requested branch has no bar, no sheet and '
        'nothing to launch (C-5)', (tester) async {
      final (container, _) = await openReal(
        tester,
        twoBranches(),
        branch: 'gone',
      );
      expect(_bar, findsNothing);
      expect(_contact, findsNothing);
      expect(launcherOf(container).calls, isEmpty);
    });

    testWidgets('the demo center: Contact stays disabled, tapping opens no '
        'sheet and launches nothing, on both branches', (tester) async {
      final (container, _) = await openCenter(tester);
      for (final branch in ['Shoubra branch', 'Ain Shams branch']) {
        if (find.text(branch).evaluate().isEmpty) {
          await _openSelector(tester);
          await _choose(tester, branch);
        }
        expect(tester.widget<FilledButton>(_contact).onPressed, isNull);
        await tester.tap(_contact, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
      }
      expect(launcherOf(container).calls, isEmpty);
    });

    testWidgets('a teacher row still opens that teacher on this branch after '
        'a contact attempt', (tester) async {
      final profile = oneBranch(branchChannels: [callChannel()]);
      final teacherProfile = centerProfileFixture(
        center: realCenterFixture(),
        branches: [
          branchProfileFixture(
            branch: branchFixture(channels: [callChannel()]),
            teachers: [
              branchTeacherFixture(
                offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
              ),
            ],
          ),
        ],
      );
      expect(profile.branches, hasLength(1));
      final (container, _) = await openReal(tester, teacherProfile);
      await openSheet(tester);
      await tester.tap(row('Call'));
      await tester.pumpAndSettle();
      await tester.tap(_inRows(find.text('Real Teacher')));
      await tester.pumpAndSettle();
      expect(_uri(container), startsWith('/teachers/'));
      expect(_uri(container), contains('location=b'));
    });

    for (final size in const [(393.0, 1.0), (360.0, 1.3), (320.0, 2.0)]) {
      testWidgets('the sheet fits at ${size.$1.round()} dp, '
          '${(size.$2 * 100).round()}% text', (tester) async {
        final handle = tester.ensureSemantics();
        await openReal(
          tester,
          oneBranch(branchChannels: [callChannel(), whatsAppChannel()]),
          width: size.$1,
          textScale: size.$2,
          height: 900,
        );
        if (size.$2 > 1.5) await _scrollToEnd(tester);
        await openSheet(tester);
        expect(tester.takeException(), isNull);
        expect(row('Call'), findsOneWidget);
        expect(row('WhatsApp'), findsOneWidget);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }
  });

  group('Directions (Step 5.2, S08 §4.7, addendum §3)', () {
    const id = CenterId('c');
    const address = '12 Example St';

    Future<(ProviderContainer, ConfigurableListings)> openReal(
      WidgetTester tester,
      CenterProfile profile, {
      String? branch,
    }) => openCenter(
      tester,
      center: id,
      branch: branch,
      listings: _CustomCenters({id: profile}),
    );

    CenterProfile oneBranch({
      String? addr = address,
      bool verified = true,
      List<ContactChannel>? channels,
    }) => centerProfileFixture(
      branches: [
        branchProfileFixture(
          branch: branchFixture(
            address: addr,
            verification: verified ? verifiedNov10 : null,
            channels: channels ?? [channelFixture()],
          ),
        ),
      ],
    );

    CenterProfile twoBranches() {
      final center = realCenterFixture();
      return centerProfileFixture(
        center: center,
        branches: [
          branchProfileFixture(
            center: center,
            branch: branchFixture(
              id: 'b1',
              name: 'North branch',
              address: '1 North Road',
              verification: verifiedNov10,
              channels: [channelFixture()],
            ),
          ),
          branchProfileFixture(
            center: center,
            branch: branchFixture(
              id: 'b2',
              name: 'South branch',
              sortOrder: 2,
              address: '2 South Road',
              verification: verifiedNov10,
              channels: [channelFixture()],
            ),
          ),
        ],
      );
    }

    testWidgets('asks the maps application for directions to the verified '
        'address, exactly as recorded; navigation is untouched', (
      tester,
    ) async {
      final (container, _) = await openReal(tester, oneBranch());
      final before = _uri(container);
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [(FakeLaunch.directions, address)]);
      expect(find.byType(SnackBar), findsNothing);
      expect(_uri(container), before);
      expect(find.byType(CenterProfileScreen), findsOneWidget);
    });

    testWidgets('a failed hand-off shows the approved message, and it can be '
        'tried again', (tester) async {
      final (container, _) = await openReal(tester, oneBranch());
      launcherOf(container).result = const Err(UnexpectedFailure('x'));
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't open maps. Try another option."),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      launcherOf(container).result = const Ok(null);
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, hasLength(2));
    });

    testWidgets('a second tap while the launch is still starting is ignored', (
      tester,
    ) async {
      final (container, _) = await openReal(tester, oneBranch());
      final gate = Completer<void>();
      launcherOf(container).hold = gate.future;
      await tester.tap(_directions);
      await tester.pump();
      await tester.tap(_directions);
      await tester.pump();
      expect(launcherOf(container).calls, hasLength(1));
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('an address with no verification record: no Directions '
        'button, the address itself still shown', (tester) async {
      await openReal(tester, oneBranch(verified: false));
      expect(_directions, findsNothing);
      expect(find.text(address), findsOneWidget);
      expect(_contact, findsOneWidget);
    });

    testWidgets('no address: no Directions button, even verified', (
      tester,
    ) async {
      await openReal(tester, oneBranch(addr: null));
      expect(_directions, findsNothing);
      expect(_contact, findsOneWidget);
    });

    testWidgets('Directions alone (no contact channel) is the primary button', (
      tester,
    ) async {
      final (container, _) = await openReal(
        tester,
        oneBranch(channels: const []),
      );
      expect(_contact, findsNothing);
      final primary = find.widgetWithText(FilledButton, 'Directions');
      expect(tester.widget<FilledButton>(primary).onPressed, isNotNull);
      await tester.tap(primary);
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [(FakeLaunch.directions, address)]);
    });

    testWidgets('switching branch changes the destination (FR-1); nothing '
        'from the first branch is handed over after it', (tester) async {
      final (container, _) = await openReal(
        tester,
        twoBranches(),
        branch: 'b1',
      );
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      await _openSelector(tester);
      await _choose(tester, 'South branch');
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(_directions);
      await tester.pumpAndSettle();
      expect(launcherOf(container).calls, [
        (FakeLaunch.directions, '1 North Road'),
        (FakeLaunch.directions, '2 South Road'),
      ]);
    });

    testWidgets('an unavailable requested branch has no bar and nothing to '
        'launch (C-5)', (tester) async {
      final (container, _) = await openReal(
        tester,
        twoBranches(),
        branch: 'gone',
      );
      expect(_bar, findsNothing);
      expect(_directions, findsNothing);
      expect(launcherOf(container).calls, isEmpty);
    });

    testWidgets('the demo center: Directions stays disabled on both branches '
        'and nothing is launched', (tester) async {
      final (container, _) = await openCenter(tester);
      for (final branch in ['Shoubra branch', 'Ain Shams branch']) {
        if (find.text(branch).evaluate().isEmpty) {
          await _openSelector(tester);
          await _choose(tester, branch);
        }
        expect(tester.widget<OutlinedButton>(_directions).onPressed, isNull);
        await tester.tap(_directions, warnIfMissed: false);
        await tester.pumpAndSettle();
      }
      expect(launcherOf(container).calls, isEmpty);
    });
  });

  group('states (S08 §7)', () {
    testWidgets('loading: the title, skeletons and the announcement', (
      tester,
    ) async {
      final gate = Completer<void>();
      await openCenter(tester, hold: gate.future, settle: false);
      expect(find.text('Center profile'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byType(AppSkeleton), findsWidgets);
      expect(find.bySemanticsLabel('Loading center profile'), findsOneWidget);
      expect(_bar, findsNothing, reason: 'no action bar while loading');
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Horizon Learning Center'), findsOneWidget);
      expect(find.byType(AppSkeleton), findsNothing);
    });

    testWidgets('error: "Something went wrong" and Try again; back works', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings())
        ..centerProfileFailure = const UnexpectedFailure('boom');
      await openCenter(tester, listings: repository);
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(
        find.text("We couldn't load this center. Please try again."),
        findsOneWidget,
      );
      expect(find.byTooltip('Back'), findsOneWidget);
      repository.centerProfileFailure = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Horizon Learning Center'), findsOneWidget);
    });

    testWidgets('offline: nothing is saved, and the page does not claim it', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings())
        ..centerProfileFailure = const OfflineFailure();
      await openCenter(tester, listings: repository);
      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.textContaining('saved'), findsNothing);
      repository.centerProfileFailure = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Horizon Learning Center'), findsOneWidget);
    });

    testWidgets('no longer listed: the message and "Back to Explore"', (
      tester,
    ) async {
      final (container, _) = await openCenter(
        tester,
        center: const CenterId('secret-internal-id'),
      );
      expect(find.text('This center is no longer listed'), findsOneWidget);
      expect(
        find.text('The listing may have been removed or is being updated.'),
        findsOneWidget,
      );
      expect(find.textContaining('secret-internal-id'), findsNothing);
      await tester.tap(find.text('Back to Explore'));
      await tester.pumpAndSettle();
      expect(find.byType(ExploreScreen), findsOneWidget);
      expect(_uri(container), '/explore');
    });

    testWidgets('pull to refresh keeps the profile when it fails', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings());
      await openCenter(tester, listings: repository, height: 1000);
      repository.centerProfileFailure = const UnexpectedFailure('boom');
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.text("Couldn't refresh. Showing earlier results."),
        findsOneWidget,
      );
      expect(find.text('Horizon Learning Center'), findsOneWidget);
    });

    testWidgets('pull to refresh keeps the branch being viewed', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings());
      await openCenter(tester, listings: repository, height: 1000);
      await _openSelector(tester);
      await _choose(tester, 'Ain Shams branch');
      final before = repository.centerProfileRequests;
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(repository.centerProfileRequests, before + 1);
      expect(find.text('Ain Shams branch'), findsOneWidget);
    });
  });

  group('back (S08 §6)', () {
    testWidgets('the back button returns to the previous page', (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1400);
      final container = await startThanawia(tester);
      container.read(appRouterProvider).go('/explore?tab=centers');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Horizon Learning Center'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(CenterProfileScreen), findsNothing);
      expect(find.byType(ExploreScreen), findsOneWidget);
    });

    testWidgets('system back does the same', (tester) async {
      final (container, _) = await openCenter(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(CenterProfileScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_uri(container), '/home');
    });

    testWidgets('opened by a link with nothing behind it, back goes Home', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1400);
      final container = await startThanawia(tester);
      container
          .read(appRouterProvider)
          .go(RoutePaths.center(DemoIds.horizon.value));
      await tester.pumpAndSettle();
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a deep link opens with the branch selected', (tester) async {
      setPhoneScreen(tester, widthDp: 393, heightDp: 1400);
      final container = await startThanawia(tester);
      container
          .read(appRouterProvider)
          .go(
            '/centers/${DemoIds.horizon.value}'
            '?branch=${DemoIds.horizonAinShams.value}',
          );
      await tester.pumpAndSettle();
      expect(find.text('Ain Shams branch'), findsOneWidget);
    });
  });

  group("the action bar's placement (S08 §4.7, T-3)", () {
    testWidgets('fixed at the bottom at 393 dp and normal text', (
      tester,
    ) async {
      await openCenter(tester, height: 800);
      expect(_barIsSticky(), isTrue);
      expect(tester.getRect(_bar).bottom, 800);
    });

    testWidgets('moves to the end of the content at 200% text on 320 dp', (
      tester,
    ) async {
      await openCenter(tester, width: 320, height: 640, textScale: 2);
      expect(_barIsSticky(), isFalse);
      await _scrollToEnd(tester);
      expect(_bar, findsOneWidget);
      expect(tester.getRect(_bar).bottom, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a fixed bar never takes more than 35% of the screen', (
      tester,
    ) async {
      for (final (width, scale) in [
        for (final w in [393.0, 360.0, 320.0])
          for (final t in [1.0, 1.3, 2.0]) (w, t),
      ]) {
        await openCenter(tester, width: width, height: 800, textScale: scale);
        if (_barIsSticky()) {
          expect(
            tester.getRect(_bar).height,
            lessThanOrEqualTo(0.35 * 800 + 0.5),
            reason: '${width.round()} dp, ${(scale * 100).round()}%',
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('the header and its title (S08 §4.1, §8)', () {
    testWidgets('the title sits between the back button and the edge', (
      tester,
    ) async {
      await openCenter(tester, height: 800);
      final bar = tester.getRect(find.byType(AppDetailBar));
      final title = tester.getRect(find.text('Center profile'));
      final back = tester.getRect(find.byTooltip('Back'));
      expect(title.left, greaterThanOrEqualTo(back.right));
      expect(bar.height, 56);
    });

    testWidgets('at large text the title wraps and the bar grows, never '
        'truncated', (tester) async {
      await openCenter(tester, width: 320, height: 800, textScale: 2);
      final bar = tester.getRect(find.byType(AppDetailBar));
      expect(bar.height, greaterThan(56));
      expect(find.text('Center profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byType(ListView).first).top,
        bar.bottom,
        reason: 'the content starts where the header ends',
      );
    });

    testWidgets('scrolled content is clipped at the header, never painted '
        'under it or the status bar', (tester) async {
      await openCenter(tester, width: 393, height: 800);
      tester.view
        ..padding = const FakeViewPadding(top: 150)
        ..viewPadding = const FakeViewPadding(top: 150);
      await tester.pumpAndSettle();
      final header = tester.getRect(find.byType(AppDetailBar));
      final list = tester.getRect(find.byType(ListView).first);
      expect(header.top, 50);
      expect(list.top, header.bottom);
      expect(
        tester.widget<ListView>(find.byType(ListView).first).clipBehavior,
        Clip.hardEdge,
      );
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(330);
      await tester.pumpAndSettle();

      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).first,
      );
      late final List<int> pixels;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ImageByteFormat.rawRgba);
        pixels = data!.buffer.asUint8List();
        image.dispose();
      });
      final back = tester.getRect(find.byTooltip('Back')).inflate(2);
      final stray = <String>[];
      for (var y = 0; y < list.top.round(); y++) {
        for (var x = 0; x < 393; x++) {
          if (back.contains(Offset(x.toDouble(), y.toDouble()))) continue;
          final i = (y * 393 + x) * 4;
          final ink =
              (255 - pixels[i]) + (255 - pixels[i + 1]) + (255 - pixels[i + 2]);
          // The title text is part of the header, so allow its rectangle.
          final title = tester.getRect(find.text('Center profile')).inflate(2);
          if (ink > 40 && !title.contains(Offset(x.toDouble(), y.toDouble()))) {
            stray.add('($x, $y)');
          }
        }
      }
      expect(stray, isEmpty);
    });
  });

  group('layout (S08 §8)', () {
    for (final width in [393.0, 360.0, 320.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        final size = '${width.round()} dp, ${(scale * 100).round()}% text';

        testWidgets('Shoubra: no overflow, and the content ends above the bar '
            'at $size', (tester) async {
          await openCenter(tester, width: width, height: 640, textScale: scale);
          expect(tester.takeException(), isNull);
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          final verified = tester.getRect(
            find.text('Branch information last verified 9 Nov 2026'),
          );
          expect(
            verified.bottom,
            lessThanOrEqualTo(tester.getRect(_bar).top + 0.5),
          );
          expect(tester.getRect(_bar).bottom, lessThanOrEqualTo(640.5));
        });

        testWidgets('expanded list, Ain Shams and the switch: no overflow at '
            '$size', (tester) async {
          await openCenter(tester, width: width, height: 640, textScale: scale);
          await tester.ensureVisible(_link('See all (3)'));
          await tester.pumpAndSettle();
          await tester.tap(_link('See all (3)'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          await tester.fling(
            find.byType(ListView).first,
            const Offset(0, 9000),
            9000,
          );
          await tester.pumpAndSettle();
          await _openSelector(tester);
          await _choose(tester, 'Ain Shams branch');
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
        });

        testWidgets('the branch sheet fits at $size', (tester) async {
          await openCenter(tester, width: width, height: 640, textScale: scale);
          await _openSelector(tester);
          expect(tester.takeException(), isNull);
          expect(find.text('Choose a branch'), findsOneWidget);
          expect(
            tester.getRect(find.text('Choose a branch')).bottom,
            lessThan(640),
          );
          if (scale >= 1.3) {
            expect(
              tester.getRect(find.text('Choose a branch')).top,
              lessThan(120),
              reason: 'full height at large text',
            );
          }
        });

        testWidgets('tap targets, labels and contrast at $size', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          await openCenter(tester, width: width, height: 900, textScale: scale);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });

        testWidgets('loading: no overflow at $size', (tester) async {
          final gate = Completer<void>();
          await openCenter(
            tester,
            hold: gate.future,
            settle: false,
            width: width,
            height: 800,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          gate.complete();
          await tester.pumpAndSettle();
        });

        testWidgets('error: no overflow at $size', (tester) async {
          final repository = ConfigurableListings(demoListings())
            ..centerProfileFailure = const UnexpectedFailure('boom');
          await openCenter(
            tester,
            listings: repository,
            width: width,
            height: 800,
            textScale: scale,
          );
          expect(find.text('Something went wrong'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });

        testWidgets('empty teachers and schedule: no overflow at $size', (
          tester,
        ) async {
          const id = CenterId('c');
          await openCenter(
            tester,
            center: id,
            listings: _CustomCenters({id: _oneBranch()}),
            width: width,
            height: 800,
            textScale: scale,
          );
          await _scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          expect(find.text('Schedule not available'), findsOneWidget);
        });
      }
    }

    testWidgets('the branch selector value wraps below the label when it does '
        'not fit (T-2)', (tester) async {
      await openCenter(tester, width: 320, height: 900, textScale: 2);
      final label = tester.getRect(find.text('Branch'));
      final value = tester.getRect(find.text('Shoubra branch'));
      expect(value.top, greaterThanOrEqualTo(label.bottom));
    });

    testWidgets('teacher rows move the photo above the text at large text', (
      tester,
    ) async {
      await openCenter(tester, width: 320, height: 1400, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(_inRows(find.text('Omar Nabil')), findsOneWidget);
    });

    testWidgets('names, addresses and schedule lines are never truncated', (
      tester,
    ) async {
      await openCenter(tester, width: 320, height: 1800, textScale: 2);
      for (final text in [
        'Horizon Learning Center',
        'Demo address · Shoubra, Cairo',
        'English · Mariam Adel · Revision group',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      for (final widget in tester.widgetList<Text>(find.byType(Text))) {
        expect(widget.overflow, isNot(TextOverflow.ellipsis));
      }
    });
  });

  group('shared pieces', () {
    testWidgets('the verified line is a shared component', (tester) async {
      await openCenter(tester);
      // The branch's own line and one line in each of the three class cards.
      expect(find.byType(AppVerifiedLine), findsNWidgets(4));
      expect(
        find.descendant(
          of: find.byType(AppOfferingCard),
          matching: find.byType(AppVerifiedLine),
        ),
        findsNWidgets(3),
      );
    });
  });
}
