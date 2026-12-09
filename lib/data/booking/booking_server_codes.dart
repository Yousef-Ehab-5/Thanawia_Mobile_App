import 'package:thanawia/data/booking/booking_rules.dart';
import 'package:thanawia/data/registration/registration_rules.dart';

/// The answers of the database functions for registration and booking
/// (`supabase/migrations/…_registration_booking.sql`), as the app's own types.
///
/// The server answers with a small JSON object such as
/// `{"outcome": "refused", "reason": "no_seats"}`. Every `reason` the SQL can
/// return has exactly one meaning here; a test reads the migration and fails if a
/// code exists on one side only, so the database and the app cannot drift apart.

/// `request_booking` refusals (and `period_availability` codes).
BookingRefusal? bookingRefusalFromCode(String code) => switch (code) {
  'not_enabled' => BookingRefusal.notEnabled,
  'registration_required' => BookingRefusal.registrationRequired,
  'registration_not_approved' => BookingRefusal.registrationNotApproved,
  'already_booked' => BookingRefusal.alreadyBooked,
  'overlapping' => BookingRefusal.overlapping,
  'availability_not_confirmed' => BookingRefusal.availabilityNotConfirmed,
  'not_open_yet' => BookingRefusal.notOpenYet,
  'joining_closed' => BookingRefusal.joiningClosed,
  'ended' => BookingRefusal.periodEnded,
  'closed_by_center' => BookingRefusal.closedByCenter,
  'no_seats' => BookingRefusal.noSeats,
  'terms_changed' => BookingRefusal.termsChanged,
  'period_not_found' || 'not_found' => BookingRefusal.periodNotFound,
  _ => null,
};

/// Refusals of the registration functions (submit, edit, contact, correction,
/// cancel, and the center's decisions).
RegistrationRefusal? registrationRefusalFromCode(String code) => switch (code) {
  'center_not_enabled' => RegistrationRefusal.centerNotEnabled,
  'window_closed' => RegistrationRefusal.windowClosed,
  'already_active' => RegistrationRefusal.alreadyActive,
  'submission_limit_reached' => RegistrationRefusal.submissionLimitReached,
  'invalid_form' => RegistrationRefusal.invalidForm,
  'consent_missing' => RegistrationRefusal.consentMissing,
  'not_found' => RegistrationRefusal.notFound,
  'not_pending' => RegistrationRefusal.notPending,
  'reason_required' => RegistrationRefusal.reasonRequired,
  'not_confirmed' => RegistrationRefusal.notConfirmed,
  'version_conflict' => RegistrationRefusal.versionConflict,
  'correction_pending' => RegistrationRefusal.correctionPending,
  _ => null,
};

/// `decide_booking` refusals.
ConfirmRefusal? confirmRefusalFromCode(String code) => switch (code) {
  'not_pending' => ConfirmRefusal.notPending,
  'expired' => ConfirmRefusal.expired,
  'registration_not_confirmed' => ConfirmRefusal.registrationNotConfirmed,
  'not_found' => ConfirmRefusal.notFound,
  'no_seats' => ConfirmRefusal.noSeats,
  'reason_required' => ConfirmRefusal.reasonRequired,
  _ => null,
};

/// `cancel_booking`: canceled, refused, or "contact the center" with a reason.
sealed class CancelAnswer {
  const CancelAnswer();
}

final class CancelDone extends CancelAnswer {
  const CancelDone();
}

final class CancelNeedsCenter extends CancelAnswer {
  const CancelNeedsCenter(this.reason);
  final ContactReason reason;
}

final class CancelNotPossible extends CancelAnswer {
  const CancelNotPossible();
}

/// Reads a `cancel_booking` answer; `null` when it is not one the app knows.
CancelAnswer? cancelAnswerFromJson(Map<String, Object?> json) {
  switch (json['outcome']) {
    case 'canceled':
      return const CancelDone();
    case 'contact_center':
      return switch (json['reason']) {
        'period_started' => const CancelNeedsCenter(
          ContactReason.periodStarted,
        ),
        'deadline_passed' => const CancelNeedsCenter(
          ContactReason.deadlinePassed,
        ),
        _ => null,
      };
    case 'refused':
      return json['reason'] == 'not_cancelable' || json['reason'] == 'not_found'
          ? const CancelNotPossible()
          : null;
    default:
      return null;
  }
}
