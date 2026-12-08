import 'package:thanawia/core/schedule_time.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_dashboard_kit/class_catalog.dart'
    show ClassClassification, TrackScope;

// The JSON of the admin server functions (migration 17) → immutable values.
// Pure functions, tested against real PostgreSQL answers (test/fixtures).

typedef Json = Map<String, dynamic>;

CalendarDate dateOf(String s) {
  final d = DateTime.parse(s);
  return CalendarDate(d.year, d.month, d.day);
}

CalendarDate? maybeDate(Object? s) => s == null ? null : dateOf(s as String);

DateTime instantOf(Object? s) => DateTime.parse(s! as String);

DateTime? maybeInstant(Object? s) =>
    s == null ? null : DateTime.parse(s as String);

int intOf(Object? v) => (v as num?)?.toInt() ?? 0;

int? maybeInt(Object? v) => (v as num?)?.toInt();

String? str(Object? v) => v as String?;

List<T> listOf<T>(Object? v, T Function(Json) f) => [
  for (final x in (v as List<dynamic>? ?? const [])) f(x as Json),
];

PageOf<T> pageOf<T>(Json j, T Function(Json) f) =>
    PageOf(intOf(j['total']), listOf(j['rows'], f));

AdminIdentity identityFromJson(Json j) => j['is_admin'] == true
    ? AdminIdentity(
        isAdmin: true,
        isOwner: j['level'] == 'owner',
        email: str(j['email']),
      )
    : const AdminIdentity.none();

/// Details of an audit entry as short "key: value" text (nested values in
/// one line); null when there are none.
String? detailsText(Object? details) {
  if (details is! Map || details.isEmpty) return null;
  String show(Object? v) => switch (v) {
    null => '—',
    final Map<dynamic, dynamic> m => [
      for (final e in m.entries) '${e.key} ${show(e.value)}',
    ].join(', '),
    final List<dynamic> l => l.map(show).join(', '),
    _ => '$v',
  };
  return [
    for (final e in details.entries)
      if (e.key != 'by_admin') '${e.key}: ${show(e.value)}',
  ].join(' · ');
}

AuditEntry auditFromJson(Json j) => AuditEntry(
  id: maybeInt(j['id']),
  at: instantOf(j['at']),
  actor: str(j['actor']),
  action: j['action'] as String,
  entity: j['entity'] as String? ?? '',
  entityId: str(j['entity_id']),
  centerName: str(j['center_name']),
  reason: str(j['reason']),
  outcome: str(j['outcome']),
  details: detailsText(j['details']),
);

ReviewItem reviewFromJson(Json j) => ReviewItem(
  id: j['id'] as String,
  name: j['name'] as String,
  status: j['status'] as String,
  isDemo: j['is_demo'] as bool? ?? false,
  since: instantOf(j['since']),
);

Queues queuesFromJson(Json j) => Queues(
  centersToVerify: listOf(j['centers_to_verify'], reviewFromJson),
  teachersToVerify: listOf(j['teachers_to_verify'], reviewFromJson),
  invitationsExpiring: listOf(
    j['invitations_expiring'],
    (x) => ExpiringInvitation(
      id: x['id'] as String,
      kind: x['kind'] as String,
      email: x['email'] as String,
      expiresAt: instantOf(x['expires_at']),
      target: str(x['target']),
    ),
  ),
  requestsWaiting: listOf(
    j['requests_waiting'],
    (x) => WaitingRequests(
      centerId: x['center_id'] as String,
      centerName: x['center_name'] as String,
      waiting: intOf(x['waiting']),
      oldest: instantOf(x['oldest']),
    ),
  ),
  securityEvents: listOf(j['security_events'], auditFromJson),
);

Overview overviewFromJson(Json j) => Overview(
  metrics: Metrics({
    for (final e in (j['metrics'] as Json).entries) e.key: intOf(e.value),
  }),
  attention: queuesFromJson(j['attention'] as Json),
  recent: listOf(j['recent'], auditFromJson),
);

