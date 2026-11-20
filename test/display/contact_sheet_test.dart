import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/display/center_profile_data.dart';
import 'package:thanawia/display/contact_sheet.dart';
import 'package:thanawia/display/teacher_profile_data.dart'
    show ActionState, ProfileActions, buildTeacherProfile;

import '../helpers/app_harness.dart';
import '../helpers/display.dart';
import '../helpers/fake_external_launcher.dart';
import '../helpers/profile_fixtures.dart';
import '../helpers/results.dart';

// The contact sheet as a pure display value (S07 §4.9, S08 §4.7, addendum §2):
// who the title names, which verified channels it lists in which order, the
// numbers exactly as stored, and the rules that decide whether a launch may
// even be attempted. All numbers are fictional and live only in these tests.

const _callNumber = '+12025550100';
const _whatsappNumber = '+12025550101';

ContactChannel _call([String number = _callNumber]) =>
    channelFixture(kind: ContactChannelKind.call, number: number);
ContactChannel _whatsApp([String number = _whatsappNumber]) =>
    channelFixture(kind: ContactChannelKind.whatsApp, number: number);

ProfileActions _teacherActions({
  List<ContactChannel> teacherChannels = const [],
  List<ContactChannel> branchChannels = const [],
  bool centerHandles = false,
}) {
  final profile = realProfile(
    teacher: teacherFixture(channels: teacherChannels),
    branch: branchFixture(channels: branchChannels),
    offerings: [offeringFixture(id: 'o', handles: centerHandles)],
  );
  return buildTeacherProfile(
    profile,
    formatters: testFormatters,
    l10n: testL10n,
    requested: const BranchLocation(BranchId('b')),
  ).actions;
}

