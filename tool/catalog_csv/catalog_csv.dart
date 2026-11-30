// Development and operations tooling (not part of the app): checks the CSV
// files of a REAL catalog import before anything reaches a database
// (pre-launch refinement, Part 10). Nothing here writes data: an import is a
// reviewed step done later on the production project, with the owner's
// approval, from files that passed this check.
//
// The templates are in docs/data-collection/templates/. Every row needs a
// source and a verification (who checked it, when): nothing is invented or
// copied from other sites. Demo rows are refused: fictional data never goes
// into a production import.

/// Parses CSV text (RFC 4180: commas, double quotes, quoted line breaks).
/// The first row is the header. Rows that are completely empty are skipped.
List<Map<String, String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var field = StringBuffer();
  var row = <String>[];
  var quoted = false;
  var i = 0;
  final s = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  // A byte-order mark from spreadsheet exports is ignored.
  if (s.startsWith('﻿')) i = 1;
  while (i < s.length) {
    final c = s[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < s.length && s[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(field.toString());
      field = StringBuffer();
    } else if (c == '\n') {
      row.add(field.toString());
      rows.add(row);
      row = <String>[];
      field = StringBuffer();
    } else {
      field.write(c);
    }
    i++;
  }
  if (field.isNotEmpty || row.isNotEmpty) {
    row.add(field.toString());
    rows.add(row);
  }
  if (rows.isEmpty) return const [];
  final header = [for (final h in rows.first) h.trim()];
  return [
    for (final r in rows.skip(1))
      if (r.any((v) => v.trim().isNotEmpty))
        {
          for (var k = 0; k < header.length; k++)
            header[k]: k < r.length ? r[k].trim() : '',
        },
  ];
}

/// One problem found in a file. [row] counts data rows from 1 (the header is
/// row 0); 0 means the whole file.
final class CsvProblem {
  const CsvProblem(this.file, this.row, this.message, {this.warning = false});

  final String file;
  final int row;
  final String message;

  /// A warning needs a person's look (a possible duplicate) but does not stop
  /// the import by itself.
  final bool warning;

  @override
  String toString() =>
      '${warning ? 'WARNING' : 'ERROR'} $file${row == 0 ? '' : ' row $row'}: '
      '$message';
}

/// The columns of each template, in order. Columns marked `*` are required.
const Map<String, List<String>> templateColumns = {
  'centers': [
    'center_key*',
    'name_en*',
    'name_ar',
    'description',
    'business_email',
    'website',
    'main_phone',
    'whatsapp',
    'source*',
    'consent_reference*',
    'verified_by*',
    'verified_on*',
    'is_demo*',
  ],
  'branches': [
    'branch_key*',
    'center_key*',
    'name*',
    'area_id*',
    'address*',
    'latitude',
    'longitude',
    'opening_hours',
    'phone',
    'address_checked_by',
    'address_checked_on',
    'source*',
  ],
  'teachers': [
    'teacher_key*',
    'name_en*',
    'name_ar',
    'main_subject_id*',
    'other_subject_ids',
    'biography',
    'photo_consent_reference',
    'source*',
    'consent_reference*',
    'verified_by*',
    'verified_on*',
    'is_demo*',
  ],
  'affiliations': [
    'teacher_key*',
    'center_key*',
    'confirmed_by_center_on*',
    'confirmed_by_teacher_on*',
  ],
  'classes': [
    'class_key*',
    'teacher_key*',
    'branch_key',
    'subject_id*',
    'system_id*',
    'grade_ids*',
    'track_scope*',
    'track_ids',
    'academic_year_id*',
    'group_label',
    'price_egp',
    'price_unit',
    'price_verified_on',
    'source*',
  ],
  'schedules': [
    'class_key*',
    'day*',
    'start*',
    'end*',
    'valid_from',
    'valid_until',
  ],
};

/// Reference values the import may use (the database's catalog). When a set
/// is empty only the format is checked.
final class CatalogIds {
  const CatalogIds({
    this.areas = const {},
    this.subjects = const {},
    this.systems = const {},
    this.grades = const {},
    this.tracks = const {},
    this.years = const {},
  });

  final Set<String> areas;
  final Set<String> subjects;
  final Set<String> systems;
  final Set<String> grades;
  final Set<String> tracks;
  final Set<String> years;
}

final RegExp _key = RegExp(r'^[a-z0-9][a-z0-9-]{1,79}$');
final RegExp _id = RegExp(r'^[a-z0-9][a-z0-9-]{0,79}$');
final RegExp _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final RegExp _time = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
const _days = {
  'saturday',
  'sunday',
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
};

