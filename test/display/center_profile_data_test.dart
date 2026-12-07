import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/display/center_profile_data.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/display/teacher_profile_data.dart'
    show ActionState, ContactTarget;
import 'package:thanawia/l10n/generated/app_localizations.dart';

import '../helpers/app_harness.dart';
import '../helpers/profile_fixtures.dart';
import '../helpers/results.dart';

// The center profile's display rules (S08 §4–§5, FR-1, C-1…C-7) as pure
// functions, on the approved demo data and on hand-built records for the cases
// the demo data deliberately cannot contain (real contact channels, a branch
// with no teachers).

final _l10n = lookupAppLocalizations(const Locale('en'));
final _formatters = DisplayFormatters(_l10n);

Future<CenterProfile> _horizon() async =>
    unwrap(await demoListings().centerProfile(DemoIds.horizon));

CenterProfileData _build(
  CenterProfile profile, {
  BranchId? requested,
  AreaId? areaId,
}) => buildCenterProfile(
  profile,
  formatters: _formatters,
  l10n: _l10n,
  requested: requested,
  areaId: areaId,
)!;

SelectedBranchData _select(CenterProfile profile, BranchId id) =>
    selectBranchData(profile, id, _formatters, _l10n)!;

/// Every string a selected branch shows.
List<String> _strings(SelectedBranchData s) => [
  s.name,
  s.selectorSemanticLabel,
  s.areaLabel,
  ?s.address,
  for (final t in s.teachers) ...[
    t.name,
    t.subject,
    t.semanticLabel,
    t.route,
    if (t.price != null) ...[t.price!.amount, t.price!.unit],
  ],
  ?s.openingInformation,
  ?s.openingInformationSemanticLabel,
  for (final c in s.classes) ...[
    c.teacherName,
    c.subject,
    ?c.gradesLabel,
    ?c.groupLabel,
    ...c.scheduleRows,
    if (c.price != null) ...[c.price!.amount, c.price!.unit],
    ?c.verifiedLabel,
    c.semanticLabel,
    c.route,
  ],
  for (final slot in s.slots) ...[slot.title, slot.detail],
  ?s.lastVerifiedLabel,
  s.announcement,
];

/// A real center with one branch and the given teachers.
CenterProfile _real({
  List<BranchTeacher> teachers = const [],
  Branch? branch,
  EducationCenter? center,
}) {
  final c = center ?? realCenterFixture();
  return centerProfileFixture(
    center: c,
    branches: [
      branchProfileFixture(
        branch: branch ?? branchFixture(),
        teachers: teachers,
        center: c,
      ),
    ],
  );
}

