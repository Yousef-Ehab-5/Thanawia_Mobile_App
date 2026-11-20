import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_notifier.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/study_fixtures.dart';

// The teacher profile's ViewModel (S07 §7, §10): loading, opening on the right
// location, switching location in one step (FR-1), and refreshing.

const _shoubra = StudentPreferences(
  areaId: DemoIds.shoubra,
  gradeId: DemoIds.secondary3,
);

ProviderContainer _container({
  ConfigurableListings? listings,
  StudentPreferences? preferences = _shoubra,
}) {
  final container = ProviderContainer(
    overrides: demoOverrides(
      listings: listings ?? ConfigurableListings(demoListings()),
      profile: DemoProfileRepository(initial: preferences ?? studentFixture()),
    ),
  );
  addTearDown(container.dispose);
  return container;
}

/// Keeps the profile alive and waits until it is no longer loading.
Future<TeacherProfileState> _loaded(
  ProviderContainer container,
  TeacherProfileRequest request,
) async {
  container.listen(teacherProfileProvider(request), (_, _) {});
  for (var i = 0; i < 200; i++) {
    final state = container.read(teacherProfileProvider(request));
    if (state is! ProfileLoading) return state;
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
  fail('The profile never finished loading');
}

TeacherProfileNotifier _notifier(
  ProviderContainer c,
  TeacherProfileRequest r,
) => c.read(teacherProfileProvider(r).notifier);

TeacherProfileState _state(ProviderContainer c, TeacherProfileRequest r) =>
    c.read(teacherProfileProvider(r));

const _omar = TeacherProfileRequest(DemoIds.omar);
const _ahmed = TeacherProfileRequest(DemoIds.ahmed);

void main() {
  group('loading (S07 §7)', () {
    test('starts loading, then shows the profile', () async {
      final c = _container();
      c.listen(teacherProfileProvider(_omar), (_, _) {});
      expect(_state(c, _omar), const ProfileLoading());
      final state = await _loaded(c, _omar);
      final data = (state as ProfileLoaded).data;
      expect(data.name, 'Omar Nabil');
      expect(data.selected, isNotNull);
    });

    test('an unknown teacher is "no longer listed"', () async {
      final c = _container();
      const request = TeacherProfileRequest(TeacherId('secret-internal-id'));
      expect(await _loaded(c, request), const ProfileNotListed());
    });

    test('a failed request is an error; "Try again" asks again', () async {
      final repository = ConfigurableListings(demoListings())
        ..profileFailure = const UnexpectedFailure('boom');
      final c = _container(listings: repository);
      final failed = await _loaded(c, _omar) as ProfileFailed;
      expect(failed.isOffline, isFalse);
      repository.profileFailure = null;
      unawaited(_notifier(c, _omar).retry());
      expect(_state(c, _omar), const ProfileLoading());
      final state = await _loaded(c, _omar);
      expect(state, isA<ProfileLoaded>());
      expect(repository.profileRequests, 2);
    });

    test('offline is its own state and never claims saved details', () async {
      final repository = ConfigurableListings(demoListings())
        ..profileFailure = const OfflineFailure();
      final c = _container(listings: repository);
      final failed = await _loaded(c, _omar) as ProfileFailed;
      expect(failed.isOffline, isTrue);
    });
  });

  group('which location opens (S07 §4.5, §6)', () {
    test('the location in the link', () async {
      final c = _container();
      const request = TeacherProfileRequest(
        DemoIds.ahmed,
        BranchLocation(DemoIds.horizonAinShams),
      );
      final data = ((await _loaded(c, request)) as ProfileLoaded).data;
      expect(data.selected!.locationId, DemoIds.horizonAinShams.value);
    });

    test('Online from the link', () async {
      final c = _container();
      const request = TeacherProfileRequest(DemoIds.ahmed, OnlineLocation());
      final data = ((await _loaded(c, request)) as ProfileLoaded).data;
      expect(data.selected!.locationId, RoutePaths.onlineLocation);
    });

    test('with no link, the first branch in the student\'s area', () async {
      final c = _container(
        preferences: const StudentPreferences(
          areaId: DemoIds.ainShams,
          gradeId: DemoIds.secondary3,
        ),
      );
      final data = ((await _loaded(c, _ahmed)) as ProfileLoaded).data;
      expect(data.selected!.locationId, DemoIds.horizonAinShams.value);
    });

    test('with no link and no area, the first location', () async {
      final c = _container(preferences: const StudentPreferences());
      final data = ((await _loaded(c, _ahmed)) as ProfileLoaded).data;
      expect(data.selected!.locationId, DemoIds.horizonShoubra.value);
    });
  });

  group('a requested location that is gone', () {
    const gone = TeacherProfileRequest(
      DemoIds.ahmed,
      BranchLocation(BranchId('removed-branch')),
    );

    test('is shown as unavailable, never replaced by another', () async {
      final c = _container();
      final data = ((await _loaded(c, gone)) as ProfileLoaded).data;
      expect(data.selected, isNull);
      expect(data.unavailable, isNotNull);
      expect(data.actions.isEmpty, isTrue);
      expect(data.name, 'Ahmed Hossam');
      expect(data.locations, hasLength(3));
    });

    test('Online asked for but not taught is unavailable too', () async {
      final c = _container();
      const request = TeacherProfileRequest(DemoIds.mariam, OnlineLocation());
      final data = ((await _loaded(c, request)) as ProfileLoaded).data;
      expect(data.selected, isNull);
      expect(data.unavailable, isNotNull);
    });

    test('the student can then choose a real location', () async {
      final c = _container();
      await _loaded(c, gone);
      final selected = _notifier(
        c,
        gone,
      ).selectLocation(RoutePaths.onlineLocation);
      expect(selected, isNotNull);
      final data = (_state(c, gone) as ProfileLoaded).data;
      expect(data.unavailable, isNull);
      expect(data.selected!.locationId, RoutePaths.onlineLocation);
    });

    test('refreshing asks for it again and still does not fall back', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _loaded(c, gone);
      expect(await _notifier(c, gone).refresh(), isTrue);
      final data = (_state(c, gone) as ProfileLoaded).data;
      expect(data.selected, isNull);
      expect(data.unavailable, isNotNull);
      expect(repository.profileRequests, 2);
    });

    test('after the student chose, refreshing keeps that choice', () async {
      final c = _container();
      await _loaded(c, gone);
      _notifier(c, gone).selectLocation(DemoIds.horizonAinShams.value);
      expect(await _notifier(c, gone).refresh(), isTrue);
      final data = (_state(c, gone) as ProfileLoaded).data;
      expect(data.selected!.locationId, DemoIds.horizonAinShams.value);
      expect(data.unavailable, isNull);
    });
  });

  group('choosing a location (FR-1, S07 §4.8)', () {
    test(
      'rebuilds the card, schedule, price, line and actions together',
      () async {
        final c = _container();
        final before = ((await _loaded(c, _ahmed)) as ProfileLoaded).data;
        expect(before.selected!.locationId, DemoIds.horizonShoubra.value);

        final announced = _notifier(
          c,
          _ahmed,
        ).selectLocation(RoutePaths.onlineLocation);
        final after = (_state(c, _ahmed) as ProfileLoaded).data;
        expect(announced, same(after.selected));
        expect(after.selected!.locationId, RoutePaths.onlineLocation);
        expect(after.selected!.card.isOnline, isTrue);
        expect(after.selected!.offerings.single.price?.unit, '/ month');
        expect(after.actions, after.selected!.actions);
        expect(after.actions.directions.name, 'hidden');
        // Teacher-level values do not change.
        expect(after.name, before.name);
        expect(after.about, before.about);
        expect(after.locations, before.locations);
      },
    );

    test('every location of a teacher can be chosen in turn', () async {
      final c = _container();
      final data = ((await _loaded(c, _ahmed)) as ProfileLoaded).data;
      for (final option in data.locations.reversed) {
        _notifier(c, _ahmed).selectLocation(option.id);
        final shown = (_state(c, _ahmed) as ProfileLoaded).data.selected!;
        expect(shown.locationId, option.id);
        expect(shown.card.isOnline, option.isOnline);
      }
    });

    test('choosing the one already shown changes nothing', () async {
      final c = _container();
      await _loaded(c, _ahmed);
      final before = _state(c, _ahmed);
      expect(
        _notifier(c, _ahmed).selectLocation(DemoIds.horizonShoubra.value),
        isNull,
      );
      expect(_state(c, _ahmed), before);
    });

    test('an unknown location changes nothing', () async {
      final c = _container();
      await _loaded(c, _ahmed);
      final before = _state(c, _ahmed);
      expect(_notifier(c, _ahmed).selectLocation('nowhere'), isNull);
      expect(_state(c, _ahmed), before);
    });

    test('choosing before the profile has loaded does nothing', () {
      final c = _container();
      c.listen(teacherProfileProvider(_ahmed), (_, _) {});
      expect(
        _notifier(c, _ahmed).selectLocation(RoutePaths.onlineLocation),
        isNull,
      );
    });

    test('choosing needs no new request', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _loaded(c, _ahmed);
      _notifier(c, _ahmed).selectLocation(RoutePaths.onlineLocation);
      expect(repository.profileRequests, 1);
    });
  });

  group('refreshing (S07 §6)', () {
    test('keeps the location the student is looking at', () async {
      final c = _container();
      await _loaded(c, _ahmed);
      _notifier(c, _ahmed).selectLocation(RoutePaths.onlineLocation);
      expect(await _notifier(c, _ahmed).refresh(), isTrue);
      final data = (_state(c, _ahmed) as ProfileLoaded).data;
      expect(data.selected!.locationId, RoutePaths.onlineLocation);
    });

    test('a failed refresh keeps the profile and says so', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _loaded(c, _omar);
      final before = _state(c, _omar);
      repository.profileFailure = const UnexpectedFailure('boom');
      expect(await _notifier(c, _omar).refresh(), isFalse);
      expect(_state(c, _omar), before);
    });

    test('a teacher who is no longer listed shows that', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _loaded(c, _omar);
      repository.profileFailure = const NotFoundFailure();
      expect(await _notifier(c, _omar).refresh(), isTrue);
      expect(_state(c, _omar), const ProfileNotListed());
    });
  });

  group('value types', () {
    test('requests and states compare by value', () {
      expect(
        const TeacherProfileRequest(DemoIds.omar, OnlineLocation()),
        const TeacherProfileRequest(DemoIds.omar, OnlineLocation()),
      );
      expect(
        const TeacherProfileRequest(DemoIds.omar),
        isNot(const TeacherProfileRequest(DemoIds.ahmed)),
      );
      expect(const ProfileLoading(), const ProfileLoading());
      expect(
        const ProfileFailed(OfflineFailure()),
        const ProfileFailed(OfflineFailure()),
      );
    });

    test('each teacher and location has its own provider state', () async {
      final c = _container();
      await _loaded(c, _omar);
      await _loaded(c, _ahmed);
      expect((_state(c, _omar) as ProfileLoaded).data.name, 'Omar Nabil');
      expect((_state(c, _ahmed) as ProfileLoaded).data.name, 'Ahmed Hossam');
    });
  });
}