SystemStatus statusFromJson(Json j) => SystemStatus(
  databaseTime: instantOf(j['database_time']),
  rulesTime: instantOf(j['rules_time']),
  latestMigration: str(j['latest_migration']),
  migrationsRecorded: maybeInt(j['migrations_recorded']),
  tablesWithoutRls: intOf(j['tables_without_rls']),
  realtimeTables: [
    for (final t in j['realtime_tables'] as List<dynamic>? ?? const []) '$t',
  ],
  lastAuditEntry: maybeInstant(j['last_audit_entry']),
  holdsLive: intOf(j['holds_live']),
);

StudentRow studentFromJson(Json j) => StudentRow(
  id: j['id'] as String,
  name: j['name'] as String,
  grade: j['grade'] as String,
  area: j['area'] as String,
  system: j['system'] as String,
  joined: instantOf(j['joined']),
  lastSignIn: maybeInstant(j['last_sign_in']),
  suspended: j['suspended'] as bool? ?? false,
  registrations: intOf(j['registrations']),
  activeBookings: intOf(j['active_bookings']),
);

StudentDetail studentDetailFromJson(Json j) {
  final s = j['suspension'] as Json?;
  return StudentDetail(
    id: j['id'] as String,
    name: j['name'] as String,
    email: str(j['email']),
    grade: j['grade'] as String,
    area: j['area'] as String,
    system: j['system'] as String,
    track: str(j['track']),
    joined: instantOf(j['joined']),
    lastSignIn: maybeInstant(j['last_sign_in']),
    roles: [for (final r in j['roles'] as List<dynamic>? ?? const []) '$r'],
    suspendedAt: maybeInstant(s?['at']),
    suspensionReason: str(s?['reason']),
    registrations: listOf(
      j['registrations'],
      (r) => StudentRegistration(
        id: r['id'] as String,
        center: r['center'] as String,
        year: r['year'] as String,
        status: r['status'] as String,
        submittedAt: maybeInstant(r['submitted_at']),
        decidedAt: maybeInstant(r['decided_at']),
      ),
    ),
    bookings: listOf(
      j['bookings'],
      (b) => StudentBooking(
        id: b['id'] as String,
        classTitle: b['class'] as String? ?? 'Class',
        center: str(b['center']),
        period: b['period'] as String,
        status: b['status'] as String,
        requestedAt: instantOf(b['requested_at']),
        decidedAt: maybeInstant(b['decided_at']),
      ),
    ),
  );
}

CenterRow centerFromJson(Json j) => CenterRow(
  id: j['id'] as String,
  name: j['name'] as String,
  status: j['status'] as String,
  verification: j['verification'] as String,
  suspended: j['suspended'] as bool? ?? false,
  isDemo: j['is_demo'] as bool? ?? false,
  branches: intOf(j['branches']),
  classesListed: intOf(j['classes_listed']),
  owners: intOf(j['owners']),
  staff: intOf(j['staff']),
  enrollments: intOf(j['enrollments']),
  createdAt: instantOf(j['created_at']),
);

CenterImpact impactFromJson(Json j) => CenterImpact(
  classesListed: intOf(j['classes_listed']),
  requestsWaiting: intOf(j['requests_waiting']),
  bookingsConfirmed: intOf(j['bookings_confirmed']),
  registrationsActive: intOf(j['registrations_active']),
  lecturesNext30Days: intOf(j['lectures_next_30_days']),
  members: intOf(j['members']),
);

Contact contactFromJson(Json j) => Contact(
  id: j['id'] as String,
  kind: j['kind'] as String,
  phone: j['phone'] as String,
  verifiedOn: maybeDate(j['verified_on']),
);

InvitationBrief invitationBriefFromJson(Json j) => InvitationBrief(
  id: j['id'] as String,
  email: j['email'] as String,
  status: j['status'] as String,
  expiresAt: instantOf(j['expires_at']),
);

