import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/features/center_profile/presentation/center_profile_notifier.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/study_fixtures.dart';

// The center profile's ViewModel (S08 §7, §10): loading, opening on the right
// branch, switching branch in one step (FR-1), the teacher list's expansion,
// a requested branch that is gone (C-5), and refreshing.

const _shoubra = StudentPreferences(
  areaId: DemoIds.shoubra,
  gradeId: DemoIds.secondary3,
);

const _horizon = CenterProfileRequest(DemoIds.horizon);
const _gone = CenterProfileRequest(DemoIds.horizon, BranchId('removed-branch'));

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

Future<CenterProfileState> _loaded(
  ProviderContainer container,
  CenterProfileRequest request,
) async {
  container.listen(centerProfileProvider(request), (_, _) {});
  for (var i = 0; i < 200; i++) {
    final state = container.read(centerProfileProvider(request));
    if (state is! CenterProfileLoading) return state;
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
  fail('The center profile never finished loading');
}

CenterProfileNotifier _notifier(ProviderContainer c, CenterProfileRequest r) =>
    c.read(centerProfileProvider(r).notifier);

CenterProfileState _state(ProviderContainer c, CenterProfileRequest r) =>
    c.read(centerProfileProvider(r));

CenterProfileLoaded _data(ProviderContainer c, CenterProfileRequest r) =>
    _state(c, r) as CenterProfileLoaded;

void main() {
  group('loading (S08 §7)', () {
    test('starts loading, then shows the profile', () async {
      final c = _container();
      c.listen(centerProfileProvider(_horizon), (_, _) {});
      expect(_state(c, _horizon), const CenterProfileLoading());
      final loaded = (await _loaded(c, _horizon)) as CenterProfileLoaded;
      expect(loaded.data.name, 'Horizon Learning Center');
      expect(loaded.data.selected!.name, 'Shoubra branch');
      expect(loaded.teachersExpanded, isFalse);
    });

    test('an unknown center is "no longer listed"', () async {
      final c = _container();
      const request = CenterProfileRequest(CenterId('secret-internal-id'));
      expect(await _loaded(c, request), const CenterNotListed());
    });

    test('a failed request is an error; "Try again" asks again', () async {
      final repository = ConfigurableListings(demoListings())
        ..centerProfileFailure = const UnexpectedFailure('boom');
      final c = _container(listings: repository);
      final failed = await _loaded(c, _horizon) as CenterProfileFailed;
      expect(failed.isOffline, isFalse);
      repository.centerProfileFailure = null;
      unawaited(_notifier(c, _horizon).retry());
      expect(_state(c, _horizon), const CenterProfileLoading());
      expect(await _loaded(c, _horizon), isA<CenterProfileLoaded>());
      expect(repository.centerProfileRequests, 2);
    });

    test('offline is its own state and never claims saved details', () async {
      final repository = ConfigurableListings(demoListings())
        ..centerProfileFailure = const OfflineFailure();
      final c = _container(listings: repository);
      final failed = await _loaded(c, _horizon) as CenterProfileFailed;
      expect(failed.isOffline, isTrue);
    });
  });

  group('which branch opens (S08 §4.4, §6)', () {
    test('the branch in the link', () async {
      final c = _container();
      const request = CenterProfileRequest(
        DemoIds.horizon,
        DemoIds.horizonAinShams,
      );
      await _loaded(c, request);
      expect(
        _data(c, request).data.selected!.branchId,
        DemoIds.horizonAinShams,
      );
    });

    test("with no link, the branch in the student's area", () async {
      final c = _container(
        preferences: const StudentPreferences(
          areaId: DemoIds.ainShams,
          gradeId: DemoIds.secondary3,
        ),
      );
      await _loaded(c, _horizon);
      expect(
        _data(c, _horizon).data.selected!.branchId,
        DemoIds.horizonAinShams,
      );
    });

    test('with no link and no area, the first branch', () async {
      final c = _container(preferences: const StudentPreferences());
      await _loaded(c, _horizon);
      expect(
        _data(c, _horizon).data.selected!.branchId,
        DemoIds.horizonShoubra,
      );
    });
  });

  group('choosing a branch (FR-1, S08 §4.4)', () {
    test(
      'rebuilds the area, address, teachers, schedule, line and actions',
      () async {
        final c = _container();
        await _loaded(c, _horizon);
        final before = _data(c, _horizon).data;
        expect(before.selected!.teachers, hasLength(3));

        final announced = _notifier(
          c,
          _horizon,
        ).selectBranch(DemoIds.horizonAinShams);
        final after = _data(c, _horizon).data;
        expect(announced, same(after.selected));
        expect(after.selected!.areaLabel, 'Ain Shams, Cairo');
        expect(after.selected!.address, 'Demo address · Ain Shams, Cairo');
        expect(
          [for (final t in after.selected!.teachers) t.name],
          ['Ahmed Hossam'],
        );
        expect(after.selected!.slots, hasLength(1));
        expect(after.actions, after.selected!.actions);
        // Center-level values do not change.
        expect(after.name, before.name);
        expect(after.description, before.description);
        expect(after.branches, before.branches);
      },
    );

    test('the teacher list collapses again on a branch change', () async {
      final c = _container();
      await _loaded(c, _horizon);
      _notifier(c, _horizon).toggleTeachers();
      expect(_data(c, _horizon).teachersExpanded, isTrue);
      _notifier(c, _horizon).selectBranch(DemoIds.horizonAinShams);
      expect(_data(c, _horizon).teachersExpanded, isFalse);
    });

    test('choosing the one already shown changes nothing', () async {
      final c = _container();
      await _loaded(c, _horizon);
      final before = _state(c, _horizon);
      expect(
        _notifier(c, _horizon).selectBranch(DemoIds.horizonShoubra),
        isNull,
      );
      expect(_state(c, _horizon), before);
    });

    test('an unknown branch changes nothing', () async {
      final c = _container();
      await _loaded(c, _horizon);
      final before = _state(c, _horizon);
      expect(
        _notifier(c, _horizon).selectBranch(const BranchId('nowhere')),
        isNull,
      );
      expect(_state(c, _horizon), before);
    });

    test('choosing before the profile has loaded does nothing', () {
      final c = _container();
      c.listen(centerProfileProvider(_horizon), (_, _) {});
      expect(
        _notifier(c, _horizon).selectBranch(DemoIds.horizonAinShams),
        isNull,
      );
    });

    test('choosing needs no new request', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _loaded(c, _horizon);
      _notifier(c, _horizon).selectBranch(DemoIds.horizonAinShams);
      expect(repository.centerProfileRequests, 1);
    });
  });

  group('"See all ({n})" (S08 C-1)', () {
    test('expands and collapses the list in place', () async {
      final c = _container();
      await _loaded(c, _horizon);
      expect(_data(c, _horizon).teachersExpanded, isFalse);
      _notifier(c, _horizon).toggleTeachers();
      expect(_data(c, _horizon).teachersExpanded, isTrue);
      _notifier(c, _horizon).toggleTeachers();
      expect(_data(c, _horizon).teachersExpanded, isFalse);
    });

    test('a branch with two teachers or fewer has nothing to expand', () async {
      final c = _container();
      const request = CenterProfileRequest(
        DemoIds.horizon,
        DemoIds.horizonAinShams,
      );
      await _loaded(c, request);
      _notifier(c, request).toggleTeachers();
      expect(_data(c, request).teachersExpanded, isFalse);
    });

    test('is ignored before the profile loads', () {
      final c = _container();
      c.listen(centerProfileProvider(_horizon), (_, _) {});
      _notifier(c, _horizon).toggleTeachers();
      expect(_state(c, _horizon), const CenterProfileLoading());
    });
  });

  group('a requested branch that is gone (C-5)', () {
    test('is shown as unavailable, never replaced by another', () async {
      final c = _container();
      await _loaded(c, _gone);
      final data = _data(c, _gone).data;
      expect(data.selected, isNull);
      expect(data.unavailable, isNotNull);
      expect(data.actions.isEmpty, isTrue);
      expect(data.name, 'Horizon Learning Center');
      expect(data.branches, hasLength(2));
    });

    test("the student's area does not pick one either", () async {
      final c = _container(
        preferences: const StudentPreferences(
          areaId: DemoIds.ainShams,
          gradeId: DemoIds.secondary3,
        ),
      );
      await _loaded(c, _gone);
      expect(_data(c, _gone).data.selected, isNull);
    });

    test('the student can then choose a real branch', () async {
      final c = _container();
      await _loaded(c, _gone);
      final selected = _notifier(
        c,
        _gone,
      ).selectBranch(DemoIds.horizonAinShams);
      expect(selected, isNotNull);
      final data = _data(c, _gone).data;
      expect(data.unavailable, isNull);
      expect(data.selected!.branchId, DemoIds.horizonAinShams);
    });

    test('refreshing asks for it again and still does not fall back', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _loaded(c, _gone);
      expect(await _notifier(c, _gone).refresh(), isTrue);
      final data = _data(c, _gone).data;
      expect(data.selected, isNull);
      expect(data.unavailable, isNotNull);
      expect(repository.centerProfileRequests, 2);
    });

    test('after the student chose, refreshing keeps that choice', () async {
      final c = _container();
      await _loaded(c, _gone);
      _notifier(c, _gone).selectBranch(DemoIds.horizonAinShams);
      expect(await _notifier(c, _gone).refresh(), isTrue);
      expect(_data(c, _gone).data.selected!.branchId, DemoIds.horizonAinShams);
    });
  });

  group('refreshing (S08 §6)', () {
    test(
      'keeps the branch the student is looking at and the expansion',
      () async {
        final c = _container();
        await _loaded(c, _horizon);
        _notifier(c, _horizon).toggleTeachers();
        expect(await _notifier(c, _horizon).refresh(), isTrue);
        expect(_data(c, _horizon).teachersExpanded, isTrue);

        _notifier(c, _horizon).selectBranch(DemoIds.horizonAinShams);
        expect(await _notifier(c, _horizon).refresh(), isTrue);
        expect(
          _data(c, _horizon).data.selected!.branchId,
          DemoIds.horizonAinShams,
        );
      },
    );

    test('a failed refresh keeps the profile and says so', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _loaded(c, _horizon);
      final before = _state(c, _horizon);
      repository.centerProfileFailure = const UnexpectedFailure('boom');
      expect(await _notifier(c, _horizon).refresh(), isFalse);
      expect(_state(c, _horizon), before);
    });

    test('a center that is no longer listed shows that', () async {
      final repository = ConfigurableListings(demoListings());
      final c = _container(listings: repository);
      await _loaded(c, _horizon);
      repository.centerProfileFailure = const NotFoundFailure();
      expect(await _notifier(c, _horizon).refresh(), isTrue);
      expect(_state(c, _horizon), const CenterNotListed());
    });
  });

  test('requests and states compare by value', () {
    expect(
      const CenterProfileRequest(DemoIds.horizon, DemoIds.horizonShoubra),
      const CenterProfileRequest(DemoIds.horizon, DemoIds.horizonShoubra),
    );
    expect(
      const CenterProfileRequest(DemoIds.horizon),
      isNot(
        const CenterProfileRequest(DemoIds.horizon, DemoIds.horizonShoubra),
      ),
    );
    expect(const CenterProfileLoading(), const CenterProfileLoading());
    expect(
      const CenterProfileFailed(OfflineFailure()),
      const CenterProfileFailed(OfflineFailure()),
    );
  });
}
