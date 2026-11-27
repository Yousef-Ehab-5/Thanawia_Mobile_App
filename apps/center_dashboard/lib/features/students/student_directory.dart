import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/registration.dart';

import 'package:thanawia_center_dashboard/features/console/center_view.dart';

// The center's students, derived from the registrations and bookings the
// center already reads (RLS: its own only). Nothing new is fetched or stored.

final class StudentRow {
  const StudentRow({
    required this.name,
    required this.registration,
    required this.bookings,
  });

  final String name;

  /// The latest registration at this center, if any.
  final Registration? registration;
  final List<CenterBooking> bookings;

  int count(BookingView view) => bookings.where((b) => b.view == view).length;
}

/// One row per student, by name; [query] matches the student's or the
/// guardian's name, or a mobile number.
List<StudentRow> studentDirectory(CenterView view, {String query = ''}) {
  // view.registrations is newest first: the first one seen is the latest.
  final latest = <Object, Registration>{};
  for (final r in view.registrations) {
    latest.putIfAbsent(r.studentId, () => r);
  }
  final bookings = <Object, List<CenterBooking>>{};
  final names = <Object, String>{};
  for (final b in view.bookings) {
    final id = b.details.booking.studentId;
    (bookings[id] ??= []).add(b);
    names.putIfAbsent(id, () => b.studentName);
  }
  final ids = {...latest.keys, ...bookings.keys};
  final q = query.trim().toLowerCase();
  bool matches(StudentRow s) {
    if (q.isEmpty) return true;
    final f = s.registration?.form;
    return [
      s.name,
      f?.guardianName,
      f?.guardianPhone,
      f?.studentPhone,
    ].any((v) => v != null && v.toLowerCase().contains(q));
  }

  return [
      for (final id in ids)
        StudentRow(
          name: latest[id]?.form.studentName ?? names[id] ?? 'Student',
          registration: latest[id],
          bookings: bookings[id] ?? const [],
        ),
    ].where(matches).toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}
