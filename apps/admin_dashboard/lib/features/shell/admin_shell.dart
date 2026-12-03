import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/analytics/analytics_page.dart';
import 'package:thanawia_admin_dashboard/features/approvals/approvals_page.dart';
import 'package:thanawia_admin_dashboard/features/attendance/attendance_page.dart';
import 'package:thanawia_admin_dashboard/features/audit/audit_page.dart';
import 'package:thanawia_admin_dashboard/features/bookings/bookings_page.dart';
import 'package:thanawia_admin_dashboard/features/branches/branches_page.dart';
import 'package:thanawia_admin_dashboard/features/catalog/catalog_page.dart';
import 'package:thanawia_admin_dashboard/features/centers/centers_page.dart';
import 'package:thanawia_admin_dashboard/features/classes/classes_page.dart';
import 'package:thanawia_admin_dashboard/features/geography/geography_page.dart';
import 'package:thanawia_admin_dashboard/features/notifications/notifications_page.dart';
import 'package:thanawia_admin_dashboard/features/overview/overview_page.dart';
import 'package:thanawia_admin_dashboard/features/permissions/permissions_page.dart';
import 'package:thanawia_admin_dashboard/features/registrations/registrations_page.dart';
import 'package:thanawia_admin_dashboard/features/settings/settings_page.dart';
import 'package:thanawia_admin_dashboard/features/students/students_page.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/features/teachers/teachers_page.dart';
import 'package:thanawia_dashboard_kit/brand_mark.dart';

/// Desktop and tablet: a sidebar with labels (it scrolls on short windows).
/// Phone: a drawer.
class AdminShell extends ConsumerWidget {
  const AdminShell({required this.identity, super.key});

  final AdminIdentity identity;

  static const double wide = 1100;
  static const double medium = 720;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(adminSectionProvider);
    final width = MediaQuery.sizeOf(context).width;
    final queues = ref.watch(queuesProvider).value;
    final badges = {
      AdminSection.approvals: queues?.reviewCount ?? 0,
      AdminSection.notifications:
          (queues?.invitationsExpiring.length ?? 0) +
          (queues?.requestsWaiting.length ?? 0),
    };
    const sections = AdminSection.values;
    void open(int i) =>
        ref.read(adminSectionProvider.notifier).open(sections[i]);
    final phone = width < medium;
    final page = Column(
      children: [
        _TopBar(identity: identity, section: section, menu: phone),
        const Divider(height: 1),
        Expanded(child: _SectionBody(section: section)),
      ],
    );
    if (!phone) {
      return Scaffold(
        backgroundColor: context.appColors.surfaceMuted,
        body: Row(
          children: [
            _ScrollingRail(
              child: NavigationRail(
                extended: true,
                minExtendedWidth: width >= wide ? 240 : 212,
                backgroundColor: Colors.white,
                selectedIndex: section.index,
                onDestinationSelected: open,
                leading: const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.s16),
                  child: SizedBox(
                    width: 188,
                    child: BrandMark(subtitle: 'Admin Dashboard'),
                  ),
                ),
                destinations: [
                  for (final s in sections)
                    NavigationRailDestination(
                      icon: _Badged(count: badges[s] ?? 0, child: Icon(s.icon)),
                      selectedIcon: _Badged(
                        count: badges[s] ?? 0,
                        child: Icon(s.selectedIcon),
                      ),
                      label: Text(s.label),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: page),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: context.appColors.surfaceMuted,
      body: SafeArea(child: page),
      drawer: NavigationDrawer(
        selectedIndex: section.index,
        onDestinationSelected: (i) {
          open(i);
          Navigator.of(context).pop();
        },
        children: [
          const Padding(
            padding: EdgeInsets.all(AppSpacing.s24),
            child: BrandMark(subtitle: 'Admin Dashboard'),
          ),
          for (final s in sections)
            NavigationDrawerDestination(
              icon: _Badged(count: badges[s] ?? 0, child: Icon(s.icon)),
              selectedIcon: _Badged(
                count: badges[s] ?? 0,
                child: Icon(s.selectedIcon),
              ),
              label: Text(s.label),
            ),
        ],
      ),
    );
  }
}

class _ScrollingRail extends StatelessWidget {
  const _ScrollingRail({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: IntrinsicHeight(child: child),
      ),
    ),
  );
}

class _Badged extends StatelessWidget {
  const _Badged({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      count == 0 ? child : Badge(label: Text('$count'), child: child);
}

class _TopBar extends ConsumerWidget {
  const _TopBar({
    required this.identity,
    required this.section,
    required this.menu,
  });

  final AdminIdentity identity;
  final AdminSection section;
  final bool menu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refreshed = ref.watch(refreshTickProvider).at;
    final accounts = ref.read(adminAccountRepositoryProvider);
    return Material(
      color: Colors.white,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s24,
          vertical: AppSpacing.s12,
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: AppSpacing.s8,
          spacing: AppSpacing.s16,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (menu)
                  IconButton(
                    tooltip: 'Sections',
                    icon: const Icon(Icons.menu),
                    onPressed: () => Scaffold.of(context).openDrawer(),
                  ),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          section.label,
                          style: context.appText.titleLarge,
                        ),
                      ),
                      Text(
                        identity.levelLabel,
                        style: context.appText.caption.copyWith(
                          color: context.appColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.s4,
              children: [
                if (refreshed != null)
                  Text(
                    'Updated ${fmtInstant(refreshed).split(', ').last}',
                    style: context.appText.caption.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: () =>
                      ref.read(refreshTickProvider.notifier).refresh(),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Account',
                  icon: const Icon(Icons.account_circle_outlined),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      enabled: false,
                      child: Text(identity.email ?? 'Signed in'),
                    ),
                    const PopupMenuItem(
                      value: 'settings',
                      child: Text('Settings'),
                    ),
                    const PopupMenuItem(
                      value: 'sign-out',
                      child: Text('Sign out'),
                    ),
                  ],
                  onSelected: (value) {
                    if (value == 'settings') {
                      ref
                          .read(adminSectionProvider.notifier)
                          .open(AdminSection.settings);
                    }
                    if (value == 'sign-out') unawaited(accounts.signOut());
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionBody extends StatelessWidget {
  const _SectionBody({required this.section});

  final AdminSection section;

  @override
  Widget build(BuildContext context) => switch (section) {
    AdminSection.overview => const OverviewPage(),
    AdminSection.students => const StudentsPage(),
    AdminSection.teachers => const TeachersPage(),
    AdminSection.centers => const CentersPage(),
    AdminSection.branches => const BranchesPage(),
    AdminSection.classes => const ClassesPage(),
    AdminSection.registrations => const RegistrationsPage(),
    AdminSection.bookings => const BookingsPage(),
    AdminSection.approvals => const ApprovalsPage(),
    AdminSection.catalog => const CatalogPage(),
    AdminSection.geography => const GeographyPage(),
    AdminSection.attendance => const AttendancePage(),
    AdminSection.analytics => const AnalyticsPage(),
    AdminSection.permissions => const PermissionsPage(),
    AdminSection.audit => const AuditPage(),
    AdminSection.notifications => const NotificationsPage(),
    AdminSection.settings => const SettingsPage(),
  };
}
