// Development tooling (not part of the app): turns the in-memory catalog into
// database rows and into the synthetic development seed. The tests use the rows
// to prove that what the database returns decodes back to the same catalog.

import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/catalog/catalog_snapshot.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/teacher.dart';

/// The rows the database would return for [snapshot] (every record readable).
CatalogRows rowsFromSnapshot(CatalogSnapshot snapshot) => CatalogRows(
  subjects: [
    for (final s in snapshot.subjects)
      {
        'id': s.id.value,
        'name': s.name,
        'curriculum_order': s.curriculumOrder,
        'icon_key': s.iconKey,
      },
  ],
  areas: [
    for (final a in snapshot.areas)
      {
        'id': a.id.value,
        'name': a.name,
        'governorate': a.governorate,
        'sort_order': a.sortOrder,
      },
  ],
  grades: [
    for (final g in snapshot.grades)
      {'id': g.id.value, 'name': g.name, 'level': g.level},
  ],
  centers: [for (final c in snapshot.centers) _centerRow(c)],
  branches: [for (final b in snapshot.branches) _branchRow(b)],
  teachers: [for (final t in snapshot.teachers) _teacherRow(t)],
  offerings: [for (final o in snapshot.offerings) _offeringRow(o)],
  contactChannels: [
    for (final c in snapshot.centers)
      for (final ch in c.contactChannels) _contactRow(ch, center: c.id.value),
    for (final b in snapshot.branches)
      for (final ch in b.contactChannels) _contactRow(ch, branch: b.id.value),
    for (final t in snapshot.teachers)
      for (final ch in t.contactChannels) _contactRow(ch, teacher: t.id.value),
  ],
);

String _status(ListingStatus s) =>
    s == ListingStatus.published ? 'published' : 'unlisted';

