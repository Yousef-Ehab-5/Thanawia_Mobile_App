import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_data_set.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';

import '../../helpers/demo_variants.dart';
import '../../helpers/results.dart';

// Missing or unavailable information: unlisted records, expired slots,
// unverified prices and missing details. Nothing may be invented to fill a
// gap, and nothing unlisted may leak into a screen (S07 §7, S08 §4.4/§7).

final _today = DateTime.utc(2026, 11, 17, 12);
final _approved = approvedDemoData();

DemoListingsRepository _repository(DemoDataSet data, {DateTime? now}) =>
    DemoListingsRepository(clock: FixedClock(now ?? _today), data: data);

Future<List<TeacherSummary>> _teachers(
  DemoListingsRepository repository,
  ListingFilters filters, {
  Money? maxPrice,
}) async => unwrap(
  await repository.searchTeachers(
    TeacherSearch(filters: filters, maxPricePerSession: maxPrice),
  ),
).items;

ListingFilters get _shoubra3 =>
    ListingFilters(areaId: DemoIds.shoubra, gradeId: DemoIds.secondary3);

List<String> _names(Iterable<TeacherSummary> teachers) => [
  for (final t in teachers) t.teacher.name,
];

void main() {
  group('unlisted teacher', () {
    final data = _approved.copyWith(
      teachers: replaceWhere(
        _approved.teachers,
        (t) => t.id == DemoIds.mariam,
        (t) => teacherWith(t, status: ListingStatus.unlisted),
      ),
    );

    test('profile is not found ("no longer listed")', () async {
      expect(
        failureOf(await _repository(data).teacherProfile(DemoIds.mariam)),
        const NotFoundFailure(),
      );
    });

    test(
      'disappears from search, branch teachers and branch schedule',
      () async {
        final repository = _repository(data);
        expect(_names(await _teachers(repository, _shoubra3)), [
          'Omar Nabil',
          'Ahmed Hossam',
        ]);
        final shoubra = unwrap(
          await repository.centerProfile(DemoIds.horizon),
        ).branches.first;
        expect(shoubra.teachers.map((t) => t.teacher.name), [
          'Omar Nabil',
          'Ahmed Hossam',
        ]);
        expect(
          shoubra.schedule.map((e) => e.teacher.name),
          isNot(contains('Mariam Adel')),
        );
      },
    );
  });

  group('unlisted branch (C-5)', () {
    final data = _approved.copyWith(
      branches: replaceWhere(
        _approved.branches,
        (b) => b.id == DemoIds.horizonAinShams,
        (b) => branchWith(b, status: ListingStatus.unlisted),
      ),
    );

    test(
      'the center profile exposes nothing about it, not even its name',
      () async {
        final profile = unwrap(
          await _repository(data).centerProfile(DemoIds.horizon),
        );
        expect(profile.branches.map((b) => b.info.branch.name), [
          'Shoubra branch',
        ]);
        // The screen only learns that the requested branch is not available
        // and shows the generic notice.
        expect(profile.hasBranch(DemoIds.horizonAinShams), isFalse);
        expect(profile.hasBranch(DemoIds.horizonShoubra), isTrue);
      },
    );

    test("is removed from teachers' locations and from search", () async {
      final repository = _repository(data);
      final ahmed = unwrap(await repository.teacherProfile(DemoIds.ahmed));
      expect(ahmed.locations.map((l) => l.branch?.branch.name ?? 'Online'), [
        'Shoubra branch',
        'Online',
      ]);

      final inAinShams = await _teachers(
        repository,
        ListingFilters(areaId: DemoIds.ainShams, gradeId: DemoIds.secondary3),
      );
      expect(
        _named(inAinShams, 'Ahmed Hossam').matchingOfferings.map((o) => o.id),
        [DemoIds.ahmedOnline],
        reason: 'only his online class is left for Ain Shams',
      );
      expect(
        unwrap(
          await repository.searchCenters(
            CenterSearch(filters: ListingFilters(areaId: DemoIds.ainShams)),
          ),
        ).items,
        isEmpty,
      );
    });
  });

  group('unlisted center', () {
    final data = _approved.copyWith(
      centers: [
        for (final c in _approved.centers)
          centerWith(c, status: ListingStatus.unlisted),
      ],
    );

    test(
      'profile is not found and its branches disappear everywhere',
      () async {
        final repository = _repository(data);
        expect(
          failureOf(await repository.centerProfile(DemoIds.horizon)),
          const NotFoundFailure(),
        );
        final omar = unwrap(await repository.teacherProfile(DemoIds.omar));
        expect(omar.locations.single.location, const OnlineLocation());
        expect(
          _names(await _teachers(repository, _shoubra3)),
          ['Omar Nabil', 'Ahmed Hossam'],
          reason: 'they still match through their online classes',
        );
        expect(
          unwrap(await repository.searchCenters(CenterSearch())).items,
          isEmpty,
        );
      },
    );
  });

  group('schedule slots are shown only while current', () {
    ScheduleSlot tuesday({CalendarDate? from, CalendarDate? until}) =>
        ScheduleSlot(
          day: Weekday.tuesday,
          start: ClockTime(17),
          end: ClockTime(19),
          validFrom: from,
          validUntil: until,
        );
    ScheduleSlot sunday() => ScheduleSlot(
      day: Weekday.sunday,
      start: ClockTime(18),
      end: ClockTime(20),
    );

    DemoDataSet withOmarShoubraSlots(List<ScheduleSlot> slots) =>
        _approved.copyWith(
          offerings: replaceWhere(
            _approved.offerings,
            (o) => o.id == DemoIds.omarShoubra,
            (o) => offeringWith(o, slots: slots),
          ),
        );

    test('an expired slot is hidden on every screen and in filters', () async {
      final repository = _repository(
        withOmarShoubraSlots([
          sunday(),
          tuesday(until: CalendarDate(2026, 11, 1)),
        ]),
      );
      final omar = unwrap(await repository.teacherProfile(DemoIds.omar));
      expect(
        omar.locations.first.offerings.single.currentSlots.map((s) => s.day),
        [Weekday.sunday],
      );
      final shoubra = unwrap(
        await repository.centerProfile(DemoIds.horizon),
      ).branches.first;
      expect(
        shoubra.schedule
            .where((e) => e.teacher.id == DemoIds.omar)
            .map((e) => e.slot.day),
        [Weekday.sunday],
      );
      expect(
        await _teachers(
          repository,
          ListingFilters(
            areaId: DemoIds.shoubra,
            subjectIds: {DemoIds.physics},
            days: {Weekday.tuesday},
          ),
        ),
        isEmpty,
      );
    });

    test('a future slot appears from its first day', () async {
      final data = withOmarShoubraSlots([
        sunday(),
        tuesday(from: CalendarDate(2026, 12, 1)),
      ]);
      Future<int> slotCount(DateTime now) async => unwrap(
        await _repository(data, now: now).teacherProfile(DemoIds.omar),
      ).locations.first.offerings.single.currentSlots.length;

      expect(await slotCount(_today), 1);
      expect(await slotCount(DateTime.utc(2026, 12, 1, 9)), 2);
    });

    test('with no current slots the offering stays listed, without price or '
        'last-verified date (T-4)', () async {
      final repository = _repository(
        withOmarShoubraSlots([tuesday(until: CalendarDate(2026, 11, 1))]),
      );
      final location = unwrap(
        await repository.teacherProfile(DemoIds.omar),
      ).locations.first;
      final offering = location.offerings.single;
      expect(offering.currentSlots, isEmpty, reason: 'Schedule not available');
      expect(offering.price, isNull, reason: 'price hidden');
      expect(location.verifiedOn, isNull, reason: 'last-verified line hidden');
      expect(
        offering.offering.price!.amount,
        Money.pounds(200),
        reason: 'the stored, verified price is kept, not deleted',
      );

      // The same price is hidden on the center profile and on cards too.
      final row = unwrap(await repository.centerProfile(DemoIds.horizon))
          .branches
          .first
          .teachers
          .singleWhere((t) => t.teacher.id == DemoIds.omar);
      expect(row.price, isNull);
      final card = unwrap(
        await repository.searchTeachers(TeacherSearch(filters: _shoubra3)),
      ).items.singleWhere((t) => t.teacher.id == DemoIds.omar);
      expect(
        card.matchingPrice!.lowest,
        Money.pounds(200),
        reason: 'from his online class, which still has a schedule',
      );
      expect(
        card.matchingOfferings
            .firstWhere((o) => o.id == DemoIds.omarShoubra)
            .price,
        isNull,
      );
    });

    test('a location with one scheduled and one unscheduled class shows the '
        'date of the scheduled one only', () async {
      final data = _approved.copyWith(
        offerings: replaceWhere(
          _approved.offerings,
          (o) => o.id == DemoIds.mariamShoubraRevision,
          (o) => offeringWith(
            o,
            slots: [
              ScheduleSlot(
                day: Weekday.wednesday,
                start: ClockTime(18),
                end: ClockTime(20),
                validUntil: CalendarDate(2026, 11, 1),
              ),
            ],
          ),
        ),
      );
      final location = unwrap(
        await _repository(data).teacherProfile(DemoIds.mariam),
      ).locations.single;
      expect(location.offerings.map((o) => o.price?.amount), [
        Money.pounds(200),
        null,
      ]);
      expect(location.verifiedOn.toString(), '2026-11-08');
    });
  });

  group('centers without classes (owner decision 3)', () {
    final data = _approved.copyWith(
      offerings: _approved.offerings.where(
        (o) => o.location != const BranchLocation(DemoIds.horizonAinShams),
      ),
    );

    test('appear in general discovery', () async {
      final center = unwrap(
        await _repository(data).searchCenters(
          CenterSearch(filters: ListingFilters(areaId: DemoIds.ainShams)),
        ),
      ).items.single;
      expect(center.matchingBranches.single.branch.name, 'Ain Shams branch');
      expect(center.matchingOfferings, isEmpty);
    });

    test('do not match filters that need classes', () async {
      for (final filters in [
        ListingFilters(areaId: DemoIds.ainShams, gradeId: DemoIds.secondary3),
        ListingFilters(areaId: DemoIds.ainShams, subjectIds: {DemoIds.math}),
        ListingFilters(areaId: DemoIds.ainShams, days: {Weekday.saturday}),
        ListingFilters(areaId: DemoIds.ainShams, query: 'math'),
      ]) {
        expect(
          unwrap(
            await _repository(
              data,
            ).searchCenters(CenterSearch(filters: filters)),
          ).items,
          isEmpty,
          reason:
              'filters: subjects ${filters.subjectIds}, grade '
              '${filters.gradeId}, days ${filters.days}, "${filters.query}"',
        );
      }
    });
  });

  group('price not verified (T-4)', () {
    final data = _approved.copyWith(
      offerings: replaceWhere(
        _approved.offerings,
        (o) => o.id == DemoIds.ahmedShoubra,
        (o) => offeringWith(o, removePrice: true),
      ),
    );

    test('no price is shown for that offering; nothing is estimated', () async {
      final repository = _repository(data);
      final shoubraRow = unwrap(await repository.centerProfile(DemoIds.horizon))
          .branches
          .first
          .teachers
          .singleWhere((t) => t.teacher.id == DemoIds.ahmed);
      expect(shoubraRow.offerings.single.price, isNull);
      expect(shoubraRow.price, isNull, reason: 'price line omitted');

      final card = _named(
        await _teachers(repository, _shoubra3),
        'Ahmed Hossam',
      );
      expect(
        card.matchingPrice!.unit,
        PriceUnit.perMonth,
        reason: 'only his verified monthly online price is left',
      );
    });

    test(
      'a max-price filter excludes offerings without a verified price',
      () async {
        final results = await _teachers(
          _repository(data),
          _shoubra3,
          maxPrice: Money.pounds(300),
        );
        expect(_names(results), ['Omar Nabil', 'Mariam Adel']);
      },
    );
  });

  group('missing details stay missing', () {
    test('no address, branch verification, about text or contact', () async {
      final data = _approved.copyWith(
        branches: replaceWhere(
          _approved.branches,
          (b) => b.id == DemoIds.horizonShoubra,
          (b) => branchWith(b, removeAddress: true, removeVerification: true),
        ),
        teachers: replaceWhere(
          _approved.teachers,
          (t) => t.id == DemoIds.omar,
          (t) => teacherWith(t, removeAbout: true, removeContact: true),
        ),
      );
      final repository = _repository(data);

      final omar = unwrap(await repository.teacherProfile(DemoIds.omar));
      expect(omar.teacher.about, isNull);
      expect(omar.teacher.contactChannels, isEmpty);
      expect(omar.locations.first.branch!.branch.address, isNull);

      final center = unwrap(
        await repository.searchCenters(CenterSearch()),
      ).items.single;
      expect(
        center.lastVerifiedOn.toString(),
        '2026-11-05',
        reason: 'derived from the branch that still has a verification',
      );
      expect(
        unwrap(
          await repository.centerProfile(DemoIds.horizon),
        ).branches.first.info.branch.verification,
        isNull,
      );
    });

    test('an unlisted offering is not shown', () async {
      final data = _approved.copyWith(
        offerings: replaceWhere(
          _approved.offerings,
          (o) => o.id == DemoIds.omarOnline,
          (o) => offeringWith(o, status: ListingStatus.unlisted),
        ),
      );
      final omar = unwrap(await _repository(data).teacherProfile(DemoIds.omar));
      expect(omar.locations.map((l) => l.location), [
        const BranchLocation(DemoIds.horizonShoubra),
      ]);
    });
  });
}

TeacherSummary _named(List<TeacherSummary> teachers, String name) =>
    teachers.singleWhere((t) => t.teacher.name == name);
