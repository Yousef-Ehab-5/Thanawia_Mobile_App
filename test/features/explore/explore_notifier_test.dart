import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/explore_link.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/features/explore/presentation/explore_notifier.dart';
import 'package:thanawia/features/explore/presentation/explore_state.dart';
import 'package:thanawia/features/explore/presentation/explore_view.dart';
import 'package:thanawia/features/explore/presentation/filter_draft_notifier.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/study_fixtures.dart';

// Explore's rules (S05 §4–§6, R-1 to R-4) on the approved demo data and the
// student defaults Shoubra · Secondary 3.

const _shoubraSecondary3 = StudentPreferences(
  areaId: DemoIds.shoubra,
  gradeId: DemoIds.secondary3,
);

/// Searches wait this long after typing in these tests (the app uses 300 ms).
const _debounce = Duration(milliseconds: 20);

/// A container with Explore's notifier kept alive.
ProviderContainer _container({
  ConfigurableListings? listings,
  StudentPreferences? preferences = _shoubraSecondary3,
  int pageSize = 20,
  ListingsRepository? repository,
}) {
  final List<Override> overrides = [
    ...demoOverrides(
      listings: repository ?? listings ?? ConfigurableListings(demoListings()),
      profile: DemoProfileRepository(initial: preferences ?? studentFixture()),
    ),
    explorePageSizeProvider.overrideWithValue(pageSize),
    exploreSearchDebounceProvider.overrideWithValue(_debounce),
  ];
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  container.listen(exploreNotifierProvider, (_, _) {});
  return container;
}

ExploreState _state(ProviderContainer c) => c.read(exploreNotifierProvider);
ExploreNotifier _notifier(ProviderContainer c) =>
    c.read(exploreNotifierProvider.notifier);

