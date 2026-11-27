import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';

/// One booking as the center sees it: the request, its class and the student's
/// name from the registration at this center (the only student details a
/// center holds).
final class CenterBooking {
  const CenterBooking({
    required this.details,
    required this.group,
    required this.studentName,
  });

  final BookingDetails details;
  final GroupSummary? group;
  final String studentName;

  BookingView get view => details.view;
  String get classTitle => group?.title ?? 'Class';
  String get where => group?.whereLabel ?? '';
}

/// The console narrowed to one center: what its pages list and count. Pure
/// Dart, derived on every read (nothing stored twice).
final class CenterView {
  CenterView._(this.bookings, this.registrations, this.periods);

  factory CenterView.of(StaffConsole console, String centerId) {
    final center = CenterId(centerId);
    final registrations = [
      for (final r in console.registrations)
        if (r.centerId == center) r,
    ]..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    final names = <StudentId, String>{
      for (final r in registrations.reversed) r.studentId: r.form.studentName,
    };
    final bookings =
        [
          for (final d in console.bookings)
            if (console.groups[d.booking.groupId]?.centerId == center)
              CenterBooking(
                details: d,
                group: console.groups[d.booking.groupId],
                studentName: names[d.booking.studentId] ?? 'Student',
              ),
        ]..sort(
          (a, b) => b.details.booking.requestedAt.compareTo(
            a.details.booking.requestedAt,
          ),
        );
    final periods = [
      for (final p in console.periods)
        if (p.group.centerId == center) p,
    ];
    return CenterView._(bookings, registrations, periods);
  }

  final List<CenterBooking> bookings;
  final List<Registration> registrations;
  final List<StaffPeriodRow> periods;

  List<CenterBooking> bookingsIn(BookingView? view) => [
    for (final b in bookings)
      if (view == null || b.view == view) b,
  ];

  int countBookings(BookingView view) =>
      bookings.where((b) => b.view == view).length;

  List<Registration> registrationsIn(RegistrationStatus? status) => [
    for (final r in registrations)
      if (status == null || r.status == status) r,
  ];

  int countRegistrations(RegistrationStatus status) =>
      registrations.where((r) => r.status == status).length;

  int get pendingBookings => countBookings(BookingView.awaiting);
  int get pendingRegistrations =>
      countRegistrations(RegistrationStatus.pending);
}
