import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/display/teacher_profile_data.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

import '../helpers/app_harness.dart';
import '../helpers/profile_fixtures.dart';
import '../helpers/results.dart';

// The teacher profile's display rules (S07 §4–§5, FR-1, T-4, T-6) as pure
// functions, on the approved demo data and on hand-built records for the cases
// the demo data deliberately cannot contain (real contact channels).

final _l10n = lookupAppLocalizations(const Locale('en'));
final _formatters = DisplayFormatters(_l10n);

Future<TeacherProfile> _demoProfile(TeacherId id) async =>
    unwrap(await demoListings().teacherProfile(id));

TeacherProfileData _build(
  TeacherProfile profile, {
  TeachingLocation? requested,
  AreaId? areaId,
}) => buildTeacherProfile(
  profile,
  formatters: _formatters,
  l10n: _l10n,
  requested: requested,
  areaId: areaId,
);

SelectedLocationData _select(TeacherProfile profile, String id) =>
    selectLocationData(profile, id, _formatters, _l10n)!;

const _shoubraId = 'demo-branch-horizon-shoubra';
const _ainShamsId = 'demo-branch-horizon-ain-shams';
const _online = RoutePaths.onlineLocation;

/// Every string a selected location shows.
List<String> _strings(SelectedLocationData s) => [
  s.selectorValue,
  s.selectorSemanticLabel,
  s.card.title,
  ?s.card.openCenterA11y,
  ?s.card.centerRoute,
  for (final row in s.card.rows) row.text,
  for (final block in s.offerings) ...[
    ?block.heading,
    ...block.slots,
    if (block.price != null) ...[
      block.price!.amount,
      block.price!.unit,
      block.price!.semanticLabel,
      block.price!.bannerSemanticLabel,
    ],
  ],
  ?s.lastVerifiedLabel,
  s.announcement,
];

