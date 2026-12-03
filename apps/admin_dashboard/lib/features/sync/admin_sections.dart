import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The sections of the dashboard, in sidebar order. Pages open another
/// section by this id (pages never import each other or the shell).
enum AdminSection {
  overview('Overview', Icons.dashboard_outlined, Icons.dashboard),
  students('Students', Icons.school_outlined, Icons.school),
  teachers('Teachers', Icons.person_outline, Icons.person),
  centers('Centers', Icons.apartment_outlined, Icons.apartment),
  branches('Branches', Icons.place_outlined, Icons.place),
  classes('Classes', Icons.groups_outlined, Icons.groups),
  registrations('Registrations', Icons.assignment_outlined, Icons.assignment),
  bookings('Bookings', Icons.event_seat_outlined, Icons.event_seat),
  attendance('Attendance', Icons.how_to_reg_outlined, Icons.how_to_reg),
  approvals('Approvals', Icons.fact_check_outlined, Icons.fact_check),
  catalog('Catalog', Icons.category_outlined, Icons.category),
  geography('Geography', Icons.public_outlined, Icons.public),
  analytics('Analytics', Icons.insights_outlined, Icons.insights),
  permissions(
    'Permissions',
    Icons.admin_panel_settings_outlined,
    Icons.admin_panel_settings,
  ),
  audit('Audit logs', Icons.history_outlined, Icons.history),
  notifications(
    'Notifications',
    Icons.notifications_none_outlined,
    Icons.notifications,
  ),
  settings('Settings', Icons.settings_outlined, Icons.settings);

  const AdminSection(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

final adminSectionProvider =
    NotifierProvider<AdminSectionNotifier, AdminSection>(
      AdminSectionNotifier.new,
    );

class AdminSectionNotifier extends Notifier<AdminSection> {
  @override
  AdminSection build() => AdminSection.overview;

  void open(AdminSection section) => state = section;
}
