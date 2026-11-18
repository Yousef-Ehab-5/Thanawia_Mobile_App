import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_guard.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// A repository whose saves fail, to check that nothing is published first.
class _FailingRepository implements ProfileRepository {
  @override
  Future<StudentPreferences> load() async =>
      const StudentPreferences(areaId: DemoIds.shoubra);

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
    test('have value equality and copy one field at a time', () {
      const a = StudentPreferences(
        areaId: DemoIds.shoubra,
        gradeId: DemoIds.secondary3,
      );
      expect(
        a,
        const StudentPreferences(
          areaId: DemoIds.shoubra,
          gradeId: DemoIds.secondary3,
        ),
      );
      expect(a.withArea(DemoIds.ainShams).gradeId, DemoIds.secondary3);
      expect(a.withGrade(null).areaId, DemoIds.shoubra);
      expect(a.withArea(null).areaId, isNull);
    });
  });

  group('DemoProfileRepository', () {
    test(
      'starts with the approved demo defaults: Shoubra, Secondary 3',
      () async {
        final preferences = await DemoProfileRepository().load();
        expect(preferences.areaId, DemoIds.shoubra);
        expect(preferences.gradeId, DemoIds.secondary3);
      },
    );

    test('remembers what is saved, in memory', () async {
      final repository = DemoProfileRepository();
      await repository.save(const StudentPreferences(areaId: DemoIds.ainShams));
      expect((await repository.load()).areaId, DemoIds.ainShams);
      expect((await DemoProfileRepository().load()).areaId, DemoIds.shoubra);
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

    test('loads the saved preferences', () async {
      final container = _container(DemoProfileRepository());
      final preferences = await container.read(
        studentPreferencesProvider.future,
      );
      expect(preferences.areaId, DemoIds.shoubra);
    });

    test('a change is saved first, then published', () async {
      final repository = DemoProfileRepository();
      final container = _container(repository);
      await container.read(studentPreferencesProvider.future);

      final failure = await container
          .read(studentPreferencesProvider.notifier)
          .changeArea(DemoIds.ainShams);
      expect(failure, isNull);
      expect(
        container.read(studentPreferencesProvider).requireValue.areaId,
        DemoIds.ainShams,
      );
      expect((await repository.load()).areaId, DemoIds.ainShams);
    });

    test('the grade can be cleared to "all grades"', () async {
      final container = _container(DemoProfileRepository());
      await container.read(studentPreferencesProvider.future);
      await container
          .read(studentPreferencesProvider.notifier)
          .changeGrade(null);
      expect(
        container.read(studentPreferencesProvider).requireValue.gradeId,
        isNull,
      );
    });

    test(
      'a failed save leaves the state unchanged and returns the failure',
      () async {
        final container = _container(_FailingRepository());
        await container.read(studentPreferencesProvider.future);

        final failure = await container
            .read(studentPreferencesProvider.notifier)
            .changeArea(DemoIds.ainShams);
        expect(failure, const UnexpectedFailure('disk full'));
        expect(
          container.read(studentPreferencesProvider).requireValue.areaId,
          DemoIds.shoubra,
          reason: 'no optimistic update (ADR-001)',
        );
      },
    );
  });
}