void main() {
  group('which location opens first (S07 §4.5)', () {
    test('the one the screen asked for', () async {
      final profile = await _demoProfile(DemoIds.ahmed);
      final data = _build(
        profile,
        requested: const OnlineLocation(),
        areaId: DemoIds.shoubra,
      );
      expect(data.selected!.locationId, _online);
    });

    test('otherwise the first branch in the student\'s area', () async {
      final profile = await _demoProfile(DemoIds.ahmed);
      final data = _build(profile, areaId: DemoIds.ainShams);
      expect(data.selected!.locationId, _ainShamsId);
    });

    test('otherwise the first location', () async {
      final profile = await _demoProfile(DemoIds.ahmed);
      expect(_build(profile).selected!.locationId, _shoubraId);
      expect(
        _build(profile, areaId: DemoIds.shoubraElKheima).selected!.locationId,
        _shoubraId,
      );
    });

    test(
      'a requested location the teacher does not have is not replaced',
      () async {
        final profile = await _demoProfile(DemoIds.mariam);
        final data = _build(
          profile,
          requested: const OnlineLocation(),
          areaId: DemoIds.shoubra,
        );
        expect(data.selected, isNull, reason: 'Shoubra is not chosen for them');
        expect(data.unavailable, isNotNull);
        expect(
          data.unavailable!.notice,
          'This location is no longer available. Please choose another location.',
        );
        expect(data.unavailable!.placeholder, 'Choose a location');
        expect(
          data.unavailable!.selectorSemanticLabel,
          'Location: none selected. Double-tap to choose a location.',
        );
      },
    );
  });

  group('a requested location that is gone (owner review, like C-5)', () {
    test(
      'nothing location-specific is built, and there is no action bar',
      () async {
        final profile = await _demoProfile(DemoIds.ahmed);
        final data = _build(
          profile,
          requested: const BranchLocation(BranchId('removed-branch')),
          areaId: DemoIds.ainShams,
        );
        expect(data.selected, isNull);
        expect(data.unavailable, isNotNull);
        expect(data.actions.contact, ActionState.hidden);
        expect(data.actions.directions, ActionState.hidden);
        expect(data.actions.note, isNull);
        expect(
          data.actions.isEmpty,
          isTrue,
          reason: 'no bar until they choose',
        );
      },
    );

    test(
      'the teacher-level information and the choices are still there',
      () async {
        final profile = await _demoProfile(DemoIds.ahmed);
        final data = _build(
          profile,
          requested: const BranchLocation(BranchId('removed-branch')),
        );
        expect(data.name, 'Ahmed Hossam');
        expect(data.about, isNotNull);
        expect(data.locations, hasLength(3));
        expect(data.hasSeveralLocations, isTrue);
      },
    );

    test('choosing one afterwards builds the whole location', () async {
      final profile = await _demoProfile(DemoIds.ahmed);
      final data = _build(
        profile,
        requested: const BranchLocation(BranchId('removed-branch')),
      );
      final chosen = data.withSelected(_select(profile, _ainShamsId));
      expect(chosen.unavailable, isNull);
      expect(chosen.selected!.locationId, _ainShamsId);
      expect(chosen.actions, chosen.selected!.actions);
    });

    test(
      'with no request, the fallbacks still apply and nothing is unavailable',
      () async {
        final profile = await _demoProfile(DemoIds.ahmed);
        final data = _build(profile, areaId: DemoIds.ainShams);
        expect(data.unavailable, isNull);
        expect(data.selected!.locationId, _ainShamsId);
      },
    );

    test('a teacher with no location at all is not "unavailable"', () {
      final profile = TeacherProfile(
        teacher: teacherFixture(),
        mainSubject: fixtureSubject,
        locations: const [],
      );
      final data = _build(profile, requested: const OnlineLocation());
      expect(data.unavailable, isNull);
      expect(data.actions.note, contains("aren't available yet"));
    });
  });

  group('teacher-level values (S07 §4.2–§4.4)', () {
    test('name, subject, grades, about and photo label', () async {
      final data = _build(await _demoProfile(DemoIds.omar));
      expect(data.name, 'Omar Nabil');
      expect(data.isDemo, isTrue);
      expect(data.subjectLabel, 'Physics');
      expect(data.gradesLabel, 'Secondary 2 & 3');
      expect(data.about, startsWith('A physics teacher'));
      expect(data.photoA11y, 'Photo of Omar Nabil');
      expect(data.photoUrl, isNull);
    });

    test('grades read as one, two, or a range', () async {
      expect(
        _build(await _demoProfile(DemoIds.ahmed)).gradesLabel,
        'Secondary 3',
      );
      expect(
        _build(await _demoProfile(DemoIds.mariam)).gradesLabel,
        'Secondary 1–3',
      );
    });

    test('a missing description hides About; nothing is invented', () {
      final profile = realProfile(
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
      );
      expect(_build(profile).about, isNull);
    });

    test('the location selector is for 2 or more locations', () async {
      expect(
        _build(await _demoProfile(DemoIds.omar)).hasSeveralLocations,
        isTrue,
      );
      expect(
        _build(await _demoProfile(DemoIds.mariam)).hasSeveralLocations,
        isFalse,
      );
      expect(_build(await _demoProfile(DemoIds.ahmed)).locations, hasLength(3));
    });
  });

  group('choosing a location updates everything together (FR-1, S07 §5)', () {
    test('Omar at the Shoubra branch', () async {
      final s = _select(await _demoProfile(DemoIds.omar), _shoubraId);
      expect(s.selectorValue, 'Shoubra branch · Horizon Learning Center');
      expect(
        s.selectorSemanticLabel,
        'Location: Horizon Learning Center, Shoubra branch. '
        'Double-tap to change.',
      );
      expect(s.card.title, 'Horizon Learning Center');
      expect(s.card.isOnline, isFalse);
      expect(
        [for (final r in s.card.rows) (r.kind, r.text)],
        [
          (LocationRowKind.branch, 'Shoubra branch'),
          (LocationRowKind.address, 'Demo address · Shoubra, Cairo'),
          (LocationRowKind.inPerson, 'In-person classes'),
        ],
      );
      expect(
        s.card.centerRoute,
        '/centers/demo-center-horizon?branch=$_shoubraId',
      );
      expect(
        s.card.openCenterA11y,
        'Open Horizon Learning Center, Shoubra branch',
      );
      expect(s.offerings, hasLength(1));
      expect(s.offerings.single.heading, isNull);
      expect(s.offerings.single.slots, [
        'Sunday · 6:00–8:00 PM',
        'Tuesday · 5:00–7:00 PM',
      ]);
      expect(s.offerings.single.price?.amount, 'EGP 200');
      expect(s.offerings.single.price?.unit, '/ session');
      expect(
        s.offerings.single.price?.bannerSemanticLabel,
        'Price: 200 Egyptian pounds per session',
      );
      expect(
        s.lastVerifiedLabel,
        'Schedule and price last verified 10 Nov 2026',
      );
      expect(
        s.announcement,
        'Showing schedule and price for Shoubra branch · '
        'Horizon Learning Center',
      );
    });

    test(
      'Omar online: its own schedule, price, no address or center',
      () async {
        final s = _select(await _demoProfile(DemoIds.omar), _online);
        expect(s.selectorValue, 'Online');
        expect(
          s.selectorSemanticLabel,
          'Location: Online. Double-tap to change.',
        );
        expect(s.card.title, 'Online');
        expect(s.card.isOnline, isTrue);
        expect(
          [for (final r in s.card.rows) (r.kind, r.text)],
          [(LocationRowKind.online, 'Online classes')],
        );
        expect(s.card.centerRoute, isNull);
        expect(s.card.openCenterA11y, isNull);
        expect(s.offerings.single.slots, ['Thursday · 7:00–9:00 PM']);
        expect(s.actions.directions, ActionState.hidden);
        expect(s.announcement, 'Showing schedule and price for Online');
      },
    );

    test(
      'Mariam: two groups at one branch, each with its own price (T-5)',
      () async {
        final s = _select(await _demoProfile(DemoIds.mariam), _shoubraId);
        expect(s.offerings, hasLength(2));
        expect(s.offerings[0].heading, 'Regular group · Secondary 1–3');
        expect(s.offerings[0].slots, ['Monday · 5:00–7:00 PM']);
        expect(s.offerings[0].price?.amount, 'EGP 200');
        expect(s.offerings[1].heading, 'Revision group · Secondary 3');
        expect(s.offerings[1].slots, ['Wednesday · 6:00–8:00 PM']);
        expect(s.offerings[1].price?.amount, 'EGP 250');
        expect(
          s.lastVerifiedLabel,
          'Schedule and price last verified 8 Nov 2026',
        );
      },
    );

    test('Ahmed: three locations, three different sets of data', () async {
      final profile = await _demoProfile(DemoIds.ahmed);
      final shoubra = _select(profile, _shoubraId);
      final ainShams = _select(profile, _ainShamsId);
      final online = _select(profile, _online);

      expect(shoubra.card.rows[0].text, 'Shoubra branch');
      expect(shoubra.offerings.single.slots, ['Tuesday · 4:00–6:00 PM']);
      expect(shoubra.offerings.single.price?.amount, 'EGP 250');

      expect(ainShams.card.rows[0].text, 'Ain Shams branch');
      expect(ainShams.card.rows[1].text, 'Demo address · Ain Shams, Cairo');
      expect(ainShams.offerings.single.slots, ['Saturday · 2:00–4:00 PM']);
      expect(ainShams.card.centerRoute, contains(_ainShamsId));

      expect(online.offerings.single.slots, ['Saturday · 8:00–9:30 PM']);
      expect(online.offerings.single.price?.amount, 'EGP 900');
      expect(online.offerings.single.price?.unit, '/ month');
      expect(
        online.offerings.single.price?.bannerSemanticLabel,
        'Price: 900 Egyptian pounds per month',
      );
    });

    test('nothing a location shows belongs to another location', () async {
      for (final teacher in [DemoIds.omar, DemoIds.mariam, DemoIds.ahmed]) {
        final profile = await _demoProfile(teacher);
        final byLocation = {
          for (final option in _build(profile).locations)
            option.id: _strings(_select(profile, option.id)),
        };
        for (final MapEntry(key: id, value: mine) in byLocation.entries) {
          final others = {
            for (final MapEntry(key: other, value: strings)
                in byLocation.entries)
              if (other != id) ...strings,
          };
          // The strings only this location has: they must not appear on the
          // other locations, and the other locations' must not appear here.
          final shared = mine.toSet().intersection(others);
          for (final string in shared) {
            // Shared text can only be generic (center name, price unit, a
            // slot that two locations really have), never a branch name,
            // address or the location's own selector value.
            expect(
              string,
              isNot(
                anyOf(
                  contains('Ain Shams branch'),
                  contains('Ain Shams, Cairo'),
                ),
              ),
              reason: '$teacher $id shows data of another location',
            );
          }
        }
        // Every location builds its own selector value and announcement.
        final selectors = {
          for (final id in byLocation.keys) _select(profile, id).selectorValue,
        };
        expect(selectors, hasLength(byLocation.length));
      }
    });

    test('the only thing selecting changes is the location\'s data', () async {
      final profile = await _demoProfile(DemoIds.ahmed);
      final first = _build(profile);
      final moved = first.withSelected(_select(profile, _online));
      expect(moved.name, first.name);
      expect(moved.about, first.about);
      expect(moved.gradesLabel, first.gradesLabel);
      expect(moved.locations, first.locations);
      expect(moved.selected!.locationId, _online);
      expect(moved.actions, moved.selected!.actions);
      expect(moved, isNot(first));
    });

    test('an unknown location builds nothing', () async {
      final profile = await _demoProfile(DemoIds.omar);
      expect(
        selectLocationData(profile, 'nowhere', _formatters, _l10n),
        isNull,
      );
    });

    test('the sheet lists every location in the profile\'s order', () async {
      final data = _build(await _demoProfile(DemoIds.ahmed));
      expect(
        [for (final o in data.locations) (o.title, o.subtitle)],
        [
          ('Horizon Learning Center', 'Shoubra branch'),
          ('Horizon Learning Center', 'Ain Shams branch'),
          ('Online', 'Classes held online'),
        ],
      );
    });
  });

  group('demo listings: contact and directions are disabled (DS-1…DS-9)', () {
    test('every demo teacher at every location', () async {
      for (final teacher in [DemoIds.omar, DemoIds.mariam, DemoIds.ahmed]) {
        final profile = await _demoProfile(teacher);
        for (final option in _build(profile).locations) {
          final a = _select(profile, option.id).actions;
          final where = '$teacher at ${option.id}';
          expect(a.contactTarget, ContactTarget.teacher, reason: where);
          expect(a.contact, ActionState.disabled, reason: where);
          expect(a.contactLabel, 'Contact teacher', reason: where);
          expect(
            a.contactSemanticLabel,
            'Contact teacher, dimmed. Demo listing: contact is disabled.',
            reason: where,
          );
          expect(a.directions, isNot(ActionState.enabled), reason: where);
          if (option.isOnline) {
            expect(a.directions, ActionState.hidden, reason: where);
            expect(a.note, 'Demo listing: contact is disabled.', reason: where);
          } else {
            expect(a.directions, ActionState.disabled, reason: where);
            expect(a.directionsLabel, 'Directions', reason: where);
            expect(
              a.directionsSemanticLabel,
              'Directions, dimmed. Demo listing: directions are disabled.',
              reason: where,
            );
            expect(
              a.note,
              'Demo listing: contact and directions are disabled.',
              reason: where,
            );
          }
        }
      }
    });

    test('the profile is marked demo and has no real contact data', () async {
      final profile = await _demoProfile(DemoIds.omar);
      expect(_build(profile).isDemo, isTrue);
      expect(profile.teacher.contactChannels, isEmpty);
      for (final location in profile.locations) {
        expect(location.branch?.branch.contactChannels ?? [], isEmpty);
      }
    });

    test('every demo record in the approved data', () {
      final data = approvedDemoData();
      expect(data.teachers.every((t) => t.isDemo), isTrue);
      expect(data.teachers.every((t) => t.contactChannels.isEmpty), isTrue);
      expect(data.branches.every((b) => b.isDemo), isTrue);
      expect(
        data.offerings.any((o) => o.centerHandlesInquiries),
        isFalse,
        reason: 'no demo center is authorized to take inquiries',
      );
    });
  });

  group('schedule and price (S07 §4.6, §4.7, T-4)', () {
    test(
      'an offering with no current schedule: no price, no verification line',
      () {
        final profile = realProfile(
          offerings: [
            Offering(
              id: const OfferingId('o'),
              teacherId: const TeacherId('t'),
              location: const BranchLocation(BranchId('b')),
              subjectId: const SubjectId('s'),
              gradeIds: const [GradeId('g')],
              price: priceFixture(300),
            ),
          ],
        );
        final s = _build(profile).selected!;
        final block = s.offerings.single;
        expect(block.hasSchedule, isFalse);
        expect(block.slots, isEmpty);
        expect(block.price, isNull, reason: 'the stored price is not shown');
        expect(block.priceUnavailable, isFalse);
        expect(s.lastVerifiedLabel, isNull);
      },
    );

    test(
      'a schedule with no verified price: "Price not available" and the generic line',
      () {
        final profile = realProfile(offerings: [offeringFixture(id: 'o')]);
        final s = _build(profile).selected!;
        final block = s.offerings.single;
        expect(block.hasSchedule, isTrue);
        expect(block.price, isNull);
        expect(block.priceUnavailable, isTrue);
        expect(s.lastVerifiedLabel, 'Last verified 10 Nov 2026');
      },
    );

    test('schedule and price both verified: the specific line', () {
      final profile = realProfile(
        offerings: [offeringFixture(id: 'o', price: priceFixture(300))],
      );
      expect(
        _build(profile).selected!.lastVerifiedLabel,
        'Schedule and price last verified 10 Nov 2026',
      );
    });

    test('the date is the oldest among offerings that have a schedule', () {
      final profile = realProfile(
        offerings: [
          offeringFixture(id: 'a', price: priceFixture(200), group: 'A'),
          offeringFixture(
            id: 'b',
            price: priceFixture(250, verifiedNov2),
            verification: verifiedNov2,
            group: 'B',
          ),
        ],
      );
      final s = _build(profile).selected!;
      expect(
        s.lastVerifiedLabel,
        'Schedule and price last verified 2 Nov 2026',
      );
    });

    test(
      'an offering without a schedule does not set the date or the wording',
      () {
        final profile = realProfile(
          offerings: [
            offeringFixture(id: 'a', price: priceFixture(200), group: 'A'),
            Offering(
              id: const OfferingId('b'),
              teacherId: const TeacherId('t'),
              location: const BranchLocation(BranchId('b')),
              subjectId: const SubjectId('s'),
              gradeIds: const [GradeId('g')],
              groupLabel: 'B',
              verification: verifiedNov2,
            ),
          ],
        );
        final s = _build(profile).selected!;
        expect(s.offerings[1].hasSchedule, isFalse);
        expect(
          s.lastVerifiedLabel,
          'Schedule and price last verified 10 Nov 2026',
          reason: 'only the offering with a schedule counts',
        );
      },
    );

    test(
      'with several offerings and no group names, the grades head each block',
      () {
        final profile = realProfile(
          offerings: [
            offeringFixture(id: 'a', price: priceFixture(200)),
            offeringFixture(
              id: 'b',
              price: priceFixture(250),
              slots: [slotFixture(Weekday.monday)],
            ),
          ],
        );
        final headings = [
          for (final b in _build(profile).selected!.offerings) b.heading,
        ];
        expect(headings, ['Secondary 3', 'Secondary 3']);
      },
    );

    test('a missing address hides the address row and Directions', () {
      final profile = realProfile(
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
        branch: branchFixture(address: null),
      );
      final s = _build(profile).selected!;
      expect(
        [for (final r in s.card.rows) r.kind],
        [LocationRowKind.branch, LocationRowKind.inPerson],
      );
      expect(s.actions.directions, ActionState.hidden);
    });
  });

  group('who "Contact" reaches (S07 §4.9, T-6)', () {
    test('the teacher\'s own verified channels: "Contact teacher"', () {
      final profile = realProfile(
        teacher: teacherFixture(channels: [channelFixture()]),
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
      );
      final a = _build(profile).actions;
      expect(a.contactTarget, ContactTarget.teacher);
      expect(a.contact, ActionState.enabled);
      expect(a.contactLabel, 'Contact teacher');
      expect(a.note, isNull);
      expect(a.directions, ActionState.enabled);
    });

    test('the center, only when authorized: "Contact center" with the note', () {
      final profile = realProfile(
        branch: branchFixture(channels: [channelFixture()]),
        offerings: [
          offeringFixture(id: 'o', price: priceFixture(200), handles: true),
        ],
      );
      final a = _build(profile).actions;
      expect(a.contactTarget, ContactTarget.center);
      expect(a.contactLabel, 'Contact center');
      expect(a.contactLabel, isNot('Contact teacher'));
      expect(
        a.note,
        "Inquiries for this location are handled by Real Center. You won't be "
        'contacting the teacher directly.',
      );
    });

    test('the teacher\'s channels win over the center', () {
      final profile = realProfile(
        teacher: teacherFixture(channels: [channelFixture()]),
        branch: branchFixture(channels: [channelFixture()]),
        offerings: [
          offeringFixture(id: 'o', price: priceFixture(200), handles: true),
        ],
      );
      expect(_build(profile).actions.contactTarget, ContactTarget.teacher);
    });

    test('a center that is not authorized is never offered', () {
      final profile = realProfile(
        branch: branchFixture(channels: [channelFixture()]),
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
      );
      final a = _build(profile).actions;
      expect(a.contactTarget, ContactTarget.none);
      expect(a.contact, ActionState.hidden);
      expect(a.note, "Contact details for this teacher aren't available yet.");
    });

    test('an authorized center with no verified channel is not offered', () {
      final profile = realProfile(
        offerings: [
          offeringFixture(id: 'o', price: priceFixture(200), handles: true),
        ],
      );
      expect(_build(profile).actions.contactTarget, ContactTarget.none);
    });

    test('online has no center fallback, and no Directions', () {
      final profile = realProfile(
        online: true,
        offerings: [
          offeringFixture(
            id: 'o',
            price: priceFixture(200),
            location: const OnlineLocation(),
          ),
        ],
      );
      final a = _build(profile).actions;
      expect(a.contactTarget, ContactTarget.none);
      expect(a.directions, ActionState.hidden);
      expect(a.note, "Contact details for this teacher aren't available yet.");
    });

    test('Directions can stand alone when nobody can be contacted', () {
      final profile = realProfile(
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
      );
      final a = _build(profile).actions;
      expect(a.contact, ActionState.hidden);
      expect(a.directions, ActionState.enabled);
      expect(a.isEmpty, isFalse);
    });

    test('a teacher with no listed location', () {
      final profile = TeacherProfile(
        teacher: teacherFixture(),
        mainSubject: fixtureSubject,
        locations: const [],
      );
      final data = _build(profile);
      expect(data.selected, isNull);
      expect(data.locations, isEmpty);
      expect(data.actions.note, contains("aren't available yet"));
      expect(data.actions.contact, ActionState.hidden);
    });
  });

  test('display values compare by value', () async {
    final a = _build(await _demoProfile(DemoIds.omar));
    final b = _build(await _demoProfile(DemoIds.omar));
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(_build(await _demoProfile(DemoIds.ahmed))));
  });
}
