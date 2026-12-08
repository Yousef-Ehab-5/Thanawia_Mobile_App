import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';

// Display-ready words for the Teacher Dashboard (English, Cairo times).

const _weekdays = [
  'saturday',
  'sunday',
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
];

/// "sunday" → "Sunday".
String dayLabel(String day) => day[0].toUpperCase() + day.substring(1);

/// Index of a server weekday name, Saturday first (as the schedule).
int dayIndex(String day) => _weekdays.indexOf(day);

/// The Saturday that starts the week of [d] (weeks run Saturday to Friday).
CalendarDate weekStartOf(CalendarDate d) {
  final i = switch (d.weekday) {
    Weekday.saturday => 0,
    Weekday.sunday => 1,
    Weekday.monday => 2,
    Weekday.tuesday => 3,
    Weekday.wednesday => 4,
    Weekday.thursday => 5,
    Weekday.friday => 6,
  };
  return d.addDays(-i);
}

String classStatusLabel(String status) => switch (status) {
  'published' => 'Listed',
  'unlisted' => 'Archived',
  _ => 'Draft',
};

String priceLabel(int? piasters, String? unit) => piasters == null
    ? 'Not set by the center'
    : 'EGP ${piasters ~/ 100}'
          '${piasters % 100 == 0 ? '' : '.${(piasters % 100).toString().padLeft(2, '0')}'}'
          ' / ${switch (unit) {
            'per_month' => 'month',
            'per_course' => 'course',
            _ => 'session',
          }}';

String timesLabel(List<ClassTime> times) => times.isEmpty
    ? 'No weekly times yet'
    : [
        for (final t in times) '${dayLabel(t.day)} ${fmtRange(t.start, t.end)}',
      ].join(' · ');

String placeLabel({
  required bool online,
  String? centerName,
  String? branchName,
  String? area,
}) {
  if (online) return 'Online';
  final parts = [
    centerName,
    branchName,
    area,
  ].whereType<String>().where((s) => s.isNotEmpty);
  return parts.isEmpty ? 'Private group' : parts.join(' · ');
}

/// What a student would find when trying to book this class now.
String bookingStateLabel(TeacherClass c) => switch (c.bookingState) {
  'open' => 'Taking bookings',
  'paused' => 'Bookings paused',
  'closed' => 'Bookings closed',
  _ => c.bookingsEnabled ? 'Taking bookings' : 'Bookings closed',
};

/// "2 confirmed · 1 waiting · 2 seats left of 5".
String seatsLine(ClassPeriod p) {
  final parts = <String>['${p.confirmed} confirmed'];
  if (p.held > 0) parts.add('${p.held} waiting');
  final left = p.seatsLeft;
  if (left != null) {
    parts.add('${left == 1 ? '1 seat' : '$left seats'} left of ${p.quota}');
  } else {
    parts.add('quota ${p.quota}');
  }
  return parts.join(' · ');
}

String dateRange(CalendarDate a, CalendarDate b) =>
    '${fmtDateYear(a)} to ${fmtDateYear(b)}';

/// "Sun 6 Dec, 6:00–8:00 PM".
String lectureWhen(Lecture l) => l.end == null
    ? '${fmtDate(l.date)}, ${fmtTime(l.start)}'
    : '${fmtDate(l.date)}, ${fmtRange(l.start, l.end!)}';

/// The title and the sentence of an in-app notification.
(String, String) eventText(TeacherEvent e) {
  final center = e.centerName ?? 'A center';
  final cls = e.classTitle ?? 'your class';
  final period = e.periodLabel == null ? '' : ' (${e.periodLabel})';
  String when(CalendarDate? d, ClockTime? t) => d == null
      ? ''
      : t == null
      ? fmtDate(d)
      : '${fmtDate(d)}, ${fmtTime(t)}';
  final reason = e.reason == null || e.reason!.isEmpty ? '' : ' ${e.reason}';
  return switch (e.kind) {
    'affiliation_requested' => (
      'New center request',
      '$center asked you to teach there. Answer it under Invitations.',
    ),
    'affiliation_accepted' => (
      'Center request accepted',
      'You now teach at $center.',
    ),
    'affiliation_declined' => (
      'Center request declined',
      'You declined the request of $center.',
    ),
    'affiliation_withdrawn' => (
      'Center request withdrawn',
      '$center withdrew its request.',
    ),
    'affiliation_ended' => (
      'Center assignment ended',
      'Your assignment at $center ended.',
    ),
    'enrollment_confirmed' => (
      'New confirmed student',
      '$center confirmed a student in $cls$period.',
    ),
    'enrollment_canceled' => (
      'Enrollment canceled',
      e.endedBy == 'student'
          ? 'A student canceled their place in $cls$period.'
          : '$center canceled a student\'s place in $cls$period.',
    ),
    'lecture_moved' => (
      'Lecture moved',
      '$cls: the lecture of ${when(e.oldDate, e.oldStart)} moves to '
          '${when(e.newDate, e.newStart)}.$reason',
    ),
    'lecture_canceled' => (
      'Lecture canceled',
      '$cls: the lecture of ${when(e.oldDate, e.oldStart)} is canceled.'
          '$reason',
    ),
    'class_assigned' => ('New class', '$center gave you a class: $cls.'),
    'class_removed' => (
      'Class moved to another teacher',
      '$center moved $cls to another teacher.',
    ),
    'class_status' => (
      'Class ${switch (e.statusTo) {
        'published' => 'listed',
        'unlisted' => 'archived',
        _ => 'set to draft',
      }}',
      '$center ${switch (e.statusTo) {
        'published' => 'listed $cls for students',
        'unlisted' => 'archived $cls',
        _ => 'made $cls a draft',
      }}.',
    ),
    'class_times' => (
      'Weekly times changed',
      '$center changed the weekly times of $cls.',
    ),
    final other => ('Update', other),
  };
}