ProfileActions _centerActions({
  List<ContactChannel> branchChannels = const [],
  List<ContactChannel> centerChannels = const [],
}) {
  final center = realCenterFixture(channels: centerChannels);
  final profile = centerProfileFixture(
    center: center,
    branches: [
      branchProfileFixture(
        center: center,
        branch: branchFixture(channels: branchChannels),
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

List<String> _labels(ContactSheetData sheet) => [
  for (final option in sheet.options) option.label,
];

void main() {
  group('buildContactSheet', () {
    test('no channel, no sheet', () {
      expect(
        buildContactSheet(title: 'T', channels: const [], l10n: testL10n),
        isNull,
      );
    });

    test('a single channel still gives a sheet (A-1)', () {
      final sheet = buildContactSheet(
        title: 'Contact X',
        channels: [_call()],
        l10n: testL10n,
      )!;
      expect(sheet.options, hasLength(1));
      expect(sheet.title, 'Contact X');
    });

    test('Call comes first, then WhatsApp, whatever the input order', () {
      final sheet = buildContactSheet(
        title: 'T',
        channels: [_whatsApp(), _call()],
        l10n: testL10n,
      )!;
      expect(_labels(sheet), ['Call', 'WhatsApp']);
      expect(sheet.options.map((o) => o.kind), [
        ContactChannelKind.call,
        ContactChannelKind.whatsApp,
      ]);
    });

    test('the number is exactly as stored: no regrouping or reformatting', () {
      const stored = '+12025550123';
      final option = buildContactSheet(
        title: 'T',
        channels: [_call(stored)],
        l10n: testL10n,
      )!.options.single;
      expect(option.number, stored);
      expect(option.number, isNot(contains(' ')));
      expect(option.number, isNot(contains('-')));
    });

    test('a screen reader hears the action and the digits one by one', () {
      final option = buildContactSheet(
        title: 'T',
        channels: [_call('+12025550123')],
        l10n: testL10n,
      )!.options.single;
      expect(option.semanticLabel, 'Call, plus 1 2 0 2 5 5 5 0 1 2 3');
    });

    test('each option has its own failure message', () {
      final sheet = buildContactSheet(
        title: 'T',
        channels: [_call(), _whatsApp()],
        l10n: testL10n,
      )!;
      expect(
        sheet.options[0].failureMessage,
        "Couldn't open phone. Try another option.",
      );
      expect(
        sheet.options[1].failureMessage,
        "Couldn't open WhatsApp. Try another option.",
      );
    });

    test('values compare by content', () {
      ContactSheetData make() => buildContactSheet(
        title: 'T',
        channels: [_call(), _whatsApp()],
        l10n: testL10n,
      )!;
      expect(make(), make());
      expect(make().options.first, make().options.first);
    });
  });

  group('who the title names (Q1: the actual recipient)', () {
    test("the teacher's own channels: the teacher", () {
      final actions = _teacherActions(teacherChannels: [_call()]);
      expect(actions.contactSheet!.title, 'Contact Real Teacher');
      expect(actions.contactLabel, 'Contact teacher');
    });

    test('a center fallback on the teacher profile: the center, never the '
        'teacher', () {
      final actions = _teacherActions(
        branchChannels: [_call(), _whatsApp()],
        centerHandles: true,
      );
      expect(actions.contactSheet!.title, 'Contact Real Center');
      expect(actions.contactSheet!.title, isNot(contains('Real Teacher')));
      expect(actions.contactLabel, 'Contact center');
      expect(_labels(actions.contactSheet!), ['Call', 'WhatsApp']);
    });

    test("the teacher's channels win over the center's", () {
      final actions = _teacherActions(
        teacherChannels: [_call('+12025550111')],
        branchChannels: [_call('+12025550222')],
        centerHandles: true,
      );
      expect(actions.contactSheet!.options.single.number, '+12025550111');
      expect(actions.contactSheet!.title, 'Contact Real Teacher');
    });

    test('the center profile: the center and the selected branch', () {
      final actions = _centerActions(branchChannels: [_call()]);
      expect(actions.contactSheet!.title, 'Contact Real Center · Main branch');
      expect(actions.contactLabel, 'Contact center');
    });

    test("the center's main channels, when the branch has none: the center "
        'only, never the branch', () {
      final actions = _centerActions(centerChannels: [_call('+12025550333')]);
      expect(actions.contactSheet!.title, 'Contact Real Center');
      expect(actions.contactSheet!.title, isNot(contains('Main branch')));
      expect(actions.contactSheet!.options.single.number, '+12025550333');
    });

    test("the branch's own channels win over the center's", () {
      final actions = _centerActions(
        branchChannels: [_call('+12025550444')],
        centerChannels: [_call('+12025550555')],
      );
      expect(actions.contactSheet!.options.single.number, '+12025550444');
    });
  });

  group('no contact information, no sheet', () {
    test('a teacher with nobody to contact', () {
      final actions = _teacherActions();
      expect(actions.contactSheet, isNull);
      expect(actions.contact, ActionState.hidden);
    });

    test('a center whose branch and center have no channel', () {
      final actions = _centerActions();
      expect(actions.contactSheet, isNull);
      expect(actions.contact, ActionState.hidden);
    });

    test('a center fallback needs authorization and branch channels', () {
      final unauthorized = _teacherActions(branchChannels: [_call()]);
      expect(unauthorized.contactSheet, isNull);
      final noChannels = _teacherActions(centerHandles: true);
      expect(noChannels.contactSheet, isNull);
    });
  });

  group('demo listings have no sheet and stay disabled (DS-1…DS-9)', () {
    test('the approved demo data contains no contact channel at all', () {
      final data = approvedDemoData();
      expect(data.teachers.expand((t) => t.contactChannels), isEmpty);
      expect(data.branches.expand((b) => b.contactChannels), isEmpty);
      expect(data.centers.expand((c) => c.contactChannels), isEmpty);
    });

    test('every demo teacher and branch: disabled, no sheet', () async {
      final repository = demoListings();
      for (final id in [DemoIds.omar, DemoIds.mariam, DemoIds.ahmed]) {
        final profile = unwrap(await repository.teacherProfile(id));
        for (final location in profile.locations) {
          final data = buildTeacherProfile(
            profile,
            formatters: testFormatters,
            l10n: testL10n,
            requested: location.location,
          );
          expect(data.actions.contact, ActionState.disabled, reason: '$id');
          expect(data.actions.contactSheet, isNull, reason: '$id');
        }
      }
      final center = unwrap(await repository.centerProfile(DemoIds.horizon));
      for (final branch in [DemoIds.horizonShoubra, DemoIds.horizonAinShams]) {
        final data = buildCenterProfile(
          center,
          formatters: testFormatters,
          l10n: testL10n,
          requested: branch,
        )!;
        expect(data.actions.contact, ActionState.disabled);
        expect(data.actions.contactSheet, isNull);
      }
    });
  });

  group('launchContactOption', () {
    late FakeExternalLauncher launcher;
    late ContactSheetData sheet;

    setUp(() {
      launcher = FakeExternalLauncher();
      sheet = buildContactSheet(
        title: 'T',
        channels: [_call(), _whatsApp()],
        l10n: testL10n,
      )!;
    });

    Future<ContactLaunchOutcome> launch({
      bool enabled = true,
      ContactSheetData? from,
      required ContactOptionData option,
    }) => launchContactOption(
      launcher: launcher,
      enabled: enabled,
      sheet: from ?? sheet,
      option: option,
    );

    test('Call hands the stored number to the dialer', () async {
      expect(
        await launch(option: sheet.options[0]),
        ContactLaunchOutcome.opened,
      );
      expect(launcher.calls, [(FakeLaunch.dial, _callNumber)]);
    });

    test('WhatsApp hands the stored number to WhatsApp', () async {
      expect(
        await launch(option: sheet.options[1]),
        ContactLaunchOutcome.opened,
      );
      expect(launcher.calls, [(FakeLaunch.whatsApp, _whatsappNumber)]);
    });

    test('a refused hand-off is a failure, not an exception', () async {
      launcher.result = const Err(UnexpectedFailure('not handled'));
      expect(
        await launch(option: sheet.options[1]),
        ContactLaunchOutcome.failed,
      );
    });

    test('a disabled action never reaches the launcher', () async {
      expect(
        await launch(enabled: false, option: sheet.options[0]),
        ContactLaunchOutcome.ignored,
      );
      expect(launcher.calls, isEmpty);
    });

    test('no sheet (demo or no channel) never reaches the launcher', () async {
      expect(
        await launchContactOption(
          launcher: launcher,
          enabled: true,
          sheet: null,
          option: sheet.options[0],
        ),
        ContactLaunchOutcome.ignored,
      );
      expect(launcher.calls, isEmpty);
    });

    test('an option that is not one of the sheet rows is ignored', () async {
      final foreign = buildContactSheet(
        title: 'T',
        channels: [_call('+12025550999')],
        l10n: testL10n,
      )!.options.single;
      expect(await launch(option: foreign), ContactLaunchOutcome.ignored);
      expect(launcher.calls, isEmpty);
    });
  });
}
