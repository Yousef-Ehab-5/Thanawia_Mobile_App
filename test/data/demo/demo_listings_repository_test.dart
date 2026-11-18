import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';

import '../../helpers/results.dart';

// Expected values come from the approved specs: S04 Home, S05 Explore
// (§4.6, §4.10, §13), S07 Teacher profile and S08 Center profile (§5).

final _clock = FixedClock(DateTime.utc(2026, 11, 17, 12));

/// The student's default scope in the specs: Shoubra · Secondary 3.
ListingFilters _scope({
  String query = '',
  Set<SubjectId> subjects = const {},
  GradeId? grade = DemoIds.secondary3,
  AreaId? area = DemoIds.shoubra,
  Set<Weekday> days = const {},
}) => ListingFilters(
  query: query,
  subjectIds: subjects,
  gradeId: grade,
  areaId: area,
  days: days,
);

Future<List<TeacherSummary>> _teachers(
  ListingsRepository repository, {
  ListingFilters? filters,
  Set<TeachingMode> modes = const {},
  Money? maxPrice,
  TeacherSort sort = TeacherSort.mostRelevant,
}) async => unwrap(
  await repository.searchTeachers(
    TeacherSearch(
      filters: filters ?? _scope(),
      modes: modes,
      maxPricePerSession: maxPrice,
      sort: sort,
    ),
  ),
).items;

Future<List<CenterSummary>> _centers(
  ListingsRepository repository, {
  ListingFilters? filters,
  CenterSort sort = CenterSort.mostRelevant,
}) async => unwrap(
  await repository.searchCenters(
    CenterSearch(filters: filters ?? _scope(), sort: sort),
  ),
).items;

List<String> _names(Iterable<TeacherSummary> teachers) => [
  for (final t in teachers) t.teacher.name,
];

TeacherSummary _named(List<TeacherSummary> teachers, String name) =>
    teachers.singleWhere((t) => t.teacher.name == name);

Set<OfferingId> _matchingIds(TeacherSummary teacher) => {
  for (final o in teacher.matchingOfferings) o.id,
};

String _slot(ScheduleSlot slot) => '${slot.day.name} ${slot.start}-${slot.end}';

