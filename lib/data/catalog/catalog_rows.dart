import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/catalog/catalog_snapshot.dart';
import 'package:thanawia/data/models/area.dart';
import 'package:thanawia/data/models/branch.dart';
import 'package:thanawia/data/models/contact_channel.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/grade.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/listing_status.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/schedule_slot.dart';
import 'package:thanawia/data/models/subject.dart';
import 'package:thanawia/data/models/teacher.dart';
import 'package:thanawia/data/models/verification.dart';

/// One row of a table, as the database API (PostgREST) returns it.
typedef CatalogRow = Map<String, Object?>;

/// The catalog tables as rows (see `supabase/migrations/…_education_catalog.sql`).
///
/// Offerings carry their grades (`offering_grades`) and weekly slots
/// (`schedule_slots`) embedded, which is how one request returns them together.
/// [contactChannels] holds the phone numbers of real (non-demo) listings.
final class CatalogRows {
  const CatalogRows({
    required this.subjects,
    required this.areas,
    required this.grades,
    required this.centers,
    required this.branches,
    required this.teachers,
    required this.offerings,
    this.contactChannels = const [],
    this.trackSubjects,
    this.governorates = const [],
  });

  final List<CatalogRow> subjects;
  final List<CatalogRow> areas;
  final List<CatalogRow> grades;
  final List<CatalogRow> centers;
  final List<CatalogRow> branches;
  final List<CatalogRow> teachers;
  final List<CatalogRow> offerings;
  final List<CatalogRow> contactChannels;

  /// The governorates (order, on or off, and the country's flag). Empty when
  /// not read: areas then stand on their own flag.
  final List<CatalogRow> governorates;

  /// The subjects of each track (`track_subjects`), or null when not read.
  final List<CatalogRow>? trackSubjects;
}

/// The public address of a photograph in Supabase Storage.
///
/// Teacher photographs are in the bucket `teacher-photos` and center covers in
/// `center-photos`, as `<teacher or center id>/<file>`; both buckets are public,
/// so the address is a plain https link built from the project URL.
final class CatalogImageUrls {
  const CatalogImageUrls(this.storageBaseUrl);

  /// For tests and for builds without storage: no image addresses at all.
  const CatalogImageUrls.none() : storageBaseUrl = null;

  /// `https://<project>.supabase.co`, with no trailing slash.
  final String? storageBaseUrl;

  static const String teacherBucket = 'teacher-photos';
  static const String centerBucket = 'center-photos';

  String? teacherPhoto(String? path) => _url(teacherBucket, path);
  String? centerCover(String? path) => _url(centerBucket, path);

  String? _url(String bucket, String? path) {
    final base = storageBaseUrl;
    if (base == null || path == null || path.isEmpty) return null;
    final encoded = path.split('/').map(Uri.encodeComponent).join('/');
    return '$base/storage/v1/object/public/$bucket/$encoded';
  }
}

/// Builds the in-memory catalog from database rows.
///
/// Everything is validated: a row that is not what the app understands (a
/// missing column, an unknown day or unit, a time that does not parse, a
/// relationship to a record that was not returned) makes the whole load fail
/// with a [FormatException] instead of showing a half-wrong catalog. The row
/// level security of the database already returned only what the public may
/// see, so a record can refer to one that was not returned only if the data
/// is inconsistent.
CatalogSnapshot snapshotFromRows(
  CatalogRows rows, {
  CatalogImageUrls images = const CatalogImageUrls.none(),
}) {
  try {
    final contacts = _contactsByOwner(rows.contactChannels);
    return CatalogSnapshot(
      subjects: [for (final r in rows.subjects) _subject(r)],
      grades: [for (final r in rows.grades) _grade(r)],
      areas: _areas(rows),
      centers: [for (final r in rows.centers) _center(r, contacts, images)],
      branches: [for (final r in rows.branches) _branch(r, contacts)],
      teachers: [for (final r in rows.teachers) _teacher(r, contacts, images)],
      offerings: [for (final r in rows.offerings) _offering(r)],
      trackSubjects: rows.trackSubjects == null
          ? null
          : _trackSubjects(rows.trackSubjects!),
    );
  } on FormatException {
    rethrow;
  } on ArgumentError catch (error) {
    throw FormatException('The catalog is inconsistent: ${error.message}');
  } on TypeError catch (error) {
    throw FormatException('A catalog row has the wrong shape: $error');
  }
}