CenterDetail centerDetailFromJson(Json answer) {
  final j = answer['center'] as Json;
  return CenterDetail(
    id: j['id'] as String,
    name: j['name'] as String,
    description: str(j['description']),
    coverPath: str(j['cover_path']),
    status: j['status'] as String,
    verification: j['verification'] as String,
    verificationNote: str(j['verification_note']),
    verifiedAt: maybeInstant(j['verified_at']),
    suspendedAt: maybeInstant(j['suspended_at']),
    suspensionReason: str(j['suspension_reason']),
    isDemo: j['is_demo'] as bool? ?? false,
    createdAt: instantOf(j['created_at']),
    branches: listOf(
      j['branches'],
      (b) => BranchBrief(
        id: b['id'] as String,
        name: b['name'] as String,
        area: b['area'] as String,
        address: str(b['address']),
        status: b['status'] as String,
      ),
    ),
    members: listOf(
      j['members'],
      (m) => Member(
        grantId: m['grant_id'] as String,
        email: m['email'] as String,
        role: m['role'] as String,
        since: instantOf(m['since']),
      ),
    ),
    teachers: listOf(
      j['teachers'],
      (t) => Affiliation(
        id: t['teacher_id'] as String,
        name: t['name'] as String,
        status: t['status'] as String,
        since: instantOf(t['since']),
        decidedAt: maybeInstant(t['decided_at']),
      ),
    ),
    classes: listOf(
      j['classes'],
      (c) => ClassBrief(
        id: c['id'] as String,
        title: c['title'] as String? ?? 'Class',
        place: str(c['branch']),
        status: c['status'] as String,
        confirmed: intOf(c['confirmed']),
        waiting: intOf(c['waiting']),
      ),
    ),
    contacts: listOf(j['contacts'], contactFromJson),
    invitations: listOf(j['invitations'], invitationBriefFromJson),
    impact: impactFromJson(answer['impact'] as Json),
  );
}

BranchRow branchFromJson(Json j) => BranchRow(
  id: j['id'] as String,
  name: j['name'] as String,
  centerId: j['center_id'] as String,
  centerName: j['center_name'] as String,
  area: j['area'] as String,
  address: str(j['address']),
  status: j['status'] as String,
  isDemo: j['is_demo'] as bool? ?? false,
  classesListed: intOf(j['classes_listed']),
  verifiedOn: maybeDate(j['verified_on']),
);

TeacherRow teacherFromJson(Json j) => TeacherRow(
  id: j['id'] as String,
  name: j['name'] as String,
  subject: j['subject'] as String,
  status: j['status'] as String,
  verification: j['verification'] as String,
  suspended: j['suspended'] as bool? ?? false,
  archived: j['archived'] as bool? ?? false,
  isDemo: j['is_demo'] as bool? ?? false,
  linked: j['linked'] as bool? ?? false,
  centers: intOf(j['centers']),
  classesListed: intOf(j['classes_listed']),
  enrollments: intOf(j['enrollments']),
  createdAt: instantOf(j['created_at']),
);

TeacherDetail teacherDetailFromJson(Json answer) {
  final j = answer['teacher'] as Json;
  final a = j['account'] as Json?;
  return TeacherDetail(
    id: j['id'] as String,
    name: j['name'] as String,
    subjectId: j['subject_id'] as String,
    subject: j['subject'] as String,
    about: str(j['about']),
    photoPath: str(j['photo_path']),
    status: j['status'] as String,
    verification: j['verification'] as String,
    verificationNote: str(j['verification_note']),
    verifiedAt: maybeInstant(j['verified_at']),
    suspendedAt: maybeInstant(j['suspended_at']),
    suspensionReason: str(j['suspension_reason']),
    isDemo: j['is_demo'] as bool? ?? false,
    createdAt: instantOf(j['created_at']),
    account: a == null
        ? null
        : AccountLink(
            grantId: a['grant_id'] as String,
            email: a['email'] as String,
            since: instantOf(a['since']),
          ),
    centers: listOf(
      j['centers'],
      (c) => Affiliation(
        id: c['center_id'] as String,
        name: c['name'] as String,
        status: c['status'] as String,
        since: instantOf(c['since']),
        decidedAt: maybeInstant(c['decided_at']),
      ),
    ),
    classes: listOf(
      j['classes'],
      (c) => ClassBrief(
        id: c['id'] as String,
        title: c['title'] as String? ?? 'Class',
        place: str(c['center']),
        status: c['status'] as String,
        confirmed: intOf(c['confirmed']),
        waiting: 0,
      ),
    ),
    contacts: listOf(j['contacts'], contactFromJson),
    invitations: listOf(j['invitations'], invitationBriefFromJson),
  );
}

