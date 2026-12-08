import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/features/center_profile/presentation/center_profile_screen.dart';
import 'package:thanawia/features/explore/presentation/explore_notifier.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';
import 'package:thanawia/features/home/presentation/home_screen.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_screen.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/location_picker.dart';
import '../../helpers/screen_size.dart';

// The Explore screen against the approved spec S05: content, search, the
// Teachers / Centers switch, filters and sort, every state, navigation to the
// profiles, the links from Home, and layout at the approved sizes.

const _shoubra = StudentPreferences(
  areaId: DemoIds.shoubra,
  gradeId: DemoIds.secondary3,
);

/// Starts the app and opens the Explore tab.
Future<(ProviderContainer, ConfigurableListings)> openExplore(
  WidgetTester tester, {
  double width = 393,
  double height = 1000,
  double textScale = 1,
  StudentPreferences preferences = _shoubra,
  ConfigurableListings? listings,
  Future<void>? hold,
  int pageSize = 20,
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
  final List<Override> overrides = [
    ...demoOverrides(
      listings: repository,
      profile: DemoProfileRepository(initial: preferences),
    ),
    explorePageSizeProvider.overrideWithValue(pageSize),
  ];
  final container = await startThanawia(
    tester,
    overrides: overrides,
    settle: settle,
  );
  await tester.tap(_tab('Explore', 2));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return (container, repository);
}

/// The text of a price part, whether glued with non-breaking spaces or not.
Finder _text(String value) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      widget.data != null &&
      widget.data!.replaceAll(' ', ' ') == value,
);

/// Starts the app on Home at 393 × 1000 dp (for the links into Explore).
Future<ProviderContainer> _startOnHome(WidgetTester tester) {
  setPhoneScreen(tester, widthDp: 393, heightDp: 1000);
  return startThanawia(tester);
}

Finder _tab(String label, int position) =>
    find.bySemanticsLabel('$label, tab, $position of 4');

Finder _segment(String label, int position) =>
    find.bySemanticsLabel('$label, tab, $position of 2');

String _uri(ProviderContainer container) =>
    container.read(appRouterProvider).state.uri.toString();

ExploreState _state(ProviderContainer container) =>
    container.read(exploreNotifierProvider);

Finder get _teacherCards => find.byType(AppTeacherListCard);
Finder get _centerCards => find.byType(AppCenterListCard);
Finder get _searchField => find.byType(TextField);
Finder get _filterButton => find.byType(AppFilterButton);
Finder get _sortButton => find.byType(AppSortButton);
Finder _chip(String label) => find.widgetWithText(AppActiveFilterChip, label);
Finder _choice(String label) => find.widgetWithText(AppChoiceChip, label);

/// Types into the search field and waits out the 300 ms pause.
Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(_searchField, text);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

Future<void> _openFilters(WidgetTester tester) async {
  await tester.tap(_filterButton);
  await tester.pumpAndSettle();
}

/// Opens the filter's location picker and chooses [label].
Future<void> _pickArea(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.byType(AppSelectorField));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(AppSelectorField));
  await tester.pumpAndSettle();
  await chooseInPicker(tester, label);
}

/// What the filter's area field shows.
String _areaValue(WidgetTester tester) =>
    tester.widget<AppSelectorField>(find.byType(AppSelectorField)).value;

