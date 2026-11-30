import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/catalog_csv/catalog_csv.dart';

// The checks a real catalog import must pass before it reaches a database
// (pre-launch refinement, Part 10). The rows below are clearly fictional
// examples ("Example …"), written only for this test.

final _today = DateTime(2026, 11, 30);

Map<String, List<Map<String, String>>> _valid() => {
  'centers': [
    {
      'center_key': 'example-center',
      'name_en': 'Example Learning Center',
      'name_ar': 'مركز المثال',
      'description': '',
      'business_email': 'office@example.test',
      'website': 'https://example.test',
      'main_phone': '010 1234 5678',
      'whatsapp': '',
      'source': 'Visit to the center, owner interview',
      'consent_reference': 'CONSENT-0001',
      'verified_by': 'Thanawia staff A',
      'verified_on': '2026-11-20',
      'is_demo': 'false',
    },
  ],
  'branches': [
    {
      'branch_key': 'example-center-main',
      'center_key': 'example-center',
      'name': 'Main branch',
      'area_id': 'shoubra',
      'address': '1 Example Street',
      'latitude': '30.0444',
      'longitude': '31.2357',
      'opening_hours': '',
      'phone': '',
      'address_checked_by': 'Thanawia staff A',
      'address_checked_on': '2026-11-20',
      'source': 'Visit',
    },
  ],
  'teachers': [
    {
      'teacher_key': 'example-teacher',
      'name_en': 'Example Teacher',
      'name_ar': 'أحمد المثال',
      'main_subject_id': 'physics',
      'other_subject_ids': 'math',
      'biography': '',
      'photo_consent_reference': '',
      'source': 'Teacher interview',
      'consent_reference': 'CONSENT-0002',
      'verified_by': 'Thanawia staff A',
      'verified_on': '2026-11-21',
      'is_demo': 'false',
    },
  ],
  'affiliations': [
    {
      'teacher_key': 'example-teacher',
      'center_key': 'example-center',
      'confirmed_by_center_on': '2026-11-21',
      'confirmed_by_teacher_on': '2026-11-22',
    },
  ],
  'classes': [
    {
      'class_key': 'example-class',
      'teacher_key': 'example-teacher',
      'branch_key': 'example-center-main',
      'subject_id': 'physics',
      'system_id': 'thanaweya-amma',
      'grade_ids': 'secondary-3',
      'track_scope': 'selected',
      'track_ids': 'ta-science|ta-math',
      'academic_year_id': '2026-2027',
      'group_label': 'Group A',
      'price_egp': '250',
      'price_unit': 'session',
      'price_verified_on': '2026-11-22',
      'source': 'Center timetable',
    },
  ],
  'schedules': [
    {
      'class_key': 'example-class',
      'day': 'saturday',
      'start': '18:00',
      'end': '19:30',
      'valid_from': '',
      'valid_until': '',
    },
  ],
};

List<String> _errors(Map<String, List<Map<String, String>>> files) => [
  for (final p in validateCatalogImport(files, today: _today))
    if (!p.warning) p.toString(),
];

void main() {
  test('CSV parsing: quotes, commas, line breaks and a byte-order mark', () {
    final rows = parseCsv(
      '﻿a,b,c\r\n"x, y","say ""hi""","two\nlines"\n,,\n1,2\n',
    );
    expect(rows, [
      {'a': 'x, y', 'b': 'say "hi"', 'c': 'two\nlines'},
      {'a': '1', 'b': '2', 'c': ''},
    ]);
  });

  test('a complete, verified import passes', () {
    expect(_errors(_valid()), isEmpty);
  });

  test('demo rows and unverified rows are refused', () {
    final f = _valid();
    f['centers']!.first['is_demo'] = 'true';
    f['teachers']!.first['verified_on'] = '2027-01-01';
    f['teachers']!.first['source'] = '';
    final e = _errors(f);
    expect(e, contains(contains('demo data is never imported')));
    expect(e, contains(contains('"verified_on" must be a past date')));
    expect(e, contains(contains('"source" is required')));
  });

  test('references, classification and price are checked', () {
    final f = _valid();
    f['affiliations']!.clear();
    f['classes']!.first
      ..['subject_id'] = 'chemistry'
      ..['track_scope'] = 'selected'
      ..['track_ids'] = ''
      ..['price_verified_on'] = '';
    f['schedules']!.first
      ..['end'] = '17:00'
      ..['day'] = 'someday';
    f['branches']!.first['longitude'] = '';
    final e = _errors(f);
    expect(e, contains(contains('no confirmed affiliation')));
    expect(e, contains(contains('not approved for the teacher')));
    expect(e, contains(contains('needs track_ids')));
    expect(e, contains(contains('needs price_verified_on')));
    expect(e, contains(contains('end after it starts')));
    expect(e, contains(contains('saturday')));
    expect(e, contains(contains('both latitude and longitude')));
  });

  test('a likely duplicate teacher is a warning (titles, Arabic forms)', () {
    final f = _valid();
    f['teachers']!.add({
      ...f['teachers']!.first,
      'teacher_key': 'example-teacher-2',
      'name_en': 'Mr. Example  Teacher',
      'name_ar': 'احمد المثال',
    });
    final all = validateCatalogImport(f, today: _today);
    expect(all.where((p) => p.warning).length, 2);
    expect(_errors(f), isEmpty);
  });

  test('phone numbers and names are normalized like the server', () {
    expect(normalizePhone('010 1234 5678'), '+201012345678');
    expect(normalizePhone('12'), isNull);
    expect(normalizeName('Dr. Mona  Adel'), 'mona adel');
    expect(normalizeName('أ. مُنى عادل'), normalizeName('منى عادل'));
  });

  test('the shipped templates have exactly the expected columns', () {
    for (final MapEntry(key: name, value: columns) in templateColumns.entries) {
      final header = File(
        'docs/data-collection/templates/$name.csv',
      ).readAsLinesSync().first;
      expect(header.split(','), [
        for (final c in columns) c.replaceAll('*', ''),
      ]);
    }
  });
}
