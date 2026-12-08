import 'package:thanawia/core/schedule_time.dart';

import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';

// The JSON of the teacher server functions (migration 15) → immutable values.
// Pure functions, so they are tested against real PostgreSQL output.

typedef Json = Map<String, dynamic>;

CalendarDate dateOf(String s) {
  final d = DateTime.parse(s);
  return CalendarDate(d.year, d.month, d.day);
}

CalendarDate? maybeDate(Object? s) => s == null ? null : dateOf(s as String);

/// "18:00" (or "18:00:00") → 18:00.
ClockTime timeOf(String s) {
  final parts = s.split(':');
  return ClockTime(int.parse(parts[0]), int.parse(parts[1]));
}

ClockTime? maybeTime(Object? s) => s == null ? null : timeOf(s as String);

DateTime? maybeInstant(Object? s) =>
    s == null ? null : DateTime.parse(s as String);

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

List<J> _list<J>(Object? v, J Function(Json) f) => [
  for (final x in (v as List<dynamic>? ?? const [])) f(x as Json),
];

/// A class's classification in words, or null when it has none yet.
String? classificationText(Json? c) {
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

TeacherClass classFromJson(Json j) => TeacherClass(
  id: j['offering_id'] as String,
  title: j['title'] as String,
  subject: j['subject'] as String,
  groupLabel: j['group_label'] as String?,
  status: j['status'] as String,
  online: j['mode'] == 'online',
  centerId: j['center_id'] as String?,
  centerName: j['center_name'] as String?,
  branchName: j['branch_name'] as String?,
  area: j['area'] as String?,
  isDemo: j['is_demo'] as bool? ?? false,
  pricePiasters: (j['price_piasters'] as num?)?.toInt(),
  priceUnit: j['price_unit'] as String?,
  bookingsEnabled: j['bookings_enabled'] as bool? ?? false,
  independent: j['independent'] as bool? ?? false,
  hybrid: j['mode'] == 'hybrid',
  bookingState: j['booking_state'] as String?,
  classification: classificationText(j['classification'] as Json?),
  grades: [for (final g in j['grades'] as List<dynamic>? ?? const []) '$g'],
  times: _list(
    j['times'],
    (t) => ClassTime(
      t['day'] as String,
      timeOf(t['start'] as String),
      timeOf(t['end'] as String),
    ),
  ),
  periods: _list(
    j['periods'],
    (p) => ClassPeriod(
      id: p['period_id'] as String,
      label: p['label'] as String,
      kind: p['kind'] as String,
      startsOn: dateOf(p['starts_on'] as String),
      endsOn: dateOf(p['ends_on'] as String),
      quota: _int(p['quota']),
      bookingsOpen: p['bookings_open'] as bool? ?? false,
      lectures: _int(p['lectures']),
      confirmed: _int(p['confirmed']),
      held: _int(p['held']),
      seatsLeft: (p['seats_left'] as num?)?.toInt(),
      availability: p['availability'] as String?,
    ),
  ),
);

Lecture lectureFromJson(Json j) => Lecture(
  date: dateOf(j['date'] as String),
  start: timeOf(j['start'] as String),
  end: maybeTime(j['end']),
  state: switch (j['state']) {
    'moved' => LectureState.moved,
    'canceled' => LectureState.canceled,
    _ => LectureState.scheduled,
  },
  oldDate: maybeDate(j['old_date']),
  oldStart: maybeTime(j['old_start']),
  reason: j['reason'] as String?,
  offeringId: j['offering_id'] as String,
  title: j['title'] as String,
  online: j['mode'] == 'online',
  centerId: j['center_id'] as String?,
  centerName: j['center_name'] as String?,
  branchName: j['branch_name'] as String?,
  area: j['area'] as String?,
  periodLabel: j['period_label'] as String? ?? '',
);

RosterEntry rosterFromJson(Json j) => RosterEntry(
  studentName: j['student_name'] as String,
  grade: j['grade'] as String,
  offeringId: j['offering_id'] as String,
  classTitle: j['class_title'] as String,
  centerName: j['center_name'] as String?,
  periodId: j['period_id'] as String,
  periodLabel: j['period_label'] as String,
  confirmedAt: maybeInstant(j['confirmed_at']),
);

CenterAffiliation affiliationFromJson(Json j) => CenterAffiliation(
  centerId: j['center_id'] as String,
  centerName: j['center_name'] as String,
  listed: j['center_listed'] as bool? ?? false,
  isDemo: j['is_demo'] as bool? ?? false,
  about: j['about'] as String?,
  areas: [for (final a in j['areas'] as List<dynamic>? ?? const []) '$a'],
  status: j['status'] as String,
  requestedAt: DateTime.parse(j['requested_at'] as String),
  decidedAt: maybeInstant(j['decided_at']),
  decidedByMe: j['decided_by_me'] as bool? ?? false,
  classes: _int(j['classes']),
  listedClasses: _int(j['listed_classes']),
);

TeacherEvent eventFromJson(Json j) {
  final d = j['details'] as Json? ?? const {};
  return TeacherEvent(
    id: _int(j['id']),
    kind: j['kind'] as String,
    at: DateTime.parse(j['at'] as String),
    centerName: j['center_name'] as String?,
    classTitle: j['class_title'] as String?,
    periodLabel: j['period_label'] as String?,
    oldDate: maybeDate(d['old_date']),
    oldStart: maybeTime(d['old_start']),
    newDate: maybeDate(d['new_date']),
    newStart: maybeTime(d['new_start']),
    reason: d['reason'] as String?,
    endedBy: d['by'] as String?,
    statusTo: d['to'] as String?,
  );
}

PeriodFill fillFromJson(Json j) => PeriodFill(
  periodId: j['period_id'] as String,
  label: j['label'] as String,
  title: j['title'] as String,
  centerName: j['center_name'] as String?,
  startsOn: dateOf(j['starts_on'] as String),
  endsOn: dateOf(j['ends_on'] as String),
  quota: _int(j['quota']),
  confirmed: _int(j['confirmed']),
  held: _int(j['held']),
);

List<TrendPoint> _trend(Object? v) => _list(
  v,
  (t) => TrendPoint(dateOf(t['week_start'] as String), _int(t['enrollments'])),
);

TeacherOverview overviewFromJson(Json j) {
  final active = j['active'] as Json? ?? const {};
  return TeacherOverview(
    activeEnrollments: _int(active['enrollments']),
    activeStudents: _int(active['unique_students']),
    groupsListed: _int(j['groups_listed']),
    centersActive: _int(j['centers_active']),
    invitationsPending: _int(j['invitations_pending']),
    lecturesNext7Days: _int(j['lectures_next_7_days']),
    periods: _list(j['periods'], fillFromJson),
    trend: _trend(j['trend']),
    nextLectures: _list(j['next_lectures'], lectureFromJson),
    recent: _list(j['recent'], eventFromJson),
  );
}

TeacherReport reportFromJson(Json j) {
  final fresh = j['new_in_range'] as Json? ?? const {};
  final active = j['active'] as Json? ?? const {};
  return TeacherReport(
    newEnrollments: _int(fresh['enrollments']),
    newStudents: _int(fresh['unique_students']),
    canceledAfterConfirming: _int(j['canceled_after_confirming']),
    activeEnrollments: _int(active['enrollments']),
    activeStudents: _int(active['unique_students']),
    byCenter: _list(
      j['by_center'],
      (c) => CenterCount(
        c['center_name'] as String? ?? 'Independent classes',
        _int(c['enrollments']),
        _int(c['unique_students']),
      ),
    ),
    byClass: _list(
      j['by_class'],
      (c) => ClassCount(
        c['title'] as String,
        c['center_name'] as String?,
        _int(c['enrollments']),
      ),
    ),
    periods: _list(j['periods'], fillFromJson),
    trend: _trend(j['trend']),
    lecturesNext7Days: _int(j['lectures_next_7_days']),
  );
}