Future<void> _applyFilters(
  WidgetTester tester,
  List<String> choose, {
  required String show,
}) async {
  await _openFilters(tester);
  for (final label in choose) {
    await tester.ensureVisible(_choice(label));
    await tester.tap(_choice(label));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(show));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  group('content (S05 §3, §4)', () {
    testWidgets('title, caption, tabs, search, controls, results line, cards', (
      tester,
    ) async {
      await openExplore(tester);
      expect(find.text('Explore'), findsWidgets);
      expect(find.text('Demo content'), findsOneWidget);
      expect(_segment('Teachers', 1), findsOneWidget);
      expect(_segment('Centers', 2), findsOneWidget);
      expect(find.text('Teacher, subject, or center'), findsOneWidget);
      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('Sort: Most relevant'), findsOneWidget);
      expect(find.text('3 teachers in Shoubra · Secondary 3'), findsOneWidget);
      expect(_teacherCards, findsNWidgets(3));
      for (final name in ['Omar Nabil', 'Mariam Adel', 'Ahmed Hossam']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      expect(find.byType(AppActiveFilterChip), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the page heading is a heading; Teachers is selected', (
      tester,
    ) async {
      await openExplore(tester);
      final title = tester.getSemantics(find.text('Explore').first);
      expect(title.getSemanticsData().flagsCollection.isHeader, isTrue);
      expect(
        tester.getSemantics(_segment('Teachers', 1)).flagsCollection.isSelected,
        Tristate.isTrue,
      );
    });

    testWidgets(
      'teacher cards: price, area, mode, Demo chip and spoken label',
      (tester) async {
        await openExplore(tester);
        expect(find.text('Demo'), findsNWidgets(3));
        expect(find.text('In-person & Online'), findsNWidgets(2));
        expect(find.text('Shoubra, Cairo · +1 more'), findsOneWidget);
        expect(
          find.bySemanticsLabel(
            'Omar Nabil, Physics, Shoubra, Cairo, In-person and Online, '
            '200 Egyptian pounds per session. Demo listing.',
          ),
          findsOneWidget,
        );
        // The "From" price when the matching prices differ (FR-2).
        expect(find.textContaining('From EGP'), findsOneWidget);
      },
    );

    testWidgets('demo listings show no contact actions or invented claims', (
      tester,
    ) async {
      await openExplore(tester);
      for (final word in [
        'Call',
        'WhatsApp',
        'Directions',
        'Verified',
        'rating',
      ]) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });

    testWidgets('the Centers tab shows the center with its subjects', (
      tester,
    ) async {
      await openExplore(tester);
      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      expect(_centerCards, findsOneWidget);
      expect(_teacherCards, findsNothing);
      expect(find.text('Horizon Learning Center'), findsOneWidget);
      expect(find.text('2 branches'), findsOneWidget);
      expect(find.text('Physics · Math · English'), findsOneWidget);
      expect(find.text('1 center in Shoubra · Secondary 3'), findsOneWidget);
      expect(find.text('Center, area, or subject'), findsOneWidget);
      expect(find.text('Demo'), findsOneWidget);
    });

    testWidgets('only the matching branch\'s area and subjects (R-2)', (
      tester,
    ) async {
      await openExplore(
        tester,
        preferences: const StudentPreferences(
          areaId: DemoIds.ainShams,
          gradeId: DemoIds.secondary3,
        ),
      );
      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      expect(find.text('Ain Shams, Cairo · +1 more'), findsOneWidget);
      expect(find.text('Math'), findsOneWidget);
    });
  });

  group('search (S05 §4.3)', () {
    testWidgets(
      'results update 300 ms after typing pauses, from 2 characters',
      (tester) async {
        final (_, repository) = await openExplore(tester);
        final before = repository.teacherRequests.length;

        await tester.enterText(_searchField, 'p');
        await tester.pump(const Duration(milliseconds: 400));
        expect(repository.teacherRequests.length, before);
        expect(_teacherCards, findsNWidgets(3));

        await tester.enterText(_searchField, 'ph');
        await tester.pump(const Duration(milliseconds: 250));
        expect(_teacherCards, findsNWidgets(3), reason: 'still within 300 ms');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(_teacherCards, findsOneWidget);
        expect(find.text('Omar Nabil'), findsOneWidget);
        expect(
          find.text('1 teacher in Shoubra · Secondary 3 matching “ph”'),
          findsOneWidget,
        );
      },
    );

    testWidgets('the clear button empties the search and restores the list', (
      tester,
    ) async {
      await openExplore(tester);
      await _search(tester, 'phys');
      expect(_teacherCards, findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(_teacherCards, findsNWidgets(3));
      expect(tester.widget<TextField>(_searchField).controller!.text, '');
    });

    testWidgets('the search text survives switching tabs', (tester) async {
      await openExplore(tester);
      await _search(tester, 'horizon');
      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(_searchField).controller!.text,
        'horizon',
      );
      expect(_centerCards, findsOneWidget);
    });

    testWidgets('the screen-reader label names what is searched', (
      tester,
    ) async {
      await openExplore(tester);
      // The field's own hint is read after the label.
      expect(
        find.bySemanticsLabel(RegExp('^Search teachers, subjects, or centers')),
        findsOneWidget,
      );
      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp('^Search centers, areas, or subjects')),
        findsOneWidget,
      );
    });

    testWidgets('the hint becomes "Search" when it does not fit', (
      tester,
    ) async {
      await openExplore(tester, width: 320, textScale: 2);
      expect(find.text('Search'), findsOneWidget);
      expect(find.text('Teacher, subject, or center'), findsNothing);
    });
  });

  group('filter sheet (S05 §4.7, S06)', () {
    testWidgets('lists the groups; teacher-only groups only on Teachers', (
      tester,
    ) async {
      await openExplore(tester);
      await _openFilters(tester);
      expect(find.text('Filters'), findsOneWidget);
      for (final group in [
        'Subject',
        'Grade',
        'Area',
        'Teaching mode',
        'Max price per session',
        'Day',
      ]) {
        expect(find.text(group), findsOneWidget, reason: group);
      }
      expect(find.text('Any'), findsOneWidget);
      expect(find.text('EGP 150'), findsOneWidget);
      expect(find.text('Saturday'), findsOneWidget);
      expect(
        find.text(
          'Applies to per-session prices. Classes priced per month are hidden '
          'while a max price is set.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close filters'));
      await tester.pumpAndSettle();

      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      await _openFilters(tester);
      expect(find.text('Teaching mode'), findsNothing);
      expect(find.text('Max price per session'), findsNothing);
      expect(find.text('Day'), findsOneWidget);
    });

    testWidgets('the profile area and grade are selected at first', (
      tester,
    ) async {
      await openExplore(tester);
      await _openFilters(tester);
      Tristate selected(String label) =>
          tester.getSemantics(_choice(label)).flagsCollection.isSelected;
      expect(_areaValue(tester), 'Shoubra, Cairo');
      expect(selected('Secondary 3'), Tristate.isTrue);
      expect(selected('Any'), Tristate.isTrue);
    });

    testWidgets('the live count follows the draft; "Show" applies it', (
      tester,
    ) async {
      await openExplore(tester);
      await _openFilters(tester);
      expect(find.text('Show 3 teachers'), findsOneWidget);
      await tester.tap(_choice('Physics'));
      await tester.pumpAndSettle();
      expect(find.text('Show 1 teacher'), findsOneWidget);
      // Nothing changed behind the sheet yet.
      expect(_teacherCards, findsNWidgets(3));
      await tester.tap(find.text('Show 1 teacher'));
      await tester.pumpAndSettle();
      expect(find.text('Filters'), findsNothing);
      expect(_teacherCards, findsOneWidget);
      expect(_chip('Physics'), findsOneWidget);
      expect(find.text('Filter · 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Filter, 1 active'), findsOneWidget);
    });

    testWidgets('closing, the scrim and Android back discard the draft', (
      tester,
    ) async {
      await openExplore(tester);
      await _openFilters(tester);
      await tester.tap(_choice('Math'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close filters'));
      await tester.pumpAndSettle();
      expect(find.byType(AppActiveFilterChip), findsNothing);
      expect(_teacherCards, findsNWidgets(3));

      // Reopening shows no leftover choice.
      await _openFilters(tester);
      expect(
        tester.getSemantics(_choice('Math')).flagsCollection.isSelected,
        Tristate.isFalse,
      );
      await tester.tapAt(const Offset(200, 40)); // the scrim
      await tester.pumpAndSettle();
      expect(find.text('Filters'), findsNothing);

      await _openFilters(tester);
      await tester.tap(_choice('Math'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Filters'), findsNothing);
      expect(find.byType(AppActiveFilterChip), findsNothing);
    });

    testWidgets('no match: the button is disabled and says so', (tester) async {
      await openExplore(tester);
      await _openFilters(tester);
      await tester.tap(_choice('Chemistry'));
      await tester.pumpAndSettle();
      expect(find.text('No matching teachers'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('No matching teachers'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('Reset returns the draft to the defaults', (tester) async {
      await openExplore(tester);
      await _openFilters(tester);
      await tester.tap(_choice('Math'));
      await _pickArea(tester, 'All areas');
      await tester.tap(find.widgetWithText(OutlinedButton, 'Reset'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(_choice('Math')).flagsCollection.isSelected,
        Tristate.isFalse,
      );
      expect(_areaValue(tester), 'Shoubra, Cairo');
    });

    testWidgets('mode, price and day filters apply together (AND)', (
      tester,
    ) async {
      await openExplore(tester);
      await _applyFilters(tester, [
        'Online',
        'Saturday',
      ], show: 'Show 1 teacher');
      expect(find.text('Ahmed Hossam'), findsOneWidget);
      expect(_chip('Online'), findsOneWidget);
      expect(_chip('Saturday'), findsOneWidget);
      expect(find.text('Filter · 2'), findsOneWidget);
      // Online only: one "Online" row replaces the area and mode rows (R-4).
      expect(_text('EGP 900'), findsOneWidget);
      expect(_text('/ month'), findsOneWidget);
    });

    testWidgets('changing the area creates a chip; removing it restores', (
      tester,
    ) async {
      await openExplore(tester);
      await _openFilters(tester);
      await _pickArea(tester, 'All areas');
      await tester.tap(find.text('Show 3 teachers'));
      await tester.pumpAndSettle();
      expect(_chip('All areas'), findsOneWidget);
      expect(
        find.text('3 teachers in all areas · Secondary 3'),
        findsOneWidget,
      );
      await tester.tap(_chip('All areas'));
      await tester.pumpAndSettle();
      expect(find.byType(AppActiveFilterChip), findsNothing);
      expect(find.text('3 teachers in Shoubra · Secondary 3'), findsOneWidget);
    });
  });

  group('active-filter chips (S05 §4.5)', () {
    testWidgets('each chip removes its filter; Reset removes them all', (
      tester,
    ) async {
      await openExplore(tester);
      await _applyFilters(tester, ['Physics', 'Math'], show: 'Show 2 teachers');
      expect(find.text('Filter · 2'), findsOneWidget);
      expect(find.bySemanticsLabel('Remove filter: Physics'), findsOneWidget);
      await tester.tap(_chip('Physics'));
      await tester.pumpAndSettle();
      expect(find.text('Filter · 1'), findsOneWidget);
      expect(_teacherCards, findsOneWidget);

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.byType(AppActiveFilterChip), findsNothing);
      expect(find.text('Filter'), findsOneWidget);
      expect(_teacherCards, findsNWidgets(3));
    });
  });

  group('sort sheet (S05 §4.8)', () {
    testWidgets('lists the options with the current one checked', (
      tester,
    ) async {
      await openExplore(tester);
      await tester.tap(_sortButton);
      await tester.pumpAndSettle();
      expect(find.text('Sort by'), findsOneWidget);
      for (final option in [
        'Most relevant',
        'Price: low to high',
        'Price: high to low',
        'Recently verified',
        'Name (A–Z)',
      ]) {
        expect(find.text(option), findsWidgets, reason: option);
      }
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(find.textContaining('Top rated'), findsNothing);
      expect(find.textContaining('Popular'), findsNothing);
      expect(find.textContaining('Nearest'), findsNothing);
    });

    testWidgets('choosing an option applies it and closes the sheet', (
      tester,
    ) async {
      await openExplore(tester);
      await tester.tap(_sortButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name (A–Z)'));
      await tester.pumpAndSettle();
      expect(find.text('Sort by'), findsNothing);
      expect(find.text('Sort: Name (A–Z)'), findsOneWidget);
      final names = [
        for (final card in tester.widgetList<AppTeacherListCard>(_teacherCards))
          card.name,
      ];
      expect(names, ['Ahmed Hossam', 'Mariam Adel', 'Omar Nabil']);
    });

    testWidgets('price sorting; centers have no price options', (tester) async {
      await openExplore(tester);
      await tester.tap(_sortButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Price: high to low'));
      await tester.pumpAndSettle();
      expect(
        tester.widgetList<AppTeacherListCard>(_teacherCards).first.name,
        'Ahmed Hossam',
      );
      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      expect(find.text('Sort: Most relevant'), findsOneWidget);
      await tester.tap(_sortButton);
      await tester.pumpAndSettle();
      expect(find.text('Price: low to high'), findsNothing);
      expect(find.text('Recently verified'), findsOneWidget);
    });

    testWidgets('closing the sheet changes nothing', (tester) async {
      await openExplore(tester);
      await tester.tap(_sortButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close sort options'));
      await tester.pumpAndSettle();
      expect(find.text('Sort: Most relevant'), findsOneWidget);
    });
  });

  group('states (S05 §6)', () {
    testWidgets('loading: four skeleton cards and a skeleton results line', (
      tester,
    ) async {
      final gate = Completer<void>();
      await openExplore(tester, hold: gate.future, settle: false);
      expect(find.byType(AppListCardSkeleton), findsNWidgets(4));
      expect(find.bySemanticsLabel('Loading teachers'), findsOneWidget);
      expect(find.textContaining('teachers in'), findsNothing);
      // The controls stay usable.
      expect(_filterButton, findsOneWidget);
      expect(_searchField, findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(_teacherCards, findsNWidgets(3));
    });

    testWidgets('loading on the Centers tab is announced for centers', (
      tester,
    ) async {
      final gate = Completer<void>();
      final (_, repository) = await openExplore(tester);
      repository.hold = gate.future;
      await tester.tap(_segment('Centers', 2));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.bySemanticsLabel('Loading centers'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('error: "Couldn\'t load teachers" and Try again', (
      tester,
    ) async {
      final repository = ConfigurableListings(
        demoListings(),
        teachersFailure: const UnexpectedFailure('boom'),
      );
      await openExplore(tester, listings: repository);
      expect(find.text("Couldn't load teachers"), findsOneWidget);
      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('teachers in'), findsNothing);
      repository.teachersFailure = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(_teacherCards, findsNWidgets(3));
    });

    testWidgets('error on the Centers tab names centers', (tester) async {
      final repository = ConfigurableListings(
        demoListings(),
        centersFailure: const UnexpectedFailure('boom'),
      );
      await openExplore(tester, listings: repository);
      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load centers"), findsOneWidget);
    });

    testWidgets('offline: nothing is saved, and the page does not claim it', (
      tester,
    ) async {
      final repository = ConfigurableListings(
        demoListings(),
        teachersFailure: const OfflineFailure(),
      );
      await openExplore(tester, listings: repository);
      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.textContaining('saved'), findsNothing);
      repository.teachersFailure = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(_teacherCards, findsNWidgets(3));
    });

    testWidgets('no results for the search: "Clear search" restores', (
      tester,
    ) async {
      await openExplore(tester);
      await _search(tester, 'zzz');
      expect(find.text('No results for “zzz”'), findsOneWidget);
      expect(
        find.text('Check the spelling or try a different subject.'),
        findsOneWidget,
      );
      expect(find.textContaining('teachers in'), findsNothing);
      await tester.tap(find.text('Clear search'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(_teacherCards, findsNWidgets(3));
      expect(tester.widget<TextField>(_searchField).controller!.text, '');
    });

    testWidgets('no results for the filters: "Clear filters" restores', (
      tester,
    ) async {
      await openExplore(tester);
      await _openFilters(tester);
      await tester.tap(_choice('Chemistry'));
      await tester.pumpAndSettle();
      // The button is disabled for 0 results, so open from a link instead.
      await tester.tap(find.byTooltip('Close filters'));
      await tester.pumpAndSettle();
      final (container, _) = (
        ProviderScope.containerOf(tester.element(find.byType(Scaffold).first)),
        null,
      );
      container
          .read(exploreNotifierProvider.notifier)
          .applyFilters(
            _state(container).filters.withSubjects({
              DemoIds.chemistry,
              const SubjectId('biology'),
            }),
          );
      await tester.pumpAndSettle();
      expect(find.text('No teachers match your filters'), findsOneWidget);
      expect(find.text('Try removing a filter.'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(_teacherCards, findsNWidgets(3));
    });

    testWidgets('no listings in the area: "Show all areas"', (tester) async {
      await openExplore(
        tester,
        preferences: const StudentPreferences(
          areaId: DemoIds.shoubraElKheima,
          gradeId: DemoIds.secondary3,
        ),
      );
      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      expect(
        find.text('No centers listed in Shoubra El Kheima yet'),
        findsOneWidget,
      );
      expect(
        find.text("We're adding verified listings. Try another area."),
        findsOneWidget,
      );
      await tester.tap(find.text('Show all areas'));
      await tester.pumpAndSettle();
      expect(_centerCards, findsOneWidget);
      expect(_chip('All areas'), findsOneWidget);
    });

    testWidgets('pull to refresh keeps the results when it fails', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings());
      await openExplore(tester, listings: repository);
      repository.teachersFailure = const UnexpectedFailure('boom');
      await tester.fling(
        find.byType(CustomScrollView),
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
      expect(_teacherCards, findsNWidgets(3));
    });
  });

  group('paging (S05 E-6)', () {
    testWidgets('the next page loads as the end of the list nears', (
      tester,
    ) async {
      final (container, repository) = await openExplore(
        tester,
        height: 560,
        pageSize: 1,
      );
      // A page of one card does not fill the screen: more are asked for, until
      // the list is complete (cards below the screen are built as they scroll
      // into view).
      final page = _state(container).results as ResultsPage;
      expect(page.items, hasLength(3));
      expect(page.hasMore, isFalse);
      expect(
        repository.teacherRequests.map((r) => r.page.offset),
        containsAll([1, 2]),
      );
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -6000),
        6000,
      );
      await tester.pumpAndSettle();
      expect(_teacherCards, findsWidgets);
      expect(find.text('Ahmed Hossam'), findsOneWidget);
    });

    testWidgets('a failed page shows the message and Try again', (
      tester,
    ) async {
      final repository = ConfigurableListings(demoListings());
      repository.failFromOffset = 1;
      final (container, _) = await openExplore(
        tester,
        listings: repository,
        pageSize: 1,
      );
      expect(find.text("Couldn't load more results."), findsOneWidget);
      expect(_teacherCards, findsOneWidget, reason: 'earlier results stay');
      repository.failFromOffset = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load more results."), findsNothing);
      final page = _state(container).results as ResultsPage;
      expect(page.items, hasLength(3));
      expect(page.moreFailed, isFalse);
    });
  });

  group('navigation (S05 §5)', () {
    testWidgets('a teacher card opens the profile on the card\'s location', (
      tester,
    ) async {
      final (container, _) = await openExplore(tester);
      await tester.tap(find.text('Omar Nabil'));
      await tester.pumpAndSettle();
      expect(_uri(container), startsWith('/teachers/'));
      expect(
        _uri(container),
        contains('location=${DemoIds.horizonShoubra.value}'),
      );
      expect(find.byType(TeacherProfileScreen), findsOneWidget);
    });

    testWidgets('an online-only card opens the Online location', (
      tester,
    ) async {
      final (container, _) = await openExplore(tester);
      await _applyFilters(tester, ['Online'], show: 'Show 2 teachers');
      await tester.tap(find.text('Omar Nabil'));
      await tester.pumpAndSettle();
      expect(_uri(container), contains('location=online'));
    });

    testWidgets('a center card opens the profile on the branch in the area', (
      tester,
    ) async {
      final (container, _) = await openExplore(
        tester,
        preferences: const StudentPreferences(
          areaId: DemoIds.ainShams,
          gradeId: DemoIds.secondary3,
        ),
      );
      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Horizon Learning Center'));
      await tester.pumpAndSettle();
      expect(
        _uri(container),
        '/centers/${DemoIds.horizon.value}'
        '?branch=${DemoIds.horizonAinShams.value}',
      );
      expect(find.byType(CenterProfileScreen), findsOneWidget);
    });

    testWidgets('going back returns to Explore as it was', (tester) async {
      await openExplore(tester);
      await _search(tester, 'phys');
      await tester.tap(find.text('Omar Nabil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(_teacherCards, findsOneWidget);
      expect(tester.widget<TextField>(_searchField).controller!.text, 'phys');
      expect(_chip('Physics'), findsNothing);
    });

    testWidgets('leaving and returning to the tab keeps its state', (
      tester,
    ) async {
      final (container, _) = await openExplore(tester);
      await tester.tap(_segment('Centers', 2));
      await tester.pumpAndSettle();
      await _applyFilters(tester, ['Math'], show: 'Show 1 center');
      await tester.tap(_tab('Schedule', 3));
      await tester.pumpAndSettle();
      await tester.tap(_tab('Explore', 2));
      await tester.pumpAndSettle();
      expect(_state(container).tab, ExploreTab.centers);
      expect(_centerCards, findsOneWidget);
      expect(_chip('Math'), findsOneWidget);
    });

    testWidgets('tapping the Explore tab again scrolls to the top', (
      tester,
    ) async {
      final (container, _) = await openExplore(tester, height: 420);
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -500),
        2000,
      );
      await tester.pumpAndSettle();
      double offset() => tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels;
      expect(offset(), greaterThan(0));
      await tester.tap(_tab('Explore', 2));
      await tester.pumpAndSettle();
      expect(offset(), 0);
      expect(_uri(container), '/explore');
    });
  });

  group('links from Home (S04 §5)', () {
    testWidgets('the Home search opens Explore with the keyboard up', (
      tester,
    ) async {
      final container = await _startOnHome(tester);
      await tester.tap(
        find.bySemanticsLabel('Search teachers, subjects, or centers'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsNothing);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(tester.testTextInput.isVisible, isTrue);
      expect(_uri(container), '/explore', reason: 'the link is cleared');
    });

    testWidgets('a subject tile opens Explore with the subject chip', (
      tester,
    ) async {
      await _startOnHome(tester);
      await tester.tap(find.widgetWithText(InkWell, 'Physics').first);
      await tester.pumpAndSettle();
      expect(_chip('Physics'), findsOneWidget);
      expect(_teacherCards, findsOneWidget);
      expect(find.text('Omar Nabil'), findsOneWidget);
      expect(find.text('1 teacher in Shoubra · Secondary 3'), findsOneWidget);
    });

    testWidgets('Arabic and Biology show no results, not invented ones', (
      tester,
    ) async {
      await _startOnHome(tester);
      final tile = find.widgetWithText(InkWell, 'Arabic');
      await tester.ensureVisible(tile.first);
      await tester.pumpAndSettle();
      await tester.tap(tile.first);
      await tester.pumpAndSettle();
      expect(_chip('Arabic'), findsOneWidget);
      expect(_teacherCards, findsNothing);
      expect(find.text('No Arabic teachers yet'), findsOneWidget);
    });

    testWidgets('"See all centers" opens the Centers tab', (tester) async {
      await _startOnHome(tester);
      await tester.tap(find.bySemanticsLabel('See all centers'));
      await tester.pumpAndSettle();
      expect(_centerCards, findsOneWidget);
      expect(
        tester.getSemantics(_segment('Centers', 2)).flagsCollection.isSelected,
        Tristate.isTrue,
      );
    });

    testWidgets('the same link works again after leaving Explore', (
      tester,
    ) async {
      await _startOnHome(tester);
      Future<void> openPhysics() async {
        await tester.tap(find.widgetWithText(InkWell, 'Physics').first);
        await tester.pumpAndSettle();
      }

      await openPhysics();
      expect(_chip('Physics'), findsOneWidget);
      await tester.tap(_chip('Physics')); // the student removes it
      await tester.pumpAndSettle();
      expect(_teacherCards, findsNWidgets(3));
      await tester.tap(_tab('Home', 1));
      await tester.pumpAndSettle();
      await openPhysics();
      expect(_chip('Physics'), findsOneWidget);
      expect(_teacherCards, findsOneWidget);
    });

    testWidgets('Home keeps working after visiting Explore', (tester) async {
      await _startOnHome(tester);
      await tester.tap(find.bySemanticsLabel('See all teachers'));
      await tester.pumpAndSettle();
      await tester.tap(_tab('Home', 1));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Omar Nabil'), findsOneWidget);
    });
  });

  group('deep links with the navigation parameters', () {
    Future<ProviderContainer> open(WidgetTester tester, String location) async {
      final container = await _startOnHome(tester);
      container.read(appRouterProvider).go(location);
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('subject and area=all', (tester) async {
      final container = await open(tester, '/explore?subject=math&area=all');
      expect(_chip('Math'), findsOneWidget);
      expect(_chip('All areas'), findsOneWidget);
      expect(find.text('1 teacher in all areas · Secondary 3'), findsOneWidget);
      expect(_uri(container), '/explore', reason: 'the link is cleared');
    });

    testWidgets('tab=centers', (tester) async {
      await open(tester, '/explore?tab=centers');
      expect(_centerCards, findsOneWidget);
      expect(find.byType(AppActiveFilterChip), findsNothing);
    });

    testWidgets('tab=centers with a subject', (tester) async {
      await open(tester, '/explore?tab=centers&subject=physics');
      expect(_chip('Physics'), findsOneWidget);
      expect(_centerCards, findsOneWidget);
    });

    testWidgets('focus=search focuses the field and opens the keyboard', (
      tester,
    ) async {
      await open(tester, '/explore?focus=search');
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('an unknown subject is ignored', (tester) async {
      await open(tester, '/explore?subject=nonsense');
      expect(find.byType(AppActiveFilterChip), findsNothing);
      expect(_teacherCards, findsNWidgets(3));
    });

    testWidgets('unknown parameters and values change nothing', (tester) async {
      await open(tester, '/explore?tab=elsewhere&area=moon&x=1');
      expect(find.byType(AppActiveFilterChip), findsNothing);
      expect(_teacherCards, findsNWidgets(3));
    });

    testWidgets('a link replaces earlier filters and search (fresh search)', (
      tester,
    ) async {
      final container = await open(tester, '/explore');
      await _search(tester, 'ma');
      await _applyFilters(tester, ['Monday'], show: 'Show 1 teacher');
      container.read(appRouterProvider).go('/explore?subject=english');
      await tester.pumpAndSettle();
      expect(_chip('Monday'), findsNothing);
      expect(_chip('English'), findsOneWidget);
      expect(tester.widget<TextField>(_searchField).controller!.text, '');
    });
  });

  group('accessibility (S05 §8)', () {
    testWidgets('labels for the controls', (tester) async {
      await openExplore(tester);
      expect(
        find.bySemanticsLabel('Sort: Most relevant. Change sort order'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Filter'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Clear search'),
        findsNothing,
        reason: 'only when there is text',
      );
      await tester.enterText(_searchField, 'x');
      await tester.pump();
      expect(find.byTooltip('Clear search'), findsOneWidget);
    });

    testWidgets('the results line is a live region', (tester) async {
      final handle = tester.ensureSemantics();
      await openExplore(tester);
      final node = tester.getSemantics(
        find.text('3 teachers in Shoubra · Secondary 3'),
      );
      expect(node.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });

    testWidgets('each card is one focusable element with a spoken label', (
      tester,
    ) async {
      await openExplore(tester);
      expect(
        find.bySemanticsLabel(
          'Mariam Adel, English, Shoubra, Cairo, In-person, '
          'from 200 Egyptian pounds per session. Demo listing.',
        ),
        findsOneWidget,
      );
    });
  });

  group('layout (S05 §7)', () {
    testWidgets('the Filter and Sort controls wrap when they do not fit', (
      tester,
    ) async {
      await openExplore(tester, width: 320, textScale: 2);
      final filter = tester.getRect(_filterButton);
      final sort = tester.getRect(_sortButton);
      expect(sort.top, greaterThanOrEqualTo(filter.bottom));
    });

    testWidgets('the segments stack when the labels do not fit', (
      tester,
    ) async {
      await openExplore(tester, width: 320, textScale: 2);
      final teachers = tester.getRect(_segment('Teachers', 1));
      final centers = tester.getRect(_segment('Centers', 2));
      expect(centers.top, greaterThanOrEqualTo(teachers.bottom));
    });

    testWidgets('the filter sheet opens to full height at large text', (
      tester,
    ) async {
      await openExplore(tester, textScale: 2, height: 800);
      await _openFilters(tester);
      expect(tester.takeException(), isNull);
      final sheet = tester.getRect(find.text('Filters'));
      expect(sheet.top, lessThan(120));
    });

    testWidgets('the filter footer stacks at 320 dp, primary on top', (
      tester,
    ) async {
      await openExplore(tester, width: 320);
      await _openFilters(tester);
      final show = tester.getRect(find.text('Show 3 teachers'));
      final reset = tester.getRect(
        find.widgetWithText(OutlinedButton, 'Reset'),
      );
      expect(show.top, lessThan(reset.top));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the filter footer is side by side at 393 dp', (tester) async {
      await openExplore(tester);
      await _openFilters(tester);
      final show = tester.getRect(find.text('Show 3 teachers'));
      final reset = tester.getRect(
        find.widgetWithText(OutlinedButton, 'Reset'),
      );
      expect((show.center.dy - reset.center.dy).abs(), lessThan(4));
    });

    for (final width in [393.0, 360.0, 320.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        final size = '${width.round()} dp, ${(scale * 100).round()}% text';

        testWidgets('no overflow, and the last card scrolls above the floating '
            'bar at $size', (tester) async {
          await openExplore(
            tester,
            width: width,
            height: 640,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          await tester.fling(
            find.byType(CustomScrollView),
            const Offset(0, -6000),
            6000,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final barTop = tester.getRect(find.byType(AppBottomNavigation)).top;
          expect(
            tester.getRect(_teacherCards.last).bottom,
            lessThanOrEqualTo(barTop),
          );
        });

        testWidgets('both sheets fit at $size', (tester) async {
          await openExplore(
            tester,
            width: width,
            height: 640,
            textScale: scale,
          );
          await _openFilters(tester);
          expect(tester.takeException(), isNull);
          final sheetBottom = tester.getRect(find.text('Filters')).bottom;
          expect(sheetBottom, lessThan(640));
          await tester.tap(find.byTooltip('Close filters'));
          await tester.pumpAndSettle();
          await tester.tap(_sortButton);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Sort by'), findsOneWidget);
        });

        testWidgets('Centers tab: no overflow at $size', (tester) async {
          await openExplore(
            tester,
            width: width,
            height: 640,
            textScale: scale,
          );
          await tester.tap(_segment('Centers', 2));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.fling(
            find.byType(CustomScrollView),
            const Offset(0, -6000),
            6000,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(_centerCards, findsOneWidget);
          final barTop = tester.getRect(find.byType(AppBottomNavigation)).top;
          expect(
            tester.getRect(_centerCards).bottom,
            lessThanOrEqualTo(barTop),
          );
        });

        testWidgets('tap targets, labels and contrast at $size', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          await openExplore(tester, width: width, textScale: scale);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });

        testWidgets('state cards and chips at $size', (tester) async {
          final handle = tester.ensureSemantics();
          await openExplore(tester, width: width, textScale: scale);
          await _applyFilters(tester, [
            'Physics',
            'Math',
          ], show: 'Show 2 teachers');
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await _search(tester, 'zzz');
          expect(find.text('No results for “zzz”'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      }
    }
  });

  group('value of the shared pieces', () {
    testWidgets('loading skeleton regions announce themselves', (tester) async {
      final gate = Completer<void>();
      await openExplore(tester, hold: gate.future, settle: false);
      expect(find.byType(AppLoadingRegion), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('state cards use the shared state view', (tester) async {
      await openExplore(tester);
      await _search(tester, 'zzz');
      expect(find.byType(AppStateView), findsOneWidget);
    });
  });
}
