import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/verification.dart';
import 'package:thanawia/display/center_profile_data.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

import '../helpers/app_harness.dart';
import '../helpers/profile_fixtures.dart';
import '../helpers/results.dart';

// "Available classes" and the opening-information row (F8, approved 19 Nov
// 2026): built from the same selected branch as the rest of the Center profile.
// The demo data gives the approved example (F8 §4.4); hand-built records give
// the cases the demo data cannot hold. Opening information is verified with
// fixtures only (F8-7): no demo branch has any.

final _l10n = lookupAppLocalizations(const Locale('en'));
final _formatters = DisplayFormatters(_l10n);

Future<CenterProfile> _horizon() async =>
    unwrap(await demoListings().centerProfile(DemoIds.horizon));

SelectedBranchData _select(CenterProfile profile, BranchId id) =>
    selectBranchData(profile, id, _formatters, _l10n)!;

/// A one-branch real center with the given teachers and branch.
CenterProfile _real({
  required List<BranchTeacher> teachers,
  String? opening,
  Verification? verification,
}) => centerProfileFixture(
  branches: [
    branchProfileFixture(
      branch: branchFixture(
        openingInformation: opening,
        verification: verification,
      ),
      teachers: teachers,
    ),
  ],
);

SelectedBranchData _only(CenterProfile profile) =>
    _select(profile, profile.branches.single.info.branch.id);