// ---------------------------------------------------------------------------
// Reference data

Subject _subject(CatalogRow r) => Subject(
  id: SubjectId(_text(r, 'id')),
  name: _text(r, 'name'),
  curriculumOrder: _int(r, 'curriculum_order'),
  iconKey: _textOrNull(r, 'icon_key'),
  nameAr: _textOrNull(r, 'name_ar'),
  active: r['active'] != false,
);

Grade _grade(CatalogRow r) => Grade(
  id: GradeId(_text(r, 'id')),
  name: _text(r, 'name'),
  level: _int(r, 'level'),
  nameAr: _textOrNull(r, 'name_ar'),
  active: r['active'] != false,
);

List<Area> _areas(CatalogRows rows) {
  final governorates = {for (final g in rows.governorates) _text(g, 'id'): g};
  return [
    for (final r in rows.areas)
      _area(r, governorates[_textOrNull(r, 'governorate_id')]),
  ];
}

/// Whether the governorate and its country are switched on.
bool _governorateOn(CatalogRow? g) {
  if (g == null) return true;
  final country = g['countries'];
  return (g['active'] as bool? ?? true) &&
      (country is! Map || (country['active'] as bool? ?? true));
}

Area _area(CatalogRow r, CatalogRow? governorate) => Area(
  id: AreaId(_text(r, 'id')),
  name: _text(r, 'name'),
  nameAr: _textOrNull(r, 'name_ar'),
  governorate: _text(r, 'governorate'),
  governorateAr: _textOrNull(r, 'governorate_ar'),
  governorateId: _textOrNull(r, 'governorate_id'),
  governorateOrder: governorate == null
      ? null
      : _int(governorate, 'sort_order'),
  sortOrder: _int(r, 'sort_order'),
  // An older schema has no flag: every area then counts as offered.
  active:
      (r.containsKey('active') ? _bool(r, 'active') : true) &&
      _governorateOn(governorate),
  latitude: _doubleOrNull(r, 'latitude'),
  longitude: _doubleOrNull(r, 'longitude'),
);

// ---------------------------------------------------------------------------
// Centers, branches, teachers

EducationCenter _center(
  CatalogRow r,
  Map<String, List<ContactChannel>> contacts,
  CatalogImageUrls images,
) {
  final id = _text(r, 'id');
  return EducationCenter(
    id: CenterId(id),
    name: _text(r, 'name'),
    nameAr: _textOrNull(r, 'name_ar'),
    description: _textOrNull(r, 'description'),
    coverUrl: images.centerCover(_textOrNull(r, 'cover_path')),
    // Logos are kept in the same bucket as covers.
    logoUrl: images.centerCover(_textOrNull(r, 'logo_path')),
    isDemo: _bool(r, 'is_demo'),
    contactChannels: contacts['center:$id'] ?? const [],
    status: _status(r),
  );
}

Branch _branch(CatalogRow r, Map<String, List<ContactChannel>> contacts) {
  final id = _text(r, 'id');
  final verifiedOn = _dateOrNull(r, 'verified_on');
  return Branch(
    id: BranchId(id),
    centerId: CenterId(_text(r, 'center_id')),
    name: _text(r, 'name'),
    areaId: AreaId(_text(r, 'area_id')),
    address: _textOrNull(r, 'address'),
    openingInformation: _textOrNull(r, 'opening_information'),
    sortOrder: _int(r, 'sort_order'),
    isDemo: _bool(r, 'is_demo'),
    contactChannels: contacts['branch:$id'] ?? const [],
    verification: verifiedOn == null ? null : Verification(verifiedOn),
    status: _status(r),
  );
}

