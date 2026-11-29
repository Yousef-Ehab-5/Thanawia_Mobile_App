import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_rows.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_format.dart';

import 'support/fakes.dart';

// The mapping of the teacher functions' JSON, on real PostgreSQL output
// (test/fixtures, exported by supabase/local-postgres/export_teacher_fixtures.py
// for the scenario of supabase/tests/teacher_dashboard_test.sql).

void main() {
  test('classes: the period counts come from the bookings', () {
    final c = classFromJson(
      (fixture('classes')['classes'] as List<dynamic>).single as Json,
    );
    expect(c.title, 'Physics · G1');
    expect(c.centerName, 'TD A');
    expect(c.online, isFalse);
    expect(c.grades, ['Secondary 3']);
    expect(c.times.single, ClassTime('sunday', ClockTime(18), ClockTime(20)));
    final p = c.periods.single;
    expect(
      [p.quota, p.confirmed, p.held, p.seatsLeft, p.lectures],
      [5, 1, 1, 3, 3],
    );
    expect(seatsLine(p), '1 confirmed · 1 waiting · 3 seats left of 5');
  });

  test('schedule: moved and canceled lectures keep their reason', () {
    final lectures = [
      for (final l in fixture('schedule')['lectures'] as List<dynamic>)
        lectureFromJson(l as Json),
    ];
    final moved = lectures.singleWhere((l) => l.state == LectureState.moved);
    expect(moved.start, ClockTime(17));
    expect(moved.end, ClockTime(19));
    expect(moved.reason, 'Teacher travel');
    expect(moved.oldStart, ClockTime(18));
    final canceled = lectures.singleWhere(
      (l) => l.state == LectureState.canceled,
    );
    expect(canceled.end, isNull);
    expect(canceled.reason, 'Holiday');
    expect(
      lectures.where((l) => l.state == LectureState.scheduled),
      hasLength(2),
    );
  });

  test('roster: only the minimum about each confirmed student', () {
    final r = rosterFromJson(
      (fixture('roster')['students'] as List<dynamic>).single as Json,
    );
    expect(r.studentName, 'Salma Family');
    expect(r.grade, 'Secondary 3');
    expect(r.classTitle, 'Physics · G1');
    expect(r.confirmedAt, isNotNull);
  });

  test('overview, report and notifications', () {
    final o = overviewFromJson(fixture('overview'));
    expect(o.activeStudents, 1);
    expect(o.activeEnrollments, 1);
    expect(o.groupsListed, 1);
    expect(o.centersActive, 1);
    expect(o.periods.single.confirmed, 1);
    expect(o.trend, isNotEmpty);
    final r = reportFromJson(fixture('report'));
    expect(r.newEnrollments, 1);
    expect(r.byCenter.single.name, 'TD A');
    expect(r.byClass.single.enrollments, 1);
    final events = [
      for (final e in fixture('notifications')['events'] as List<dynamic>)
        eventFromJson(e as Json),
    ];
    final moved = events.firstWhere((e) => e.kind == 'lecture_moved');
    expect(moved.reason, 'Teacher travel');
    expect(eventText(moved).$1, 'Lecture moved');
    expect(eventText(moved).$2, contains('moves to'));
    expect(
      events.map((e) => e.kind),
      containsAll(['enrollment_confirmed', 'lecture_canceled']),
    );
  });

  test('centers: a pending request is listed first', () {
    final centers = [
      for (final c in fixture('centers')['centers'] as List<dynamic>)
        affiliationFromJson(c as Json),
    ];
    expect(centers.first.status, 'pending');
    expect(centers.first.centerName, 'TD A');
    expect(centers.last.isActive, isTrue);
  });

  test('weeks start on Saturday', () {
    expect(weekStartOf(CalendarDate(2026, 11, 28)), CalendarDate(2026, 11, 28));
    expect(weekStartOf(CalendarDate(2026, 12, 4)), CalendarDate(2026, 11, 28));
    expect(weekStartOf(CalendarDate(2026, 12, 5)), CalendarDate(2026, 12, 5));
  });

  test('a class classification in words', () {
    expect(classificationText({'classified': false}), isNull);
    expect(
      classificationText({
        'classified': true,
        'system': 'Thanaweya Amma',
        'track_scope': 'listed',
        'tracks': [
          {'id': 'ta-science', 'name': 'Science'},
        ],
        'academic_year': '2026–2027',
      }),
      'Thanaweya Amma · Science · 2026–2027',
    );
    expect(
      classificationText({
        'classified': true,
        'system': 'Thanaweya Amma',
        'track_scope': 'none',
        'academic_year': '2026–2027',
      }),
      'Thanaweya Amma · 2026–2027',
    );
  });
}
