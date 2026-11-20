import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/demo_guard.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

import '../../helpers/study_fixtures.dart';

/// A repository whose saves fail, to check that nothing is published first.
class _FailingRepository implements ProfileRepository {
  _FailingRepository(this.start);

  final StudentPreferences start;

  @override
  Future<StudyLoad> load() async => StudyLoad(start);

  @override
  Future<Result<StudentPreferences>> save(
    StudentPreferences preferences,
  ) async => const Err(UnexpectedFailure('disk full'));
}

ProviderContainer _container(ProfileRepository repository) {
  final container = ProviderContainer(
    overrides: [profileRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('StudentPreferences', () {
    test('have value equality and change the area on its own', () {
      final a = studentFixture();
      expect(a, studentFixture());
      expect(
        a,
        isNot(studentFixture(area: ainShamsArea)),
        reason: 'the area is part of the value',
      );
      final moved = a.withArea(ainShamsArea);
      expect(moved.areaId, ainShamsArea);
      expect(moved.gradeId, a.gradeId);
      expect(moved.systemChoice, a.systemChoice);
      expect(moved.trackId, a.trackId);
      expect(a.withArea(null).areaId, isNull);
    });

    test('an undecided system and a decided one are different values', () {
      expect(
        const StudentPreferences(systemChoice: UndecidedSystem()),
        isNot(
          const StudentPreferences(systemChoice: DecidedSystem(thanaweyaAmma)),
        ),
      );
      expect(
        const StudentPreferences(systemChoice: UndecidedSystem()),
        const StudentPreferences(systemChoice: UndecidedSystem()),
      );
    });
  });

  group('DemoProfileRepository (a test double)', () {
    test(
      'starts EMPTY, like a genuine first run: no prefilled student',
      () async {
        final load = await DemoProfileRepository().load();
        expect(load.preferences, const StudentPreferences());
        expect(load.firstRun, isTrue);
        expect(load.recovery, StudyRecovery.none);
      },
    );

    test('starts with exactly what a test gives it', () async {
      final load = await DemoProfileRepository(
        initial: studentFixture(),
      ).load();
      expect(load.preferences, studentFixture());
      expect(load.firstRun, isFalse);
    });

    test('remembers what is saved, in memory', () async {
      final repository = DemoProfileRepository();
      await repository.save(studentFixture(area: ainShamsArea));
      expect((await repository.load()).preferences.areaId, ainShamsArea);
      expect(
        (await DemoProfileRepository().load()).preferences,
        const StudentPreferences(),
      );
    });

    test('refuses to start in release builds (DS-9)', () {
      expect(
        () => DemoProfileRepository(releaseBuild: true),
        throwsA(isA<DemoDataNotAllowedError>()),
      );
    });
  });

  group('studentPreferencesProvider', () {
    test('must be given a repository by the composition root', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        () => container.read(profileRepositoryProvider),
        throwsA(predicate((e) => e.toString().contains('must be overridden'))),
      );
    });

    test('loads the saved preferences and the recovery state', () async {
      final container = _container(
        DemoProfileRepository(initial: studentFixture()),
      );
      final preferences = await container.read(
        studentPreferencesProvider.future,
      );
      expect(preferences, studentFixture());
      final notifier = container.read(studentPreferencesProvider.notifier);
      expect(notifier.recovery, StudyRecovery.none);
      expect(notifier.firstRun, isFalse);
    });

    test('a genuine first run is reported as one', () async {
      final container = _container(DemoProfileRepository());
      await container.read(studentPreferencesProvider.future);
      expect(
        container.read(studentPreferencesProvider.notifier).firstRun,
        isTrue,
      );
    });

    test('an area change is saved first, then published', () async {
      final repository = DemoProfileRepository(initial: studentFixture());
      final container = _container(repository);
      await container.read(studentPreferencesProvider.future);

      final failure = await container
          .read(studentPreferencesProvider.notifier)
          .changeArea(ainShamsArea);
      expect(failure, isNull);
      final shown = container.read(studentPreferencesProvider).requireValue;
      expect(shown.areaId, ainShamsArea);
      expect(shown.gradeId, secondary3, reason: 'only the area changed');
      expect(shown.trackId, taScience);
      expect((await repository.load()).preferences.areaId, ainShamsArea);
    });

    test('saveAll replaces every detail', () async {
      final container = _container(
        DemoProfileRepository(initial: studentFixture()),
      );
      await container.read(studentPreferencesProvider.future);
      const next = StudentPreferences(
        areaId: ainShamsArea,
        gradeId: secondary1,
        systemChoice: UndecidedSystem(),
      );
      expect(
        await container.read(studentPreferencesProvider.notifier).saveAll(next),
        isNull,
      );
      expect(container.read(studentPreferencesProvider).requireValue, next);
    });

    test(
      'a failed save leaves the state unchanged and returns the failure',
      () async {
        final container = _container(_FailingRepository(studentFixture()));
        await container.read(studentPreferencesProvider.future);

        final failure = await container
            .read(studentPreferencesProvider.notifier)
            .changeArea(ainShamsArea);
        expect(failure, const UnexpectedFailure('disk full'));
        expect(
          container.read(studentPreferencesProvider).requireValue.areaId,
          shoubraArea,
          reason: 'no optimistic update (ADR-001)',
        );
      },
    );
  });
}