Teacher _teacher(
  CatalogRow r,
  Map<String, List<ContactChannel>> contacts,
  CatalogImageUrls images,
) {
  final id = _text(r, 'id');
  return Teacher(
    id: TeacherId(id),
    name: _text(r, 'name'),
    nameAr: _textOrNull(r, 'name_ar'),
    mainSubjectId: SubjectId(_text(r, 'main_subject_id')),
    about: _textOrNull(r, 'about'),
    photoUrl: images.teacherPhoto(_textOrNull(r, 'photo_path')),
    isDemo: _bool(r, 'is_demo'),
    contactChannels: contacts['teacher:$id'] ?? const [],
    status: _status(r),
  );
}

// ---------------------------------------------------------------------------
// Offerings, grades, weekly slots, price

Offering _offering(CatalogRow r) {
  final branchId = _textOrNull(r, 'branch_id');
  final verifiedOn = _dateOrNull(r, 'verified_on');
  final verification = verifiedOn == null ? null : Verification(verifiedOn);
  final piasters = r['price_piasters'];
  Price? price;
  if (piasters != null) {
    final unit = _priceUnit(_text(r, 'price_unit'));
    final priceDate = _date(r, 'price_verified_on');
    price = Price(
      amount: Money.piasters(piasters as int),
      unit: unit,
      verification: Verification(priceDate),
    );
  }
  return Offering(
    id: OfferingId(_text(r, 'id')),
    teacherId: TeacherId(_text(r, 'teacher_id')),
    location: branchId == null
        ? const OnlineLocation()
        : BranchLocation(BranchId(branchId)),
    subjectId: SubjectId(_text(r, 'subject_id')),
    gradeIds: [
      for (final g in _list(r, 'offering_grades'))
        GradeId(_text(g, 'grade_id')),
    ],
    groupLabel: _textOrNull(r, 'group_label'),
    price: price,
    slots: [for (final s in _list(r, 'schedule_slots')) _slot(s)],
    verification: verification,
    centerHandlesInquiries: _bool(r, 'center_handles_inquiries'),
    status: _status(r),
    classification: _classification(r),
  );
}

/// The class's classification (migration 21). Rows read before it existed,
/// or of a class not classified yet, have none.
OfferingClassification? _classification(CatalogRow r) {
  final system = r['system_id'];
  if (system == null) return null;
  final scope = switch (_text(r, 'track_scope')) {
    'none' => TrackScope.none,
    'all' => TrackScope.all,
    'listed' => TrackScope.listed,
    final other => throw FormatException('Unknown track scope: $other'),
  };
  return OfferingClassification(
    systemId: EducationSystemId(system as String),
    trackScope: scope,
    trackIds: [
      for (final t in r['track_ids'] as List<Object?>? ?? const [])
        AcademicTrackId(t! as String),
    ],
    academicYearId: _text(r, 'academic_year_id'),
  );
}

/// Active (track, subject) rows → each track's subject list.
Map<AcademicTrackId, Set<SubjectId>> _trackSubjects(List<CatalogRow> rows) {
  final result = <AcademicTrackId, Set<SubjectId>>{};
  for (final r in rows) {
    final track = AcademicTrackId(_text(r, 'track_id'));
    final list = result.putIfAbsent(track, () => <SubjectId>{});
    if (r['active'] != false) list.add(SubjectId(_text(r, 'subject_id')));
  }
  return result;
}

ScheduleSlot _slot(CatalogRow r) => ScheduleSlot(
  day: _weekday(_text(r, 'day')),
  start: _time(_text(r, 'start_time')),
  end: _time(_text(r, 'end_time')),
  validFrom: _dateOrNull(r, 'valid_from'),
  validUntil: _dateOrNull(r, 'valid_until'),
);

