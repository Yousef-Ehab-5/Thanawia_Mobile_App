import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/display/listing_card_data.dart';

import '../helpers/display.dart';
import '../helpers/results.dart';

// Card values for the approved demo data, checked against the examples in the
// specs: S04 §4.5/§4.6/§8, S05 §4.6/§13.

final _repository = DemoListingsRepository(
  clock: FixedClock(DateTime.utc(2026, 11, 17, 12)),
);

ListingFilters _scope({AreaId? area = DemoIds.shoubra}) =>
    ListingFilters(areaId: area, gradeId: DemoIds.secondary3);

Future<TeacherCardData> _teacherCard(
  TeacherId id, {
  AreaId? area = DemoIds.shoubra,
  Set<TeachingMode> modes = const {},
  Set<SubjectId> subjects = const {},
  bool compact = false,
}) async {
  final page = unwrap(
    await _repository.searchTeachers(
      TeacherSearch(
        filters: ListingFilters(
          areaId: area,
          gradeId: DemoIds.secondary3,
          subjectIds: subjects,
        ),
        modes: modes,
      ),
    ),
  );
  final summary = page.items.singleWhere((t) => t.teacher.id == id);
  return buildTeacherCard(
    summary,
    testFormatters,
    activeAreaId: area,
    compact: compact,
  );
}

Future<CenterCardData> _centerCard({
  AreaId? area = DemoIds.shoubra,
  bool compact = false,
}) async {
  final page = unwrap(
    await _repository.searchCenters(CenterSearch(filters: _scope(area: area))),
  );
  return buildCenterCard(page.items.single, testFormatters, compact: compact);
}

