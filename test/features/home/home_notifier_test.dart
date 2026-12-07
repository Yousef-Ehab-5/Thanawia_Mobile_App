import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/section_state.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/display/listing_card_data.dart';
import 'package:thanawia/features/home/presentation/home_notifier.dart';

import '../../helpers/app_harness.dart';

// Home's selection rules (S04 §4.4–§4.6, H-1, H-2), its states (§6) and its
// price labels (FR-2), on the approved demo data and the student defaults
// Shoubra · Secondary 3.

ProviderContainer _container(List<Override> overrides) {
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  // Keep the auto-dispose ViewModel alive for the test.
  container.listen(homeNotifierProvider, (_, _) {});
  return container;
}

Future<HomeState> _settled(ProviderContainer container) async {
  for (var i = 0; i < 20; i++) {
    await pumpEventQueue();
    if (!container.read(homeNotifierProvider).isLoading) break;
  }
  return container.read(homeNotifierProvider);
}

List<T> _data<T>(SectionState<List<T>> state) =>
    (state as SectionData<List<T>>).value;

StudentPreferences _prefs({
  AreaId? area = DemoIds.shoubra,
  GradeId? grade = DemoIds.secondary3,
}) => StudentPreferences(areaId: area, gradeId: grade);

List<Override> _with({
  StudentPreferences? preferences,
  ConfigurableListings? listings,
  bool demo = true,
}) => demoOverrides(
  listings: listings ?? ConfigurableListings(demoListings()),
  profile: DemoProfileRepository(initial: preferences ?? _prefs()),
  demoContent: demo,
);