String dateText(CalendarDate d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

String timeText(ClockTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:'
    '${t.minute.toString().padLeft(2, '0')}:00';

Map<String, Object?> _centerRow(EducationCenter c) => {
  'id': c.id.value,
  'name': c.name,
  'description': c.description,
  'cover_path': c.coverUrl,
  'status': _status(c.status),
  'is_demo': c.isDemo,
};

Map<String, Object?> _branchRow(Branch b) => {
  'id': b.id.value,
  'center_id': b.centerId.value,
  'name': b.name,
  'area_id': b.areaId.value,
  'address': b.address,
  'opening_information': b.openingInformation,
  'sort_order': b.sortOrder,
  'verified_on': b.verification == null
      ? null
      : dateText(b.verification!.verifiedOn),
  'status': _status(b.status),
  'is_demo': b.isDemo,
};

Map<String, Object?> _teacherRow(Teacher t) => {
  'id': t.id.value,
  'name': t.name,
  'main_subject_id': t.mainSubjectId.value,
  'about': t.about,
  'photo_path': t.photoUrl,
  'status': _status(t.status),
  'is_demo': t.isDemo,
};

Map<String, Object?> _offeringRow(Offering o) {
  final Price? price = o.price;
  return {
    'id': o.id.value,
    'teacher_id': o.teacherId.value,
    'branch_id': switch (o.location) {
      BranchLocation(:final branchId) => branchId.value,
      PrivateGroupLocation() || OnlineLocation() => null,
    },
    'subject_id': o.subjectId.value,
    'group_label': o.groupLabel,
    'price_piasters': price?.amount.piasters,
    'price_unit': price == null
        ? null
        : switch (price.unit) {
            PriceUnit.perSession => 'per_session',
            PriceUnit.perMonth => 'per_month',
            PriceUnit.perCourse => 'per_course',
          },
    'price_verified_on': price == null
        ? null
        : dateText(price.verification.verifiedOn),
    'verified_on': o.verification == null
        ? null
        : dateText(o.verification!.verifiedOn),
    'center_handles_inquiries': o.centerHandlesInquiries,
    'status': _status(o.status),
    'is_demo': true,
    'offering_grades': [
      for (final g in o.gradeIds) {'grade_id': g.value},
    ],
    'schedule_slots': [for (final s in o.slots) _slotRow(s)],
  };
}

Map<String, Object?> _slotRow(ScheduleSlot s) => {
  'day': s.day.name,
  'start_time': timeText(s.start),
  'end_time': timeText(s.end),
  'valid_from': s.validFrom == null ? null : dateText(s.validFrom!),
  'valid_until': s.validUntil == null ? null : dateText(s.validUntil!),
};

Map<String, Object?> _contactRow(
  ContactChannel c, {
  String? teacher,
  String? center,
  String? branch,
}) => {
  'teacher_id': teacher,
  'center_id': center,
  'branch_id': branch,
  'kind': c.kind == ContactChannelKind.call ? 'call' : 'whatsapp',
  'phone_number': c.phoneNumber,
  'verified_on': dateText(c.verification.verifiedOn),
};

// ---------------------------------------------------------------------------
// The synthetic development seed

String _q(Object? value) => switch (value) {
  null => 'null',
  final bool b => b ? 'true' : 'false',
  final int n => '$n',
  final String s => "'${s.replaceAll("'", "''")}'",
  _ => throw ArgumentError('cannot quote $value'),
};

String _insert(
  String table,
  List<String> columns,
  Iterable<Map<String, Object?>> rows,
) {
  final list = rows.toList();
  if (list.isEmpty) return '';
  final values = [
    for (final r in list)
      '  (${[for (final c in columns) _q(r[c])].join(', ')})',
  ].join(',\n');
  return 'insert into public.$table (${columns.join(', ')}) values\n$values;\n\n';
}

/// The development seed: synthetic teachers, centers, branches, assignments and
/// offerings, **every row `is_demo = true`**. Reference data (subjects, grades,
/// areas) is already in the migrations. Re-running it first deletes the demo rows
/// (and only those), so it is safe to repeat.
String devSeedSql(CatalogSnapshot snapshot) {
  final rows = rowsFromSnapshot(snapshot);
  final out = StringBuffer()
    ..writeln(
      '-- SYNTHETIC DEVELOPMENT DATA. Generated by tool/generate_dev_seed.dart;',
    )
    ..writeln(
      '-- do not edit by hand. Every row is is_demo = true. Fictional teachers,',
    )
    ..writeln(
      '-- centers, addresses and prices: nothing here is a real business record',
    )
    ..writeln('-- and nothing here may be run on a production database.')
    ..writeln('--')
    ..writeln('-- Run in the SQL editor AFTER the education catalog migration.')
    ..writeln(
      '-- Re-running deletes the demo rows first (only is_demo = true rows).',
    )
    ..writeln('-- Remove it all: supabase/seed/remove_dev_demo_catalog.sql')
    ..writeln()
    ..writeln('begin;')
    ..writeln()
    ..writeln('delete from public.teachers where is_demo;')
    ..writeln('delete from public.centers where is_demo;')
    ..writeln()
    ..write(
      _insert('centers', [
        'id',
        'name',
        'description',
        'cover_path',
        'status',
        'is_demo',
      ], rows.centers),
    )
    ..write(
      _insert('branches', [
        'id',
        'center_id',
        'name',
        'area_id',
        'address',
        'opening_information',
        'sort_order',
        'verified_on',
        'status',
        'is_demo',
      ], rows.branches),
    )
    ..write(
      _insert('teachers', [
        'id',
        'name',
        'main_subject_id',
        'about',
        'photo_path',
        'status',
        'is_demo',
      ], rows.teachers),
    );

  // Assignments: one active row per (teacher, center) that has an in-person
  // offering, so the validation trigger accepts the published offerings.
  final centerOfBranch = {for (final b in snapshot.branches) b.id: b.centerId};
  final pairs = <(String, String)>{
    for (final o in snapshot.offerings)
      if (o.location case BranchLocation(:final branchId))
        (o.teacherId.value, centerOfBranch[branchId]!.value),
  };
  out.write(
    _insert(
      'teacher_center_affiliations',
      ['teacher_id', 'center_id', 'status'],
      [
        for (final (teacher, center) in pairs)
          {'teacher_id': teacher, 'center_id': center, 'status': 'active'},
      ],
    ),
  );

  out.write(
    _insert('offerings', [
      'id',
      'teacher_id',
      'branch_id',
      'subject_id',
      'group_label',
      'price_piasters',
      'price_unit',
      'price_verified_on',
      'verified_on',
      'center_handles_inquiries',
      'status',
      'is_demo',
    ], rows.offerings),
  );
  out.write(
    _insert(
      'offering_grades',
      ['offering_id', 'grade_id'],
      [
        for (final o in rows.offerings)
          for (final g
              in (o['offering_grades']! as List).cast<Map<String, Object?>>())
            {'offering_id': o['id'], 'grade_id': g['grade_id']},
      ],
    ),
  );
  out.write(
    _insert(
      'schedule_slots',
      [
        'offering_id',
        'day',
        'start_time',
        'end_time',
        'valid_from',
        'valid_until',
      ],
      [
        for (final o in rows.offerings)
          for (final s
              in (o['schedule_slots']! as List).cast<Map<String, Object?>>())
            {'offering_id': o['id'], ...s},
      ],
    ),
  );
  out.writeln('commit;');
  return out.toString();
}
