import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/demo/prototype_demo_data.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/snapshot_listings_repository.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';

import '../../../tool/catalog/catalog_encoder.dart';

// The catalog as the REAL database returns it (a PostgreSQL 17 loaded with the
// migrations and the development seed, read as the anonymous visitor; see
// supabase/local-postgres) must decode into the app's models and behave exactly
// like the demo data it was generated from.

CatalogRows _rowsFromJson(Map<String, dynamic> json) {
  List<CatalogRow> table(String name) => [
    for (final row in json[name] as List) (row as Map).cast<String, Object?>(),
  ];
  return CatalogRows(
    subjects: table('subjects'),
    areas: table('areas'),
    grades: table('grades'),
    centers: table('centers'),
    branches: table('branches'),
    teachers: table('teachers'),
    offerings: table('offerings'),
    contactChannels: table('contact_channels'),
  );
}

Map<String, dynamic> _fixture() =>
    jsonDecode(File('test/fixtures/catalog/anon_view.json').readAsStringSync())
        as Map<String, dynamic>;

final _clock = FixedClock(DateTime.utc(2026, 11, 17, 12));

SnapshotListingsRepository _fromDatabase() => SnapshotListingsRepository(
  clock: _clock,
  snapshot: snapshotFromRows(_rowsFromJson(_fixture())),
);

DemoListingsRepository _demo() =>
    DemoListingsRepository(clock: _clock, data: prototypeDemoData());

T _ok<T>(Result<T> r) => (r as Ok<T>).value;

/// Sorts every list of rows by its JSON text, so the order of unordered lists
/// (slots, grades) never matters in a comparison.
Object? _normal(Object? value) {
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final k in keys) k: _normal(value[k])};
  }
  if (value is List) {
    final items = value.map(_normal).toList()
      ..sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
    return items;
  }
  return value;
}

List<String> _teacherIds(ListingPage<TeacherSummary> page) => [
  for (final t in page.items) t.teacher.id.value,
];

