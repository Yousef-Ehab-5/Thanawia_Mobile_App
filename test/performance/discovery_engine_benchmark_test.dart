@Tags(['benchmark'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/snapshot_listings_repository.dart';
import 'package:thanawia/data/listings/study_fit.dart';
import 'package:thanawia/data/models/ids.dart';

// Phase 7F: the student app's discovery engine (search, filters, sort and the
// profile pages run on the device over the downloaded catalog) at the scale of
// the database workload: 60 centers, 180 branches, 400 teachers, 2 400
// classes. Run on request:
//
//   flutter test --tags benchmark test/performance
//
// Prints the median of 9 runs of each operation (JIT, debug test VM: a phone
// running the release build is faster). Fails only if an operation takes
// more than a generous budget, to catch a regression of a different order.

const _subjects = [
  'arabic',
  'english',
  'math',
  'physics',
  'chemistry',
  'biology',
];

CatalogRows _rows() => CatalogRows(
  subjects: [
    for (final (i, s) in _subjects.indexed)
      {'id': s, 'name': s.toUpperCase(), 'curriculum_order': i},
  ],
  areas: [
    {
      'id': 'shoubra',
      'name': 'Shoubra',
      'governorate': 'Cairo',
      'sort_order': 1,
    },
    {
      'id': 'ain-shams',
      'name': 'Ain Shams',
      'governorate': 'Cairo',
      'sort_order': 2,
    },
  ],
  grades: [
    {'id': 'secondary-2', 'name': 'Secondary 2', 'level': 2},
    {'id': 'secondary-3', 'name': 'Secondary 3', 'level': 3},
  ],
  centers: [
    for (var c = 1; c <= 60; c++)
      {
        'id': 'pc-$c',
        'name': 'Center $c',
        'status': 'published',
        'is_demo': true,
      },
  ],
  branches: [
    for (var c = 1; c <= 60; c++)
      for (var b = 1; b <= 3; b++)
        {
          'id': 'pb-$c-$b',
          'center_id': 'pc-$c',
          'name': 'Branch $b',
          'area_id': (c + b).isEven ? 'shoubra' : 'ain-shams',
          'sort_order': b,
          'verified_on': '2026-11-20',
          'status': 'published',
          'is_demo': true,
        },
  ],
  teachers: [
    for (var t = 1; t <= 400; t++)
      {
        'id': 'pt-$t',
        'name': 'Teacher Number $t',
        'main_subject_id': _subjects[t % _subjects.length],
        'status': 'published',
        'is_demo': true,
      },
  ],
  offerings: [
    for (var n = 1; n <= 2400; n++)
      {
        'id': 'po-$n',
        'teacher_id': 'pt-${1 + n % 400}',
        'branch_id': 'pb-${1 + n % 60}-${1 + n % 3}',
        'subject_id': _subjects[(1 + n % 400) % _subjects.length],
        'price_piasters': 15000 + (n % 10) * 1000,
        'price_unit': 'per_session',
        'price_verified_on': '2026-11-20',
        'verified_on': '2026-11-20',
        'center_handles_inquiries': false,
        'status': 'published',
        'is_demo': true,
        'system_id': 'thanaweya-amma',
        'track_scope': 'all',
        'track_ids': const <String>[],
        'academic_year_id': '2026-2027',
        'offering_grades': [
          {'grade_id': 'secondary-3'},
          if (n.isEven) {'grade_id': 'secondary-2'},
        ],
        'schedule_slots': [
          {'day': 'sunday', 'start_time': '16:00:00', 'end_time': '17:30:00'},
          {
            'day': 'wednesday',
            'start_time': '16:00:00',
            'end_time': '17:30:00',
          },
        ],
      },
  ],
);

Future<double> _median(Future<void> Function() run) async {
  final times = <double>[];
  for (var i = 0; i < 9; i++) {
    final w = Stopwatch()..start();
    await run();
    times.add(w.elapsedMicroseconds / 1000);
  }
  times.sort();
  return times[times.length ~/ 2];
}

void main() {
  test('discovery at 2 400 classes', () async {
    final results = <String, double>{};
    late SnapshotListingsRepository engine;
    final rows = _rows();
    results['map rows to the catalog snapshot'] = await _median(() async {
      engine = SnapshotListingsRepository(
        clock: FixedClock(DateTime.utc(2026, 11, 29, 10)),
        snapshot: snapshotFromRows(rows),
      );
    });
    Future<void> teachers(
      ListingFilters f, [
      TeacherSort s = TeacherSort.mostRelevant,
    ]) async {
      final r = await engine.searchTeachers(TeacherSearch(filters: f, sort: s));
      expect(r, isA<Ok<ListingPage<TeacherSummary>>>());
    }

    const study = StudyProfile(
      systemId: EducationSystemId('thanaweya-amma'),
      gradeId: GradeId('secondary-3'),
      trackId: AcademicTrackId('ta-science'),
    );
    results['teachers, no filter'] = await _median(
      () => teachers(ListingFilters()),
    );
    results['teachers, recommended for the student'] = await _median(
      () => teachers(ListingFilters(study: study)),
    );
    results['teachers, text search'] = await _median(
      () => teachers(ListingFilters(query: 'Number 12')),
    );
    results['teachers, subject + grade + area + days'] = await _median(
      () => teachers(
        ListingFilters(
          subjectIds: {const SubjectId('physics')},
          gradeId: const GradeId('secondary-3'),
          areaId: const AreaId('shoubra'),
        ),
        TeacherSort.priceLowToHigh,
      ),
    );
    results['centers, no filter'] = await _median(() async {
      final r = await engine.searchCenters(CenterSearch());
      expect(r, isA<Ok<ListingPage<CenterSummary>>>());
    });
    results['teacher profile page'] = await _median(() async {
      expect(
        await engine.teacherProfile(const TeacherId('pt-7')),
        isA<Ok<Object>>(),
      );
    });
    results['center profile page'] = await _median(() async {
      expect(
        await engine.centerProfile(const CenterId('pc-7')),
        isA<Ok<Object>>(),
      );
    });
    for (final e in results.entries) {
      // ignore: avoid_print
      print('${e.value.toStringAsFixed(1).padLeft(8)} ms  ${e.key}');
    }
    for (final e in results.entries) {
      expect(e.value, lessThan(1500), reason: e.key);
    }
  });
}
