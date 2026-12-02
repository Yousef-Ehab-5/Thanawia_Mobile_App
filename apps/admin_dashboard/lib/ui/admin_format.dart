import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/display/proto_format.dart';

// Display-ready words for the Admin Dashboard (English, Cairo times).

/// "Sun 6 Dec, 4:00 PM" or "—".
String when(DateTime? instant) => instant == null ? '—' : fmtInstant(instant);

String day(CalendarDate? d) => d == null ? '—' : fmtDateYear(d);

String dateRange(CalendarDate a, CalendarDate b) =>
    '${fmtDateYear(a)} to ${fmtDateYear(b)}';

/// "to_verify" → "To verify".
String words(String key) {
  final s = key.replaceAll('_', ' ');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// A listing status of a center, a teacher, a branch or a class.
String listingLabel(String status) => switch (status) {
  'published' => 'Listed',
  'unlisted' => 'Unlisted',
  'draft' => 'Draft',
  _ => words(status),
};

String verificationLabel(String status) => switch (status) {
  'pending' => 'To verify',
  'verified' => 'Verified',
  'rejected' => 'Verification rejected',
  _ => words(status),
};

String roleLabel(String role) => switch (role) {
  'center_owner' => 'Center owner',
  'center_staff' => 'Center staff',
  'teacher' => 'Teacher',
  'thanawia_admin' => 'Administrator',
  'center_representative' => 'Center representative',
  _ => words(role),
};

String grantLabel(String role, String? level) => role == 'thanawia_admin'
    ? (level == 'owner' ? 'Platform owner' : 'Administrator staff')
    : roleLabel(role);

/// A booking as the server reads it now.
String bookingLabel(String status) => switch (status) {
  'pending' => 'Waiting for the center',
  'confirmed' => 'Confirmed',
  'rejected' => 'Rejected',
  'canceled' => 'Canceled',
  'expired' => 'Expired',
  _ => words(status),
};

String registrationLabel(String status) => switch (status) {
  'pending' => 'Waiting for the center',
  'confirmed' => 'Confirmed',
  'rejected' => 'Rejected',
  'canceled' => 'Canceled',
  _ => words(status),
};

String invitationLabel(String status) => switch (status) {
  'pending' => 'Open',
  'accepted' => 'Accepted',
  'revoked' => 'Revoked',
  'expired' => 'Expired',
  _ => words(status),
};

String affiliationLabel(String status) => switch (status) {
  'pending' => 'Asked, waiting',
  'active' => 'Teaching there',
  'declined' => 'Declined',
  'withdrawn' => 'Withdrawn',
  'ended' => 'Ended',
  _ => words(status),
};

String endedByLabel(String? endedBy) => switch (endedBy) {
  'student' => 'the student',
  'center' => 'the center',
  'system' => 'Thanawia',
  _ => '—',
};

String paymentLabel(String? status) => switch (status) {
  'not_applicable' || null => 'No payment in Thanawia',
  'due' => 'Due at the center',
  'partial' => 'Partly received by the center',
  'received' => 'Received by the center',
  _ => words(status),
};

/// "83%" or "—" when there is nothing to divide.
String percent(double? rate) => rate == null ? '—' : '${(rate * 100).round()}%';

/// "3 of 25" style counts for lists.
String countLine(int n, String one, String many) =>
    n == 1 ? '1 $one' : '$n $many';

/// The words of an audit action.
String auditAction(String action, String entity) =>
    '${words(action)} · ${words(entity)}';