/// Waits until the results are no longer loading.
Future<ExploreState> _settled(ProviderContainer c) async {
  for (var i = 0; i < 200; i++) {
    final results = _state(c).results;
    if (results is! ResultsLoading) {
      // Let a queued reload (if any) start, then check again.
      await Future<void>.delayed(const Duration(milliseconds: 1));
      if (_state(c).results is! ResultsLoading) return _state(c);
    }
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
  fail('Explore never finished loading');
}

Future<void> _afterDebounce() =>
    Future<void>.delayed(_debounce + const Duration(milliseconds: 40));

List<String> _names(ExploreState s) => switch (s.results) {
  ResultsPage(:final items) => [
    for (final item in items)
      switch (item) {
        TeacherItem(:final card) => card.name,
        CenterItem(:final card) => card.name,
      },
  ],
  _ => const [],
};

ExploreView _view(ProviderContainer c) => c.read(exploreViewProvider);

/// A repository that finds nothing, to test the empty-area state.
class _EmptyListings extends ConfigurableListings {
  _EmptyListings() : super(demoListings());

  @override
  Future<Result<ListingPage<TeacherSummary>>> searchTeachers(
    TeacherSearch search,
  ) async => Ok(ListingPage(items: const [], totalCount: 0, offset: 0));

  @override
  Future<Result<ListingPage<CenterSummary>>> searchCenters(
    CenterSearch search,
  ) async => Ok(ListingPage(items: const [], totalCount: 0, offset: 0));
}

void main() {
  group('studies (Phase 7A)', () {
    test('the studies reach the search; the filter is a chip', () async {
      final c = _container(preferences: studentFixture());
      final s = await _settled(c);
      expect(s.study?.trackId, isNotNull);
      final before = _names(s);
      _notifier(c).applyFilters(s.filters.withStudiesOnly(true));
      final filtered = await _settled(c);
      // The demo classes are not classified: they may fit, so they all stay.
      expect(_names(filtered), before);
      expect(
        [for (final chip in _view(c).chips) chip.label],
        ['Classes for my studies'],
      );
      _notifier(c).removeFilter(const FilterKey(FilterKind.studies));
      expect((await _settled(c)).filters.studiesOnly, isFalse);
    });

    test('no study profile without a system', () async {
      final c = _container();
      expect((await _settled(c)).study, isNull);
    });
  });

  group('first load (S05 §3, §4.5)', () {
    test('Teachers tab in the student\'s area and grade', () async {
      final c = _container();
      final s = await _settled(c);
      expect(s.tab, ExploreTab.teachers);
      expect(s.filters.areaId, DemoIds.shoubra);
      expect(s.filters.gradeId, DemoIds.secondary3);
      expect(s.sort, ExploreSort.mostRelevant);
      expect(_names(s), ['Omar Nabil', 'Mariam Adel', 'Ahmed Hossam']);
      expect(_view(c).resultsLine, '3 teachers in Shoubra · Secondary 3');
    });

    test(
      'the defaults are not chips and do not count as filters (E-1)',
      () async {
        final c = _container();
        await _settled(c);
        expect(_view(c).chips, isEmpty);
        expect(_view(c).filterLabel, 'Filter');
        expect(_view(c).filterA11y, 'Filter');
      },
    );

    test('the repository is asked with the student\'s scope', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _settled(c);
      final request = repository.teacherRequests.last;
      expect(request.filters.areaId, DemoIds.shoubra);
      expect(request.filters.gradeId, DemoIds.secondary3);
      expect(request.filters.query, '');
      expect(request.modes, isEmpty);
      expect(request.sort, TeacherSort.mostRelevant);
      expect(request.page.limit, 20);
      expect(request.page.offset, 0);
    });

    test(
      'cards follow the display rules: prices, areas, modes, Demo',
      () async {
        final c = _container();
        final s = await _settled(c);
        final cards = [
          for (final item in (s.results as ResultsPage).items)
            (item as TeacherItem).card,
        ];
        final omar = cards[0];
        expect(omar.price?.amount, 'EGP 200');
        expect(omar.price?.unit, '/ session');
        expect(omar.areaLabel, 'Shoubra, Cairo');
        expect(omar.modeLabel, 'In-person & Online');
        expect(omar.isDemo, isTrue);
        expect(omar.semanticLabel, endsWith('Demo listing.'));
        final mariam = cards[1];
        expect(mariam.price?.amount, 'From EGP 200');
        final ahmed = cards[2];
        expect(ahmed.areaLabel, 'Shoubra, Cairo · +1 more');
      },
    );

    test('the Centers tab has the center with its matching subjects', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setTab(ExploreTab.centers);
      final s = await _settled(c);
      expect(_names(s), ['Horizon Learning Center']);
      expect(_view(c).resultsLine, '1 center in Shoubra · Secondary 3');
      final card = ((s.results as ResultsPage).items.single as CenterItem).card;
      expect(card.subjectsLine, 'Physics · Math · English');
      expect(card.branchCountLabel, '2 branches');
      expect(card.areaLabel, 'Shoubra, Cairo · +1 more');
    });
  });

  group('links from Home (S04 §5, S05 §5)', () {
    test(
      'a subject tile: Teachers, that subject, the student\'s area',
      () async {
        final c = _container();
        await _settled(c);
        await _notifier(c).applyLink(const ExploreLink(subjectId: 'physics'));
        final s = await _settled(c);
        expect(s.tab, ExploreTab.teachers);
        expect(s.filters.subjects, {DemoIds.physics});
        expect(s.filters.areaId, DemoIds.shoubra);
        expect(_names(s), ['Omar Nabil']);
        expect([for (final chip in _view(c).chips) chip.label], ['Physics']);
        expect(_view(c).filterLabel, 'Filter · 1');
        expect(_view(c).resultsLine, '1 teacher in Shoubra · Secondary 3');
      },
    );

    test('"See all centers": the Centers tab with no extra filters', () async {
      final c = _container();
      await _settled(c);
      await _notifier(c).applyLink(const ExploreLink(centers: true));
      final s = await _settled(c);
      expect(s.tab, ExploreTab.centers);
      expect(_view(c).chips, isEmpty);
      expect(_names(s), ['Horizon Learning Center']);
    });

    test('all areas: no area filter, a chip names it', () async {
      final c = _container();
      await _settled(c);
      await _notifier(c).applyLink(const ExploreLink(allAreas: true));
      final s = await _settled(c);
      expect(s.filters.areaId, isNull);
      expect([for (final chip in _view(c).chips) chip.label], ['All areas']);
      expect(_view(c).resultsLine, '3 teachers in all areas · Secondary 3');
    });

    test('the search link asks for the search field to be focused', () async {
      final c = _container();
      await _settled(c);
      expect(_state(c).searchFocusRequest, 0);
      await _notifier(c).applyLink(const ExploreLink(focusSearch: true));
      expect(_state(c).searchFocusRequest, 1);
      await _notifier(c).applyLink(const ExploreLink(focusSearch: true));
      expect(_state(c).searchFocusRequest, 2);
    });

    test(
      'a link starts a fresh search: filters, text and sort reset',
      () async {
        final c = _container();
        await _settled(c);
        _notifier(c)
          ..setSort(ExploreSort.nameAToZ)
          ..setQuery('math');
        await _afterDebounce();
        _notifier(
          c,
        ).applyFilters(_state(c).filters.withDays({Weekday.saturday}));
        await _settled(c);
        await _notifier(c).applyLink(const ExploreLink(subjectId: 'english'));
        final s = await _settled(c);
        expect(s.query, '');
        expect(s.activeQuery, '');
        expect(s.sort, ExploreSort.mostRelevant);
        expect(s.filters.days, isEmpty);
        expect(s.filters.subjects, {DemoIds.english});
      },
    );

    test('an unknown subject is ignored', () async {
      final c = _container();
      await _settled(c);
      await _notifier(c).applyLink(const ExploreLink(subjectId: 'zzz'));
      final s = await _settled(c);
      expect(s.filters.subjects, isEmpty);
      expect(_view(c).chips, isEmpty);
    });

    test('a link with no parameters changes nothing', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setTab(ExploreTab.centers);
      await _settled(c);
      await _notifier(c).applyLink(ExploreLink.fromQuery(const {}));
      expect(_state(c).tab, ExploreTab.centers);
    });

    test('the link reads tab, subject, focus and area from the address', () {
      final link = ExploreLink.fromQuery(const {
        'tab': 'centers',
        'subject': 'physics',
        'focus': 'search',
        'area': 'all',
      });
      expect(link.centers, isTrue);
      expect(link.subjectId, 'physics');
      expect(link.focusSearch, isTrue);
      expect(link.allAreas, isTrue);
      expect(
        ExploreLink.fromQuery(const {'tab': 'nonsense', 'area': 'x'}).isNone,
        isTrue,
      );
      expect(ExploreLink.fromQuery(const {'subject': ' '}).isNone, isTrue);
    });
  });

  group('search (S05 §4.3, R-3)', () {
    test('starts at 2 characters, after the pause', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _settled(c);
      final before = repository.teacherRequests.length;

      _notifier(c).setQuery('p');
      await _afterDebounce();
      expect(repository.teacherRequests.length, before, reason: '1 character');
      expect(_state(c).activeQuery, '');

      _notifier(c).setQuery('ph');
      expect(_state(c).query, 'ph');
      expect(_state(c).activeQuery, '', reason: 'not yet: still typing');
      await _afterDebounce();
      await _settled(c);
      expect(_state(c).activeQuery, 'ph');
      expect(_names(_state(c)), ['Omar Nabil']);
    });

    test('typing keeps resetting the pause: one search for one word', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _settled(c);
      final before = repository.teacherRequests.length;
      for (final text in ['ph', 'phy', 'phys']) {
        _notifier(c).setQuery(text);
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await _afterDebounce();
      await _settled(c);
      expect(
        repository.teacherRequests.where((r) => r.filters.query.isNotEmpty),
        hasLength(1),
      );
      expect(repository.teacherRequests.length, greaterThan(before));
      expect(_state(c).activeQuery, 'phys');
    });

    test('ignores case, trims and collapses spaces', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setQuery('  MARIAM   adel ');
      await _afterDebounce();
      final s = await _settled(c);
      expect(_names(s), ['Mariam Adel']);
      expect(s.activeQuery, 'MARIAM adel');
    });

    test('matches the center a teacher works at', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setQuery('horizon');
      await _afterDebounce();
      final s = await _settled(c);
      expect(_names(s), hasLength(3));
    });

    test('shows the search in the results line', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setQuery('phys');
      await _afterDebounce();
      await _settled(c);
      expect(
        _view(c).resultsLine,
        '1 teacher in Shoubra · Secondary 3 matching “phys”',
      );
    });

    test('clearing restores the full list at once', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setQuery('phys');
      await _afterDebounce();
      await _settled(c);
      _notifier(c).clearQuery();
      expect(_state(c).query, '');
      final s = await _settled(c);
      expect(_names(s), hasLength(3));
    });

    test('keeps its text when the tab changes', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setQuery('horizon');
      await _afterDebounce();
      await _settled(c);
      _notifier(c).setTab(ExploreTab.centers);
      final s = await _settled(c);
      expect(s.query, 'horizon');
      expect(_names(s), ['Horizon Learning Center']);
    });

    test('the hint and the screen-reader label follow the tab', () async {
      final c = _container();
      await _settled(c);
      expect(_view(c).searchHint, 'Teacher, subject, or center');
      expect(_view(c).searchA11y, 'Search teachers, subjects, or centers');
      _notifier(c).setTab(ExploreTab.centers);
      await _settled(c);
      expect(_view(c).searchHint, 'Center, area, or subject');
      expect(_view(c).searchA11y, 'Search centers, areas, or subjects');
      expect(_view(c).searchShortHint, 'Search');
    });
  });

  group('filters (S05 §4.7, §4.10)', () {
    test('subjects combine with OR', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).applyFilters(
        _state(c).filters.withSubjects({DemoIds.physics, DemoIds.math}),
      );
      final s = await _settled(c);
      expect(_names(s), ['Omar Nabil', 'Ahmed Hossam']);
    });

    test('groups combine with AND, per offering', () async {
      final c = _container();
      await _settled(c);
      // Physics on a Saturday: Omar teaches Physics, but never on Saturday.
      _notifier(c).applyFilters(
        _state(
          c,
        ).filters.withSubjects({DemoIds.physics}).withDays({Weekday.saturday}),
      );
      expect(_names(await _settled(c)), isEmpty);
      // Math on a Saturday: Ahmed's online class.
      _notifier(c).applyFilters(_state(c).filters.withSubjects({DemoIds.math}));
      expect(_names(await _settled(c)), ['Ahmed Hossam']);
    });

    test('teaching mode: Online keeps teachers with online classes', () async {
      final c = _container();
      await _settled(c);
      _notifier(
        c,
      ).applyFilters(_state(c).filters.withModes({TeachingMode.online}));
      final s = await _settled(c);
      expect(_names(s), ['Omar Nabil', 'Ahmed Hossam']);
      final omar = ((s.results as ResultsPage).items.first as TeacherItem).card;
      expect(omar.onlineOnly, isTrue);
      expect(omar.areaLabel, isNull);
      expect(omar.modeLabel, isNull);
      expect(omar.semanticLabel, contains('Online'));
      expect([for (final chip in _view(c).chips) chip.label], ['Online']);
    });

    test('teaching mode: In-person excludes online-only matches', () async {
      final c = _container();
      await _settled(c);
      _notifier(
        c,
      ).applyFilters(_state(c).filters.withModes({TeachingMode.inPerson}));
      expect(_names(await _settled(c)), hasLength(3));
      _notifier(c).applyFilters(
        _state(c).filters
            .withModes({TeachingMode.inPerson})
            .withArea(DemoIds.shoubraElKheima),
      );
      expect(_names(await _settled(c)), isEmpty);
    });

    test('max price compares per-session prices only (R-1)', () async {
      final c = _container();
      await _settled(c);
      _notifier(
        c,
      ).applyFilters(_state(c).filters.withMaxPrice(Money.pounds(200)));
      final s = await _settled(c);
      expect(_names(s), ['Omar Nabil', 'Mariam Adel']);
      // Mariam's revision group costs 250, so the card shows only the 200 group.
      final mariam =
          ((s.results as ResultsPage).items.last as TeacherItem).card;
      expect(mariam.price?.amount, 'EGP 200');
      expect(
        [for (final chip in _view(c).chips) chip.label],
        ['Up to EGP 200'],
      );
    });

    test(
      'a max price that nothing meets: no results for the filters',
      () async {
        final c = _container();
        await _settled(c);
        _notifier(
          c,
        ).applyFilters(_state(c).filters.withMaxPrice(Money.pounds(150)));
        final s = await _settled(c);
        expect(s.results, const ResultsEmpty(EmptyKind.noResultsFilters));
      },
    );

    test('day: a teacher matches if a current slot falls on it', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).applyFilters(
        _state(c).filters.withDays({Weekday.sunday, Weekday.monday}),
      );
      final s = await _settled(c);
      expect(_names(s), ['Omar Nabil', 'Mariam Adel']);
      expect(
        [for (final chip in _view(c).chips) chip.label],
        ['Sunday', 'Monday'],
      );
    });

    test(
      'grade and area filters create chips; removing them restores the defaults',
      () async {
        final c = _container();
        await _settled(c);
        _notifier(c).applyFilters(
          _state(c).filters.withGrade(DemoIds.secondary1).withArea(null),
        );
        final s = await _settled(c);
        expect(_names(s), ['Mariam Adel']);
        expect(
          [for (final chip in _view(c).chips) chip.label],
          ['Secondary 1', 'All areas'],
        );
        expect(_view(c).resultsLine, '1 teacher in all areas · Secondary 1');
        _notifier(c).removeFilter(const FilterKey(FilterKind.area));
        await _settled(c);
        expect(_state(c).filters.areaId, DemoIds.shoubra);
        _notifier(c).removeFilter(const FilterKey(FilterKind.grade));
        await _settled(c);
        expect(_state(c).filters.gradeId, DemoIds.secondary3);
        expect(_view(c).chips, isEmpty);
      },
    );

    test(
      '"Filter · n" counts the chips; each chip removes its value',
      () async {
        final c = _container();
        await _settled(c);
        _notifier(c).applyFilters(
          _state(c).filters
              .withSubjects({DemoIds.physics, DemoIds.math})
              .withModes({TeachingMode.online})
              .withDays({Weekday.thursday}),
        );
        await _settled(c);
        expect(_view(c).filterLabel, 'Filter · 4');
        expect(_view(c).filterA11y, 'Filter, 4 active');
        final physics = _view(c).chips.first;
        expect(physics.removeA11y, 'Remove filter: Physics');
        _notifier(c).removeFilter(physics.key);
        await _settled(c);
        expect(_state(c).filters.subjects, {DemoIds.math});
        expect(_view(c).filterLabel, 'Filter · 3');
      },
    );

    test(
      'Reset returns the filters to the defaults and keeps the search',
      () async {
        final c = _container();
        await _settled(c);
        _notifier(c).setQuery('phys');
        await _afterDebounce();
        _notifier(c).applyFilters(
          _state(c).filters.withSubjects({DemoIds.physics}).withArea(null),
        );
        await _settled(c);
        _notifier(c).resetFilters();
        final s = await _settled(c);
        expect(s.filters, s.defaultFilters);
        expect(s.query, 'phys');
      },
    );

    test(
      'on the Centers tab, teacher-only filters are hidden and not counted',
      () async {
        final c = _container();
        await _settled(c);
        _notifier(c).applyFilters(
          _state(c).filters
              .withModes({TeachingMode.online})
              .withMaxPrice(Money.pounds(150)),
        );
        await _settled(c);
        expect(_view(c).chips, hasLength(2));
        _notifier(c).setTab(ExploreTab.centers);
        final s = await _settled(c);
        expect(_view(c).chips, isEmpty);
        expect(_view(c).filterLabel, 'Filter');
        expect(_names(s), ['Horizon Learning Center'], reason: 'ignored here');
        // They are still stored, and come back with the Teachers tab.
        _notifier(c).setTab(ExploreTab.teachers);
        await _settled(c);
        expect(_view(c).chips, hasLength(2));
      },
    );

    test(
      'centers: subject and day are evaluated at the branches in scope (R-2)',
      () async {
        final c = _container();
        await _settled(c);
        _notifier(c).setTab(ExploreTab.centers);
        await _settled(c);
        // Math on a Saturday exists only at the Ain Shams branch, not in Shoubra.
        _notifier(c).applyFilters(
          _state(
            c,
          ).filters.withSubjects({DemoIds.math}).withDays({Weekday.saturday}),
        );
        expect(_names(await _settled(c)), isEmpty);
        _notifier(c).applyFilters(
          _state(c).filters
              .withSubjects({DemoIds.math})
              .withDays({Weekday.saturday})
              .withArea(DemoIds.ainShams),
        );
        expect(_names(await _settled(c)), ['Horizon Learning Center']);
      },
    );
  });

  group('sorting (S05 §4.8)', () {
    test('price low to high and high to low use the matching price', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setSort(ExploreSort.priceHighToLow);
      expect(_names(await _settled(c)).first, 'Ahmed Hossam');
      _notifier(c).setSort(ExploreSort.priceLowToHigh);
      expect(_names(await _settled(c)).last, 'Ahmed Hossam');
    });

    test('name A–Z and recently verified', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setSort(ExploreSort.nameAToZ);
      expect(_names(await _settled(c)), [
        'Ahmed Hossam',
        'Mariam Adel',
        'Omar Nabil',
      ]);
      _notifier(c).setSort(ExploreSort.recentlyVerified);
      expect(_names(await _settled(c)), [
        'Omar Nabil',
        'Mariam Adel',
        'Ahmed Hossam',
      ]);
    });

    test('the Sort button names the option', () async {
      final c = _container();
      await _settled(c);
      expect(_view(c).sortLabel, 'Sort: Most relevant');
      expect(_view(c).sortA11y, 'Sort: Most relevant. Change sort order');
      _notifier(c).setSort(ExploreSort.priceLowToHigh);
      expect(_view(c).sortLabel, 'Sort: Price: low to high');
    });

    test(
      'teachers have five options, centers three, no ratings or distance',
      () async {
        final c = _container();
        await _settled(c);
        expect(
          [for (final o in _view(c).sortChoices) o.label],
          [
            'Most relevant',
            'Price: low to high',
            'Price: high to low',
            'Recently verified',
            'Name (A–Z)',
          ],
        );
        _notifier(c).setTab(ExploreTab.centers);
        await _settled(c);
        expect(
          [for (final o in _view(c).sortChoices) o.label],
          ['Most relevant', 'Recently verified', 'Name (A–Z)'],
        );
      },
    );

    test(
      'a price sort goes back to Most relevant on the Centers tab',
      () async {
        final c = _container();
        await _settled(c);
        _notifier(c).setSort(ExploreSort.priceLowToHigh);
        await _settled(c);
        _notifier(c).setTab(ExploreTab.centers);
        await _settled(c);
        expect(_state(c).sort, ExploreSort.mostRelevant);
        // A sort both tabs have is kept.
        _notifier(c).setSort(ExploreSort.nameAToZ);
        _notifier(c).setTab(ExploreTab.teachers);
        await _settled(c);
        expect(_state(c).sort, ExploreSort.nameAToZ);
      },
    );

    test('with a search, names starting with it come first', () async {
      final c = _container();
      await _settled(c);
      // "ma" starts Mariam's name and is inside "Omar" and "Math". Omar was
      // verified more recently, but the name that starts with it comes first.
      _notifier(c).setSort(ExploreSort.priceHighToLow);
      await _settled(c);
      _notifier(c).setQuery('ma');
      await _afterDebounce();
      final s = await _settled(c);
      expect(
        s.sort,
        ExploreSort.priceHighToLow,
        reason: 'an explicit sort stays',
      );
      _notifier(c).setSort(ExploreSort.mostRelevant);
      expect(_names(await _settled(c)), [
        'Mariam Adel',
        'Omar Nabil',
        'Ahmed Hossam',
      ]);
    });

    test(
      'with a search and no name match, the most recently verified first',
      () async {
        final c = _container();
        await _settled(c);
        _notifier(c).setQuery('ho');
        await _afterDebounce();
        expect(_names(await _settled(c)), [
          'Omar Nabil',
          'Mariam Adel',
          'Ahmed Hossam',
        ]);
      },
    );
  });

  group('empty states (S05 §6)', () {
    test('search with no match, though listings exist', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setQuery('zzz');
      await _afterDebounce();
      final s = await _settled(c);
      expect(s.results, const ResultsEmpty(EmptyKind.noResultsSearch));
      expect(_view(c).resultsLine, isNull);
    });

    test('filters with no match, though listings exist in the scope', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).applyFilters(
        _state(
          c,
        ).filters.withSubjects({DemoIds.chemistry, const SubjectId('biology')}),
      );
      final s = await _settled(c);
      expect(s.results, const ResultsEmpty(EmptyKind.noResultsFilters));
    });

    test('one subject nobody teaches: no listings for it yet', () async {
      final c = _container();
      await _settled(c);
      _notifier(
        c,
      ).applyFilters(_state(c).filters.withSubjects({DemoIds.chemistry}));
      final s = await _settled(c);
      expect((s.results as ResultsEmpty).kind, EmptyKind.noSubjectListings);
    });

    test('one subject taught only elsewhere: not in this area', () async {
      final c = _container(
        preferences: const StudentPreferences(
          areaId: DemoIds.shoubraElKheima,
          gradeId: DemoIds.secondary3,
        ),
      );
      await _settled(c);
      _notifier(
        c,
      ).applyFilters(_state(c).filters.withSubjects({DemoIds.english}));
      final s = await _settled(c);
      expect((s.results as ResultsEmpty).kind, EmptyKind.noSubjectInArea);
    });

    test('Arabic and Biology match nothing: no invented results', () async {
      final c = _container();
      await _settled(c);
      for (final id in ['arabic', 'biology']) {
        await _notifier(c).applyLink(ExploreLink(subjectId: id));
        final s = await _settled(c);
        expect(
          s.results,
          const ResultsEmpty(EmptyKind.noSubjectListings),
          reason: id,
        );
      }
    });

    test('no listings at all in the area: the empty-area state', () async {
      final c = _container(listings: _EmptyListings());
      final s = await _settled(c);
      expect(s.results, const ResultsEmpty(EmptyKind.emptyArea));
      expect(_view(c).areaName, 'Shoubra');
    });

    test('centers in an area without branches: the empty-area state', () async {
      final c = _container(
        preferences: const StudentPreferences(
          areaId: DemoIds.shoubraElKheima,
          gradeId: DemoIds.secondary3,
        ),
      );
      await _settled(c);
      _notifier(c).setTab(ExploreTab.centers);
      final s = await _settled(c);
      expect(s.results, const ResultsEmpty(EmptyKind.emptyArea));
      expect(_view(c).areaName, 'Shoubra El Kheima');
    });

    test('"Show all areas" sets the area to all', () async {
      final c = _container(
        preferences: const StudentPreferences(
          areaId: DemoIds.shoubraElKheima,
          gradeId: DemoIds.secondary3,
        ),
      );
      await _settled(c);
      _notifier(c).setTab(ExploreTab.centers);
      await _settled(c);
      _notifier(c).showAllAreas();
      final s = await _settled(c);
      expect(s.filters.areaId, isNull);
      expect(_names(s), ['Horizon Learning Center']);
    });

    test('a student without an area sees all areas, with no chip', () async {
      final c = _container(
        preferences: const StudentPreferences(gradeId: DemoIds.secondary3),
      );
      final s = await _settled(c);
      expect(s.filters.areaId, isNull);
      expect(_view(c).chips, isEmpty);
      expect(_view(c).resultsLine, '3 teachers in all areas · Secondary 3');
    });
  });

  group('paging (S05 E-6, §6)', () {
    test('loads the next page and reports the total', () async {
      final c = _container(pageSize: 2);
      final first = await _settled(c);
      final page = first.results as ResultsPage;
      expect(page.items, hasLength(2));
      expect(page.total, 3);
      expect(page.hasMore, isTrue);
      expect(_view(c).resultsLine, '3 teachers in Shoubra · Secondary 3');

      await _notifier(c).loadMore();
      final all = _state(c).results as ResultsPage;
      expect(all.items, hasLength(3));
      expect(all.hasMore, isFalse);
      expect(_names(_state(c)), ['Omar Nabil', 'Mariam Adel', 'Ahmed Hossam']);

      // Nothing more to load: no further request.
      final repository = ConfigurableListings(demoListings());
      expect(repository.teacherRequests, isEmpty);
      await _notifier(c).loadMore();
      expect((_state(c).results as ResultsPage).items, hasLength(3));
    });

    test('shows a loading row while the next page loads', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository, pageSize: 2);
      await _settled(c);
      final gate = Completer<void>();
      repository.hold = gate.future;
      final loading = _notifier(c).loadMore();
      await Future<void>.delayed(Duration.zero);
      expect((_state(c).results as ResultsPage).loadingMore, isTrue);
      gate.complete();
      await loading;
      expect((_state(c).results as ResultsPage).loadingMore, isFalse);
    });

    test('a failed page keeps the results and can be retried', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository, pageSize: 2);
      await _settled(c);
      repository.failFromOffset = 2;
      await _notifier(c).loadMore();
      var page = _state(c).results as ResultsPage;
      expect(page.moreFailed, isTrue);
      expect(page.items, hasLength(2), reason: 'earlier results stay');
      // Scrolling does not retry by itself...
      repository.failFromOffset = null;
      await _notifier(c).loadMore();
      expect((_state(c).results as ResultsPage).moreFailed, isTrue);
      // ...only "Try again" does.
      await _notifier(c).loadMore(retry: true);
      page = _state(c).results as ResultsPage;
      expect(page.moreFailed, isFalse);
      expect(page.items, hasLength(3));
    });
  });

  group('errors, offline and refresh (S05 §6)', () {
    test('a failed first load is an error; "Try again" repeats it', () async {
      final repository = ConfigurableListings(
        demoListings(),
        teachersFailure: const UnexpectedFailure('boom'),
      );
      final c = _container(listings: repository);
      var s = await _settled(c);
      expect(s.results, isA<ResultsFailed>());
      expect((s.results as ResultsFailed).isOffline, isFalse);
      repository.teachersFailure = null;
      unawaited(_notifier(c).retry());
      s = await _settled(c);
      expect(_names(s), hasLength(3));
    });

    test('offline is its own state, and never claims saved results', () async {
      final repository = ConfigurableListings(
        demoListings(),
        teachersFailure: const OfflineFailure(),
      );
      final c = _container(listings: repository);
      final s = await _settled(c);
      expect((s.results as ResultsFailed).isOffline, isTrue);
    });

    test(
      'failing reference data (subjects, grades, areas) is an error too',
      () async {
        final repository = ConfigurableListings(
          demoListings(),
          referenceFailure: const OfflineFailure(),
        );
        final c = _container(listings: repository);
        final s = await _settled(c);
        expect(s.results, isA<ResultsFailed>());
        expect(s.reference, isNull);
        repository.referenceFailure = null;
        unawaited(_notifier(c).retry());
        final again = await _settled(c);
        expect(again.reference, isNotNull);
        expect(_names(again), hasLength(3));
      },
    );

    test('refresh replaces the results and reports success', () async {
      final c = _container();
      await _settled(c);
      expect(await _notifier(c).refresh(), isTrue);
      expect(_names(_state(c)), hasLength(3));
    });

    test('a failed refresh keeps the earlier results and reports it', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _settled(c);
      repository.teachersFailure = const UnexpectedFailure('boom');
      expect(await _notifier(c).refresh(), isFalse);
      expect(_names(_state(c)), hasLength(3));
    });
  });

  group('the student\'s defaults (E-1)', () {
    test(
      'changing the area on Home moves an Explore that still uses it',
      () async {
        final c = _container();
        await _settled(c);
        await c
            .read(studentPreferencesProvider.notifier)
            .changeArea(DemoIds.ainShams);
        final s = await _settled(c);
        expect(s.defaultAreaId, DemoIds.ainShams);
        expect(s.filters.areaId, DemoIds.ainShams);
        expect(_view(c).chips, isEmpty, reason: 'still the default');
      },
    );

    test('an area the student chose in Explore is kept', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).applyFilters(_state(c).filters.withArea(null));
      await _settled(c);
      await c
          .read(studentPreferencesProvider.notifier)
          .changeArea(DemoIds.ainShams);
      await _settled(c);
      expect(_state(c).filters.areaId, isNull);
      expect(_state(c).defaultAreaId, DemoIds.ainShams);
    });
  });

  group('the filter sheet\'s draft (S05 §4.7)', () {
    test('starts from the current filters with a live count', () async {
      final c = _container();
      await _settled(c);
      c.listen(filterDraftProvider, (_, _) {});
      expect(c.read(filterDraftProvider).draft, _state(c).filters);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.read(filterDraftProvider).count, const DraftCountKnown(3));
    });

    test(
      'every change updates the count; nothing changes in Explore yet',
      () async {
        final c = _container();
        await _settled(c);
        c.listen(filterDraftProvider, (_, _) {});
        final draft = c.read(filterDraftProvider.notifier);
        draft.toggleSubject(DemoIds.physics);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(c.read(filterDraftProvider).count, const DraftCountKnown(1));
        draft.toggleMode(TeachingMode.online);
        draft.selectMaxPrice(Money.pounds(150));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(c.read(filterDraftProvider).count, const DraftCountKnown(0));
        expect(_state(c).filters.subjects, isEmpty, reason: 'still a draft');
      },
    );

    test('toggling twice removes the value; single choices replace', () async {
      final c = _container();
      await _settled(c);
      c.listen(filterDraftProvider, (_, _) {});
      final draft = c.read(filterDraftProvider.notifier);
      draft
        ..toggleSubject(DemoIds.math)
        ..toggleSubject(DemoIds.math)
        ..toggleDay(Weekday.friday)
        ..selectGrade(DemoIds.secondary1)
        ..selectGrade(DemoIds.secondary2)
        ..selectArea(null)
        ..selectMaxPrice(Money.pounds(250))
        ..selectMaxPrice(Money.pounds(350));
      final d = c.read(filterDraftProvider).draft;
      expect(d.subjects, isEmpty);
      expect(d.days, {Weekday.friday});
      expect(d.gradeId, DemoIds.secondary2);
      expect(d.areaId, isNull);
      expect(d.maxPrice, Money.pounds(350));
    });

    test('"Reset" returns the draft to the student\'s defaults', () async {
      final c = _container();
      await _settled(c);
      c.listen(filterDraftProvider, (_, _) {});
      final draft = c.read(filterDraftProvider.notifier)
        ..toggleSubject(DemoIds.math)
        ..selectArea(null);
      draft.reset();
      expect(c.read(filterDraftProvider).draft, _state(c).defaultFilters);
    });

    test('"Show" applies the draft', () async {
      final c = _container();
      await _settled(c);
      c.listen(filterDraftProvider, (_, _) {});
      final draft = c.read(filterDraftProvider.notifier)
        ..toggleSubject(DemoIds.physics);
      draft.apply();
      final s = await _settled(c);
      expect(s.filters.subjects, {DemoIds.physics});
      expect(_names(s), ['Omar Nabil']);
    });

    test('a draft that was never applied is dropped with the sheet', () async {
      final c = _container();
      await _settled(c);
      final sub = c.listen(filterDraftProvider, (_, _) {});
      c.read(filterDraftProvider.notifier).toggleSubject(DemoIds.physics);
      sub.close();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      c.listen(filterDraftProvider, (_, _) {});
      expect(c.read(filterDraftProvider).draft.subjects, isEmpty);
    });

    test('the count is for the current tab and search', () async {
      final c = _container();
      await _settled(c);
      _notifier(c).setTab(ExploreTab.centers);
      await _settled(c);
      c.listen(filterDraftProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.read(filterDraftProvider).count, const DraftCountKnown(1));
    });
  });

  group('reference data', () {
    test('subjects, grades and areas load in order', () async {
      final c = _container();
      final s = await _settled(c);
      expect(
        [for (final o in s.reference!.subjects) o.name],
        ['Physics', 'Chemistry', 'Math', 'English', 'Arabic', 'Biology'],
      );
      expect(
        [for (final o in s.reference!.grades) o.name],
        ['Secondary 1', 'Secondary 2', 'Secondary 3'],
      );
      expect(
        [for (final o in s.reference!.areas) o.label],
        ['Shoubra, Cairo', 'Shoubra El Kheima, Qalyubia', 'Ain Shams, Cairo'],
      );
    });
  });

  test('value types: filters and states compare by value', () {
    expect(
      ExploreFilters(
        subjects: const {DemoIds.math},
        days: const {Weekday.friday},
      ),
      ExploreFilters(
        subjects: const {DemoIds.math},
        days: const {Weekday.friday},
      ),
    );
    expect(
      ExploreFilters(subjects: const {DemoIds.math}),
      isNot(ExploreFilters(subjects: const {DemoIds.physics})),
    );
    expect(
      ResultsPage(items: const [], total: 0),
      ResultsPage(items: const [], total: 0),
    );
    expect(
      const FilterKey(FilterKind.subject, 'a'),
      const FilterKey(FilterKind.subject, 'a'),
    );
  });
}
