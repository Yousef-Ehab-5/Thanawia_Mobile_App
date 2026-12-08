import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/device_profile_repository.dart';
import 'package:thanawia/design_system/widgets/app_action_bar.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_selector.dart';
import 'package:thanawia/features/onboarding/presentation/study_form_screen.dart';
import 'package:thanawia/routing/app_router.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/fake_external_launcher.dart';
import '../helpers/location_picker.dart';
import '../helpers/profile_fixtures.dart';
import '../helpers/screen_size.dart';
import '../helpers/study_fixtures.dart';

// D-1 on the real screens: a message never covers Continue, Save changes,
// Contact or Directions, and the student can act again at once. Failed save,
// successful save, repeated actions, leaving, and Directions failures, at the
// three verification sizes.

const _complete =
    '{"v":1,"gradeId":"secondary-3","systemStatus":"decided",'
    '"systemId":"thanaweya-amma","trackId":"ta-science","areaId":"shoubra"}';

const _sizes = <(double, double, double)>[
  (393, 1.0, 900),
  (360, 1.3, 1100),
  (320, 2.0, 1500),
];

Future<ProviderContainer> _start(
  WidgetTester tester,
  FakeStudyStorage storage,
  (double, double, double) size,
) {
  setPhoneScreen(
    tester,
    widthDp: size.$1,
    heightDp: size.$3,
    textScale: size.$2,
  );
  return startThanawia(
    tester,
    overrides: demoOverrides(
      profile: DeviceProfileRepository(storage: storage),
      realGate: true,
    ),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _openStudyPreferences(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Profile, tab, 4 of 4'));
  await tester.pumpAndSettle();
  await _tap(tester, find.text('Study preferences'));
}

Finder _primary(String label) => find.widgetWithText(FilledButton, label);
Finder get _snack => find.byType(SnackBar);

Rect _pill(WidgetTester tester) => tester.getRect(
  find.descendant(of: _snack, matching: find.byType(Material)).first,
);

void _expectAboveBar(WidgetTester tester) {
  final bar = tester.getRect(find.byType(AppActionBar));
  expect(_pill(tester).overlaps(bar), isFalse);
}

/// Fills the onboarding form for a Thanaweya Amma, Secondary 3, Science student
/// but stops before Continue.
Future<void> _fillScience(WidgetTester tester) async {
  await _tap(tester, find.widgetWithText(AppChoiceChip, 'Secondary 3'));
  await _tap(tester, find.widgetWithText(AppChoiceChip, 'Thanaweya Amma'));
  await _tap(tester, find.widgetWithText(AppChoiceChip, 'Science'));
  await _tap(tester, find.byType(AppSelectorField));
  await chooseInPicker(tester, 'Shoubra, Cairo');
}

const _failMessage = "We couldn't save your choices. Try again.";

class _Centers extends ConfigurableListings {
  _Centers(this.centers) : super(demoListings());

  final Map<CenterId, CenterProfile> centers;

  @override
  Future<Result<CenterProfile>> centerProfile(CenterId id) async {
    final profile = centers[id];
    return profile == null ? super.centerProfile(id) : Ok(profile);
  }
}

class _Profiles extends ConfigurableListings {
  _Profiles(this.profiles) : super(demoListings());

  final Map<TeacherId, TeacherProfile> profiles;

  @override
  Future<Result<TeacherProfile>> teacherProfile(TeacherId id) async {
    final profile = profiles[id];
    return profile == null ? super.teacherProfile(id) : Ok(profile);
  }
}

void main() {
  setUpAll(loadBrandFonts);

  for (final size in _sizes) {
    final name = '${size.$1.round()} dp / ${(size.$2 * 100).round()}%';

    group('at $name', () {
      testWidgets('failed save on onboarding: the message is above Continue, '
          'and Continue works at once', (tester) async {
        final storage = FakeStudyStorage()..failWrites = true;
        final container = await _start(tester, storage, size);
        await _fillScience(tester);
        await _tap(tester, _primary('Continue'));

        expect(find.text(_failMessage), findsOneWidget);
        _expectAboveBar(tester);
        expect(_primary('Continue').hitTestable(), findsOneWidget);

        // Retry immediately, without waiting for the message to go.
        storage.failWrites = false;
        await tester.tap(_primary('Continue'));
        await tester.pumpAndSettle();
        expect(storage.stored, contains('"trackId":"ta-science"'));
        expect(container.read(appRouterProvider).state.uri.toString(), '/home');
      });

      testWidgets('repeated failures: one message at a time, always above '
          'the bar', (tester) async {
        final storage = FakeStudyStorage()..failWrites = true;
        await _start(tester, storage, size);
        await _fillScience(tester);
        for (var i = 0; i < 3; i++) {
          await tester.tap(_primary('Continue'));
          await tester.pumpAndSettle();
          expect(_snack, findsOneWidget);
          expect(find.text(_failMessage), findsOneWidget);
          _expectAboveBar(tester);
        }
      });

      testWidgets('failed save in Study preferences, then back: the message '
          'goes with the screen', (tester) async {
        final storage = FakeStudyStorage(_complete);
        await _start(tester, storage, size);
        await _openStudyPreferences(tester);
        await _tap(tester, find.widgetWithText(AppChoiceChip, 'Mathematics'));
        storage.failWrites = true;
        await _tap(tester, _primary('Save changes'));
        expect(find.text(_failMessage), findsOneWidget);
        _expectAboveBar(tester);

        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.byType(StudyFormScreen), findsNothing);
        expect(find.text(_failMessage), findsNothing);
        expect(_snack, findsNothing);
      });

      testWidgets('successful save: the message shows on Profile, and '
          'reopening Study preferences at once leaves Save changes free', (
        tester,
      ) async {
        final storage = FakeStudyStorage(_complete);
        await _start(tester, storage, size);
        await _openStudyPreferences(tester);
        await _tap(tester, _primary('Save changes'));

        // Back on Profile, with the message.
        expect(find.byType(StudyFormScreen), findsNothing);
        expect(find.text('Study preferences updated'), findsOneWidget);

        // Reopen within the message's lifetime (no waiting).
        await _tap(tester, find.text('Study preferences').first);
        expect(find.byType(StudyFormScreen), findsOneWidget);
        expect(find.text('Study preferences updated'), findsNothing);
        expect(_snack, findsNothing);
        expect(_primary('Save changes').hitTestable(), findsOneWidget);

        // And Save changes works straight away.
        await tester.tap(_primary('Save changes'));
        await tester.pumpAndSettle();
        expect(find.byType(StudyFormScreen), findsNothing);
        expect(find.text('Study preferences updated'), findsOneWidget);
      });
    });
  }

  group('Directions failure above the bar (Contact and Directions)', () {
    const centerId = CenterId('c');
    const teacherId = TeacherId('t');

    CenterProfile center() => centerProfileFixture(
      branches: [
        branchProfileFixture(
          branch: branchFixture(verification: verifiedNov10),
          teachers: [
            branchTeacherFixture(
              offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
            ),
          ],
        ),
      ],
    );

    for (final size in _sizes) {
      final name = '${size.$1.round()} dp / ${(size.$2 * 100).round()}%';

      testWidgets('center profile at $name', (tester) async {
        setPhoneScreen(
          tester,
          widthDp: size.$1,
          heightDp: size.$3,
          textScale: size.$2,
        );
        final container = await startThanawia(
          tester,
          overrides: demoOverrides(listings: _Centers({centerId: center()})),
        );
        unawaited(
          container
              .read(appRouterProvider)
              .push(RoutePaths.center(centerId.value)),
        );
        await tester.pumpAndSettle();
        launcherOf(container).result = const Err(UnexpectedFailure('x'));

        final directions = find.descendant(
          of: find.byType(AppActionBar),
          matching: find.text('Directions'),
        );
        await tester.ensureVisible(directions);
        await tester.pumpAndSettle();
        await tester.tap(directions);
        await tester.pumpAndSettle();
        expect(
          find.text("Couldn't open maps. Try another option."),
          findsOneWidget,
        );
        _expectAboveBar(tester);
        expect(directions.hitTestable(), findsOneWidget);

        // Try again at once.
        await tester.tap(directions);
        await tester.pumpAndSettle();
        expect(launcherOf(container).calls, hasLength(2));
        expect(_snack, findsOneWidget);
      });

      testWidgets('teacher profile at $name', (tester) async {
        setPhoneScreen(
          tester,
          widthDp: size.$1,
          heightDp: size.$3,
          textScale: size.$2,
        );
        final profile = realProfile(
          offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
        );
        final container = await startThanawia(
          tester,
          overrides: demoOverrides(listings: _Profiles({teacherId: profile})),
        );
        unawaited(
          container
              .read(appRouterProvider)
              .push(RoutePaths.teacher(teacherId.value)),
        );
        await tester.pumpAndSettle();
        launcherOf(container).result = const Err(UnexpectedFailure('x'));

        final directions = find.descendant(
          of: find.byType(AppActionBar),
          matching: find.text('Directions'),
        );
        await tester.ensureVisible(directions);
        await tester.pumpAndSettle();
        await tester.tap(directions);
        await tester.pumpAndSettle();
        expect(
          find.text("Couldn't open maps. Try another option."),
          findsOneWidget,
        );
        _expectAboveBar(tester);
        expect(directions.hitTestable(), findsOneWidget);

        await tester.tap(directions);
        await tester.pumpAndSettle();
        expect(launcherOf(container).calls, hasLength(2));
      });
    }
  });
}