void main() {
  group('teacher cards (Explore)', () {
    test(
      'Omar: area, both modes, exact price, opens on his Shoubra branch',
      () async {
        final card = await _teacherCard(DemoIds.omar);
        expect(card.name, 'Omar Nabil');
        expect(card.subject, 'Physics');
        expect(card.areaLabel, 'Shoubra, Cairo');
        expect(card.modeLabel, 'In-person & Online');
        expect(card.onlineOnly, isFalse);
        expect(card.price!.amount, 'EGP 200');
        expect(card.price!.unit, '/ session');
        expect(card.isDemo, isTrue);
        expect(
          card.route,
          '/teachers/demo-teacher-omar-nabil'
          '?location=demo-branch-horizon-shoubra',
        );
        expect(
          card.semanticLabel,
          'Omar Nabil, Physics, Shoubra, Cairo, In-person and Online, '
          '200 Egyptian pounds per session. Demo listing.',
        );
      },
    );

    test(
      'Ahmed: "+1 more" for his other branch area (S05 §2 deviation 4, §4.6)',
      () async {
        final card = await _teacherCard(DemoIds.ahmed);
        expect(card.areaLabel, 'Shoubra, Cairo · +1 more');
        expect(card.price!.amount, 'EGP 250');
        expect(
          card.semanticLabel,
          'Ahmed Hossam, Math, Shoubra, Cairo and 1 more, In-person and Online, '
          '250 Egyptian pounds per session. Demo listing.',
        );
      },
    );

    test('Mariam: prices differ, so "From" (FR-2); in-person only', () async {
      final card = await _teacherCard(DemoIds.mariam);
      expect(card.price!.amount, 'From EGP 200');
      expect(card.price!.semanticLabel, 'from 200 Egyptian pounds per session');
      expect(card.modeLabel, 'In-person');
    });

    test('the active area decides which branch is shown and opened', () async {
      final card = await _teacherCard(DemoIds.ahmed, area: DemoIds.ainShams);
      expect(card.areaLabel, 'Ain Shams, Cairo · +1 more');
      expect(
        card.route,
        '/teachers/demo-teacher-ahmed-hossam'
        '?location=demo-branch-horizon-ain-shams',
      );
    });

    test(
      'only online classes match: one "Online" row, opens Online (R-4)',
      () async {
        final card = await _teacherCard(
          DemoIds.omar,
          modes: {TeachingMode.online},
        );
        expect(card.onlineOnly, isTrue);
        expect(card.areaLabel, isNull);
        expect(card.modeLabel, isNull);
        expect(card.route, '/teachers/demo-teacher-omar-nabil?location=online');
        expect(
          card.semanticLabel,
          'Omar Nabil, Physics, Online, 200 Egyptian pounds per session. '
          'Demo listing.',
        );
      },
    );

    test('a monthly price matches only online classes (R-1)', () async {
      final card = await _teacherCard(
        DemoIds.ahmed,
        modes: {TeachingMode.online},
      );
      expect(card.price!.amount, 'EGP 900');
      expect(card.price!.unit, '/ month');
    });

    test('the matching subject shows when a filter chose it', () async {
      final card = await _teacherCard(
        DemoIds.omar,
        subjects: {DemoIds.physics},
      );
      expect(card.subject, 'Physics');
    });

    test('Home: the spoken label leaves out the mode (S04 §8)', () async {
      final card = await _teacherCard(DemoIds.omar, compact: true);
      expect(
        card.semanticLabel,
        'Omar Nabil, Physics, Shoubra, Cairo, 200 Egyptian pounds per '
        'session. Demo listing.',
      );
    });
  });

  group('center cards', () {
    test('Explore: area, branch count and the matching subjects', () async {
      final card = await _centerCard();
      expect(card.name, 'Horizon Learning Center');
      expect(card.areaLabel, 'Shoubra, Cairo · +1 more');
      expect(card.branchCountLabel, '2 branches');
      expect(card.subjectsLine, 'Physics · Math · English');
      expect(card.isDemo, isTrue);
      expect(
        card.route,
        '/centers/demo-center-horizon?branch=demo-branch-horizon-shoubra',
      );
      expect(
        card.semanticLabel,
        'Horizon Learning Center, Shoubra, Cairo and 1 more, 2 branches, '
        'Physics · Math · English. Demo listing.',
      );
    });

    test('Home: the branch line and its spoken label (S04 §4.6, §8)', () async {
      final card = await _centerCard(compact: true);
      expect(card.branchName, 'Shoubra branch');
      expect(card.branchLine, 'Shoubra branch · 2 branches');
      expect(
        card.semanticLabel,
        'Horizon Learning Center, Shoubra branch, 2 branches. Demo listing.',
      );
    });

    test('the active area picks the branch and the subjects there', () async {
      final card = await _centerCard(area: DemoIds.ainShams);
      expect(card.areaLabel, 'Ain Shams, Cairo · +1 more');
      expect(card.branchName, 'Ain Shams branch');
      expect(card.subjectsLine, 'Math');
      expect(
        card.route,
        '/centers/demo-center-horizon?branch=demo-branch-horizon-ain-shams',
      );
    });
  });

  group('demo safety on cards', () {
    test('every card built from demo data is a demo card with no contact '
        'route', () async {
      final teachers = unwrap(
        await _repository.searchTeachers(TeacherSearch()),
      ).items;
      final centers = unwrap(
        await _repository.searchCenters(CenterSearch()),
      ).items;
      for (final teacher in teachers) {
        final card = buildTeacherCard(teacher, testFormatters);
        expect(card.isDemo, isTrue, reason: card.name);
        expect(card.semanticLabel, endsWith('Demo listing.'));
        expect(card.route, startsWith('/teachers/'));
        expect(card.photoUrl, isNull, reason: 'neutral placeholders (D6)');
      }
      for (final center in centers) {
        final card = buildCenterCard(center, testFormatters);
        expect(card.isDemo, isTrue);
        expect(card.semanticLabel, endsWith('Demo listing.'));
        expect(card.coverUrl, isNull);
      }
    });
  });
}