InvitationRow invitationFromJson(Json j) => InvitationRow(
  id: j['id'] as String,
  role: j['role'] as String,
  email: j['email'] as String,
  target: str(j['target']),
  status: j['status'] as String,
  createdAt: instantOf(j['created_at']),
  expiresAt: instantOf(j['expires_at']),
  decidedAt: maybeInstant(j['decided_at']),
  invitedBy: str(j['invited_by']),
  revocable: j['revocable'] as bool? ?? false,
);

PeriodSeats periodSeatsFromJson(Json p) => PeriodSeats(
  label: p['label'] as String,
  startsOn: dateOf(p['starts_on'] as String),
  endsOn: dateOf(p['ends_on'] as String),
  quota: intOf(p['quota']),
  confirmed: intOf(p['confirmed']),
  held: intOf(p['held']),
  seatsLeft: maybeInt(p['seats_left']),
);

ClassRow classFromJson(Json j) => ClassRow(
  id: j['id'] as String,
  title: j['title'] as String? ?? 'Class',
  centerId: str(j['center_id']),
  centerName: str(j['center_name']),
  branch: str(j['branch']),
  status: j['status'] as String,
  bookingsEnabled: j['bookings_enabled'] as bool? ?? false,
  isDemo: j['is_demo'] as bool? ?? false,
  periods: listOf(j['periods'], periodSeatsFromJson),
  subjectId: str(j['subject_id']),
  gradeIds: [
    for (final g in j['grades'] as List<dynamic>? ?? const [])
      (g as Json)['id'] as String,
  ],
  gradeNames: [
    for (final g in j['grades'] as List<dynamic>? ?? const [])
      (g as Json)['name'] as String,
  ],
  classification: classificationFromJson(j['classification'] as Json?),
  classificationText: classificationWords(j['classification'] as Json?),
  suggestions: listOf(
    j['suggestions'],
    (s) => ClassificationHint(
      systemId: s['system_id'] as String,
      system: s['system'] as String,
      needsTracks: s['needs_tracks'] as bool? ?? false,
      tracks: [
        for (final t in s['tracks'] as List<dynamic>? ?? const [])
          (t as Json)['name'] as String,
      ]..sort(),
    ),
  ),
);

/// The server's classification of a class, or null when it has none.
ClassClassification? classificationFromJson(Json? c) {
  final scope = TrackScope.fromKey(c?['track_scope'] as String?);
  if (c == null || c['classified'] != true || scope == null) return null;
  return ClassClassification(
    systemId: c['system_id'] as String,
    trackScope: scope,
    trackIds: [
      for (final t in c['tracks'] as List<dynamic>? ?? const [])
        (t as Json)['id'] as String,
    ],
    academicYearId: c['academic_year_id'] as String,
  );
}

/// "Thanaweya Amma · Science · 2026–2027", or null.
String? classificationWords(Json? c) {
  if (c == null || c['classified'] != true) return null;
  final tracks = switch (c['track_scope']) {
    'all' => 'All tracks',
    'listed' => [
      for (final t in c['tracks'] as List<dynamic>? ?? const [])
        (t as Json)['name'] as String,
    ].join(', '),
    _ => null,
  };
  return [
    c['system'] as String? ?? c['system_id'] as String,
    ?tracks,
    c['academic_year'] as String? ?? c['academic_year_id'] as String,
  ].join(' · ');
}