void main() {
  group('rows from the real database', () {
    test('decode into a consistent catalog', () {
      final snapshot = snapshotFromRows(_rowsFromJson(_fixture()));
      expect(snapshot.subjects, hasLength(6));
      expect(snapshot.centers, hasLength(3));
      expect(snapshot.branches, hasLength(5));
      expect(snapshot.teachers, hasLength(7));
      expect(snapshot.offerings, hasLength(13));
      // The development seed is entirely synthetic.
      expect(snapshot.centers.every((c) => c.isDemo), isTrue);
      expect(snapshot.teachers.every((t) => t.isDemo), isTrue);
      expect(snapshot.branches.every((b) => b.isDemo), isTrue);
      // ... so no demo listing carries a contact number.
      expect(snapshot.teachers.every((t) => t.contactChannels.isEmpty), isTrue);
    });

    test('are exactly what the app\'s own demo data encodes to', () {
      // This ties the SQL (migration + generated seed) to the models: if a
      // column, a unit or a time format changed, the two would differ.
      final fromDatabase = _fixture();
      final fromApp = rowsFromSnapshot(prototypeDemoData().toSnapshot());
      final expected = {
        'subjects': fromApp.subjects,
        'areas': fromApp.areas,
        'grades': fromApp.grades,
        'centers': fromApp.centers,
        'branches': fromApp.branches,
        'teachers': fromApp.teachers,
        'offerings': fromApp.offerings,
        'contact_channels': fromApp.contactChannels,
      };
      for (final table in expected.keys) {
        expect(
          _normal(fromDatabase[table]),
          _normal(expected[table]),
          reason: 'table $table differs between the database and the demo data',
        );
      }
    });

    test(
      'a teacher can work at two centers (Sara: Nile Academy and Delta)',
      () async {
        final profile = _ok(
          await _fromDatabase().teacherProfile(
            const TeacherId('demo-teacher-sara-mostafa'),
          ),
        );
        final centers = {
          for (final location in profile.locations)
            if (location.branch != null) location.branch!.center.id.value,
        };
        expect(centers, {'demo-center-nile', 'demo-center-delta'});
        // Online lessons come too.
        expect(
          profile.locations.any((l) => l.location is OnlineLocation),
          isTrue,
        );
      },
    );
  });

  group('the database-backed catalog behaves like the demo', () {
    final searches = <String, TeacherSearch>{
      'everyone, most relevant': TeacherSearch(),
      'name A to Z': TeacherSearch(sort: TeacherSort.nameAToZ),
      'price low to high': TeacherSearch(sort: TeacherSort.priceLowToHigh),
      'recently verified': TeacherSearch(sort: TeacherSort.recentlyVerified),
      'physics': TeacherSearch(
        filters: ListingFilters(subjectIds: {const SubjectId('physics')}),
      ),
      'chemistry, Secondary 3, Shoubra': TeacherSearch(
        filters: ListingFilters(
          subjectIds: {const SubjectId('chemistry')},
          gradeId: const GradeId('secondary-3'),
          areaId: const AreaId('shoubra'),
        ),
      ),
      'in person on Saturday': TeacherSearch(
        filters: ListingFilters(days: {Weekday.saturday}),
        modes: {TeachingMode.inPerson},
      ),
      'online only': TeacherSearch(modes: {TeachingMode.online}),
      'text "sa"': TeacherSearch(filters: ListingFilters(query: 'sa')),
      'nothing matches': TeacherSearch(
        filters: ListingFilters(query: 'zzzz-no-one'),
      ),
    };

    for (final MapEntry(key: name, value: search) in searches.entries) {
      test('teachers: $name', () async {
        final a = _ok(await _fromDatabase().searchTeachers(search));
        final b = _ok(await _demo().searchTeachers(search));
        expect(_teacherIds(a), _teacherIds(b));
        expect(a.totalCount, b.totalCount);
        for (var i = 0; i < a.items.length; i++) {
          final x = a.items.elementAt(i);
          final y = b.items.elementAt(i);
          // Offerings tied on every sort key come in input order (the database
          // orders them by id, the demo by declaration): compare as sets.
          expect(
            {for (final o in x.matchingOfferings) o.id.value},
            {for (final o in y.matchingOfferings) o.id.value},
          );
        }
      });
    }

    test('centers: all, by area, by subject', () async {
      for (final search in [
        CenterSearch(),
        CenterSearch(
          filters: ListingFilters(areaId: const AreaId('ain-shams')),
        ),
        CenterSearch(
          filters: ListingFilters(subjectIds: {const SubjectId('biology')}),
        ),
        CenterSearch(filters: ListingFilters(query: 'nile')),
      ]) {
        final a = _ok(await _fromDatabase().searchCenters(search));
        final b = _ok(await _demo().searchCenters(search));
        expect(
          [for (final c in a.items) c.center.id.value],
          [for (final c in b.items) c.center.id.value],
        );
        expect(
          [
            for (final c in a.items)
              [for (final x in c.matchingBranches) x.branch.id.value],
          ],
          [
            for (final c in b.items)
              [for (final x in c.matchingBranches) x.branch.id.value],
          ],
        );
      }
    });

    test('every teacher profile and every center profile', () async {
      final database = _fromDatabase();
      final demo = _demo();
      final data = prototypeDemoData();
      for (final teacher in data.teachers) {
        final a = _ok(await database.teacherProfile(teacher.id));
        final b = _ok(await demo.teacherProfile(teacher.id));
        expect(
          [
            for (final l in a.locations)
              [
                l.branch?.branch.id.value,
                for (final o in l.offerings) o.id.value,
              ],
          ],
          [
            for (final l in b.locations)
              [
                l.branch?.branch.id.value,
                for (final o in l.offerings) o.id.value,
              ],
          ],
          reason: 'profile of ${teacher.name}',
        );
      }
      for (final center in data.centers) {
        final a = _ok(await database.centerProfile(center.id));
        final b = _ok(await demo.centerProfile(center.id));
        expect(
          [
            for (final br in a.branches)
              [
                br.info.branch.id.value,
                for (final t in br.teachers) t.teacher.id.value,
              ],
          ],
          [
            for (final br in b.branches)
              [
                br.info.branch.id.value,
                for (final t in br.teachers) t.teacher.id.value,
              ],
          ],
          reason: 'profile of ${center.name}',
        );
      }
    });

    test('an unknown teacher or center is not found', () async {
      expect(
        await _fromDatabase().teacherProfile(const TeacherId('nobody')),
        isA<Err<TeacherProfile>>(),
      );
      expect(
        await _fromDatabase().centerProfile(const CenterId('nowhere')),
        isA<Err<CenterProfile>>(),
      );
    });
  });

  group('rows that are not what the app understands', () {
    CatalogRows rows(
      void Function(Map<String, List<Map<String, Object?>>>) edit,
    ) {
      final json = _fixture();
      final copy = {
        for (final e in json.entries)
          e.key: [
            for (final r in e.value as List)
              jsonDecode(jsonEncode(r)) as Map<String, Object?>,
          ],
      };
      edit(copy);
      return CatalogRows(
        subjects: copy['subjects']!,
        areas: copy['areas']!,
        grades: copy['grades']!,
        centers: copy['centers']!,
        branches: copy['branches']!,
        teachers: copy['teachers']!,
        offerings: copy['offerings']!,
        contactChannels: copy['contact_channels']!,
      );
    }

    void expectRejected(
      void Function(Map<String, List<Map<String, Object?>>>) edit,
      String why,
    ) {
      expect(
        () => snapshotFromRows(rows(edit)),
        throwsA(isA<FormatException>()),
        reason: why,
      );
    }

    test('an unknown weekday', () {
      expectRejected((t) {
        ((t['offerings']!.first['schedule_slots']! as List).first
                as Map)['day'] =
            'someday';
      }, 'unknown day');
    });

    test('a time that does not parse', () {
      expectRejected((t) {
        ((t['offerings']!.first['schedule_slots']! as List).first
                as Map)['start_time'] =
            '6pm';
      }, 'bad time');
    });

    test(
      'an unknown price unit, and a price without its verification date',
      () {
        expectRejected(
          (t) => t['offerings']!.first['price_unit'] = 'per_year',
          'unit',
        );
        expectRejected(
          (t) => t['offerings']!.first['price_verified_on'] = null,
          'price date',
        );
      },
    );

    test('a column of the wrong type or a missing column', () {
      expectRejected(
        (t) => t['teachers']!.first['name'] = 42,
        'name as number',
      );
      expectRejected(
        (t) => t['centers']!.first.remove('is_demo'),
        'missing flag',
      );
    });

    test('a reference to a record that was not returned', () {
      expectRejected(
        (t) => t['offerings']!.first['teacher_id'] = 'not-a-teacher',
        'orphan offering',
      );
      expectRejected(
        (t) => t['branches']!.first['center_id'] = 'not-a-center',
        'orphan branch',
      );
    });

    test('a contact with two owners, or on a demo listing', () {
      expectRejected((t) {
        t['contact_channels']!.add({
          'teacher_id': 'demo-teacher-omar-nabil',
          'center_id': 'demo-center-horizon',
          'branch_id': null,
          'kind': 'call',
          'phone_number': '+201000000001',
          'verified_on': '2026-11-01',
        });
      }, 'two owners');
      expectRejected((t) {
        t['contact_channels']!.add({
          'teacher_id': 'demo-teacher-omar-nabil',
          'center_id': null,
          'branch_id': null,
          'kind': 'call',
          'phone_number': '+201000000001',
          'verified_on': '2026-11-01',
        });
      }, 'a demo teacher with a phone number');
    });

    test('unpublished records are decoded but never listed', () async {
      final repo = SnapshotListingsRepository(
        clock: _clock,
        snapshot: snapshotFromRows(
          rows((t) {
            t['teachers']!.first['status'] = 'draft';
          }),
        ),
      );
      final draftId =
          (_fixture()['teachers'] as List)
                  .cast<Map<String, dynamic>>()
                  .first['id']
              as String;
      final all = _ok(await repo.searchTeachers(TeacherSearch()));
      expect(_teacherIds(all), isNot(contains(draftId)));
      expect(
        await repo.teacherProfile(TeacherId(draftId)),
        isA<Err<TeacherProfile>>(),
      );
    });
  });

  group('CatalogImageUrls', () {
    const urls = CatalogImageUrls('https://abc.supabase.co');

    test('builds the public storage address of a photograph', () {
      expect(
        urls.teacherPhoto('t-1/portrait.jpg'),
        'https://abc.supabase.co/storage/v1/object/public/teacher-photos/t-1/portrait.jpg',
      );
      expect(
        urls.centerCover('c-1/cover image.png'),
        'https://abc.supabase.co/storage/v1/object/public/center-photos/c-1/cover%20image.png',
      );
    });

    test('has no address without a photograph or without storage', () {
      expect(urls.teacherPhoto(null), isNull);
      expect(urls.teacherPhoto(''), isNull);
      expect(const CatalogImageUrls.none().teacherPhoto('t/p.jpg'), isNull);
    });

    test('photo paths in rows become addresses on the models', () {
      final rows = _rowsFromJson(_fixture());
      rows.teachers.first['photo_path'] = 'demo-t/p.jpg';
      rows.centers.first['cover_path'] = 'demo-c/c.jpg';
      final snapshot = snapshotFromRows(rows, images: urls);
      expect(
        snapshot.teachers.first.photoUrl,
        contains('/teacher-photos/demo-t/p.jpg'),
      );
      expect(
        snapshot.centers.first.coverUrl,
        contains('/center-photos/demo-c/c.jpg'),
      );
    });
  });

  test('the committed seed is what the generator writes today', () {
    final committed = File(
      'supabase/seed/dev_demo_catalog.sql',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    expect(committed, devSeedSql(prototypeDemoData().toSnapshot()));
  });

  test('every seeded catalog row is flagged is_demo = true', () {
    final seed = File(
      'supabase/seed/dev_demo_catalog.sql',
    ).readAsStringSync().replaceAll('\r\n', '\n');
    // The last column of every row of these tables is `true`.
    for (final table in ['centers', 'branches', 'teachers', 'offerings']) {
      final statement = RegExp(
        'insert into public\\.$table \\(.*?\\) values\\n(.*?);\\n',
        dotAll: true,
      ).firstMatch(seed);
      expect(statement, isNotNull, reason: 'no insert for $table');
      final rows = statement!.group(1)!.split('\n');
      expect(rows, isNotEmpty);
      for (final row in rows) {
        expect(row, matches(RegExp(r'true\),?$')), reason: '$table row: $row');
      }
    }
    // The seed only ever deletes its own demo rows.
    expect(seed, contains('delete from public.teachers where is_demo;'));
    expect(seed, contains('delete from public.centers where is_demo;'));
    expect(
      RegExp(
        r'delete from public\.(?!teachers where is_demo;|centers where is_demo;)',
      ).hasMatch(seed),
      isFalse,
    );
  });
}