/// The phone number as stored (`+201012345678`), or null when it is not one.
/// The same rule as the server's `normalize_phone`.
String? normalizePhone(String raw) {
  final v = raw.replaceAll(RegExp(r'[\s().-]'), '');
  final String e164;
  if (RegExp(r'^01[0-9]{9}$').hasMatch(v)) {
    e164 = '+20${v.substring(1)}';
  } else if (RegExp(r'^00[1-9]').hasMatch(v)) {
    e164 = '+${v.substring(2)}';
  } else if (RegExp(r'^20[0-9]{10}$').hasMatch(v)) {
    e164 = '+$v';
  } else {
    e164 = v;
  }
  return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(e164) ? e164 : null;
}

/// A name as compared for duplicates: the server's `normalize_search_text`
/// (case, Arabic letter forms, short vowels, tatweel and common titles).
String normalizeName(String text) {
  var t = text
      .toLowerCase()
      .replaceAll(RegExp('[ً-ْـ]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .trim();
  t = t.replaceFirst(
    RegExp(
      r'^(mr|mrs|ms|miss|dr|prof|mister|أ|ا|استاذ|استاذه|مستر|مس|د|دكتور)[ ./]+',
    ),
    '',
  );
  return t.replaceAll(RegExp(r'[\s./,-]+'), ' ').trim();
}

bool _isDate(String v) {
  if (!_date.hasMatch(v)) return false;
  final d = DateTime.tryParse(v);
  return d != null && d.toIso8601String().startsWith(v);
}

List<String> _list(String v) => [
  for (final x in v.split('|'))
    if (x.trim().isNotEmpty) x.trim(),
];

/// Checks one import: [files] maps a template name (`centers`, `branches`,
/// `teachers`, `affiliations`, `classes`, `schedules`) to its parsed rows.
/// [today] bounds verification dates (nothing verified in the future).
List<CsvProblem> validateCatalogImport(
  Map<String, List<Map<String, String>>> files, {
  required DateTime today,
  CatalogIds ids = const CatalogIds(),
}) {
  final problems = <CsvProblem>[];
  void err(String f, int r, String m) => problems.add(CsvProblem(f, r, m));
  void warn(String f, int r, String m) =>
      problems.add(CsvProblem(f, r, m, warning: true));
  final todayText =
      '${today.year.toString().padLeft(4, '0')}-'
      '${today.month.toString().padLeft(2, '0')}-'
      '${today.day.toString().padLeft(2, '0')}';

  for (final name in files.keys) {
    if (!templateColumns.containsKey(name)) {
      err(name, 0, 'unknown file (expected one of ${templateColumns.keys})');
    }
  }

  // Columns and required values.
  for (final MapEntry(key: name, value: columns) in templateColumns.entries) {
    final rows = files[name];
    if (rows == null) continue;
    final present = rows.isEmpty ? <String>{} : rows.first.keys.toSet();
    for (final c in columns) {
      final col = c.replaceAll('*', '');
      if (rows.isNotEmpty && !present.contains(col)) {
        err(name, 0, 'missing column "$col"');
      }
    }
    for (final (i, r) in rows.indexed) {
      for (final c in columns.where((c) => c.endsWith('*'))) {
        final col = c.replaceAll('*', '');
        if ((r[col] ?? '').isEmpty) err(name, i + 1, '"$col" is required');
      }
    }
  }

  Set<String> keys(String file, String col) {
    final seen = <String>{};
    for (final (i, r) in (files[file] ?? const []).indexed) {
      final k = r[col] ?? '';
      if (k.isEmpty) continue;
      if (!_key.hasMatch(k)) {
        err(file, i + 1, '"$col" must be lower-case letters, digits and -');
      }
      if (!seen.add(k)) err(file, i + 1, 'duplicate $col "$k"');
    }
    return seen;
  }

  final centers = keys('centers', 'center_key');
  final branches = keys('branches', 'branch_key');
  final teachers = keys('teachers', 'teacher_key');
  final classes = keys('classes', 'class_key');

  void verification(String file, int row, Map<String, String> r) {
    final on = r['verified_on'] ?? '';
    if (on.isNotEmpty && (!_isDate(on) || on.compareTo(todayText) > 0)) {
      err(file, row, '"verified_on" must be a past date (YYYY-MM-DD)');
    }
    final demo = (r['is_demo'] ?? '').toLowerCase();
    if (demo.isNotEmpty && demo != 'false') {
      err(file, row, 'is_demo must be false: demo data is never imported');
    }
  }

  void ref(Set<String> allowed, String file, int row, String col, String v) {
    if (v.isEmpty) return;
    if (!_id.hasMatch(v) || (allowed.isNotEmpty && !allowed.contains(v))) {
      err(file, row, 'unknown $col "$v"');
    }
  }

  // Centers.
  final centerNames = <String, int>{};
  for (final (i, r) in (files['centers'] ?? const []).indexed) {
    final row = i + 1;
    verification('centers', row, r);
    final email = r['business_email'] ?? '';
    if (email.isNotEmpty && !_email.hasMatch(email)) {
      err('centers', row, 'business_email is not an email address');
    }
    final site = r['website'] ?? '';
    if (site.isNotEmpty && !RegExp(r'^https://\S+$').hasMatch(site)) {
      err('centers', row, 'website must start with https://');
    }
    for (final col in ['main_phone', 'whatsapp']) {
      final v = r[col] ?? '';
      if (v.isNotEmpty && normalizePhone(v) == null) {
        err('centers', row, '$col is not a phone number');
      }
    }
    for (final col in ['name_en', 'name_ar']) {
      final n = normalizeName(r[col] ?? '');
      if (n.isEmpty) continue;
      final before = centerNames['$col:$n'];
      if (before != null) {
        warn('centers', row, 'same $col as row $before: the same center?');
      } else {
        centerNames['$col:$n'] = row;
      }
    }
  }

  // Branches.
  for (final (i, r) in (files['branches'] ?? const []).indexed) {
    final row = i + 1;
    final center = r['center_key'] ?? '';
    if (center.isNotEmpty && !centers.contains(center)) {
      err('branches', row, 'center_key "$center" is not in centers.csv');
    }
    ref(ids.areas, 'branches', row, 'area_id', r['area_id'] ?? '');
    final lat = r['latitude'] ?? '';
    final lng = r['longitude'] ?? '';
    if (lat.isEmpty != lng.isEmpty) {
      err('branches', row, 'give both latitude and longitude, or neither');
    } else if (lat.isNotEmpty) {
      final a = double.tryParse(lat);
      final b = double.tryParse(lng);
      if (a == null || b == null || a.abs() > 90 || b.abs() > 180) {
        err('branches', row, 'latitude and longitude must be decimal degrees');
      } else if (a < 22 || a > 32 || b < 24 || b > 37) {
        warn('branches', row, 'the position is outside Egypt: check it');
      }
    }
    final checked = r['address_checked_on'] ?? '';
    if (checked.isNotEmpty) {
      if (!_isDate(checked) || checked.compareTo(todayText) > 0) {
        err('branches', row, 'address_checked_on must be a past date');
      }
      if ((r['address_checked_by'] ?? '').isEmpty) {
        err('branches', row, 'address_checked_on needs address_checked_by');
      }
    }
    final phone = r['phone'] ?? '';
    if (phone.isNotEmpty && normalizePhone(phone) == null) {
      err('branches', row, 'phone is not a phone number');
    }
  }

  // Teachers.
  final teacherNames = <String, int>{};
  final teacherSubjects = <String, Set<String>>{};
  for (final (i, r) in (files['teachers'] ?? const []).indexed) {
    final row = i + 1;
    verification('teachers', row, r);
    final main = r['main_subject_id'] ?? '';
    ref(ids.subjects, 'teachers', row, 'main_subject_id', main);
    final others = _list(r['other_subject_ids'] ?? '');
    for (final s in others) {
      ref(ids.subjects, 'teachers', row, 'subject', s);
    }
    teacherSubjects[r['teacher_key'] ?? ''] = {main, ...others};
    for (final col in ['name_en', 'name_ar']) {
      final n = normalizeName(r[col] ?? '');
      if (n.isEmpty) continue;
      final before = teacherNames['$col:$n'];
      if (before != null) {
        warn(
          'teachers',
          row,
          'same $col as row $before (titles and spelling ignored): the same '
              'teacher? One person must have one teacher record',
        );
      } else {
        teacherNames['$col:$n'] = row;
      }
    }
  }

  // Affiliations: both sides confirmed.
  final affiliated = <String>{};
  for (final (i, r) in (files['affiliations'] ?? const []).indexed) {
    final row = i + 1;
    final t = r['teacher_key'] ?? '';
    final c = r['center_key'] ?? '';
    if (t.isNotEmpty && !teachers.contains(t)) {
      err('affiliations', row, 'teacher_key "$t" is not in teachers.csv');
    }
    if (c.isNotEmpty && !centers.contains(c)) {
      err('affiliations', row, 'center_key "$c" is not in centers.csv');
    }
    for (final col in ['confirmed_by_center_on', 'confirmed_by_teacher_on']) {
      final v = r[col] ?? '';
      if (v.isNotEmpty && (!_isDate(v) || v.compareTo(todayText) > 0)) {
        err('affiliations', row, '$col must be a past date');
      }
    }
    if (!affiliated.add('$t|$c')) {
      err('affiliations', row, 'the same teacher and center twice');
    }
  }

  // Classes: the teacher's subject, an affiliation for in-person classes,
  // the education classification, and a verified price.
  final branchCenter = {
    for (final r in files['branches'] ?? const <Map<String, String>>[])
      r['branch_key'] ?? '': r['center_key'] ?? '',
  };
  for (final (i, r) in (files['classes'] ?? const []).indexed) {
    final row = i + 1;
    final t = r['teacher_key'] ?? '';
    final b = r['branch_key'] ?? '';
    if (t.isNotEmpty && !teachers.contains(t)) {
      err('classes', row, 'teacher_key "$t" is not in teachers.csv');
    }
    if (b.isNotEmpty) {
      if (!branches.contains(b)) {
        err('classes', row, 'branch_key "$b" is not in branches.csv');
      } else if (!affiliated.contains('$t|${branchCenter[b]}')) {
        err(
          'classes',
          row,
          'the teacher has no confirmed affiliation with the branch\'s center',
        );
      }
    }
    final subject = r['subject_id'] ?? '';
    ref(ids.subjects, 'classes', row, 'subject_id', subject);
    final approved = teacherSubjects[t];
    if (approved != null && subject.isNotEmpty && !approved.contains(subject)) {
      err('classes', row, 'subject "$subject" is not approved for the teacher');
    }
    ref(ids.systems, 'classes', row, 'system_id', r['system_id'] ?? '');
    ref(
      ids.years,
      'classes',
      row,
      'academic_year_id',
      r['academic_year_id'] ?? '',
    );
    for (final g in _list(r['grade_ids'] ?? '')) {
      ref(ids.grades, 'classes', row, 'grade', g);
    }
    final scope = r['track_scope'] ?? '';
    final tracks = _list(r['track_ids'] ?? '');
    if (scope.isNotEmpty &&
        !const {'none', 'all', 'selected'}.contains(scope)) {
      err('classes', row, 'track_scope must be none, all or selected');
    } else if (scope == 'selected' && tracks.isEmpty) {
      err('classes', row, 'track_scope "selected" needs track_ids');
    } else if (scope != 'selected' && tracks.isNotEmpty) {
      err('classes', row, 'track_ids are only for track_scope "selected"');
    }
    for (final tr in tracks) {
      ref(ids.tracks, 'classes', row, 'track', tr);
    }
    final price = r['price_egp'] ?? '';
    final unit = r['price_unit'] ?? '';
    final verified = r['price_verified_on'] ?? '';
    if (price.isNotEmpty) {
      final p = double.tryParse(price);
      if (p == null ||
          p <= 0 ||
          p > 100000 ||
          !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(price)) {
        err(
          'classes',
          row,
          'price_egp must be a positive amount like 250 or 250.50',
        );
      }
      if (!const {'session', 'month', 'course'}.contains(unit)) {
        err('classes', row, 'price_unit must be session, month or course');
      }
      if (!_isDate(verified) || verified.compareTo(todayText) > 0) {
        err('classes', row, 'a price needs price_verified_on (a past date)');
      }
    } else if (unit.isNotEmpty || verified.isNotEmpty) {
      err('classes', row, 'price_unit and price_verified_on need price_egp');
    }
  }

  // Weekly lecture times.
  for (final (i, r) in (files['schedules'] ?? const []).indexed) {
    final row = i + 1;
    final c = r['class_key'] ?? '';
    if (c.isNotEmpty && !classes.contains(c)) {
      err('schedules', row, 'class_key "$c" is not in classes.csv');
    }
    if (!_days.contains((r['day'] ?? '').toLowerCase())) {
      err('schedules', row, 'day must be saturday … friday');
    }
    final start = r['start'] ?? '';
    final end = r['end'] ?? '';
    if (!_time.hasMatch(start) || !_time.hasMatch(end)) {
      err('schedules', row, 'start and end must be HH:MM (24-hour)');
    } else if (end.compareTo(start) <= 0) {
      err('schedules', row, 'the lecture must end after it starts');
    }
    final from = r['valid_from'] ?? '';
    final until = r['valid_until'] ?? '';
    if ((from.isNotEmpty && !_isDate(from)) ||
        (until.isNotEmpty && !_isDate(until)) ||
        (from.isNotEmpty && until.isNotEmpty && until.compareTo(from) < 0)) {
      err(
        'schedules',
        row,
        'valid_from and valid_until must be dates in order',
      );
    }
  }
  return problems;
}