void main() {
  group('the approved example (F8 §4.4)', () {
    test('Shoubra: four cards, in order, with their own details', () async {
      final shoubra = _select(await _horizon(), DemoIds.horizonShoubra);
      expect(
        [
          for (final c in shoubra.classes)
            (c.teacherName, c.subject, c.gradesLabel, c.groupLabel),
        ],
        [
          ('Omar Nabil', 'Physics', 'Secondary 2 & 3', null),
          ('Mariam Adel', 'English', 'Secondary 1–3', 'Regular group'),
          ('Mariam Adel', 'English', 'Secondary 3', 'Revision group'),
          ('Ahmed Hossam', 'Math', 'Secondary 3', null),
        ],
      );
    });

    test(
      'every slot, the price and the date belong to that offering',
      () async {
        final classes = _select(
          await _horizon(),
          DemoIds.horizonShoubra,
        ).classes;
        final omar = classes[0];
        expect(omar.scheduleRows, [
          'Sunday · 6:00–8:00 PM',
          'Tuesday · 5:00–7:00 PM',
        ]);
        expect(omar.price?.amount, 'EGP 200');
        expect(omar.price?.unit, '/ session');
        expect(
          omar.verifiedLabel,
          'Schedule and price last verified 10 Nov 2026',
        );

        // Mariam's two groups never share a slot or a price.
        expect(classes[1].scheduleRows, ['Monday · 5:00–7:00 PM']);
        expect(classes[1].price?.amount, 'EGP 200');
        expect(classes[2].scheduleRows, ['Wednesday · 6:00–8:00 PM']);
        expect(classes[2].price?.amount, 'EGP 250');
        expect(
          classes[2].verifiedLabel,
          'Schedule and price last verified 8 Nov 2026',
        );

        expect(classes[3].scheduleRows, ['Tuesday · 4:00–6:00 PM']);
        expect(classes[3].price?.amount, 'EGP 250');
        expect(
          classes[3].verifiedLabel,
          'Schedule and price last verified 5 Nov 2026',
        );
      },
    );

    test('Ain Shams: one card, no other branch data', () async {
      final ainShams = _select(await _horizon(), DemoIds.horizonAinShams);
      expect(ainShams.classes, hasLength(1));
      final ahmed = ainShams.classes.single;
      expect(ahmed.teacherName, 'Ahmed Hossam');
      expect(ahmed.scheduleRows, ['Saturday · 2:00–4:00 PM']);
      expect(ahmed.price?.amount, 'EGP 250');
      expect(
        ahmed.route,
        contains('location=${DemoIds.horizonAinShams.value}'),
      );
    });

    test('a card opens that teacher on this branch', () async {
      final shoubra = _select(await _horizon(), DemoIds.horizonShoubra);
      expect(
        shoubra.classes.map((c) => c.route),
        everyElement(contains('location=${DemoIds.horizonShoubra.value}')),
      );
      expect(shoubra.classes.first.route, startsWith('/teachers/'));
    });

    test(
      'switching branches replaces every class, in both directions',
      () async {
        final profile = await _horizon();
        final shoubra = _select(profile, DemoIds.horizonShoubra);
        final ainShams = _select(profile, DemoIds.horizonAinShams);
        final shoubraOnly = {
          for (final c in shoubra.classes) ...[...c.scheduleRows, c.route],
        };
        final ainShamsOnly = {
          for (final c in ainShams.classes) ...[...c.scheduleRows, c.route],
        };
        expect(shoubraOnly.intersection(ainShamsOnly), isEmpty);
        // Shoubra's strings never mention Ain Shams' slot and vice versa.
        expect(shoubraOnly, isNot(contains('Saturday · 2:00–4:00 PM')));
        expect(ainShamsOnly, isNot(contains('Sunday · 6:00–8:00 PM')));
        expect(ainShams.classes.map((c) => c.teacherName), ['Ahmed Hossam']);
      },
    );

    test('the announcement names classes, teachers and schedule', () async {
      final shoubra = _select(await _horizon(), DemoIds.horizonShoubra);
      expect(
        shoubra.announcement,
        'Showing classes, teachers and schedule for Shoubra branch',
      );
    });

    test(
      'a demo card is spoken with the Demo notice, in one sentence',
      () async {
        final classes = _select(
          await _horizon(),
          DemoIds.horizonShoubra,
        ).classes;
        expect(
          classes[2].semanticLabel,
          'Mariam Adel, English, Secondary 3, Revision group, '
          'Wednesday 6:00 to 8:00 PM, 250 Egyptian pounds per session, '
          'Schedule and price last verified 8 Nov 2026. Demo listing.',
        );
        expect(classes.every((c) => c.isDemo), isTrue);
      },
    );
  });

  group('incomplete offerings are never completed (T-4)', () {
    test('no current slot: "Schedule not available", no price, no date', () {
      final data = _only(
        _real(
          teachers: [
            branchTeacherFixture(
              offerings: [
                offeringFixture(id: 'o', price: priceFixture(200), slots: []),
              ],
            ),
          ],
        ),
      );
      final card = data.classes.single;
      expect(card.scheduleRows, isEmpty);
      expect(card.scheduleUnavailable, isTrue);
      expect(card.price, isNull);
      expect(card.priceUnavailable, isFalse);
      expect(card.verifiedLabel, isNull);
      expect(card.semanticLabel, contains('Schedule not available'));
    });

    test('an unverified price: "Price not available" and a plain date', () {
      final data = _only(
        _real(
          teachers: [
            branchTeacherFixture(offerings: [offeringFixture(id: 'o')]),
          ],
        ),
      );
      final card = data.classes.single;
      expect(card.price, isNull);
      expect(card.priceUnavailable, isTrue);
      expect(card.verifiedLabel, 'Last verified 10 Nov 2026');
      expect(card.semanticLabel, contains('Price not available'));
      expect(card.isDemo, isFalse);
      expect(card.semanticLabel, isNot(contains('Demo')));
    });

    test('a branch with no offering has no classes (the empty state)', () {
      expect(_only(_real(teachers: const [])).classes, isEmpty);
    });

    test('groups of one teacher sit together: no label, then by label', () {
      final data = _only(
        _real(
          teachers: [
            branchTeacherFixture(
              offerings: [
                offeringFixture(
                  id: 'b',
                  group: 'Revision group',
                  slots: [slotFixture(Weekday.wednesday)],
                ),
                offeringFixture(
                  id: 'a',
                  group: 'Regular group',
                  slots: [slotFixture(Weekday.monday)],
                ),
              ],
            ),
          ],
        ),
      );
      expect(data.classes.map((c) => c.groupLabel), [
        'Regular group',
        'Revision group',
      ]);
      expect(data.classes.first.scheduleRows.single, startsWith('Monday'));
    });

    test('slots are Saturday first, then by time', () {
      final data = _only(
        _real(
          teachers: [
            branchTeacherFixture(
              offerings: [
                offeringFixture(
                  id: 'multi',
                  price: priceFixture(150),
                  slots: [
                    ScheduleSlot(
                      day: Weekday.tuesday,
                      start: ClockTime(17),
                      end: ClockTime(19),
                    ),
                    ScheduleSlot(
                      day: Weekday.saturday,
                      start: ClockTime(10),
                      end: ClockTime(12),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      expect(data.classes.single.scheduleRows.first, startsWith('Saturday'));
    });
  });

  group('opening information (F8 §3)', () {
    const text = 'Open Saturday to Thursday, 4:00–9:00 PM';

    test('shown as recorded when the branch has text and a verification', () {
      final data = _only(
        _real(teachers: const [], opening: text, verification: verifiedNov10),
      );
      expect(data.openingInformation, text);
      expect(
        data.openingInformationSemanticLabel,
        'Opening information: $text',
      );
    });

    test('hidden when the branch has no verification record', () {
      final data = _only(_real(teachers: const [], opening: text));
      expect(data.openingInformation, isNull);
      expect(data.openingInformationSemanticLabel, isNull);
    });

    test('hidden when there is no text, or only whitespace', () {
      expect(
        _only(
          _real(teachers: const [], verification: verifiedNov10),
        ).openingInformation,
        isNull,
      );
      expect(
        _only(
          _real(
            teachers: const [],
            opening: '   \n ',
            verification: verifiedNov10,
          ),
        ).openingInformation,
        isNull,
      );
    });

    test('is never reformatted: the recorded text, trimmed, is what shows', () {
      final data = _only(
        _real(
          teachers: const [],
          opening: '  Open daily 9–5  ',
          verification: verifiedNov10,
        ),
      );
      expect(data.openingInformation, 'Open daily 9–5');
    });

    test('follows the selected branch and leaves nothing behind', () {
      final profile = centerProfileFixture(
        branches: [
          branchProfileFixture(
            branch: branchFixture(
              id: 'with',
              name: 'With hours',
              openingInformation: text,
              verification: verifiedNov10,
            ),
          ),
          branchProfileFixture(
            branch: branchFixture(
              id: 'without',
              name: 'Without hours',
              sortOrder: 2,
              verification: verifiedNov10,
            ),
          ),
        ],
      );
      expect(_select(profile, const BranchId('with')).openingInformation, text);
      final other = _select(profile, const BranchId('without'));
      expect(other.openingInformation, isNull);
      expect(other.openingInformationSemanticLabel, isNull);
    });

    test('no runtime demo branch has any (F8-7)', () async {
      final profile = await _horizon();
      for (final branch in profile.branches) {
        expect(branch.info.branch.openingInformation, isNull);
        final data = _select(profile, branch.info.branch.id);
        expect(data.openingInformation, isNull);
      }
    });
  });
}
