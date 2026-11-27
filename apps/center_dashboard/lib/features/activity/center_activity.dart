import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/registration.dart';

import 'package:thanawia_center_dashboard/features/console/center_view.dart';

// The center's notifications: what happened recently, derived from the
// registrations and bookings it already reads (nothing stored, nothing sent).

enum ActivityKind {
  bookingRequested,
  holdEndingSoon,
  holdExpired,
  bookingCanceledByStudent,
  registrationSent,
  registrationCorrected,
  registrationCanceled,
}

final class Activity {
  const Activity({
    required this.kind,
    required this.at,
    required this.title,
    required this.detail,
  });

  final ActivityKind kind;
  final DateTime at;
  final String title;
  final String detail;

  /// Needs a decision from the center.
  bool get needsAction => switch (kind) {
    ActivityKind.bookingRequested ||
    ActivityKind.holdEndingSoon ||
    ActivityKind.registrationSent ||
    ActivityKind.registrationCorrected => true,
    _ => false,
  };
}

/// The last [days] days at [now], newest first. A waiting request whose hold
/// ends within 12 hours is flagged; an expired hold is reported as missed,
/// never as waiting.
List<Activity> centerActivity(
  CenterView view, {
  required DateTime now,
  int days = 14,
}) {
  final since = now.subtract(Duration(days: days));
  final out = <Activity>[];
  for (final b in view.bookings) {
    final booking = b.details.booking;
    final what = '${b.classTitle} · ${b.details.period.label}';
    switch (b.view) {
      case BookingView.awaiting:
        final left = booking.holdEndsAt.difference(now);
        out.add(
          left <= const Duration(hours: 12)
              ? Activity(
                  kind: ActivityKind.holdEndingSoon,
                  at: booking.requestedAt,
                  title:
                      '${b.studentName}\'s request ends in '
                      '${left.inHours < 1 ? 'less than an hour' : '${left.inHours} h'}',
                  detail: '$what. Decide before the hold ends.',
                )
              : Activity(
                  kind: ActivityKind.bookingRequested,
                  at: booking.requestedAt,
                  title: '${b.studentName} asked for a place',
                  detail: what,
                ),
        );
      case BookingView.expired:
        out.add(
          Activity(
            kind: ActivityKind.holdExpired,
            at: booking.holdEndsAt,
            title: '${b.studentName}\'s request expired without a decision',
            detail: '$what. The seat was released.',
          ),
        );
      case BookingView.canceled when booking.endedBy == EndedBy.student:
        out.add(
          Activity(
            kind: ActivityKind.bookingCanceledByStudent,
            at: booking.decidedAt ?? booking.requestedAt,
            title: '${b.studentName} canceled a booking',
            detail: '$what. The seat was released.',
          ),
        );
      default:
        break;
    }
  }
  for (final r in view.registrations) {
    final name = r.form.studentName;
    if (r.status == RegistrationStatus.pending && !r.correctionRequested) {
      final corrected = r.versionNumber > 1;
      out.add(
        Activity(
          kind: corrected
              ? ActivityKind.registrationCorrected
              : ActivityKind.registrationSent,
          at: corrected ? r.latest.savedAt : r.submittedAt,
          title: corrected
              ? '$name corrected their registration'
              : '$name sent a registration',
          detail: corrected
              ? 'Version ${r.versionNumber} is waiting for your decision.'
              : 'Waiting for your decision.',
        ),
      );
    } else if (r.status == RegistrationStatus.canceled &&
        r.endedBy == EndedBy.student) {
      out.add(
        Activity(
          kind: ActivityKind.registrationCanceled,
          at: r.decidedAt ?? r.submittedAt,
          title: '$name withdrew their registration',
          detail: 'No decision is needed.',
        ),
      );
    }
  }
  return out.where((a) => !a.at.isBefore(since)).toList()
    ..sort((a, b) => b.at.compareTo(a.at));
}
