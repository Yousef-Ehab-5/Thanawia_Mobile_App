import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/listings/snapshot_listings_repository.dart';

/// A small invented catalog of one teacher with a center class, a private
/// group and an online class, as the database returns it (migrations 43 to
/// 46). Test data only.
CatalogRows independentRows({
  bool demo = false,
  String verification = 'verified',
  bool extras = true,
  List<CatalogRow>? links,
}) {
  CatalogRow offering(
    String id, {
    String? branch,
    required int piasters,
    required String unit,
    required String day,
  }) => {
    'id': id,
    'teacher_id': 't1',
    'branch_id': branch,
    'subject_id': 'phy',
    'group_label': null,
    'price_piasters': piasters,
    'price_unit': unit,
    'price_verified_on': '2026-11-10',
    'verified_on': '2026-11-10',
    'center_handles_inquiries': false,
    'status': 'published',
    'is_demo': demo,
    'offering_grades': [
      {'grade_id': 'g3'},
    ],
    'schedule_slots': [
      {'day': day, 'start_time': '17:00:00', 'end_time': '19:00:00'},
    ],
  };

  return CatalogRows(
    subjects: [
      {'id': 'phy', 'name': 'Physics', 'curriculum_order': 1},
      {'id': 'math', 'name': 'Mathematics', 'curriculum_order': 2},
    ],
    grades: [
      {'id': 'g3', 'name': 'Secondary 3', 'level': 3},
    ],
    areas: [
      {
        'id': 'north',
        'name': 'North Area',
        'governorate': 'Cairo',
        'sort_order': 1,
      },
      {
        'id': 'south',
        'name': 'South Area',
        'governorate': 'Cairo',
        'sort_order': 2,
      },
    ],
    centers: [
      {
        'id': 'c1',
        'name': 'Test Center',
        'status': 'published',
        'is_demo': demo,
      },
    ],
    branches: [
      {
        'id': 'b1',
        'center_id': 'c1',
        'name': 'First branch',
        'area_id': 'north',
        'sort_order': 1,
        'status': 'published',
        'is_demo': demo,
      },
    ],
    teachers: [
      {
        'id': 't1',
        'name': 'Test Teacher',
        'name_ar': 'مدرس تجريبي',
        'main_subject_id': 'phy',
        'about': null,
        'status': 'published',
        'is_demo': demo,
        'verification_status': verification,
      },
    ],
    offerings: [
      offering(
        'at-center',
        branch: 'b1',
        piasters: 20000,
        unit: 'per_session',
        day: 'saturday',
      ),
      offering('private', piasters: 300000, unit: 'per_course', day: 'sunday'),
      offering('web', piasters: 40000, unit: 'per_month', day: 'monday'),
    ],
    classDetails: extras
        ? [
            {
              'offering_id': 'private',
              'hosting': 'private_group',
              'delivery_mode': 'hybrid',
              'title': 'مراجعة الفيزياء',
              'description': 'Small revision group.',
              'group_name': 'Evening group',
              'area_id': 'south',
              'online_platform': 'Zoom',
            },
            {
              'offering_id': 'web',
              'hosting': 'online',
              'delivery_mode': 'online',
              'title': 'Online physics',
              'description': null,
              'group_name': null,
              'area_id': null,
              'online_platform': null,
            },
          ]
        : const [],
    teacherDetails: extras
        ? [
            {
              'teacher_id': 't1',
              'experience': 'Teaching since school.',
              'qualifications': 'بكالوريوس علوم',
              'delivery_modes': ['in_person', 'online', 'hybrid'],
            },
          ]
        : const [],
    teacherLinks:
        links ??
        (extras
            ? [
                linkRow(
                  '1',
                  'lms',
                  'https://learn.sample.edu/p',
                  'My platform',
                ),
                linkRow('2', 'website', 'https://www.sample.edu'),
              ]
            : const []),
    teacherSubjects: extras
        ? [
            {'teacher_id': 't1', 'subject_id': 'phy'},
            {'teacher_id': 't1', 'subject_id': 'math'},
          ]
        : const [],
  );
}

CatalogRow linkRow(
  String id,
  String kind,
  String url, [
  String? label,
  String status = 'approved',
]) => {
  'id': id,
  'teacher_id': 't1',
  'kind': kind,
  'label': label,
  'url': url,
  'status': status,
};

SnapshotListingsRepository independentListings(CatalogRows rows) =>
    SnapshotListingsRepository(
      clock: FixedClock(DateTime.utc(2026, 11, 17, 12)),
      snapshot: snapshotFromRows(rows),
    );
