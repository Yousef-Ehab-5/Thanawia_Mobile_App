import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_location_picker.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';
import 'package:thanawia/design_system/widgets/app_subject.dart';
import 'package:thanawia/features/center_profile/presentation/center_profile_screen.dart';
import 'package:thanawia/features/explore/presentation/explore_notifier.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';
import 'package:thanawia/features/home/presentation/widgets/home_sections.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_screen.dart';
import 'package:thanawia/routing/app_router.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/location_picker.dart';
import '../../helpers/screen_size.dart';
import '../../helpers/study_fixtures.dart';

// The Home screen against the approved spec S04: content, demo labelling,
// navigation, the area picker, every state, refresh, and layout at the
// approved sizes.

const _nbsp = ' ';

/// The subjects Home shows, in order, with the Explore link each one opens.
const _subjects = [
  ('Physics', 'physics'),
  ('Chemistry', 'chemistry'),
  ('Math', 'math'),
  ('English', 'english'),
  ('Arabic', 'arabic'),
  ('Biology', 'biology'),
];

const _ainShams = StudentPreferences(
  areaId: DemoIds.ainShams,
  gradeId: DemoIds.secondary3,
);

Future<(ProviderContainer, ConfigurableListings)> _home(
  WidgetTester tester, {
  double width = 393,
  double height = 1000,
  double textScale = 1,
  StudentPreferences? preferences,
  ConfigurableListings? listings,
  bool demoContent = true,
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
    profile: DemoProfileRepository(initial: preferences ?? studentFixture()),
    demoContent: demoContent,
  );
  final container = await startThanawia(
    tester,
    overrides: overrides,
    settle: settle,
  );
  return (container, repository);
}

/// The text of a price part, whether glued with non-breaking spaces or not.
Finder _text(String value) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      widget.data != null &&
      widget.data!.replaceAll(_nbsp, ' ') == value,
);

/// What Explore received from the link Home opened (Explore applies the link,
/// then clears it from the address).
ExploreState _explore(ProviderContainer container) =>
    container.read(exploreNotifierProvider);

String _uri(ProviderContainer container) =>
    container.read(appRouterProvider).state.uri.toString();

Finder _subjectScrollable() => find
    .descendant(
      of: find.byType(HomeSubjectTiles),
      matching: find.byType(Scrollable),
    )
    .first;

Finder _tile(String name) => find.widgetWithText(AppSubjectTile, name);

Finder _tab(String label, int position) =>
    find.bySemanticsLabel('$label, tab, $position of 4');

const _omarLabel =
    'Omar Nabil, Physics, Shoubra, Cairo, 200 Egyptian pounds per session. '
    'Demo listing.';
const _centerLabel =
    'Horizon Learning Center, Shoubra branch, 2 branches. Demo listing.';
const _areaSelector = 'Area: Shoubra, Cairo. Change area';

