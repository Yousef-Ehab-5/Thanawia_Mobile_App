import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/listings/class_booking_states.dart';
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

/// One venue of the whole profile.
VenueData _venue(TeacherProfile profile, String id) =>
    _build(profile).venues.singleWhere((v) => v.locationId == id);

const _shoubraId = 'demo-branch-horizon-shoubra';
const _ainShamsId = 'demo-branch-horizon-ain-shams';
const _online = RoutePaths.onlineLocation;

/// Every string a venue shows.
List<String> _strings(VenueData v) => [
  v.card.title,
  ?v.card.openCenterA11y,
  ?v.card.centerRoute,
  for (final row in v.card.rows) row.text,
  for (final block in v.classes) ...[
    block.place,
    ?block.heading,
    ...block.slots,
    if (block.price != null) ...[
      block.price!.amount,
      block.price!.unit,
      block.price!.semanticLabel,
      block.price!.bannerSemanticLabel,
    ],
  ],
  ?v.lastVerifiedLabel,
];

List<String> _ids(TeacherProfileData data) => [
  for (final venue in data.venues) venue.locationId,
];

void main() {
  group('every venue is listed; which one comes first (S07 §4.5)', () {
    test('the one the screen asked for', () async {
      final data = _build(
        await _demoProfile(DemoIds.ahmed),
        requested: const OnlineLocation(),
        areaId: DemoIds.shoubra,
      );
      expect(_ids(data), [_online, _shoubraId, _ainShamsId]);
      expect(data.locationNotice, isNull);
    });

    test('otherwise the first branch in the student\'s area', () async {
      final data = _build(
        await _demoProfile(DemoIds.ahmed),
        areaId: DemoIds.ainShams,
      );
      expect(_ids(data), [_ainShamsId, _shoubraId, _online]);
    });

    test('otherwise the profile\'s order', () async {
      final profile = await _demoProfile(DemoIds.ahmed);
      expect(_ids(_build(profile)), [_shoubraId, _ainShamsId, _online]);
      expect(_ids(_build(profile, areaId: DemoIds.shoubraElKheima)), [
        _shoubraId,
        _ainShamsId,
        _online,
      ]);
    });

    test(
      'a requested location that is gone is said, and all are shown',
      () async {
        final data = _build(
          await _demoProfile(DemoIds.ahmed),
          requested: const BranchLocation(BranchId('removed-branch')),
        );
        expect(
          data.locationNotice,
          'That location is no longer listed. These are the current classes.',
        );
        expect(data.venues, hasLength(3));
      },
    );

    test('a teacher with no location at all says nothing about one', () {
      final profile = TeacherProfile(
        teacher: teacherFixture(),
        mainSubject: fixtureSubject,
        locations: const [],
      );
      final data = _build(profile, requested: const OnlineLocation());
      expect(data.locationNotice, isNull);
      expect(data.tabs, isEmpty);
      expect(data.actions.note, contains("aren't available yet"));
    });

    test('several venues carry their own actions and have no bar', () async {
      final data = _build(await _demoProfile(DemoIds.ahmed));
      expect(data.actionsPerVenue, isTrue);
      expect(data.actions.isEmpty, isTrue);
      final one = _build(await _demoProfile(DemoIds.mariam));
      expect(one.actionsPerVenue, isFalse);
      expect(one.actions, one.venues.single.actions);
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

    test('the four filters are offered', () async {
      final data = _build(await _demoProfile(DemoIds.mariam));
      expect(
        [for (final tab in data.tabs) tab.label],
        ['All', 'Educational centers', 'Private groups', 'Online'],
      );
      expect(data.tab, ClassTab.all);
    });

    test('a filter with no class says so and shows nothing', () async {
      final data = buildTeacherProfile(
        await _demoProfile(DemoIds.mariam),
        formatters: _formatters,
        l10n: _l10n,
        tab: ClassTab.privateGroups,
      );
      expect(data.venues, isEmpty);
      expect(data.noClassesMessage, 'No classes of this kind.');
      expect(data.actions.isEmpty, isTrue);
    });

    test(
      'each class shows the booking state the server gave, or none',
      () async {
        final profile = await _demoProfile(DemoIds.mariam);
        final ids = [for (final o in profile.locations.single.offerings) o.id];
        final data = buildTeacherProfile(
          profile,
          formatters: _formatters,
          l10n: _l10n,
          bookingStates: {ids.first: ClassBookingState.full},
        );
        final classes = data.venues.single.classes;
        expect(classes.first.bookingLabel, 'Fully booked');
        expect(classes.last.bookingLabel, isNull);
      },
    );
  });

  group('each venue holds only its own data (FR-1, S07 §5)', () {
    test('Omar at the Shoubra branch', () async {
      final v = _venue(await _demoProfile(DemoIds.omar), _shoubraId);
      expect(v.card.title, 'Horizon Learning Center');
      expect(v.card.isOnline, isFalse);
      expect(
        [for (final r in v.card.rows) (r.kind, r.text)],
        [
          (LocationRowKind.branch, 'Shoubra branch'),
          (LocationRowKind.address, 'Demo address · Shoubra, Cairo'),
          (LocationRowKind.inPerson, 'In-person classes'),
        ],
      );
      expect(
        v.card.centerRoute,
        '/centers/demo-center-horizon?branch=$_shoubraId',
      );
      expect(
        v.card.openCenterA11y,
        'Open Horizon Learning Center, Shoubra branch',
      );
      final block = v.classes.single;
      expect(block.place, 'Shoubra branch · Horizon Learning Center');
      expect(block.heading, isNull);
      expect(block.slots, ['Sunday · 6:00–8:00 PM', 'Tuesday · 5:00–7:00 PM']);
      expect(block.price?.amount, 'EGP 200');
      expect(block.price?.unit, '/ session');
      expect(
        block.price?.bannerSemanticLabel,
        'Price: 200 Egyptian pounds per session',
      );
      expect(
        v.lastVerifiedLabel,
        'Schedule and price last verified 10 Nov 2026',
      );
    });

    test(
      'Omar online: its own schedule, price, no address or center',
      () async {
        final v = _venue(await _demoProfile(DemoIds.omar), _online);
        expect(v.card.title, 'Online');
        expect(v.card.isOnline, isTrue);
        expect(
          [for (final r in v.card.rows) (r.kind, r.text)],
          [(LocationRowKind.online, 'Online classes')],
        );
        expect(v.card.centerRoute, isNull);
        expect(v.card.openCenterA11y, isNull);
        expect(v.classes.single.place, 'Online');
        expect(v.classes.single.slots, ['Thursday · 7:00–9:00 PM']);
        expect(v.actions.directions, ActionState.hidden);
      },
    );

    test(
      'Mariam: two groups at one branch, each with its own price (T-5)',
      () async {
        final v = _venue(await _demoProfile(DemoIds.mariam), _shoubraId);
        expect(v.classes, hasLength(2));
        expect(v.classes[0].heading, 'Regular group · Secondary 1–3');
        expect(v.classes[0].slots, ['Monday · 5:00–7:00 PM']);
        expect(v.classes[0].price?.amount, 'EGP 200');
        expect(v.classes[1].heading, 'Revision group · Secondary 3');
        expect(v.classes[1].slots, ['Wednesday · 6:00–8:00 PM']);
        expect(v.classes[1].price?.amount, 'EGP 250');
        expect(
          v.lastVerifiedLabel,
          'Schedule and price last verified 8 Nov 2026',
        );
      },
    );

    test('Ahmed: three venues, three different sets of data', () async {
      final profile = await _demoProfile(DemoIds.ahmed);
      final shoubra = _venue(profile, _shoubraId);
      final ainShams = _venue(profile, _ainShamsId);
      final online = _venue(profile, _online);

      expect(shoubra.card.rows[0].text, 'Shoubra branch');
      expect(shoubra.classes.single.slots, ['Tuesday · 4:00–6:00 PM']);
      expect(shoubra.classes.single.price?.amount, 'EGP 250');

      expect(ainShams.card.rows[0].text, 'Ain Shams branch');
      expect(ainShams.card.rows[1].text, 'Demo address · Ain Shams, Cairo');
      expect(ainShams.classes.single.slots, ['Saturday · 2:00–4:00 PM']);
      expect(ainShams.card.centerRoute, contains(_ainShamsId));

      expect(online.classes.single.slots, ['Saturday · 8:00–9:30 PM']);
      expect(online.classes.single.price?.amount, 'EGP 900');
      expect(online.classes.single.price?.unit, '/ month');
      expect(
        online.classes.single.price?.bannerSemanticLabel,
        'Price: 900 Egyptian pounds per month',
      );
    });

    test('nothing a venue shows belongs to another venue', () async {
      for (final teacher in [DemoIds.omar, DemoIds.mariam, DemoIds.ahmed]) {
        final data = _build(await _demoProfile(teacher));
        for (final venue in data.venues) {
          if (venue.locationId == _ainShamsId) continue;
          for (final string in _strings(venue)) {
            expect(
              string,
              isNot(
                anyOf(
                  contains('Ain Shams branch'),
                  contains('Ain Shams, Cairo'),
                ),
              ),
              reason:
                  '$teacher ${venue.locationId} shows another venue\'s data',
            );
          }
        }
        // Every class names its own venue.
        final places = {for (final v in data.venues) v.classes.first.place};
        expect(places, hasLength(data.venues.length));
      }
    });
  });

  group('demo listings: contact and directions are disabled (DS-1…DS-9)', () {
    test('every demo teacher at every location', () async {
      for (final teacher in [DemoIds.omar, DemoIds.mariam, DemoIds.ahmed]) {
        final profile = await _demoProfile(teacher);
        for (final venue in _build(profile).venues) {
          final a = venue.actions;
          final where = '$teacher at ${venue.locationId}';
          expect(a.contactTarget, ContactTarget.teacher, reason: where);
          expect(a.contact, ActionState.disabled, reason: where);
          expect(a.contactLabel, 'Contact teacher', reason: where);
          expect(
            a.contactSemanticLabel,
            'Contact teacher, dimmed. Demo listing: contact is disabled.',
            reason: where,
          );
          expect(a.directions, isNot(ActionState.enabled), reason: where);
          if (venue.card.isOnline) {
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
        final v = _build(profile).venues.single;
        final block = v.classes.single;
        expect(block.hasSchedule, isFalse);
        expect(block.slots, isEmpty);
        expect(block.price, isNull, reason: 'the stored price is not shown');
        expect(block.priceUnavailable, isFalse);
        expect(v.lastVerifiedLabel, isNull);
      },
    );

    test(
      'a schedule with no verified price: "Price not available" and the generic line',
      () {
        final profile = realProfile(offerings: [offeringFixture(id: 'o')]);
        final v = _build(profile).venues.single;
        final block = v.classes.single;
        expect(block.hasSchedule, isTrue);
        expect(block.price, isNull);
        expect(block.priceUnavailable, isTrue);
        expect(v.lastVerifiedLabel, 'Last verified 10 Nov 2026');
      },
    );

    test('schedule and price both verified: the specific line', () {
      final profile = realProfile(
        offerings: [offeringFixture(id: 'o', price: priceFixture(300))],
      );
      expect(
        _build(profile).venues.single.lastVerifiedLabel,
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
      final v = _build(profile).venues.single;
      expect(
        v.lastVerifiedLabel,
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
        final v = _build(profile).venues.single;
        expect(v.classes[1].hasSchedule, isFalse);
        expect(
          v.lastVerifiedLabel,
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
          for (final b in _build(profile).venues.single.classes) b.heading,
        ];
        expect(headings, ['Secondary 3', 'Secondary 3']);
      },
    );

    test('a missing address hides the address row and Directions', () {
      final profile = realProfile(
        offerings: [offeringFixture(id: 'o', price: priceFixture(200))],
        branch: branchFixture(address: null),
      );
      final v = _build(profile).venues.single;
      expect(
        [for (final r in v.card.rows) r.kind],
        [LocationRowKind.branch, LocationRowKind.inPerson],
      );
      expect(v.actions.directions, ActionState.hidden);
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
      expect(data.venues, isEmpty);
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