RegistrationRow registrationFromJson(Json j) => RegistrationRow(
  id: j['id'] as String,
  studentId: j['student_id'] as String,
  studentName: j['student_name'] as String,
  centerId: j['center_id'] as String,
  centerName: j['center_name'] as String,
  year: j['year'] as String,
  status: j['status'] as String,
  version: intOf(j['version']),
  submittedAt: maybeInstant(j['submitted_at']),
  decidedAt: maybeInstant(j['decided_at']),
);

BookingRow bookingFromJson(Json j) => BookingRow(
  id: j['id'] as String,
  studentId: j['student_id'] as String,
  studentName: j['student_name'] as String,
  classTitle: j['class_title'] as String? ?? 'Class',
  centerId: str(j['center_id']),
  centerName: str(j['center_name']),
  period: j['period'] as String,
  status: j['status'] as String,
  requestedAt: instantOf(j['requested_at']),
  decidedAt: maybeInstant(j['decided_at']),
  holdEndsAt: maybeInstant(j['hold_ends_at']),
  paymentStatus: str(j['payment_status']),
  endedBy: str(j['ended_by']),
);

BookingDetail bookingDetailFromJson(Json answer) {
  final j = answer['booking'] as Json;
  final seats = j['seats'] as Json?;
  return BookingDetail(
    id: j['id'] as String,
    studentName: j['student_name'] as String,
    studentId: j['student_id'] as String,
    classTitle: j['class_title'] as String? ?? 'Class',
    centerName: str(j['center_name']),
    branch: str(j['branch']),
    period: j['period'] as String,
    periodStarts: dateOf(j['period_starts'] as String),
    periodEnds: dateOf(j['period_ends'] as String),
    status: j['status'] as String,
    requestedAt: instantOf(j['requested_at']),
    holdEndsAt: maybeInstant(j['hold_ends_at']),
    decidedAt: maybeInstant(j['decided_at']),
    decidedBy: str(j['decided_by']),
    reason: str(j['reason']),
    endedBy: str(j['ended_by']),
    paymentStatus: str(j['payment_status']),
    seatsLeft: maybeInt(seats?['seats_left']),
    quota: maybeInt(seats?['quota']),
    history: listOf(
      j['history'],
      (h) => AuditEntry(
        at: instantOf(h['at']),
        action: h['action'] as String,
        entity: 'booking',
        reason: str(h['reason']),
        actor: str(h['actor']),
      ),
    ),
  );
}

Catalog catalogFromJson(Json j) {
  final names = <String, String>{};
  CatalogEntry item(CatalogKind kind, Json x, {String? detail}) {
    final id = x['id'] as String;
    final name = (x['name'] ?? x['label']) as String;
    names['${kind.key}:$id'] = name;
    return CatalogEntry(
      kind: kind,
      id: id,
      name: name,
      active: x['active'] as bool? ?? true,
      used: maybeInt(x['used']),
      detail: detail,
      // Present only once the database keeps Arabic names (migration 40).
      nameAr: str(x['name_ar']),
      hasArabicName: x.containsKey('name_ar'),
      parentId: str(x['system_id']),
      // Present only once the database returns icons (migration 42).
      iconKey: str(x['icon_key']),
      hasIcon: x.containsKey('icon_key'),
    );
  }

  final areas = listOf(
    j['areas'],
    (x) => item(CatalogKind.area, x, detail: str(x['governorate'])),
  );
  final systems = listOf(j['systems'], (x) => item(CatalogKind.system, x));
  final grades = listOf(
    j['grades'],
    (x) => item(CatalogKind.grade, x, detail: 'Level ${intOf(x['level'])}'),
  );
  final tracks = listOf(j['tracks'], (x) => item(CatalogKind.track, x));
  final subjects = listOf(j['subjects'], (x) => item(CatalogKind.subject, x));
  final years = listOf(
    j['years'],
    (x) => item(
      CatalogKind.year,
      x,
      detail: '${x['starts_on']} to ${x['ends_on']}',
    ),
  );
  String nameOf(CatalogKind k, Object? id) => names['${k.key}:$id'] ?? '$id';
  final trackOptions = listOf(
    j['track_options'],
    (x) => CatalogEntry(
      kind: CatalogKind.trackOption,
      id: '${x['system_id']}|${x['grade_id']}|${x['track_id']}',
      name:
          '${nameOf(CatalogKind.system, x['system_id'])} · '
          '${nameOf(CatalogKind.grade, x['grade_id'])} · '
          '${nameOf(CatalogKind.track, x['track_id'])}',
      active: x['active'] as bool? ?? true,
    ),
  );
  final trackSubjects = listOf(
    j['track_subjects'],
    (x) => CatalogEntry(
      kind: CatalogKind.trackSubject,
      id: '${x['track_id']}|${x['subject_id']}',
      name:
          '${nameOf(CatalogKind.track, x['track_id'])} · '
          '${nameOf(CatalogKind.subject, x['subject_id'])}',
      active: x['active'] as bool? ?? true,
    ),
  );
  return Catalog({
    CatalogKind.area: areas,
    CatalogKind.system: systems,
    CatalogKind.grade: grades,
    CatalogKind.track: tracks,
    CatalogKind.trackOption: trackOptions,
    CatalogKind.subject: subjects,
    CatalogKind.trackSubject: trackSubjects,
    CatalogKind.year: years,
  });
}

