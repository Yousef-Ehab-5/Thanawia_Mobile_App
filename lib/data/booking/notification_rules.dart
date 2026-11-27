import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';

/// What happened (prototype in-app notification feed).
enum NotificationKind {
  registrationConfirmed,
  registrationRejected,
  registrationCorrection,
  bookingConfirmed,
  bookingRejected,
  bookingCanceled,
  holdEnding,
  lectureReminder,
  lectureChanged,
}

/// A lecture a center moved ([toDate] and [toStart] set) or canceled (both
/// null), with the reason the center gave. Cairo dates and times.
final class LectureChange with ValueEquality {
  const LectureChange({
    required this.periodId,
    required this.fromDate,
    required this.fromStart,
    required this.toDate,
    required this.toStart,
    required this.reason,
    required this.changedAt,
  });

  final PeriodId periodId;
  final CalendarDate fromDate;
  final ClockTime fromStart;
  final CalendarDate? toDate;
  final ClockTime? toStart;
  final String reason;
  final DateTime changedAt;

  bool get canceled => toDate == null;

  @override
  List<Object?> get props => [
    periodId,
    fromDate,
    fromStart,
    toDate,
    toStart,
    reason,
    changedAt,
  ];
}

/// One entry of the in-app feed. Built from the student's own records; nothing
/// is sent to the device (prototype).
final class AppNotification with ValueEquality {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    this.bookingId,
    this.registrationId,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;
  final DateTime at;
  final BookingId? bookingId;
  final RegistrationId? registrationId;

  @override
  List<Object?> get props => [
    id,
    kind,
    title,
    body,
    at,
    bookingId,
    registrationId,
  ];
}

/// The feed at [now], newest first: decisions on registrations and bookings,
/// holds about to end, and lectures starting within the next 24 hours.
List<AppNotification> buildNotifications({
  required List<Registration> registrations,
  required List<BookingDetails> bookings,
  required Map<OfferingId, GroupSummary> groups,
  required Map<CenterId, String> centerNames,
  required DateTime now,
  List<LectureChange> lectureChanges = const [],
}) {
  final out = <AppNotification>[];
  // A change reaches the students holding (or waiting for) a place in that
  // period; the Schedule already shows the new session list.
  for (final c in lectureChanges) {
    for (final d in bookings) {
      if (d.booking.periodId != c.periodId ||
          (d.view != BookingView.confirmed && d.view != BookingView.awaiting)) {
        continue;
      }
      final name = groups[d.booking.groupId]?.title ?? 'Your class';
      final from = _when(c.fromDate, c.fromStart);
      out.add(
        AppNotification(
          id:
              'change-${d.booking.id.value}-${c.fromDate}-${c.fromStart}-'
              '${c.changedAt.millisecondsSinceEpoch}',
          kind: NotificationKind.lectureChanged,
          title: c.canceled ? 'Lecture canceled' : 'Lecture moved',
          body: c.canceled
              ? '$name: the lecture of $from is canceled. ${c.reason}'
              : '$name: the lecture of $from moves to '
                    '${_when(c.toDate!, c.toStart!)}. ${c.reason}',
          at: c.changedAt,
          bookingId: d.booking.id,
        ),
      );
    }
  }
  for (final r in registrations) {
    final center = centerNames[r.centerId] ?? 'the center';
    final at = r.decidedAt ?? r.submittedAt;
    switch (r.status) {
      case RegistrationStatus.confirmed:
        out.add(
          AppNotification(
            id: 'reg-ok-${r.id.value}',
            kind: NotificationKind.registrationConfirmed,
            title: 'Registration confirmed',
            body:
                '$center confirmed your registration. You can now book '
                'classes there.',
            at: at,
            registrationId: r.id,
          ),
        );
      case RegistrationStatus.rejected:
        out.add(
          AppNotification(
            id: 'reg-no-${r.id.value}',
            kind: NotificationKind.registrationRejected,
            title: 'Registration not approved',
            body: r.decisionReason ?? '$center did not approve it.',
            at: at,
            registrationId: r.id,
          ),
        );
      case RegistrationStatus.pending:
        if (r.correctionRequested) {
          out.add(
            AppNotification(
              id: 'reg-fix-${r.id.value}',
              kind: NotificationKind.registrationCorrection,
              title: 'Please correct your registration',
              body: r.correctionMessage!,
              at: r.submittedAt,
              registrationId: r.id,
            ),
          );
        }
      case RegistrationStatus.canceled:
        break;
    }
  }
  for (final d in bookings) {
    final b = d.booking;
    final name = groups[b.groupId]?.title ?? 'your class';
    final period = d.period.label;
    switch (d.view) {
      case BookingView.confirmed:
        out.add(
          AppNotification(
            id: 'book-ok-${b.id.value}',
            kind: NotificationKind.bookingConfirmed,
            title: 'Booking confirmed',
            body: '$name, $period, is confirmed.',
            at: b.decidedAt ?? b.requestedAt,
            bookingId: b.id,
          ),
        );
        final next = _nextSession(d.sessions, now);
        if (next != null &&
            next.startsAt.difference(now) <= const Duration(hours: 24)) {
          out.add(
            AppNotification(
              id: 'remind-${b.id.value}-${next.date.day}-${next.date.month}',
              kind: NotificationKind.lectureReminder,
              title: 'Lecture soon',
              body: '$name starts within 24 hours.',
              at: next.startsAt.subtract(const Duration(hours: 24)),
              bookingId: b.id,
            ),
          );
        }
      case BookingView.rejected:
        out.add(
          AppNotification(
            id: 'book-no-${b.id.value}',
            kind: NotificationKind.bookingRejected,
            title: 'Booking not approved',
            body: b.reason ?? '$name was not approved.',
            at: b.decidedAt ?? b.requestedAt,
            bookingId: b.id,
          ),
        );
      case BookingView.canceled:
        if (b.endedBy == EndedBy.center || b.endedBy == EndedBy.system) {
          out.add(
            AppNotification(
              id: 'book-x-${b.id.value}',
              kind: NotificationKind.bookingCanceled,
              title: 'Booking canceled by the center',
              body: b.reason ?? '$name was canceled.',
              at: b.decidedAt ?? b.requestedAt,
              bookingId: b.id,
            ),
          );
        }
      case BookingView.awaiting:
        final left = b.holdEndsAt.difference(now);
        if (left > Duration.zero && left <= const Duration(hours: 12)) {
          out.add(
            AppNotification(
              id: 'hold-${b.id.value}',
              kind: NotificationKind.holdEnding,
              title: 'Your request is about to expire',
              body:
                  '$name has not been confirmed yet. Your place is held '
                  'for ${left.inHours + 1} more hour(s).',
              at: now,
              bookingId: b.id,
            ),
          );
        }
      case BookingView.expired:
      case BookingView.completed:
        break;
    }
  }
  out.sort((a, b) => b.at.compareTo(a.at));
  return out;
}

PeriodSession? _nextSession(List<PeriodSession> sessions, DateTime now) {
  for (final s in sessions) {
    if (s.startsAt.isAfter(now)) return s;
  }
  return null;
}

String _when(CalendarDate d, ClockTime t) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final weekday = DateTime.utc(d.year, d.month, d.day).weekday;
  final hh = t.hour.toString().padLeft(2, '0');
  final mm = t.minute.toString().padLeft(2, '0');
  return '${days[weekday - 1]} ${d.day} ${months[d.month - 1]}, $hh:$mm';
}