void main() {
  setUpAll(loadBrandFonts);

  group('content (S04 §3, §4)', () {
    testWidgets('brand, area, caption, search, subjects, teachers, centers', (
      tester,
    ) async {
      await _home(tester);
      expect(find.byType(ThanawiaLogo), findsOneWidget);
      expect(find.bySemanticsLabel(_areaSelector), findsOneWidget);
      expect(find.text('Demo content'), findsOneWidget);
      expect(find.text('Teacher, subject, or center'), findsOneWidget);
      for (final (subject, _) in _subjects) {
        expect(_tile(subject), findsOneWidget, reason: subject);
      }
      expect(find.text('Explore teachers'), findsOneWidget);
      expect(find.text('Explore centers'), findsOneWidget);
      expect(find.text('Omar Nabil'), findsOneWidget);
      expect(find.text('Mariam Adel'), findsOneWidget);
      expect(
        find.text('Ahmed Hossam'),
        findsNothing,
        reason: 'two cards (H-1)',
      );
      expect(find.text('Horizon Learning Center'), findsOneWidget);
      expect(find.text('Shoubra branch · 2 branches'), findsOneWidget);
      expect(find.text('See all'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('subjects appear in curriculum order, left to right', (
      tester,
    ) async {
      await _home(tester);
      final lefts = [
        for (final (s, _) in _subjects) tester.getRect(_tile(s)).left,
      ];
      expect([...lefts]..sort(), lefts);
    });

    testWidgets('the Books section is not part of Milestone 1 (H-3)', (
      tester,
    ) async {
      await _home(tester);
      expect(find.textContaining('Books'), findsNothing);
    });

    testWidgets('no ranking or trust claims appear', (tester) async {
      await _home(tester);
      for (final word in ['Top', 'Best', 'Popular', 'Verified', 'rated']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });
  });

  group('price labels (FR-2)', () {
    testWidgets('exact when equal, "From" when prices differ', (tester) async {
      await _home(tester);
      expect(_text('EGP 200'), findsOneWidget, reason: 'Omar');
      expect(_text('From EGP 200'), findsOneWidget, reason: 'Mariam');
      expect(_text('/ session'), findsNWidgets(2));
    });

    testWidgets('card prices are spoken per session', (tester) async {
      await _home(tester);
      expect(find.bySemanticsLabel(_omarLabel), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Mariam Adel, English, Shoubra, Cairo, from 200 Egyptian pounds '
          'per session. Demo listing.',
        ),
        findsOneWidget,
      );
    });
  });

  group('demo listings are clearly labelled (D5, DS-1…DS-9)', () {
    testWidgets('every card shows "Demo" and says so to screen readers', (
      tester,
    ) async {
      await _home(tester);
      expect(find.text('Demo'), findsNWidgets(3));
      expect(find.bySemanticsLabel(_omarLabel), findsOneWidget);
      expect(find.bySemanticsLabel(_centerLabel), findsOneWidget);
    });

    testWidgets('Home offers no contact or directions actions', (tester) async {
      await _home(tester);
      for (final text in ['Call', 'WhatsApp', 'Contact', 'Directions']) {
        expect(find.textContaining(text), findsNothing, reason: text);
      }
    });

    testWidgets('the "Demo content" caption belongs to demo builds only', (
      tester,
    ) async {
      await _home(tester, demoContent: false);
      expect(find.text('Demo content'), findsNothing);
      expect(
        find.text('Demo'),
        findsNWidgets(3),
        reason: 'demo records stay labelled by their own flag',
      );
    });
  });

  group('navigation (S04 §5)', () {
    testWidgets('a teacher card opens the profile above the tabs on the branch '
        'in the area, and back returns', (tester) async {
      final (container, _) = await _home(tester);
      await tester.tap(find.bySemanticsLabel(_omarLabel));
      await tester.pumpAndSettle();

      final screen = tester.widget<TeacherProfileScreen>(
        find.byType(TeacherProfileScreen),
      );
      expect(screen.teacherId, DemoIds.omar);
      expect(screen.location, const BranchLocation(DemoIds.horizonShoubra));
      expect(find.byType(AppBottomNavigation), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(TeacherProfileScreen), findsNothing);
      expect(_uri(container), '/home');
      expect(find.text('Omar Nabil'), findsOneWidget);
    });

    testWidgets('a center card opens the profile on the matching branch', (
      tester,
    ) async {
      await _home(tester);
      await tester.tap(find.bySemanticsLabel(_centerLabel));
      await tester.pumpAndSettle();
      final screen = tester.widget<CenterProfileScreen>(
        find.byType(CenterProfileScreen),
      );
      expect(screen.centerId, DemoIds.horizon);
      expect(screen.branchId, DemoIds.horizonShoubra);
    });

    testWidgets('the search bar opens Explore with the search focused (H-4)', (
      tester,
    ) async {
      final (container, _) = await _home(tester);
      await tester.tap(
        find.bySemanticsLabel('Search teachers, subjects, or centers'),
      );
      await tester.pumpAndSettle();
      expect(_uri(container), '/explore');
      expect(_explore(container).searchFocusRequest, 1);
      expect(
        tester.getSemantics(_tab('Explore', 2)).flagsCollection.isSelected,
        Tristate.isTrue,
      );
    });

    for (final (name, id) in _subjects) {
      testWidgets('the $name tile opens Explore with $id preselected', (
        tester,
      ) async {
        final (container, _) = await _home(tester);
        await tester.ensureVisible(_tile(name));
        await tester.pumpAndSettle();
        await tester.tap(_tile(name));
        await tester.pumpAndSettle();
        expect(_uri(container), '/explore');
        expect(_explore(container).tab, ExploreTab.teachers);
        expect(_explore(container).filters.subjects, {SubjectId(id)});
      });
    }

    testWidgets('"See all" links open the matching Explore tab', (
      tester,
    ) async {
      final (container, _) = await _home(tester);
      await tester.tap(find.bySemanticsLabel('See all teachers'));
      await tester.pumpAndSettle();
      expect(_uri(container), '/explore');
      expect(_explore(container).tab, ExploreTab.teachers);

      await tester.tap(_tab('Home', 1));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('See all centers'));
      await tester.pumpAndSettle();
      expect(_uri(container), '/explore');
      expect(_explore(container).tab, ExploreTab.centers);
    });

    testWidgets('leaving and returning keeps Home as it was', (tester) async {
      final (container, _) = await _home(tester);
      await tester.tap(_tab('Schedule', 3));
      await tester.pumpAndSettle();
      await tester.tap(_tab('Home', 1));
      await tester.pumpAndSettle();
      expect(_uri(container), '/home');
      expect(find.text('Omar Nabil'), findsOneWidget);
    });
  });

  group('changing the area (§4.1, §5)', () {
    testWidgets('the picker lists governorates, then their areas', (
      tester,
    ) async {
      await _home(tester);
      await tester.tap(find.bySemanticsLabel(_areaSelector));
      await tester.pumpAndSettle();
      expect(find.text('Choose area'), findsOneWidget);
      expect(find.text('Selected: Shoubra, Cairo'), findsOneWidget);
      expect(inPicker(find.text('Cairo')), findsOneWidget);
      expect(inPicker(find.text('Qalyubia')), findsOneWidget);
      expect(pickerRow('Ain Shams'), findsNothing);

      await openGovernorate(tester, 'Cairo');
      expect(pickerRow('Shoubra'), findsOneWidget);
      expect(pickerRow('Ain Shams'), findsOneWidget);
      expect(pickerRow('Shoubra El Kheima'), findsNothing);
      expect(inPicker(find.byIcon(Icons.check)), findsOneWidget);

      await tester.tap(find.text('All governorates'));
      await tester.pumpAndSettle();
      expect(inPicker(find.text('Qalyubia')), findsOneWidget);
    });

    testWidgets('system back leaves a governorate before the picker', (
      tester,
    ) async {
      await _home(tester);
      await tester.tap(find.bySemanticsLabel(_areaSelector));
      await tester.pumpAndSettle();
      await openGovernorate(tester, 'Cairo');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(inPicker(find.text('Qalyubia')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AppLocationPicker), findsNothing);
    });

    testWidgets('search finds areas directly and by governorate', (
      tester,
    ) async {
      await _home(tester);
      await tester.tap(find.bySemanticsLabel(_areaSelector));
      await tester.pumpAndSettle();
      final field = inPicker(find.byType(TextField));
      await tester.enterText(field, 'qaly');
      await tester.pumpAndSettle();
      expect(pickerRow('Shoubra El Kheima'), findsOneWidget);
      expect(pickerRow('Ain Shams'), findsNothing);
      await tester.enterText(field, 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No area matches your search.'), findsOneWidget);
      await tester.enterText(field, 'ain sh');
      await tester.pumpAndSettle();
      await tester.tap(pickerRow('Ain Shams'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Area: Ain Shams, Cairo. Change area'),
        findsOneWidget,
      );
    });

    testWidgets('choosing an area reloads Home and announces it', (
      tester,
    ) async {
      await _home(tester);
      await tester.tap(find.bySemanticsLabel(_areaSelector));
      await tester.pumpAndSettle();
      await chooseInPicker(tester, 'Ain Shams, Cairo', settle: false);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Showing results for Ain Shams, Cairo'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Area: Ain Shams, Cairo. Change area'),
        findsOneWidget,
      );
      expect(find.text('Ahmed Hossam'), findsOneWidget);
      expect(find.text('Omar Nabil'), findsNothing);
      expect(find.text('Ain Shams branch · 2 branches'), findsOneWidget);
    });

    testWidgets('the picker sits above the floating navigation bar', (
      tester,
    ) async {
      await _home(tester);
      await tester.tap(find.bySemanticsLabel(_areaSelector));
      await tester.pumpAndSettle();
      // A row where the bar lies must still reach the sheet, not the bar.
      final bar = tester.getRect(find.byType(AppBottomNavigation));
      final row = Offset(bar.center.dx, bar.center.dy);
      final hits = tester.hitTestOnBinding(row).path.map((e) => e.target);
      final sheet = tester.renderObject(find.byType(AppSheet));
      expect(hits, contains(sheet));
    });

    testWidgets('closing the picker changes nothing', (tester) async {
      await _home(tester);
      await tester.tap(find.bySemanticsLabel(_areaSelector));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close area options'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(_areaSelector), findsOneWidget);
      expect(find.textContaining('Showing results'), findsNothing);
    });
  });

  group('states (§6)', () {
    testWidgets('loading: skeletons and one announcement per section', (
      tester,
    ) async {
      final gate = Completer<void>();
      await _home(tester, hold: gate.future, settle: false);
      // The sections are still waiting on the gate.
      expect(find.byType(AppTeacherGridCardSkeleton), findsNWidgets(2));
      expect(find.byType(AppCoverCardSkeleton), findsOneWidget);
      expect(find.bySemanticsLabel('Loading teachers'), findsOneWidget);
      expect(find.bySemanticsLabel('Loading centers'), findsOneWidget);
      expect(
        find.byType(ThanawiaLogo),
        findsOneWidget,
        reason: 'bar shows at once',
      );
      expect(
        find.text('Physics'),
        findsOneWidget,
        reason: 'subjects load alone',
      );
      expect(find.byType(AppSkeleton), findsWidgets);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AppTeacherGridCardSkeleton), findsNothing);
      expect(find.text('Omar Nabil'), findsOneWidget);
    });

    testWidgets('empty area: inline cards, no See all, a way to change area', (
      tester,
    ) async {
      final (container, _) = await _home(
        tester,
        preferences: const StudentPreferences(
          areaId: DemoIds.shoubraElKheima,
          gradeId: DemoIds.secondary3,
        ),
      );
      expect(
        find.text('No teachers listed in Shoubra El Kheima yet'),
        findsOne,
      );
      expect(find.text('No centers listed in Shoubra El Kheima yet'), findsOne);
      expect(
        find.text(
          "We're adding verified teachers. Try another area or explore all "
          'teachers.',
        ),
        findsOneWidget,
      );
      expect(find.text('Try another area or explore all centers.'), findsOne);
      expect(find.text('See all'), findsNothing);
      expect(
        find.text('Explore teachers'),
        findsOneWidget,
        reason: 'header stays',
      );
      expect(find.text('Change area'), findsOneWidget);

      await tester.tap(find.text('Explore all teachers'));
      await tester.pumpAndSettle();
      expect(_uri(container), '/explore');
      expect(_explore(container).tab, ExploreTab.teachers);
      expect(_explore(container).filters.areaId, isNull);
    });

    testWidgets('"Explore all centers" opens the Centers tab without an area', (
      tester,
    ) async {
      final (container, _) = await _home(
        tester,
        preferences: const StudentPreferences(
          areaId: DemoIds.shoubraElKheima,
          gradeId: DemoIds.secondary3,
        ),
      );
      await tester.ensureVisible(find.text('Explore all centers'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Explore all centers'));
      await tester.pumpAndSettle();
      expect(_uri(container), '/explore');
      expect(_explore(container).tab, ExploreTab.centers);
      expect(_explore(container).filters.areaId, isNull);
    });

    testWidgets('"Change area" opens the picker', (tester) async {
      await _home(
        tester,
        preferences: const StudentPreferences(
          areaId: DemoIds.shoubraElKheima,
          gradeId: DemoIds.secondary3,
        ),
      );
      await tester.ensureVisible(find.text('Change area'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change area'));
      await tester.pumpAndSettle();
      expect(find.text('Choose area'), findsOneWidget);
    });

    testWidgets('no area chosen: a prompt instead of listings (§6.4)', (
      tester,
    ) async {
      await _home(
        tester,
        preferences: const StudentPreferences(gradeId: DemoIds.secondary3),
      );
      expect(find.text('Choose your area'), findsOneWidget);
      expect(
        find.text('Pick your area to see teachers and centers near you.'),
        findsOneWidget,
      );
      expect(find.text('Omar Nabil'), findsNothing);
      expect(
        find.bySemanticsLabel('Choose area'),
        findsNWidgets(2),
        reason: 'the selector and the prompt button both read "Choose area"',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Choose area'));
      await tester.pumpAndSettle();
      await openGovernorate(tester, 'Cairo');
      expect(pickerRow('Ain Shams'), findsOneWidget);
    });

    testWidgets('one failed section shows its own error and can retry', (
      tester,
    ) async {
      final listings = ConfigurableListings(demoListings())
        ..teachersFailure = const UnexpectedFailure('boom');
      await _home(tester, listings: listings);
      expect(find.text("Couldn't load teachers"), findsOneWidget);
      expect(find.text('Horizon Learning Center'), findsOneWidget);
      expect(find.text('Physics'), findsOneWidget);

      listings.teachersFailure = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load teachers"), findsNothing);
      expect(find.text('Omar Nabil'), findsOneWidget);
    });

    testWidgets('every section failed: a full-page error, subjects stay', (
      tester,
    ) async {
      final listings = ConfigurableListings(demoListings())
        ..teachersFailure = const UnexpectedFailure('boom')
        ..centersFailure = const UnexpectedFailure('boom');
      await _home(tester, listings: listings);
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(
        find.text("We couldn't load your home page. Please try again."),
        findsOneWidget,
      );
      expect(_tile('Physics'), findsOneWidget);
      expect(find.text('Explore teachers'), findsNothing);

      listings
        ..teachersFailure = null
        ..centersFailure = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Omar Nabil'), findsOneWidget);
    });

    testWidgets('offline: asks to check the connection and never claims saved '
        'results', (tester) async {
      final listings = ConfigurableListings(demoListings())
        ..teachersFailure = const OfflineFailure()
        ..centersFailure = const OfflineFailure();
      await _home(tester, listings: listings);
      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.textContaining('saved on this device'), findsNothing);
      expect(find.textContaining('Showing results saved'), findsNothing);
      expect(_tile('Physics'), findsOneWidget);
    });
  });

  group('pull to refresh (§6.2)', () {
    testWidgets('a failed refresh keeps the content and says so', (
      tester,
    ) async {
      final (_, listings) = await _home(tester);
      listings.centersFailure = const OfflineFailure();
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, 400),
        1500,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't refresh. Showing earlier results."),
        findsOneWidget,
      );
      expect(find.text('Horizon Learning Center'), findsOneWidget);
      expect(find.text('Omar Nabil'), findsOneWidget);
    });
  });

  group('tapping the Home tab on Home (§4.8)', () {
    testWidgets('scrolls back to the top', (tester) async {
      await _home(tester, height: 560);
      final scrollable = find.byType(Scrollable).first;
      await tester.fling(scrollable, const Offset(0, -600), 2000);
      await tester.pumpAndSettle();
      double offset() =>
          tester.state<ScrollableState>(scrollable).position.pixels;
      expect(offset(), greaterThan(0));

      await tester.tap(_tab('Home', 1));
      await tester.pumpAndSettle();
      expect(offset(), 0);
    });
  });

  group('accessibility', () {
    testWidgets('screen-reader labels for the controls (§8)', (tester) async {
      await _home(tester);
      expect(find.bySemanticsLabel(_areaSelector), findsOneWidget);
      expect(
        find.bySemanticsLabel('Search teachers, subjects, or centers'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('See all teachers'), findsOneWidget);
      expect(find.bySemanticsLabel('See all centers'), findsOneWidget);
    });

    testWidgets('section titles are headings', (tester) async {
      await _home(tester);
      for (final title in ['Explore teachers', 'Explore centers']) {
        final node = tester.getSemantics(find.text(title));
        expect(
          node.getSemanticsData().flagsCollection.isHeader,
          isTrue,
          reason: title,
        );
      }
    });

    testWidgets('keyboard: Tab reaches the area, then the search; Enter opens '
        'Explore', (tester) async {
      final (container, _) = await _home(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      Tristate focused(String label) => tester
          .getSemantics(find.bySemanticsLabel(label))
          .flagsCollection
          .isFocused;

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused(_areaSelector), Tristate.isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      const search = 'Search teachers, subjects, or centers';
      expect(focused(search), Tristate.isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_uri(container), '/explore');
      expect(_explore(container).searchFocusRequest, 1);
    });
  });

  group('layout (§7)', () {
    for (final width in [393.0, 360.0]) {
      testWidgets('${width.round()} dp: two teacher cards share a row with '
          'equal heights and aligned prices', (tester) async {
        await _home(tester, width: width);
        final cards = find.byType(AppTeacherGridCard);
        final omar = tester.getRect(cards.first);
        final mariam = tester.getRect(cards.last);
        expect(omar.top, mariam.top);
        expect(omar.height, mariam.height);
        final prices = find.byType(AppPriceTag);
        expect(
          tester.getRect(prices.first).bottom,
          tester.getRect(prices.last).bottom,
          reason: 'prices line up at the bottom',
        );
        expect(tester.takeException(), isNull);
      });
    }

    for (final (width, scale) in [(320.0, 1.0), (393.0, 1.3), (320.0, 2.0)]) {
      testWidgets('${width.round()} dp, ${(scale * 100).round()}% text: one '
          'column of teacher cards', (tester) async {
        await _home(tester, width: width, textScale: scale);
        final cards = find.byType(AppTeacherGridCard);
        expect(
          tester.getRect(cards.last).top,
          greaterThanOrEqualTo(tester.getRect(cards.first).bottom),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('130% as Android reports it (1.2999999…) is large text: one '
        'column', (tester) async {
      await _home(tester, textScale: 1.2999999523162842);
      final cards = find.byType(AppTeacherGridCard);
      expect(
        tester.getRect(cards.last).top,
        greaterThanOrEqualTo(tester.getRect(cards.first).bottom),
      );
      expect(tester.takeException(), isNull);
    });

    bool scrollsSideways() => find
        .byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        )
        .evaluate()
        .isNotEmpty;

    ConfigurableListings withSubjects(List<Subject> subjects) =>
        ConfigurableListings(demoListings(subjects: subjects));

    // Equal tiles only when every label fits on one line in one (with the
    // 8 dp side padding that is three subjects at 393 dp).
    final three = [
      for (final s in approvedDemoData().subjects)
        if (const {'physics', 'math', 'english'}.contains(s.id.value)) s,
    ];

    testWidgets('a few subjects fill the row equally on a standard phone', (
      tester,
    ) async {
      await _home(tester, listings: withSubjects(three));
      expect(scrollsSideways(), isFalse);
      final widths = [
        for (final s in ['Physics', 'Math', 'English'])
          tester.getSize(_tile(s)).width,
      ];
      expect(widths.every((w) => (w - widths.first).abs() < 0.5), isTrue);
    });

    for (final (width, scale) in [
      for (final w in [393.0, 360.0, 320.0])
        for (final t in [1.0, 1.3, 2.0]) (w, t),
    ]) {
      testWidgets('six subjects scroll sideways at ${width.round()} dp, '
          '${(scale * 100).round()}% text: whole labels, 8 dp padding, '
          'targets of at least 48 dp, with a scroll bar', (tester) async {
        await _home(tester, width: width, textScale: scale);
        expect(scrollsSideways(), isTrue);
        expect(find.byKey(const Key('subjectScrollTrack')), findsOneWidget);
        final heights = <double>[];
        for (final (s, _) in _subjects) {
          final size = tester.getSize(_tile(s));
          expect(size.width, greaterThanOrEqualTo(84), reason: s);
          expect(size.height, greaterThanOrEqualTo(48), reason: s);
          final label = find.descendant(of: _tile(s), matching: find.text(s));
          heights.add(tester.getSize(label).height);
          // The label plus 8 dp on each side fits the tile: nothing is clipped.
          expect(
            tester.getSize(label).width + 16,
            lessThanOrEqualTo(size.width + 0.5),
            reason: s,
          );
        }
        // A label that broke mid-word would be taller than the others.
        expect(
          heights.every((h) => (h - heights.first).abs() < 0.5),
          isTrue,
          reason: '$heights',
        );
        // More subjects are off-screen to the right.
        expect(
          tester
              .state<ScrollableState>(_subjectScrollable())
              .position
              .extentAfter,
          greaterThan(0),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a subject added to the catalog needs no change to Home', (
      tester,
    ) async {
      final extra = [
        ...approvedDemoData().subjects,
        Subject(
          id: const SubjectId('geography'),
          name: 'Geography',
          curriculumOrder: 7,
        ),
        Subject(
          id: const SubjectId('history'),
          name: 'History',
          curriculumOrder: 8,
          iconKey: 'a-key-the-app-does-not-know',
        ),
      ];
      final (container, _) = await _home(tester, listings: withSubjects(extra));
      expect(_tile('Geography'), findsOneWidget);
      expect(_tile('History'), findsOneWidget);
      // The neutral school icon for subjects without a known icon key.
      expect(
        find.descendant(
          of: find.byType(AppSubjectTile),
          matching: find.byIcon(Icons.school_outlined),
        ),
        findsNWidgets(2),
      );
      await tester.ensureVisible(_tile('Geography'));
      await tester.pumpAndSettle();
      await tester.tap(_tile('Geography'));
      await tester.pumpAndSettle();
      expect(_uri(container), '/explore');
      expect(_explore(container).filters.subjects, {
        const SubjectId('geography'),
      });
    });

    testWidgets('the scroll track sits under the tiles and its thumb follows '
        'the row', (tester) async {
      await _home(tester);
      final track = find.byKey(const Key('subjectScrollTrack'));
      final thumb = find.byKey(const Key('subjectScrollThumb'));
      expect(track, findsOneWidget);
      final tiles = tester.getRect(_tile('Physics'));
      expect(tester.getRect(track).top, greaterThanOrEqualTo(tiles.bottom));
      final before = tester.getRect(thumb);
      expect(before.left, tester.getRect(track).left);
      expect(before.width, lessThan(tester.getRect(track).width));

      await tester.drag(_subjectScrollable(), const Offset(-600, 0));
      await tester.pumpAndSettle();
      final after = tester.getRect(thumb);
      expect(after.left, greaterThan(before.left));
      expect(after.right, closeTo(tester.getRect(track).right, 0.5));
    });

    testWidgets('no scroll track when the tiles fit', (tester) async {
      await _home(tester, listings: withSubjects(three));
      expect(find.byKey(const Key('subjectScrollTrack')), findsNothing);
    });

    testWidgets('each subject has its own icon', (tester) async {
      await _home(tester);
      final glyphs = [
        for (final (s, _) in _subjects)
          tester
              .widget<AppSubjectIcon>(
                find.descendant(
                  of: _tile(s),
                  matching: find.byType(AppSubjectIcon),
                ),
              )
              .glyph,
      ];
      expect(glyphs, [
        AppSubjectGlyph.physics,
        AppSubjectGlyph.chemistry,
        AppSubjectGlyph.math,
        AppSubjectGlyph.english,
        AppSubjectGlyph.arabic,
        AppSubjectGlyph.biology,
      ]);
      expect(find.byIcon(Icons.history_edu_outlined), findsOneWidget);
      expect(find.byIcon(Icons.biotech_outlined), findsOneWidget);
    });

    group('one or two teachers', () {
      testWidgets('exactly one teacher: a full-width list card, no empty '
          'half row', (tester) async {
        await _home(tester, preferences: _ainShams);
        expect(find.text('Ahmed Hossam'), findsOneWidget);
        expect(find.byType(AppTeacherGridCard), findsNothing);
        final card = tester.getRect(find.byType(AppTeacherListCard));
        expect(card.left, 16);
        expect(card.right, 393 - 16);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the single card opens the teacher profile', (tester) async {
        final (container, _) = await _home(tester, preferences: _ainShams);
        await tester.tap(find.text('Ahmed Hossam'));
        await tester.pumpAndSettle();
        expect(_uri(container), startsWith('/teachers/'));
        expect(find.byType(TeacherProfileScreen), findsOneWidget);
      });

      testWidgets('two teachers keep the two-column grid', (tester) async {
        await _home(tester);
        expect(find.byType(AppTeacherGridCard), findsNWidgets(2));
        expect(find.byType(AppTeacherListCard), findsNothing);
      });

      for (final (width, scale) in [
        for (final w in [393.0, 360.0, 320.0])
          for (final t in [1.0, 1.3, 2.0]) (w, t),
      ]) {
        testWidgets('one teacher at ${width.round()} dp, '
            '${(scale * 100).round()}% text: no overflow, full width', (
          tester,
        ) async {
          await _home(
            tester,
            width: width,
            textScale: scale,
            preferences: _ainShams,
          );
          final card = tester.getRect(find.byType(AppTeacherListCard));
          expect(card.width, closeTo(width - 32, 0.5));
          expect(tester.takeException(), isNull);
        });
      }
    });

    testWidgets('the area selector wraps below the brand when they do not fit '
        '(S04 §4.1)', (tester) async {
      await _home(tester, width: 320, textScale: 2);
      final brand = tester.getRect(find.byType(ThanawiaLogo));
      final selector = tester.getRect(find.bySemanticsLabel(_areaSelector));
      expect(selector.top, greaterThanOrEqualTo(brand.bottom));
      expect(selector.left, lessThan(brand.right + 1));
    });

    for (final width in [393.0, 360.0, 320.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        final size = '${width.round()} dp, ${(scale * 100).round()}% text';

        testWidgets('no overflow, and the last item scrolls above the '
            'floating bar at $size', (tester) async {
          await _home(tester, width: width, height: 640, textScale: scale);
          expect(tester.takeException(), isNull);
          await tester.fling(
            find.byType(Scrollable).first,
            const Offset(0, -6000),
            6000,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final barTop = tester.getRect(find.byType(AppBottomNavigation)).top;
          expect(
            tester.getRect(find.byType(AppCenterCoverCard)).bottom,
            lessThanOrEqualTo(barTop),
          );
        });

        testWidgets('tap targets, labels and contrast at $size', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          await _home(tester, width: width, textScale: scale);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      }
    }
  });
}
