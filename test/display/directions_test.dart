import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/display/center_profile_data.dart';
import 'package:thanawia/display/directions.dart';
import 'package:thanawia/display/launch_outcome.dart';
import 'package:thanawia/display/teacher_profile_data.dart'
    show ActionState, ProfileActions, buildTeacherProfile;

import '../helpers/app_harness.dart';
import '../helpers/display.dart';
import '../helpers/fake_external_launcher.dart';
import '../helpers/profile_fixtures.dart';
import '../helpers/results.dart';

// Directions as a pure display value (S07 §4.9, S08 §4.7, addendum §3): when a
// branch can offer them, what is asked of the maps application, and the rules
// that decide whether a launch may even be attempted.

const _address = '12 Example St';

Branch _branch({String? address = _address, bool verified = true}) =>
    branchFixture(
      address: address,
      verification: verified ? verifiedNov10 : null,
    );

ProfileActions _teacher({
  String? address = _address,
  bool verified = true,
  bool online = false,
}) {
  final profile = realProfile(
    online: online,
    branch: _branch(address: address, verified: verified),
    offerings: [
      offeringFixture(
        id: 'o',
        location: online
            ? const OnlineLocation()
            : const BranchLocation(BranchId('b')),
      ),
    ],
  );
  return buildTeacherProfile(
    profile,
    formatters: testFormatters,
    l10n: testL10n,
    requested: online
        ? const OnlineLocation()
        : const BranchLocation(BranchId('b')),
  ).actions;
}

ProfileActions _center({String? address = _address, bool verified = true}) {
  final profile = centerProfileFixture(
    branches: [
      branchProfileFixture(
        branch: _branch(address: address, verified: verified),
      ),
    ],
  );
  return buildCenterProfile(
    profile,
    formatters: testFormatters,
    l10n: testL10n,
    requested: const BranchId('b'),
  )!.actions;
}

void main() {
  group('directionsDestination', () {
    test('the address exactly as recorded, when the branch is verified', () {
      expect(directionsDestination(_branch()), _address);
      expect(
        directionsDestination(_branch(address: '  7 Spaced Rd ')),
        '  7 Spaced Rd ',
        reason: 'nothing is trimmed, completed or reformatted',
      );
    });

    test('no address: nothing', () {
      expect(directionsDestination(_branch(address: null)), isNull);
    });

    test(
      'the model itself refuses a blank address, so one never gets here',
      () {
        expect(() => _branch(address: ''), throwsArgumentError);
        expect(() => _branch(address: '   '), throwsArgumentError);
      },
    );

    test('an address nobody verified: nothing', () {
      expect(directionsDestination(_branch(verified: false)), isNull);
    });
  });

  group('when Directions are offered', () {
    test('the teacher profile: address and verification, enabled', () {
      final a = _teacher();
      expect(a.directions, ActionState.enabled);
      expect(a.directionsDestination, _address);
      expect(
        a.directionsFailureMessage,
        "Couldn't open maps. Try another option.",
      );
    });

    test('the center profile: address and verification, enabled', () {
      final a = _center();
      expect(a.directions, ActionState.enabled);
      expect(a.directionsDestination, _address);
      expect(
        a.directionsFailureMessage,
        "Couldn't open maps. Try another option.",
      );
    });

    test('an unverified address is hidden on both', () {
      for (final a in [_teacher(verified: false), _center(verified: false)]) {
        expect(a.directions, ActionState.hidden);
        expect(a.directionsDestination, isNull);
        expect(a.directionsFailureMessage, isNull);
      }
    });

    test('no address is hidden on both, even when verified', () {
      for (final a in [_teacher(address: null), _center(address: null)]) {
        expect(a.directions, ActionState.hidden);
        expect(a.directionsDestination, isNull);
      }
    });

    test('an online location never has Directions', () {
      final a = _teacher(online: true);
      expect(a.directions, ActionState.hidden);
      expect(a.directionsDestination, isNull);
    });

    test('Directions do not depend on there being a contact channel', () {
      final a = _teacher();
      expect(a.contact, ActionState.hidden);
      expect(a.directions, ActionState.enabled);
    });
  });

  group('demo listings (DS-1…DS-9)', () {
    test('every demo location and branch: Directions disabled, no '
        'destination, no failure message', () async {
      final repository = demoListings();
      for (final id in [DemoIds.omar, DemoIds.mariam, DemoIds.ahmed]) {
        final profile = unwrap(await repository.teacherProfile(id));
        for (final location in profile.locations) {
          final actions = buildTeacherProfile(
            profile,
            formatters: testFormatters,
            l10n: testL10n,
            requested: location.location,
          ).actions;
          expect(actions.directions, isNot(ActionState.enabled), reason: '$id');
          expect(actions.directionsDestination, isNull, reason: '$id');
        }
      }
      final center = unwrap(await repository.centerProfile(DemoIds.horizon));
      for (final branch in [DemoIds.horizonShoubra, DemoIds.horizonAinShams]) {
        final actions = buildCenterProfile(
          center,
          formatters: testFormatters,
          l10n: testL10n,
          requested: branch,
        )!.actions;
        expect(actions.directions, ActionState.disabled);
        expect(actions.directionsDestination, isNull);
      }
    });
  });

  group('launchDirections', () {
    late FakeExternalLauncher launcher;

    setUp(() => launcher = FakeExternalLauncher());

    Future<LaunchOutcome> launch({
      bool enabled = true,
      String? offered = _address,
      String destination = _address,
    }) => launchDirections(
      launcher: launcher,
      enabled: enabled,
      offered: offered,
      destination: destination,
    );

    test('hands the offered address to the maps application', () async {
      expect(await launch(), LaunchOutcome.opened);
      expect(launcher.calls, [(FakeLaunch.directions, _address)]);
    });

    test('a refused hand-off is a failure, not an exception', () async {
      launcher.result = const Err(UnexpectedFailure('x'));
      expect(await launch(), LaunchOutcome.failed);
    });

    test('a disabled action never reaches the launcher', () async {
      expect(await launch(enabled: false), LaunchOutcome.ignored);
      expect(launcher.calls, isEmpty);
    });

    test('no offered destination (demo, hidden) never reaches the '
        'launcher', () async {
      expect(await launch(offered: null), LaunchOutcome.ignored);
      expect(launcher.calls, isEmpty);
    });

    test('an address the screen did not offer is ignored', () async {
      expect(
        await launch(destination: '1 Somewhere Else'),
        LaunchOutcome.ignored,
      );
      expect(launcher.calls, isEmpty);
    });
  });
}