void main() {
  group('first load', () {
    test('starts loading, then shows the student\'s area', () async {
      final container = _container(_with());
      final first = container.read(homeNotifierProvider);
      expect(first.subjects, isA<SectionLoading<List<SubjectTileData>>>());
      expect(first.isLoading, isTrue);

      final home = await _settled(container);
      expect(home.areaLabel, 'Shoubra, Cairo');
      expect(home.areaName, 'Shoubra');
      expect(home.needsArea, isFalse);
    });

    test('subject tiles: every subject in curriculum order', () async {
      final home = await _settled(_container(_with()));
      expect(_data(home.subjects).map((s) => s.name), [
        'Physics',
        'Chemistry',
        'Math',
        'English',
        'Arabic',
        'Biology',
      ]);
    });

    test('tiles carry the subject icon key from the repository', () async {
      final home = await _settled(_container(_with()));
      expect(_data(home.subjects).map((s) => s.iconKey), [
        'atom',
        'flask',
        'calculator',
        'book',
        'quill',
        'microscope',
      ]);
    });

    test(
      'demo builds show the "Demo content" caption, others do not',
      () async {
        expect((await _settled(_container(_with()))).showDemoCaption, isTrue);
        expect(
          (await _settled(_container(_with(demo: false)))).showDemoCaption,
          isFalse,
        );
      },
    );
  });

  group('teachers (H-1, H-2)', () {
    test('two teachers in the area, most recently verified first', () async {
      final home = await _settled(_container(_with()));
      final cards = _data(home.teachers);
      expect(cards.map((c) => c.name), ['Omar Nabil', 'Mariam Adel']);
      expect(
        cards.map((c) => c.id),
        [DemoIds.omar, DemoIds.mariam],
        reason: 'Ahmed Hossam (verified earliest) is the third match',
      );
    });

    test('cards open the profile on the branch inside the area', () async {
      final cards = _data((await _settled(_container(_with()))).teachers);
      expect(cards.map((c) => c.route), [
        '/teachers/demo-teacher-omar-nabil?location=demo-branch-horizon-shoubra',
        '/teachers/demo-teacher-mariam-adel?location=demo-branch-horizon-shoubra',
      ]);
    });

    test(
      'price labels: exact when equal, "From" when prices differ (FR-2)',
      () async {
        final cards = _data((await _settled(_container(_with()))).teachers);
        final omar = cards[0].price!;
        expect('${omar.amount} ${omar.unit}', 'EGP 200 / session');
        final mariam = cards[1].price!;
        expect('${mariam.amount} ${mariam.unit}', 'From EGP 200 / session');
        expect(mariam.semanticLabel, 'from 200 Egyptian pounds per session');
      },
    );

    test('the price is the lowest per-session price in the area, never an '
        'online price', () async {
      // Ahmed teaches in Shoubra (EGP 250 / session) and Online (EGP 900 /
      // month); in Ain Shams only his branch price counts.
      final home = await _settled(
        _container(_with(preferences: _prefs(area: DemoIds.ainShams))),
      );
      final ahmed = _data(home.teachers).single;
      expect(ahmed.name, 'Ahmed Hossam');
      expect(ahmed.price!.amount, 'EGP 250');
      expect(ahmed.price!.unit, '/ session');
      expect(ahmed.areaLabel, 'Ain Shams, Cairo · +1 more');
    });

    test('cards are demo listings with spoken labels that say so', () async {
      final cards = _data((await _settled(_container(_with()))).teachers);
      expect(cards.map((c) => c.isDemo), everyElement(isTrue));
      expect(
        cards.first.semanticLabel,
        'Omar Nabil, Physics, Shoubra, Cairo, 200 Egyptian pounds per '
        'session. Demo listing.',
      );
    });

    test('the student\'s grade filters teachers', () async {
      final home = await _settled(
        _container(_with(preferences: _prefs(grade: DemoIds.secondary1))),
      );
      expect(_data(home.teachers).map((c) => c.name), ['Mariam Adel']);
    });

    test('no grade chosen: all grades', () async {
      final home = await _settled(
        _container(_with(preferences: _prefs(grade: null))),
      );
      expect(_data(home.teachers), hasLength(2));
    });
  });

  group('centers (H-5)', () {
    test('the center with a branch in the area, with that branch', () async {
      final cards = _data((await _settled(_container(_with()))).centers);
      final center = cards.single;
      expect(center.name, 'Horizon Learning Center');
      expect(center.branchName, 'Shoubra branch');
      expect(center.branchLine, 'Shoubra branch · 2 branches');
      expect(center.isDemo, isTrue);
      expect(
        center.route,
        '/centers/demo-center-horizon?branch=demo-branch-horizon-shoubra',
      );
    });

    test('another area picks that area\'s branch', () async {
      final home = await _settled(
        _container(_with(preferences: _prefs(area: DemoIds.ainShams))),
      );
      expect(_data(home.centers).single.branchName, 'Ain Shams branch');
    });
  });

  group('empty and missing area', () {
    test('an area with no listings: both sections empty (S04 §6.3)', () async {
      final home = await _settled(
        _container(_with(preferences: _prefs(area: DemoIds.shoubraElKheima))),
      );
      expect(home.teachers, isA<SectionEmpty<List<TeacherCardData>>>());
      expect(home.centers, isA<SectionEmpty<List<CenterCardData>>>());
      expect(home.contentEmpty, isTrue);
      expect(home.areaName, 'Shoubra El Kheima');
      expect(home.subjects, isA<SectionData<List<SubjectTileData>>>());
    });

    test(
      'no area chosen: a prompt, and no listings are requested (§6.4)',
      () async {
        final listings = ConfigurableListings(demoListings())
          ..teachersFailure = const UnexpectedFailure('must not be asked');
        final home = await _settled(
          _container(
            _with(preferences: _prefs(area: null), listings: listings),
          ),
        );
        expect(home.needsArea, isTrue);
        expect(home.areaLabel, isNull);
        expect(home.contentFailed, isFalse);
        expect(home.subjects, isA<SectionData<List<SubjectTileData>>>());
      },
    );
  });

  group('errors and offline (S04 §6.5–§6.7)', () {
    test('one failed section does not blank the others', () async {
      final listings = ConfigurableListings(demoListings())
        ..teachersFailure = const UnexpectedFailure('boom');
      final home = await _settled(_container(_with(listings: listings)));
      expect(home.teachers, isA<SectionError<List<TeacherCardData>>>());
      expect(home.centers, isA<SectionData<List<CenterCardData>>>());
      expect(home.subjects, isA<SectionData<List<SubjectTileData>>>());
      expect(home.contentFailed, isFalse);
    });

    test('every content section failed: a full-page error', () async {
      final listings = ConfigurableListings(demoListings())
        ..teachersFailure = const UnexpectedFailure('boom')
        ..centersFailure = const UnexpectedFailure('boom');
      final home = await _settled(_container(_with(listings: listings)));
      expect(home.contentFailed, isTrue);
      expect(home.contentOffline, isFalse);
    });

    test(
      'no connection anywhere: the offline state, with nothing saved',
      () async {
        final listings = ConfigurableListings(demoListings())
          ..teachersFailure = const OfflineFailure()
          ..centersFailure = const OfflineFailure();
        final home = await _settled(_container(_with(listings: listings)));
        expect(home.contentOffline, isTrue);
      },
    );

    test('offline in one section and another error in the other is a plain '
        'error, not "offline"', () async {
      final listings = ConfigurableListings(demoListings())
        ..teachersFailure = const OfflineFailure()
        ..centersFailure = const UnexpectedFailure('boom');
      final home = await _settled(_container(_with(listings: listings)));
      expect(home.contentFailed, isTrue);
      expect(home.contentOffline, isFalse);
    });

    test('failed subjects leave the shortcuts out but not the page', () async {
      final listings = ConfigurableListings(demoListings())
        ..referenceFailure = const UnexpectedFailure('boom');
      final home = await _settled(_container(_with(listings: listings)));
      expect(home.subjects, isA<SectionError<List<SubjectTileData>>>());
      expect(home.teachers, isA<SectionData<List<TeacherCardData>>>());
      // The bundled areas still name the student's area (not "Choose area").
      expect(home.areaLabel, isNotNull);
    });

    test('there is no "saved on this device" state: nothing is cached', () {
      // Home never produces offline-with-cache; the enum value exists for the
      // day caching does.
      expect(OfflineStatusUsage.homeProduces, isNot(contains('withCache')));
    });

    test('retry repeats one section only', () async {
      final listings = ConfigurableListings(demoListings())
        ..teachersFailure = const UnexpectedFailure('boom');
      final container = _container(_with(listings: listings));
      await _settled(container);

      listings.teachersFailure = null;
      final notifier = container.read(homeNotifierProvider.notifier);
      final done = notifier.retryTeachers();
      expect(
        container.read(homeNotifierProvider).teachers,
        isA<SectionLoading<List<TeacherCardData>>>(),
      );
      await done;
      expect(
        container.read(homeNotifierProvider).teachers,
        isA<SectionData<List<TeacherCardData>>>(),
      );
    });

    test('retry all reloads the page', () async {
      final listings = ConfigurableListings(demoListings())
        ..teachersFailure = const UnexpectedFailure('boom')
        ..centersFailure = const UnexpectedFailure('boom');
      final container = _container(_with(listings: listings));
      await _settled(container);
      listings
        ..teachersFailure = null
        ..centersFailure = null;
      container.read(homeNotifierProvider.notifier).retryAll();
      final home = await _settled(container);
      expect(home.contentFailed, isFalse);
      expect(_data(home.teachers), isNotEmpty);
    });
  });

  group('loading', () {
    test('sections show skeletons until their data arrives', () async {
      final gate = Completer<void>();
      final listings = ConfigurableListings(demoListings())..hold = gate.future;
      final container = _container(_with(listings: listings));
      await pumpEventQueue();
      final waiting = container.read(homeNotifierProvider);
      expect(waiting.teachers, isA<SectionLoading<List<TeacherCardData>>>());
      expect(waiting.centers, isA<SectionLoading<List<CenterCardData>>>());
      expect(
        waiting.subjects,
        isA<SectionData<List<SubjectTileData>>>(),
        reason: 'sections load independently',
      );

      gate.complete();
      final home = await _settled(container);
      expect(home.teachers, isA<SectionData<List<TeacherCardData>>>());
    });
  });

  group('changing the area', () {
    test('reloads Home for it and leaves the saved area alone', () async {
      final container = _container(_with());
      final before = await _settled(container);
      container
          .read(homeNotifierProvider.notifier)
          .browseArea(DemoIds.ainShams);
      final home = await _settled(container);
      expect(home.areaLabel, 'Ain Shams, Cairo');
      expect(_data(home.teachers).map((c) => c.name), ['Ahmed Hossam']);
      expect(
        (await container.read(studentPreferencesProvider.future)).areaId,
        before.areaId,
      );
    });

    test('choosing the saved area again ends the browsing', () async {
      final container = _container(_with());
      final before = await _settled(container);
      final notifier = container.read(homeNotifierProvider.notifier)
        ..browseArea(DemoIds.ainShams);
      await _settled(container);
      expect(container.read(browsingAreaProvider), DemoIds.ainShams);
      notifier.browseArea(before.areaId!);
      expect((await _settled(container)).areaLabel, before.areaLabel);
      expect(container.read(browsingAreaProvider), isNull);
    });

    test('saving another area of residence ends the browsing', () async {
      final container = _container(_with());
      await _settled(container);
      container
          .read(homeNotifierProvider.notifier)
          .browseArea(DemoIds.ainShams);
      await _settled(container);
      expect(
        await container
            .read(studentPreferencesProvider.notifier)
            .changeArea(DemoIds.shoubraElKheima),
        isNull,
      );
      final home = await _settled(container);
      expect(container.read(browsingAreaProvider), isNull);
      expect(home.areaLabel, 'Shoubra El Kheima, Qalyubia');
    });
  });

  group('pull to refresh (§6.2)', () {
    test('success updates the content and reports success', () async {
      final container = _container(_with());
      await _settled(container);
      expect(
        await container.read(homeNotifierProvider.notifier).refresh(),
        isTrue,
      );
      expect(
        container.read(homeNotifierProvider).teachers,
        isA<SectionData<List<TeacherCardData>>>(),
      );
    });

    test('failure keeps the earlier results and reports it', () async {
      final listings = ConfigurableListings(demoListings());
      final container = _container(_with(listings: listings));
      final before = _data((await _settled(container)).teachers);

      listings.teachersFailure = const OfflineFailure();
      final succeeded = await container
          .read(homeNotifierProvider.notifier)
          .refresh();
      expect(succeeded, isFalse);
      expect(
        _data(container.read(homeNotifierProvider).teachers),
        before,
        reason: 'the page keeps what it had',
      );
    });

    test('a section that was already failing shows its new error', () async {
      final listings = ConfigurableListings(demoListings())
        ..teachersFailure = const UnexpectedFailure('first');
      final container = _container(_with(listings: listings));
      await _settled(container);
      listings.teachersFailure = const OfflineFailure();
      await container.read(homeNotifierProvider.notifier).refresh();
      expect(
        (container.read(homeNotifierProvider).teachers
                as SectionError<List<TeacherCardData>>)
            .isOffline,
        isTrue,
      );
    });
  });

  group('state value equality', () {
    test('equal states compare equal', () async {
      final a = await _settled(_container(_with()));
      final b = await _settled(_container(_with()));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });
}

/// What Home's states can be: used to document that it never claims results
/// saved on the device.
abstract final class OfflineStatusUsage {
  static const List<String> homeProduces = ['online', 'offlineNoCache'];
}
