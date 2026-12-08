import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/listings/class_booking_states.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/display/teacher_profile_data.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_notifier.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/results.dart';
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
  ReadClassBookingStates? states,
}) {
  final container = ProviderContainer(
    overrides: [
      ...demoOverrides(
        listings: listings ?? ConfigurableListings(demoListings()),
        profile: DemoProfileRepository(
          initial: preferences ?? studentFixture(),
        ),
      ),
      if (states != null) classBookingStatesProvider.overrideWithValue(states),
    ],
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
      expect(data.venues, isNotEmpty);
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

  group('which venue comes first (S07 §4.5, §6)', () {
    Future<List<String>> order(
      ProviderContainer c,
      TeacherProfileRequest request,
    ) async => [
      for (final v
          in ((await _loaded(c, request)) as ProfileLoaded).data.venues)
        v.locationId,
    ];

    test('the location in the link', () async {
      const request = TeacherProfileRequest(
        DemoIds.ahmed,
        BranchLocation(DemoIds.horizonAinShams),
      );
      final ids = await order(_container(), request);
      expect(ids.first, DemoIds.horizonAinShams.value);
      expect(ids, hasLength(3));
    });

    test('Online from the link', () async {
      const request = TeacherProfileRequest(DemoIds.ahmed, OnlineLocation());
      final ids = await order(_container(), request);
      expect(ids.first, RoutePaths.onlineLocation);
    });

    test('with no link, the first branch in the student\'s area', () async {
      final c = _container(
        preferences: const StudentPreferences(
          areaId: DemoIds.ainShams,
          gradeId: DemoIds.secondary3,
        ),
      );
      expect((await order(c, _ahmed)).first, DemoIds.horizonAinShams.value);
    });

    test('with no link and no area, the profile\'s order', () async {
      final c = _container(preferences: const StudentPreferences());
      expect((await order(c, _ahmed)).first, DemoIds.horizonShoubra.value);
    });

    test('a linked location that is gone is said; all are shown', () async {
      const gone = TeacherProfileRequest(
        DemoIds.ahmed,
        BranchLocation(BranchId('removed-branch')),
      );
      final c = _container();
      final data = ((await _loaded(c, gone)) as ProfileLoaded).data;
      expect(data.locationNotice, isNotNull);
      expect(data.venues, hasLength(3));
      expect(await _notifier(c, gone).refresh(), isTrue);
      expect((_state(c, gone) as ProfileLoaded).data.locationNotice, isNotNull);
    });
  });

  group('filtering the classes', () {
    test('rebuilds from those classes only, without a new request', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _loaded(c, _ahmed);
      _notifier(c, _ahmed).selectTab(ClassTab.online);
      final data = (_state(c, _ahmed) as ProfileLoaded).data;
      expect(data.tab, ClassTab.online);
      expect(data.venues.single.locationId, RoutePaths.onlineLocation);
      expect(data.venues.single.classes.single.price?.unit, '/ month');
      expect(data.actions, data.venues.single.actions);
      expect(repository.profileRequests, 1);
    });

    test('before the profile has loaded does nothing', () {
      final c = _container();
      c.listen(teacherProfileProvider(_ahmed), (_, _) {});
      _notifier(c, _ahmed).selectTab(ClassTab.online);
      expect(_state(c, _ahmed), const ProfileLoading());
    });
  });

  group('booking states come from the server', () {
    test('are shown per class, read again on refresh', () async {
      var state = ClassBookingState.open;
      final listings = demoListings();
      final profile = unwrap(await listings.teacherProfile(DemoIds.omar));
      final first = profile.locations.first.offerings.first.id;
      final c = _container(states: (_) async => {first: state});
      List<String?> labels() => [
        for (final v in (_state(c, _omar) as ProfileLoaded).data.venues)
          for (final b in v.classes) b.bookingLabel,
      ];
      await _loaded(c, _omar);
      expect(labels(), contains('Booking open'));
      expect(labels(), contains(null));
      state = ClassBookingState.paused;
      await _notifier(c, _omar).refresh();
      expect(labels(), contains('Booking paused'));
    });

    test('a failed read hides them and keeps the profile', () async {
      final c = _container(states: (_) async => throw StateError('offline'));
      final data = ((await _loaded(c, _omar)) as ProfileLoaded).data;
      expect([
        for (final v in data.venues)
          for (final b in v.classes) b.bookingLabel,
      ], everyElement(isNull));
    });
  });

  group('refreshing (S07 §6)', () {
    test('keeps the filter the student chose', () async {
      final c = _container();
      await _loaded(c, _ahmed);
      _notifier(c, _ahmed).selectTab(ClassTab.online);
      expect(await _notifier(c, _ahmed).refresh(), isTrue);
      expect((_state(c, _ahmed) as ProfileLoaded).data.tab, ClassTab.online);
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