void main() {
  late DemoListingsRepository repository;

  setUp(() => repository = DemoListingsRepository(clock: _clock));

  group('reference lists', () {
    test(
      'subjects in curriculum order, grades by level, areas in order',
      () async {
        expect(unwrap(await repository.subjects()).map((s) => s.name), [
          'Physics',
          'Chemistry',
          'Math',
          'English',
          'Arabic',
          'Biology',
        ]);
        expect(unwrap(await repository.grades()).map((g) => g.name), [
          'Secondary 1',
          'Secondary 2',
          'Secondary 3',
        ]);
        expect(
          unwrap(
            await repository.areas(),
          ).map((a) => '${a.name}, ${a.governorate}'),
          ['Shoubra, Cairo', 'Shoubra El Kheima, Qalyubia', 'Ain Shams, Cairo'],
        );
      },
    );
  });

  group('Explore: teachers (S05)', () {
    test('default scope Shoubra · Secondary 3 finds 3 teachers', () async {
      final page = unwrap(
        await repository.searchTeachers(TeacherSearch(filters: _scope())),
      );
      expect(page.totalCount, 3);
      expect(_names(page.items), ['Omar Nabil', 'Mariam Adel', 'Ahmed Hossam']);
    });

    test('card data comes from the matching offerings (S05 §4.6)', () async {
      final results = await _teachers(repository);

      final ahmed = _named(results, 'Ahmed Hossam');
      expect(_matchingIds(ahmed), {DemoIds.ahmedShoubra, DemoIds.ahmedOnline});
      expect(ahmed.matchingPrice!.unit, PriceUnit.perSession);
      expect(ahmed.matchingPrice!.lowest, Money.pounds(250));
      expect(ahmed.matchingPrice!.varies, isFalse, reason: 'EGP 250 / session');
      expect(
        {for (final o in ahmed.matchingOfferings) o.mode},
        {TeachingMode.inPerson, TeachingMode.online},
        reason: 'In-person & Online',
      );
      expect(
        {for (final o in ahmed.offerings) o.branch?.area.name},
        containsAll(['Shoubra', 'Ain Shams']),
        reason: 'Shoubra, Cairo · +1 more',
      );

      final mariam = _named(results, 'Mariam Adel');
      expect(mariam.matchingPrice!.lowest, Money.pounds(200));
      expect(mariam.matchingPrice!.varies, isTrue, reason: 'From EGP 200');

      final omar = _named(results, 'Omar Nabil');
      expect(_matchingIds(omar), {DemoIds.omarShoubra, DemoIds.omarOnline});
      expect(omar.matchingPrice!.lowest, Money.pounds(200));
      expect(omar.matchingPrice!.varies, isFalse);
    });

    test('S05 sample: Physics + Math, Online finds Omar and Ahmed', () async {
      final results = await _teachers(
        repository,
        filters: _scope(subjects: {DemoIds.physics, DemoIds.math}),
        modes: {TeachingMode.online},
      );
      expect(_names(results), ['Omar Nabil', 'Ahmed Hossam']);
      expect(_matchingIds(results[0]), {DemoIds.omarOnline});
      expect(results[0].matchingPrice!.lowest, Money.pounds(200));
      expect(_matchingIds(results[1]), {DemoIds.ahmedOnline});
      expect(results[1].matchingPrice!.unit, PriceUnit.perMonth);
      expect(results[1].matchingPrice!.lowest, Money.pounds(900));
    });

    group('filters', () {
      test('by subject', () async {
        expect(
          _names(
            await _teachers(
              repository,
              filters: _scope(subjects: {DemoIds.physics}),
            ),
          ),
          ['Omar Nabil'],
        );
        expect(
          await _teachers(
            repository,
            filters: _scope(subjects: {DemoIds.chemistry}),
          ),
          isEmpty,
        );
      });

      test('Arabic and Biology match nothing: no invented results', () async {
        for (final subject in [DemoIds.arabic, DemoIds.biology]) {
          for (final area in [DemoIds.shoubra, DemoIds.ainShams, null]) {
            final filters = _scope(
              subjects: {subject},
              area: area,
              grade: null,
            );
            expect(
              await _teachers(repository, filters: filters),
              isEmpty,
              reason: '$subject teachers in $area',
            );
            expect(
              await _centers(repository, filters: filters),
              isEmpty,
              reason: '$subject centers in $area',
            );
          }
        }
      });

      test('by grade', () async {
        final results = await _teachers(
          repository,
          filters: _scope(grade: DemoIds.secondary1),
        );
        expect(_names(results), ['Mariam Adel']);
        expect(_matchingIds(results.single), {DemoIds.mariamShoubraRegular});
      });

      test('by area: online offerings count in every area (R-4)', () async {
        final inAinShams = await _teachers(
          repository,
          filters: _scope(area: DemoIds.ainShams),
        );
        expect(_names(inAinShams), ['Omar Nabil', 'Ahmed Hossam']);
        expect(_matchingIds(inAinShams[0]), {DemoIds.omarOnline});
        expect(_matchingIds(inAinShams[1]), {
          DemoIds.ahmedAinShams,
          DemoIds.ahmedOnline,
        });

        final inPersonOnly = await _teachers(
          repository,
          filters: _scope(area: DemoIds.ainShams),
          modes: {TeachingMode.inPerson},
        );
        expect(_names(inPersonOnly), ['Ahmed Hossam']);

        expect(
          await _teachers(
            repository,
            filters: _scope(area: DemoIds.shoubraElKheima),
            modes: {TeachingMode.inPerson},
          ),
          isEmpty,
          reason: 'no branch in Shoubra El Kheima',
        );
      });

      test('by day', () async {
        final saturday = await _teachers(
          repository,
          filters: _scope(area: null, days: {Weekday.saturday}),
        );
        expect(_names(saturday), ['Ahmed Hossam']);
        expect(_matchingIds(saturday.single), {
          DemoIds.ahmedAinShams,
          DemoIds.ahmedOnline,
        });
      });

      test('all groups must match on the same offering (S05 §4.10)', () async {
        // Mariam's Secondary 1 class is on Monday; Wednesday is the
        // Secondary 3 revision group.
        expect(
          await _teachers(
            repository,
            filters: _scope(
              grade: DemoIds.secondary1,
              days: {Weekday.wednesday},
            ),
          ),
          isEmpty,
        );
        expect(
          _names(
            await _teachers(
              repository,
              filters: _scope(
                grade: DemoIds.secondary1,
                days: {Weekday.monday},
              ),
            ),
          ),
          ['Mariam Adel'],
        );
        expect(
          await _teachers(
            repository,
            filters: _scope(
              area: null,
              subjects: {DemoIds.physics},
              days: {Weekday.saturday},
            ),
          ),
          isEmpty,
        );
      });

      test('max price uses per-session prices only (R-1)', () async {
        final upTo200 = await _teachers(
          repository,
          maxPrice: Money.pounds(200),
        );
        expect(_names(upTo200), ['Omar Nabil', 'Mariam Adel']);
        expect(_matchingIds(_named(upTo200, 'Mariam Adel')), {
          DemoIds.mariamShoubraRegular,
        });

        final upTo250 = await _teachers(
          repository,
          maxPrice: Money.pounds(250),
        );
        final ahmed = _named(upTo250, 'Ahmed Hossam');
        expect(
          _matchingIds(ahmed),
          {DemoIds.ahmedShoubra},
          reason: 'the monthly online class is hidden while a max price is set',
        );
        expect(ahmed.matchingPrice!.unit, PriceUnit.perSession);
      });
    });

    group('search (R-3)', () {
      test('matches teacher names, ignoring case and extra spaces', () async {
        expect(
          _names(
            await _teachers(
              repository,
              filters: _scope(query: '  OMAR   nabil '),
            ),
          ),
          ['Omar Nabil'],
        );
      });

      test('matches subjects of the offerings', () async {
        expect(
          _names(await _teachers(repository, filters: _scope(query: 'phys'))),
          ['Omar Nabil'],
        );
      });

      test('matches center names', () async {
        final results = await _teachers(
          repository,
          filters: _scope(query: 'horizon'),
        );
        expect(_names(results), ['Omar Nabil', 'Mariam Adel', 'Ahmed Hossam']);
        expect(
          _matchingIds(_named(results, 'Omar Nabil')),
          {DemoIds.omarShoubra},
          reason: 'his online class is not at Horizon',
        );
      });

      test('matches branch areas, combined with the area filter', () async {
        final everywhere = await _teachers(
          repository,
          filters: _scope(query: 'ain', area: null),
        );
        expect(_names(everywhere), ['Ahmed Hossam']);
        expect(_matchingIds(everywhere.single), {DemoIds.ahmedAinShams});

        expect(
          await _teachers(repository, filters: _scope(query: 'ain')),
          isEmpty,
          reason: 'search AND area: the Ain Shams class is outside Shoubra',
        );
      });
    });
  });

  group('Home (S04)', () {
    test(
      'teachers at a branch in the area, most recently verified first',
      () async {
        final page = unwrap(
          await repository.searchTeachers(
            TeacherSearch(
              filters: _scope(),
              modes: {TeachingMode.inPerson},
              sort: TeacherSort.recentlyVerified,
              page: PageRequest(limit: 2),
            ),
          ),
        );
        expect(_names(page.items), ['Omar Nabil', 'Mariam Adel']);
        expect(page.hasMore, isTrue);

        final omar = page.items[0];
        expect(_matchingIds(omar), {DemoIds.omarShoubra});
        expect(omar.matchingPrice!.lowest, Money.pounds(200));
        expect(
          omar.matchingPrice!.varies,
          isFalse,
          reason: 'EGP 200 / session',
        );

        final mariam = page.items[1];
        expect(mariam.matchingPrice!.lowest, Money.pounds(200));
        expect(mariam.matchingPrice!.varies, isTrue, reason: 'From EGP 200');
      },
    );

    test('the center in the area, with its branch count', () async {
      final centers = await _centers(repository);
      expect(centers.single.center.name, 'Horizon Learning Center');
      expect(
        centers.single.matchingBranches.single.branch.name,
        'Shoubra branch',
      );
      expect(centers.single.branches, hasLength(2), reason: '2 branches');
    });
  });

  group('sorting', () {
    test('recently verified: newest first', () async {
      final results = await _teachers(
        repository,
        sort: TeacherSort.recentlyVerified,
      );
      expect(_names(results), ['Omar Nabil', 'Mariam Adel', 'Ahmed Hossam']);
      expect(results.map((t) => t.lastVerifiedOn.toString()), [
        '2026-11-10',
        '2026-11-08',
        '2026-11-05',
      ]);
    });

    test('name A–Z', () async {
      expect(_names(await _teachers(repository, sort: TeacherSort.nameAToZ)), [
        'Ahmed Hossam',
        'Mariam Adel',
        'Omar Nabil',
      ]);
    });

    test('price low to high and high to low (ties by name)', () async {
      expect(
        _names(await _teachers(repository, sort: TeacherSort.priceLowToHigh)),
        ['Mariam Adel', 'Omar Nabil', 'Ahmed Hossam'],
      );
      expect(
        _names(await _teachers(repository, sort: TeacherSort.priceHighToLow)),
        ['Ahmed Hossam', 'Mariam Adel', 'Omar Nabil'],
      );
    });

    test('per-session prices sort before monthly ones', () async {
      for (final sort in [
        TeacherSort.priceLowToHigh,
        TeacherSort.priceHighToLow,
      ]) {
        final results = await _teachers(
          repository,
          filters: _scope(subjects: {DemoIds.physics, DemoIds.math}),
          modes: {TeachingMode.online},
          sort: sort,
        );
        expect(_names(results), [
          'Omar Nabil',
          'Ahmed Hossam',
        ], reason: '$sort');
      }
    });

    test('most relevant: names starting with the search first', () async {
      final results = await _teachers(repository, filters: _scope(query: 'ma'));
      // Mariam starts with "ma"; Omar ("Omar") and Ahmed ("Math") contain it
      // and follow by verification date.
      expect(_names(results), ['Mariam Adel', 'Omar Nabil', 'Ahmed Hossam']);
    });
  });

  test('paging (20 per page by default, E-6)', () async {
    expect(PageRequest().limit, 20);
    final first = unwrap(
      await repository.searchTeachers(
        TeacherSearch(filters: _scope(), page: PageRequest(limit: 2)),
      ),
    );
    final second = unwrap(
      await repository.searchTeachers(
        TeacherSearch(
          filters: _scope(),
          page: PageRequest(offset: 2, limit: 2),
        ),
      ),
    );
    expect(first.items, hasLength(2));
    expect(first.hasMore, isTrue);
    expect(_names(second.items), ['Ahmed Hossam']);
    expect(second.hasMore, isFalse);
    expect(second.totalCount, 3);
  });

  group('Explore: centers (S05, R-2)', () {
    test('default scope: the Shoubra branch with its subjects', () async {
      final center = (await _centers(repository)).single;
      expect(center.matchingBranches.map((b) => b.branch.name), [
        'Shoubra branch',
      ]);
      expect(center.matchingSubjects.map((s) => s.name), [
        'Physics',
        'Math',
        'English',
      ]);
      expect(center.lastVerifiedOn.toString(), '2026-11-09');
    });

    test('filters are evaluated on the branches in the area', () async {
      final inAinShams = (await _centers(
        repository,
        filters: _scope(area: DemoIds.ainShams),
      )).single;
      expect(
        inAinShams.matchingBranches.single.branch.name,
        'Ain Shams branch',
      );
      expect(inAinShams.matchingSubjects.map((s) => s.name), ['Math']);

      expect(
        await _centers(
          repository,
          filters: _scope(area: DemoIds.ainShams, subjects: {DemoIds.physics}),
        ),
        isEmpty,
        reason: 'Physics is taught only at the Shoubra branch',
      );
      expect(
        await _centers(
          repository,
          filters: _scope(area: DemoIds.shoubraElKheima),
        ),
        isEmpty,
      );
    });

    test('subject and day must match the same class', () async {
      final mathSaturday = (await _centers(
        repository,
        filters: _scope(
          area: null,
          subjects: {DemoIds.math},
          days: {Weekday.saturday},
        ),
      )).single;
      expect(
        mathSaturday.matchingBranches.single.branch.name,
        'Ain Shams branch',
      );
      expect(
        await _centers(
          repository,
          filters: _scope(
            area: null,
            subjects: {DemoIds.physics},
            days: {Weekday.saturday},
          ),
        ),
        isEmpty,
      );
    });

    test('search matches center names, branch areas and subjects', () async {
      Future<List<String>> branchesFor(String query) async => [
        for (final center in await _centers(
          repository,
          filters: _scope(query: query, area: null, grade: null),
        ))
          for (final branch in center.matchingBranches) branch.branch.name,
      ];
      expect(await branchesFor('horizon'), [
        'Shoubra branch',
        'Ain Shams branch',
      ]);
      expect(await branchesFor('AIN shams'), ['Ain Shams branch']);
      expect(await branchesFor('english'), ['Shoubra branch']);
      expect(await branchesFor('chemistry'), isEmpty);
    });
  });

  group('Teacher profile (S07)', () {
    test('Omar: Shoubra branch, then Online', () async {
      final profile = unwrap(await repository.teacherProfile(DemoIds.omar));
      expect(profile.mainSubject.name, 'Physics');
      expect(profile.grades.map((g) => g.name), ['Secondary 2', 'Secondary 3']);
      expect(profile.teacher.about, startsWith('A physics teacher'));

      final [shoubra, online] = profile.locations;
      expect(shoubra.branch!.center.name, 'Horizon Learning Center');
      expect(shoubra.branch!.branch.name, 'Shoubra branch');
      expect(shoubra.branch!.branch.address, 'Demo address · Shoubra, Cairo');
      expect(shoubra.mode, TeachingMode.inPerson);
      expect(shoubra.offerings.single.currentSlots.map(_slot), [
        'sunday 18:00-20:00',
        'tuesday 17:00-19:00',
      ]);
      expect(shoubra.offerings.single.price!.amount, Money.pounds(200));
      expect(shoubra.verifiedOn.toString(), '2026-11-10');

      expect(online.branch, isNull);
      expect(online.mode, TeachingMode.online);
      expect(online.offerings.single.currentSlots.map(_slot), [
        'thursday 19:00-21:00',
      ]);
    });

    test(
      'Mariam: two groups at one branch, each with its own price (T-5)',
      () async {
        final profile = unwrap(await repository.teacherProfile(DemoIds.mariam));
        expect(profile.grades.map((g) => g.name), [
          'Secondary 1',
          'Secondary 2',
          'Secondary 3',
        ]);
        final location = profile.locations.single;
        expect(
          location.offerings.map(
            (o) =>
                '${o.offering.groupLabel} ${o.price!.amount} '
                '${o.currentSlots.map(_slot).join()}',
          ),
          [
            'Regular group EGP 200 monday 17:00-19:00',
            'Revision group EGP 250 wednesday 18:00-20:00',
          ],
        );
      },
    );

    test('Ahmed: Shoubra, Ain Shams, then Online priced per month', () async {
      final profile = unwrap(await repository.teacherProfile(DemoIds.ahmed));
      expect(profile.locations.map((l) => l.branch?.branch.name ?? 'Online'), [
        'Shoubra branch',
        'Ain Shams branch',
        'Online',
      ]);
      final ainShams = profile.locations[1].offerings.single;
      expect(ainShams.currentSlots.map(_slot), ['saturday 14:00-16:00']);
      expect(ainShams.price!.amount, Money.pounds(250));
      final online = profile.locations[2].offerings.single;
      expect(online.price!.unit, PriceUnit.perMonth);
      expect(online.price!.amount, Money.pounds(900));
      expect(online.currentSlots.map(_slot), ['saturday 20:00-21:30']);
    });

    test('unknown teacher → not found', () async {
      expect(
        failureOf(await repository.teacherProfile(const TeacherId('nobody'))),
        const NotFoundFailure(),
      );
    });
  });

  group('Center profile (S08)', () {
    test('branch switch example (S08 §5)', () async {
      final profile = unwrap(await repository.centerProfile(DemoIds.horizon));
      expect(profile.center.description, startsWith('Subject specialists'));
      expect(profile.hasBranch(DemoIds.horizonAinShams), isTrue);

      final [shoubra, ainShams] = profile.branches;

      expect(
        '${shoubra.info.area.name}, ${shoubra.info.area.governorate}',
        'Shoubra, Cairo',
      );
      expect(shoubra.info.branch.address, 'Demo address · Shoubra, Cairo');
      expect(
        shoubra.teachers.map(
          (t) =>
              '${t.teacher.name} ${t.price!.lowest}'
              '${t.price!.varies ? ' (from)' : ''}',
        ),
        [
          'Omar Nabil EGP 200',
          'Mariam Adel EGP 200 (from)',
          'Ahmed Hossam EGP 250',
        ],
      );
      expect(
        shoubra.schedule.map(
          (e) =>
              '${_slot(e.slot)} ${e.offering.subject.name} · '
              '${e.teacher.name}'
              '${e.offering.offering.groupLabel == null ? '' : ' · ${e.offering.offering.groupLabel}'}',
        ),
        [
          'sunday 18:00-20:00 Physics · Omar Nabil',
          'monday 17:00-19:00 English · Mariam Adel · Regular group',
          'tuesday 16:00-18:00 Math · Ahmed Hossam',
          'tuesday 17:00-19:00 Physics · Omar Nabil',
          'wednesday 18:00-20:00 English · Mariam Adel · Revision group',
        ],
      );
      expect(
        shoubra.info.branch.verification!.verifiedOn.toString(),
        '2026-11-09',
      );

      expect(ainShams.info.area.name, 'Ain Shams');
      expect(ainShams.info.branch.address, 'Demo address · Ain Shams, Cairo');
      expect(ainShams.teachers.map((t) => t.teacher.name), ['Ahmed Hossam']);
      expect(ainShams.teachers.single.price!.lowest, Money.pounds(250));
      expect(ainShams.schedule.map((e) => _slot(e.slot)), [
        'saturday 14:00-16:00',
      ]);
      expect(
        ainShams.info.branch.verification!.verifiedOn.toString(),
        '2026-11-05',
      );
    });

    test('unknown center → not found', () async {
      expect(
        failureOf(await repository.centerProfile(const CenterId('nowhere'))),
        const NotFoundFailure(),
      );
    });
  });

  group('the same data on every screen', () {
    test('every offering shows the same price, schedule and place on Explore, '
        'the teacher profile and the center profile', () async {
      final everywhere = await _teachers(
        repository,
        filters: _scope(area: null, grade: null),
      );
      final center = unwrap(await repository.centerProfile(DemoIds.horizon));

      var checked = 0;
      for (final summary in everywhere) {
        final profile = unwrap(
          await repository.teacherProfile(summary.teacher.id),
        );
        final fromProfile = [
          for (final location in profile.locations) ...location.offerings,
        ];
        expect(
          {for (final o in fromProfile) o.id},
          {for (final o in summary.offerings) o.id},
        );

        for (final offering in fromProfile) {
          final inSearch = summary.offerings.singleWhere(
            (o) => o.id == offering.id,
          );
          expect(inSearch.offering, offering.offering);
          expect(inSearch.price, offering.price);
          expect(inSearch.currentSlots, offering.currentSlots);
          expect(inSearch.branch?.branch, offering.branch?.branch);

          final branch = offering.branch;
          if (branch == null) continue;
          final atBranch = center.branches
              .singleWhere((b) => b.info.branch.id == branch.branch.id)
              .teachers
              .singleWhere((t) => t.teacher.id == summary.teacher.id)
              .offerings
              .singleWhere((o) => o.id == offering.id);
          expect(atBranch.price, offering.price);
          expect(atBranch.currentSlots, offering.currentSlots);
          expect(atBranch.branch!.branch, branch.branch);
          checked++;
        }
      }
      expect(checked, 5, reason: 'all 5 branch offerings compared');
    });

    test('a teacher is ordered the same way on Home, Explore and the center '
        'profile', () async {
      final explore = await _teachers(
        repository,
        sort: TeacherSort.recentlyVerified,
      );
      final center = unwrap(await repository.centerProfile(DemoIds.horizon));
      expect(
        center.branches.first.teachers.map((t) => t.teacher.name),
        _names(explore),
      );
      for (final row in center.branches.first.teachers) {
        expect(
          row.lastVerifiedOn,
          _named(explore, row.teacher.name).lastVerifiedOn,
        );
      }
    });

    test('Home card price equals the center profile row price', () async {
      final home = await _teachers(repository, modes: {TeachingMode.inPerson});
      final center = unwrap(await repository.centerProfile(DemoIds.horizon));
      for (final row in center.branches.first.teachers) {
        expect(row.price, _named(home, row.teacher.name).matchingPrice);
      }
    });
  });
}
