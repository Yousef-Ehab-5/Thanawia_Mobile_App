import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia_admin_dashboard/features/bookings/bookings_page.dart';
import 'package:thanawia_admin_dashboard/features/centers/centers_page.dart';
import 'package:thanawia_admin_dashboard/features/registrations/registrations_page.dart';
import 'package:thanawia_admin_dashboard/features/students/students_page.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/features/teachers/teachers_page.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';

/// The sections whose records open in a dialog named by the address.
const adminRecordSections = {
  AdminSection.students,
  AdminSection.teachers,
  AdminSection.centers,
  AdminSection.registrations,
  AdminSection.bookings,
};

/// The details of one record of [section]. The title is read from the record,
/// so it is right after a browser refresh too.
class AdminRecordDialog extends ConsumerWidget {
  const AdminRecordDialog({required this.section, required this.id, super.key});

  final AdminSection section;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, child) = switch (section) {
      AdminSection.students => (
        ref.watch(studentDetailProvider(id)).value?.name ?? 'Student',
        StudentDetailView(id: id),
      ),
      AdminSection.teachers => (
        ref.watch(teacherDetailProvider(id)).value?.name ?? 'Teacher',
        TeacherDetailView(id: id),
      ),
      AdminSection.centers => (
        ref.watch(centerDetailProvider(id)).value?.name ?? 'Center',
        CenterDetailView(id: id),
      ),
      AdminSection.registrations => (
        'Registration',
        RegistrationHistoryView(
          id: id,
          title:
              ref
                  .watch(registrationsProvider)
                  .value
                  ?.rows
                  .where((r) => r.id == id)
                  .map((r) => '${r.studentName} · ${r.centerName}')
                  .firstOrNull ??
              'Registration history',
        ),
      ),
      AdminSection.bookings => ('Booking', BookingDetailView(id: id)),
      _ => ('Record', const SizedBox.shrink()),
    };
    return DetailDialog(title: title, child: child);
  }
}