GrantRow grantFromJson(Json j) => GrantRow(
  id: j['id'] as String,
  accountId: j['account_id'] as String,
  email: j['email'] as String,
  role: j['role'] as String,
  adminLevel: str(j['admin_level']),
  centerName: str(j['center_name']),
  teacherName: str(j['teacher_name']),
  status: j['status'] as String,
  createdAt: instantOf(j['created_at']),
  revokedAt: maybeInstant(j['revoked_at']),
  grantedBy: str(j['granted_by']),
  suspended: j['suspended'] as bool? ?? false,
  isMe: j['is_me'] as bool? ?? false,
);

List<Breakdown> _breakdown(Object? v) => listOf(
  v,
  (x) => Breakdown(
    x['name'] as String? ?? '—',
    intOf(x['enrollments']),
    intOf(x['students']),
  ),
);

AdminReport reportFromJson(Json j) {
  final r = j['requests'] as Json;
  final a = j['active'] as Json;
  return AdminReport(
    from: dateOf(j['from'] as String),
    to: dateOf(j['to'] as String),
    requests: RequestFigures(
      requests: intOf(r['requests']),
      confirmed: intOf(r['confirmed']),
      rejected: intOf(r['rejected']),
      canceled: intOf(r['canceled']),
      expired: intOf(r['expired']),
      waiting: intOf(r['waiting']),
      uniqueStudents: intOf(r['unique_students']),
    ),
    active: Enrollments(
      enrollments: intOf(a['enrollments']),
      uniqueStudents: intOf(a['unique_students']),
      byCenter: _breakdown(a['by_center']),
      byTeacher: _breakdown(a['by_teacher']),
      bySubject: _breakdown(a['by_subject']),
      byArea: _breakdown(a['by_area']),
    ),
    weeks: listOf(
      j['weeks'],
      (w) => GrowthWeek(
        weekStart: dateOf(w['week_start'] as String),
        students: intOf(w['students']),
        teachers: intOf(w['teachers']),
        centers: intOf(w['centers']),
        registrations: intOf(w['registrations']),
        bookings: intOf(w['bookings']),
      ),
    ),
    occupancy: listOf(
      j['occupancy'],
      (o) => OccupancyRow(
        title: o['title'] as String? ?? 'Class',
        center: str(o['center']),
        period: o['period'] as String,
        quota: intOf(o['quota']),
        confirmed: intOf(o['confirmed']),
        held: intOf(o['held']),
        seatsLeft: maybeInt(o['seats_left']),
      ),
    ),
  );
}