void main() {
  group('which branch opens first (S08 §4.4)', () {
    test('the branch passed in', () async {
      final data = _build(
        await _horizon(),
        requested: DemoIds.horizonAinShams,
        areaId: DemoIds.shoubra,
      );
      expect(data.selected!.branchId, DemoIds.horizonAinShams);
    });

    test("otherwise the branch in the student's area", () async {
      final data = _build(await _horizon(), areaId: DemoIds.ainShams);
      expect(data.selected!.branchId, DemoIds.horizonAinShams);
    });

    test('otherwise the first branch', () async {
      final profile = await _horizon();
      expect(_build(profile).selected!.branchId, DemoIds.horizonShoubra);
      expect(
        _build(profile, areaId: DemoIds.shoubraElKheima).selected!.branchId,
        DemoIds.horizonShoubra,
      );
    });
  });

  group('center-level values (S08 §4.2, §4.3)', () {
    test('name, Demo, description, cover label and the branches', () async {
      final data = _build(await _horizon());
      expect(data.name, 'Horizon Learning Center');
      expect(data.isDemo, isTrue);
      expect(data.description, startsWith('Subject specialists'));
      expect(data.coverA11y, 'Photo of Horizon Learning Center');
      expect(data.coverUrl, isNull);
      expect(
        [for (final b in data.branches) (b.name, b.areaLabel)],
        [
          ('Shoubra branch', 'Shoubra, Cairo'),
          ('Ain Shams branch', 'Ain Shams, Cairo'),
        ],
      );
      expect(data.hasSeveralBranches, isTrue);
    });

    test('a missing description is hidden, not invented', () {
      final data = _build(_real(center: realCenterFixture(description: null)));
      expect(data.description, isNull);
    });

    test('a center with one branch is not a "several branches" center', () {
      expect(_build(_real()).hasSeveralBranches, isFalse);
    });

    test('a center with no published branch builds nothing', () {
      expect(
        buildCenterProfile(
          centerProfileFixture(branches: const []),
          formatters: _formatters,
          l10n: _l10n,
        ),
        isNull,
      );
    });
  });

  test("a teacher row carries the teacher's photograph", () {
    final data = _build(
      _real(
        teachers: [
          branchTeacherFixture(
            offerings: [offeringFixture(id: 'o')],
            teacher: teacherFixture(photoUrl: 'https://example.test/p.jpg'),
          ),
        ],
      ),
    );
    expect(
      data.selected!.teachers.single.photoUrl,
      'https://example.test/p.jpg',
    );
  });

  group('switching the branch updates everything together (FR-1, S08 §5)', () {
    test('Shoubra branch: the §5 example', () async {
      final s = _select(await _horizon(), DemoIds.horizonShoubra);
      expect(s.name, 'Shoubra branch');
      expect(
        s.selectorSemanticLabel,
        'Branch: Shoubra branch. Double-tap to change.',
      );
      expect(s.areaLabel, 'Shoubra, Cairo');
      expect(s.address, 'Demo address · Shoubra, Cairo');
      expect(
        [for (final t in s.teachers) (t.name, t.price?.amount, t.price?.unit)],
        [
          ('Omar Nabil', 'EGP 200', '/ session'),
          ('Mariam Adel', 'From EGP 200', '/ session'),
          ('Ahmed Hossam', 'EGP 250', '/ session'),
        ],
      );
      expect(
        [for (final slot in s.slots) (slot.title, slot.detail)],
        [
          ('Sunday · 6:00–8:00 PM', 'Physics · Omar Nabil'),
          ('Monday · 5:00–7:00 PM', 'English · Mariam Adel · Regular group'),
          ('Tuesday · 4:00–6:00 PM', 'Math · Ahmed Hossam'),
          ('Tuesday · 5:00–7:00 PM', 'Physics · Omar Nabil'),
          (
            'Wednesday · 6:00–8:00 PM',
            'English · Mariam Adel · Revision group',
          ),
        ],
      );
      expect(
        s.lastVerifiedLabel,
        'Branch information last verified 9 Nov 2026',
      );
      expect(
        s.announcement,
        'Showing classes, teachers and schedule for Shoubra branch',
      );
    });

    test('Ain Shams branch: the §5 example', () async {
      final s = _select(await _horizon(), DemoIds.horizonAinShams);
      expect(s.name, 'Ain Shams branch');
      expect(s.areaLabel, 'Ain Shams, Cairo');
      expect(s.address, 'Demo address · Ain Shams, Cairo');
      expect(
        [for (final t in s.teachers) (t.name, t.price?.amount, t.price?.unit)],
        [('Ahmed Hossam', 'EGP 250', '/ session')],
      );
      expect(
        [for (final slot in s.slots) (slot.title, slot.detail)],
        [('Saturday · 2:00–4:00 PM', 'Math · Ahmed Hossam')],
      );
      expect(
        s.lastVerifiedLabel,
        'Branch information last verified 5 Nov 2026',
      );
      expect(
        s.announcement,
        'Showing classes, teachers and schedule for Ain Shams branch',
      );
    });

    test('nothing a branch shows belongs to the other branch', () async {
      final profile = await _horizon();
      final shoubra = _strings(_select(profile, DemoIds.horizonShoubra));
      final ainShams = _strings(_select(profile, DemoIds.horizonAinShams));
      for (final text in shoubra) {
        expect(text, isNot(contains('Ain Shams')), reason: text);
      }
      // Ain Shams has only Ahmed's Saturday class: no other teacher's slot,
      // no other branch's address, date or area.
      for (final text in ainShams) {
        expect(text, isNot(contains('Shoubra')), reason: text);
        expect(text, isNot(contains('Omar')), reason: text);
        expect(text, isNot(contains('Mariam')), reason: text);
        expect(text, isNot(contains('Sunday')), reason: text);
        expect(text, isNot(contains('9 Nov')), reason: text);
      }
    });

    test('teachers appear only at the branches where they teach', () async {
      final profile = await _horizon();
      final names = {
        for (final id in [DemoIds.horizonShoubra, DemoIds.horizonAinShams])
          id: [for (final t in _select(profile, id).teachers) t.name],
      };
      expect(names[DemoIds.horizonShoubra], hasLength(3));
      expect(names[DemoIds.horizonAinShams], ['Ahmed Hossam']);
    });

    test('only the branch-dependent values change', () async {
      final profile = await _horizon();
      final first = _build(profile);
      final moved = first.withSelected(
        _select(profile, DemoIds.horizonAinShams),
      );
      expect(moved.name, first.name);
      expect(moved.description, first.description);
      expect(moved.coverA11y, first.coverA11y);
      expect(moved.branches, first.branches);
      expect(moved.selected!.branchId, DemoIds.horizonAinShams);
      expect(moved.actions, moved.selected!.actions);
      expect(moved, isNot(first));
    });

    test('an unknown branch builds nothing', () async {
      expect(
        selectBranchData(
          await _horizon(),
          const BranchId('nowhere'),
          _formatters,
          _l10n,
        ),
        isNull,
      );
    });
  });

  group('teacher rows (S08 §4.5)', () {
    test(
      'the order is most recently verified first (Omar, Mariam, Ahmed)',
      () async {
        final s = _select(await _horizon(), DemoIds.horizonShoubra);
        expect(
          [for (final t in s.teachers) t.name],
          ['Omar Nabil', 'Mariam Adel', 'Ahmed Hossam'],
        );
      },
    );

    test('each row opens the teacher profile on this branch', () async {
      final profile = await _horizon();
      final shoubra = _select(profile, DemoIds.horizonShoubra);
      expect(
        shoubra.teachers.first.route,
        '/teachers/demo-teacher-omar-nabil?location=demo-branch-horizon-shoubra',
      );
      final ainShams = _select(profile, DemoIds.horizonAinShams);
      expect(
        ainShams.teachers.single.route,
        '/teachers/demo-teacher-ahmed-hossam'
        '?location=demo-branch-horizon-ain-shams',
      );
    });

    test('spoken labels end with "Demo listing."', () async {
      final s = _select(await _horizon(), DemoIds.horizonShoubra);
      expect(
        s.teachers[0].semanticLabel,
        'Omar Nabil, Physics, 200 Egyptian pounds per session. Demo listing.',
      );
      expect(
        s.teachers[1].semanticLabel,
        'Mariam Adel, English, from 200 Egyptian pounds per session. '
        'Demo listing.',
      );
      expect(s.teachers.every((t) => t.isDemo), isTrue);
    });

    test('a price that is not verified is left out (T-4)', () {
      final row = _build(
        _real(
          teachers: [
            branchTeacherFixture(offerings: [offeringFixture(id: 'o')]),
          ],
        ),
      ).selected!.teachers.single;
      expect(row.price, isNull);
      expect(row.semanticLabel, 'Real Teacher, Physics');
      expect(row.isDemo, isFalse);
    });

    test('a branch with no teachers has an empty list and no schedule', () {
      final s = _build(_real()).selected!;
      expect(s.teachers, isEmpty);
      expect(s.slots, isEmpty);
    });
  });

  group('weekly schedule (S08 §4.6, C-6)', () {
    test('a group label only when the teacher runs several groups here', () {
      final one = _build(
        _real(
          teachers: [
            branchTeacherFixture(
              offerings: [
                offeringFixture(
                  id: 'a',
                  price: priceFixture(200),
                  group: 'Solo',
                ),
              ],
            ),
          ],
        ),
      ).selected!;
      expect(one.slots.single.detail, 'Physics · Real Teacher');

      final two = _build(
        _real(
          teachers: [
            branchTeacherFixture(
              offerings: [
                offeringFixture(
                  id: 'a',
                  price: priceFixture(200),
                  group: 'Regular',
                ),
                offeringFixture(
                  id: 'b',
                  price: priceFixture(250),
                  group: 'Revision',
                  slots: [slotFixture(Weekday.monday)],
                ),
              ],
            ),
          ],
        ),
      ).selected!;
      expect(
        [for (final s in two.slots) s.detail],
        [
          'Physics · Real Teacher · Regular',
          'Physics · Real Teacher · Revision',
        ],
      );
    });

    test(
      'the slots follow the repository order: Saturday first, then time',
      () async {
        final profile = await _horizon();
        final ainShams = _select(profile, DemoIds.horizonAinShams);
        expect(ainShams.slots.single.title, startsWith('Saturday'));
        final titles = [
          for (final slot in _select(profile, DemoIds.horizonShoubra).slots)
            slot.title.split(' · ').first,
        ];
        expect(titles, ['Sunday', 'Monday', 'Tuesday', 'Tuesday', 'Wednesday']);
      },
    );
  });

  group('contact and directions (S08 §4.7, C-4, DS-1…DS-9)', () {
    test('demo: both disabled with the note, at every branch', () async {
      final profile = await _horizon();
      for (final id in [DemoIds.horizonShoubra, DemoIds.horizonAinShams]) {
        final a = _select(profile, id).actions;
        final name = id == DemoIds.horizonShoubra
            ? 'Shoubra branch'
            : 'Ain Shams branch';
        expect(a.contactTarget, ContactTarget.center, reason: name);
        expect(a.contact, ActionState.disabled, reason: name);
        expect(a.directions, ActionState.disabled, reason: name);
        expect(a.contactLabel, 'Contact center', reason: name);
        expect(
          a.contactSemanticLabel,
          'Contact center, $name, dimmed. Demo listing: contact is disabled.',
        );
        expect(
          a.directionsSemanticLabel,
          'Directions to $name, dimmed. Demo listing: directions are disabled.',
        );
        expect(
          a.note,
          'Demo listing: contact and directions are disabled.',
          reason: name,
        );
      }
    });

    test('demo without an address: no Directions, the shorter note', () {
      final center = EducationCenter(
        id: const CenterId('c'),
        name: 'Demo Center',
        isDemo: true,
      );
      final branch = Branch(
        id: const BranchId('b'),
        centerId: const CenterId('c'),
        name: 'Demo branch',
        areaId: const AreaId('a'),
        isDemo: true,
        sortOrder: 1,
      );
      final a = _build(_real(center: center, branch: branch)).selected!.actions;
      expect(a.contact, ActionState.disabled);
      expect(a.directions, ActionState.hidden);
      expect(a.note, 'Demo listing: contact is disabled.');
    });

    test("a real branch's own verified channels", () {
      final a = _build(
        _real(
          branch: branchFixture(
            channels: [channelFixture()],
            verification: verifiedNov10,
          ),
        ),
      ).selected!.actions;
      expect(a.contact, ActionState.enabled);
      expect(a.contactLabel, 'Contact center');
      expect(a.note, isNull);
      expect(a.directions, ActionState.enabled);
    });

    test("the center's main channel when the branch has none (C-4)", () {
      final a = _build(
        _real(center: realCenterFixture(channels: [channelFixture()])),
      ).selected!.actions;
      expect(a.contact, ActionState.enabled);
      expect(a.contactTarget, ContactTarget.center);
    });

    test('no verified channel at all: the note, and Directions alone', () {
      final a = _build(
        _real(branch: branchFixture(verification: verifiedNov10)),
      ).selected!.actions;
      expect(a.contact, ActionState.hidden);
      expect(a.contactTarget, ContactTarget.none);
      expect(a.note, "Contact details for this branch aren't available yet.");
      expect(a.directions, ActionState.enabled);
    });

    test('no address: Directions is hidden and the address row is too', () {
      final s = _build(
        _real(
          branch: branchFixture(address: null, channels: [channelFixture()]),
        ),
      ).selected!;
      expect(s.address, isNull);
      expect(s.actions.directions, ActionState.hidden);
    });
  });

  group('verification and the other missing information (S08 §4.8, §7)', () {
    test('a missing verification date hides the line', () {
      expect(_build(_real()).selected!.lastVerifiedLabel, isNull);
    });

    test('a verified branch shows its own date', () {
      final s = _build(
        _real(branch: branchFixture(verification: verifiedNov2)),
      ).selected!;
      expect(
        s.lastVerifiedLabel,
        'Branch information last verified 2 Nov 2026',
      );
    });
  });

  group('a requested branch that is gone (C-5)', () {
    test('is never replaced by another branch', () async {
      final data = _build(
        await _horizon(),
        requested: const BranchId('removed-branch'),
        areaId: DemoIds.ainShams,
      );
      expect(data.selected, isNull);
      expect(data.unavailable, isNotNull);
      expect(
        data.unavailable!.notice,
        'This branch is no longer available. Please choose another branch.',
      );
      expect(data.unavailable!.placeholder, 'Choose a branch');
      expect(
        data.unavailable!.selectorSemanticLabel,
        'Branch: none selected. Double-tap to choose a branch.',
      );
    });

    test('the notice never names the branch that was asked for', () async {
      final data = _build(
        await _horizon(),
        requested: const BranchId('secret-removed-branch'),
      );
      final text = [
        data.unavailable!.notice,
        data.unavailable!.placeholder,
        data.unavailable!.selectorSemanticLabel,
      ].join(' ');
      expect(text, isNot(contains('secret')));
      expect(text, isNot(contains('removed-branch')));
    });

    test('no branch-specific data and no action bar', () async {
      final data = _build(
        await _horizon(),
        requested: const BranchId('removed-branch'),
      );
      expect(data.actions.isEmpty, isTrue);
      expect(data.selected, isNull);
    });

    test('the center-level information and the choices remain', () async {
      final data = _build(
        await _horizon(),
        requested: const BranchId('removed-branch'),
      );
      expect(data.name, 'Horizon Learning Center');
      expect(data.description, isNotNull);
      expect(data.branches, hasLength(2));
    });

    test('choosing a branch afterwards shows it normally', () async {
      final profile = await _horizon();
      final data = _build(profile, requested: const BranchId('removed-branch'));
      final chosen = data.withSelected(
        _select(profile, DemoIds.horizonAinShams),
      );
      expect(chosen.unavailable, isNull);
      expect(chosen.selected!.name, 'Ain Shams branch');
    });
  });

  test('display values compare by value', () async {
    final a = _build(await _horizon());
    final b = _build(await _horizon());
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(
      a,
      isNot(_build(await _horizon(), requested: DemoIds.horizonAinShams)),
    );
  });
}
