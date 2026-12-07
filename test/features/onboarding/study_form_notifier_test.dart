import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/demo/demo_profile_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/profile/device_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_draft.dart' show StudyField;
import 'package:thanawia/features/onboarding/presentation/study_form_notifier.dart';
import 'package:thanawia/routing/study_gate.dart';

import '../../helpers/study_fixtures.dart';

// The form's ViewModel and the first-run gate without any widget: the intents,
// what a failed Continue returns, persist-first saving, and the gate states.

ProviderContainer _container(FakeStudyStorage storage, {String? accountId}) {
  final container = ProviderContainer(
    overrides: [
      accountScopeProvider.overrideWithValue(accountId),
      profileRepositoryProvider.overrideWithValue(
        DeviceProfileRepository(storage: storage),
      ),
      demoDataActiveProvider.overrideWithValue(false),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<StudyFormNotifier> _loaded(
  ProviderContainer container,
  StudyFormMode mode,
) async {
  // Keep the autoDispose provider alive for the whole test.
  container.listen(studyFormProvider(mode), (_, _) {});
  await container.read(studentPreferencesProvider.future);
  await Future<void>.delayed(Duration.zero);
  return container.read(studyFormProvider(mode).notifier);
}

void main() {
  group('the ViewModel', () {
    test('loads empty on a first run, without a notice', () async {
      final container = _container(FakeStudyStorage());
      await _loaded(container, StudyFormMode.onboarding);
      final state = container.read(studyFormProvider(StudyFormMode.onboarding));
      expect(state.loading, isFalse);
      expect(state.draft, const StudentPreferences());
      expect(state.data?.banner, isNull);
      expect(state.showDemoCaption, isFalse);
    });

    test('says choices go to the account only when there is one', () async {
      for (final (accountId, expected) in [(null, false), ('a1', true)]) {
        final container = _container(FakeStudyStorage(), accountId: accountId);
        await _loaded(container, StudyFormMode.edit);
        expect(
          container.read(studyFormProvider(StudyFormMode.edit)).savedToAccount,
          expected,
        );
      }
    });

    test('shows the recovery notice in onboarding only', () async {
      final container = _container(FakeStudyStorage('garbage'));
      final onboarding = await _loaded(container, StudyFormMode.onboarding);
      expect(onboarding, isNotNull);
      expect(
        container
            .read(studyFormProvider(StudyFormMode.onboarding))
            .data
            ?.banner,
        isNotNull,
      );
      await _loaded(container, StudyFormMode.edit);
      expect(
        container.read(studyFormProvider(StudyFormMode.edit)).data?.banner,
        isNull,
      );
    });

    test('a grade tap announces itself; a repeat tap does nothing', () async {
      final container = _container(FakeStudyStorage());
      final notifier = await _loaded(container, StudyFormMode.onboarding);
      expect(notifier.selectGrade('secondary-3'), 'Secondary 3 selected.');
      expect(notifier.selectGrade('secondary-3'), isNull);
    });

    test('clearing the track by a grade change announces it', () async {
      final container = _container(FakeStudyStorage());
      final notifier = await _loaded(container, StudyFormMode.onboarding);
      notifier
        ..selectGrade('secondary-3')
        ..selectSystem('thanaweya-amma')
        ..selectTrack('ta-science');
      expect(
        notifier.selectGrade('secondary-2'),
        'Track options changed. Choose your academic track.',
      );
      final draft = container
          .read(studyFormProvider(StudyFormMode.onboarding))
          .draft;
      expect(draft.trackId, isNull);
      expect(draft.systemChoice, isNotNull);
    });

    test(
      'an invalid Continue names the first missing field in order',
      () async {
        final storage = FakeStudyStorage();
        final container = _container(storage);
        final notifier = await _loaded(container, StudyFormMode.onboarding);

        var result = await notifier.submit();
        expect(result.kind, StudySubmitKind.invalid);
        expect(result.firstMissing, StudyField.grade);
        expect(
          result.announcement,
          'Choose your grade. Choose your education system. '
          'Choose your area.',
        );

        notifier
          ..selectGrade('secondary-3')
          ..selectSystem('egyptian-baccalaureate')
          ..selectArea('shoubra');
        result = await notifier.submit();
        expect(result.firstMissing, StudyField.track);
        expect(storage.writes, isEmpty);
      },
    );

    test('a valid Continue persists first, then publishes', () async {
      final storage = FakeStudyStorage();
      final container = _container(storage);
      final notifier = await _loaded(container, StudyFormMode.onboarding);
      notifier
        ..selectGrade('secondary-3')
        ..selectSystem('thanaweya-amma')
        ..selectTrack('ta-science')
        ..selectArea('ain-shams');
      final result = await notifier.submit();
      expect(result.kind, StudySubmitKind.saved);
      expect(storage.writes, hasLength(1));
      expect(
        container.read(studentPreferencesProvider).value,
        const StudentPreferences(
          areaId: ainShamsArea,
          gradeId: secondary3,
          systemChoice: DecidedSystem(thanaweyaAmma),
          trackId: taScience,
        ),
      );
    });

    test('a failed save publishes nothing and keeps the draft', () async {
      final storage = FakeStudyStorage()..failWrites = true;
      final container = _container(storage);
      final notifier = await _loaded(container, StudyFormMode.onboarding);
      notifier
        ..selectGrade('secondary-1')
        ..selectSystem('undecided')
        ..selectArea('shoubra');
      final result = await notifier.submit();
      expect(result.kind, StudySubmitKind.failed);
      expect(
        container.read(studentPreferencesProvider).value,
        const StudentPreferences(),
        reason: 'persist first, then publish',
      );
      final state = container.read(studyFormProvider(StudyFormMode.onboarding));
      expect(state.saving, isFalse);
      expect(state.draft.gradeId, secondary1);
    });
  });

  group('the first-run gate', () {
    Future<StudyGate> gate(String? stored, {bool failReads = false}) async {
      final storage = FakeStudyStorage(stored)..failReads = failReads;
      final container = _container(storage);
      expect(container.read(studyGateProvider), StudyGate.loading);
      container.listen(studyGateProvider, (_, _) {});
      await container
          .read(studentPreferencesProvider.future)
          .catchError((_) => const StudentPreferences());
      return container.read(studyGateProvider);
    }

    test('is loading until the saved details are read', () async {
      final container = _container(FakeStudyStorage());
      expect(container.read(studyGateProvider), StudyGate.loading);
    });

    test('opens the app for complete details', () async {
      expect(
        await gate(
          '{"v":1,"gradeId":"secondary-3","systemStatus":"decided",'
          '"systemId":"thanaweya-amma","trackId":"ta-science",'
          '"areaId":"shoubra"}',
        ),
        StudyGate.ready,
      );
    });

    test(
      'asks for onboarding on a first run, partial or unreadable details',
      () async {
        expect(await gate(null), StudyGate.needsOnboarding);
        expect(
          await gate('{"v":1,"gradeId":"secondary-3","areaId":"shoubra"}'),
          StudyGate.needsOnboarding,
        );
        expect(await gate('not json'), StudyGate.needsOnboarding);
        expect(await gate('{"v":2}'), StudyGate.needsOnboarding);
      },
    );

    test('a storage failure never opens the app', () async {
      expect(await gate(null, failReads: true), StudyGate.needsOnboarding);
    });

    test('an in-memory demo student is ready only when complete', () async {
      final container = ProviderContainer(
        overrides: [
          profileRepositoryProvider.overrideWithValue(
            DemoProfileRepository(initial: studentFixture()),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(studyGateProvider, (_, _) {});
      await container.read(studentPreferencesProvider.future);
      expect(container.read(studyGateProvider), StudyGate.ready);
    });
  });

  group('the onboarding link', () {
    test('carries the page the student was heading for', () {
      expect(RoutePaths.welcome(), '/welcome');
      expect(
        RoutePaths.welcome(from: '/teachers/omar?location=online'),
        '/welcome?from=%2Fteachers%2Fomar%3Flocation%3Donline',
      );
    });

    test('only an in-app path is followed afterwards', () {
      expect(
        RoutePaths.safeReturnPath('/centers/x?branch=y'),
        '/centers/x?branch=y',
      );
      expect(RoutePaths.safeReturnPath(null), '/home');
      expect(RoutePaths.safeReturnPath(''), '/home');
      expect(RoutePaths.safeReturnPath('https://evil.example'), '/home');
      expect(RoutePaths.safeReturnPath('//evil.example/x'), '/home');
      expect(RoutePaths.safeReturnPath('/welcome?from=/home'), '/home');
      expect(RoutePaths.safeReturnPath('relative'), '/home');
    });
  });
}