Map<String, List<ContactChannel>> _contactsByOwner(List<CatalogRow> rows) {
  final result = <String, List<ContactChannel>>{};
  for (final r in rows) {
    final owner = switch ((
      _textOrNull(r, 'teacher_id'),
      _textOrNull(r, 'center_id'),
      _textOrNull(r, 'branch_id'),
    )) {
      (final String id, null, null) => 'teacher:$id',
      (null, final String id, null) => 'center:$id',
      (null, null, final String id) => 'branch:$id',
      _ => throw const FormatException(
        'A contact channel must belong to exactly one owner',
      ),
    };
    result
        .putIfAbsent(owner, () => [])
        .add(
          ContactChannel(
            kind: switch (_text(r, 'kind')) {
              'call' => ContactChannelKind.call,
              'whatsapp' => ContactChannelKind.whatsApp,
              final other => throw FormatException(
                'Unknown contact kind: $other',
              ),
            },
            phoneNumber: _text(r, 'phone_number'),
            verification: Verification(_date(r, 'verified_on')),
          ),
        );
  }
  return result;
}

// ---------------------------------------------------------------------------
// Small readers. They name the column in every error.

/// `published` is the only status the public sees; `draft` and `unlisted` are
/// both "not listed" to the app.
ListingStatus _status(CatalogRow r) => _text(r, 'status') == 'published'
    ? ListingStatus.published
    : ListingStatus.unlisted;

PriceUnit _priceUnit(String value) => switch (value) {
  'per_session' => PriceUnit.perSession,
  'per_month' => PriceUnit.perMonth,
  _ => throw FormatException('Unknown price unit: $value'),
};

Weekday _weekday(String value) {
  for (final day in Weekday.values) {
    if (day.name == value) return day;
  }
  throw FormatException('Unknown day: $value');
}

/// `18:00`, `18:00:00` or `18:00:00.000` (Postgres `time`).
ClockTime _time(String value) {
  final match = RegExp(
    r'^(\d{1,2}):(\d{2})(?::\d{2}(?:\.\d+)?)?$',
  ).firstMatch(value);
  if (match == null) throw FormatException('Not a time: $value');
  return ClockTime(int.parse(match.group(1)!), int.parse(match.group(2)!));
}

/// `2026-11-10` (Postgres `date`); a time part, if any, is ignored.
CalendarDate _parseDate(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
  if (match == null) throw FormatException('Not a date: $value');
  return CalendarDate(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  );
}

CalendarDate _date(CatalogRow r, String column) => _parseDate(_text(r, column));

CalendarDate? _dateOrNull(CatalogRow r, String column) {
  final value = _textOrNull(r, column);
  return value == null ? null : _parseDate(value);
}

String _text(CatalogRow r, String column) {
  final value = r[column];
  if (value is String) return value;
  throw FormatException('Column "$column" must be text, was: $value');
}

String? _textOrNull(CatalogRow r, String column) {
  final value = r[column];
  if (value == null) return null;
  if (value is String) return value;
  throw FormatException('Column "$column" must be text, was: $value');
}

double? _doubleOrNull(CatalogRow r, String column) {
  final value = r[column];
  if (value == null) return null;
  if (value is num) return value.toDouble();
  throw FormatException('Column "$column" must be a number, was: $value');
}

int _int(CatalogRow r, String column) {
  final value = r[column];
  if (value is int) return value;
  throw FormatException('Column "$column" must be a whole number, was: $value');
}

bool _bool(CatalogRow r, String column) {
  final value = r[column];
  if (value is bool) return value;
  throw FormatException('Column "$column" must be true or false, was: $value');
}

List<CatalogRow> _list(CatalogRow r, String column) {
  final value = r[column];
  if (value == null) return const [];
  if (value is List) {
    return [
      for (final item in value)
        if (item is Map)
          item.cast<String, Object?>()
        else
          throw FormatException('Column "$column" holds a non-row'),
    ];
  }
  throw FormatException('Column "$column" must be a list, was: $value');
}
