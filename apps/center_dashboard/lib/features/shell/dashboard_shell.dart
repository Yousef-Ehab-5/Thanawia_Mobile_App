import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/features/activity/center_activity.dart';
import 'package:thanawia_center_dashboard/features/activity/notifications_page.dart';
import 'package:thanawia_center_dashboard/features/attendance/attendance_page.dart';
import 'package:thanawia_center_dashboard/features/bookings/booking_requests_page.dart';
import 'package:thanawia_center_dashboard/features/branches/branches_page.dart';
import 'package:thanawia_center_dashboard/features/classes/classes_page.dart';
import 'package:thanawia_center_dashboard/features/console/center_view.dart';
import 'package:thanawia_center_dashboard/features/console/console_notifier.dart';
import 'package:thanawia_center_dashboard/features/join/join_center.dart';
import 'package:thanawia_center_dashboard/features/overview/overview_page.dart';
import 'package:thanawia_center_dashboard/features/registrations/registrations_page.dart';
import 'package:thanawia_center_dashboard/features/reports/reports_page.dart';
import 'package:thanawia_center_dashboard/features/schedule/schedule_page.dart';
import 'package:thanawia_center_dashboard/features/setup/setup_notifier.dart';
import 'package:thanawia_center_dashboard/features/students/students_page.dart';
import 'package:thanawia_center_dashboard/features/team/profile_page.dart';
import 'package:thanawia_center_dashboard/features/team/staff_page.dart';
import 'package:thanawia_center_dashboard/features/team/teachers_page.dart';
import 'package:thanawia_center_dashboard/features/team/team_notifier.dart';
import 'package:thanawia_dashboard_kit/brand_mark.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';

/// The dashboard's sections. Only what works against the server is listed;
/// later sections arrive with their features (no placeholder pages).
enum DashboardSection {
  overview('Overview', Icons.dashboard_outlined, Icons.dashboard),
  bookings('Booking requests', Icons.event_seat_outlined, Icons.event_seat),
  registrations(
    'Registrations',
    Icons.assignment_ind_outlined,
    Icons.assignment_ind,
  ),
  students('Students', Icons.school_outlined, Icons.school),
  teachers('Teachers', Icons.co_present_outlined, Icons.co_present),
  branches(
    'Branches',
    Icons.store_mall_directory_outlined,
    Icons.store_mall_directory,
  ),
  classes('Classes and groups', Icons.groups_outlined, Icons.groups),
  schedule('Schedule', Icons.calendar_month_outlined, Icons.calendar_month),
  attendance('Check-in', Icons.qr_code_scanner_outlined, Icons.qr_code_scanner),
  reports('Reports', Icons.insights_outlined, Icons.insights),
  notifications(
    'Notifications',
    Icons.notifications_none_outlined,
    Icons.notifications,
  ),
  staff('Staff', Icons.badge_outlined, Icons.badge, ownerOnly: true),
  profile(
    'Center profile',
    Icons.storefront_outlined,
    Icons.storefront,
    ownerOnly: true,
  );

  const DashboardSection(
    this.label,
    this.icon,
    this.selectedIcon, {
    this.ownerOnly = false,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// Shown to the center's owners only (the server refuses staff anyway).
  final bool ownerOnly;

  /// The sections a member with [role] sees, in order.
  static List<DashboardSection> forRole(String role) => [
    for (final s in values)
      if (!s.ownerOnly || role == 'center_owner') s,
  ];
}

final dashboardSectionProvider =
    NotifierProvider<DashboardSectionNotifier, DashboardSection>(
      DashboardSectionNotifier.new,
    );

class DashboardSectionNotifier extends Notifier<DashboardSection> {
  @override
  DashboardSection build() => DashboardSection.overview;

  void open(DashboardSection section) => state = section;
}

/// Desktop: an extended sidebar. Tablet: a compact rail. Phone: a drawer
/// (too many sections for a bottom bar).
class DashboardShell extends ConsumerWidget {
  const DashboardShell({required this.centers, super.key});

  final List<CenterAccess> centers;

  static const double wide = 1100;
  static const double medium = 720;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(selectedCenterProvider);
    final center = centers.firstWhere(
      (c) => c.centerId == chosen,
      orElse: () => centers.first,
    );
    final sections = DashboardSection.forRole(center.role);
    final asked = ref.watch(dashboardSectionProvider);
    // A section of another role (after switching centers) falls back.
    final section = sections.contains(asked)
        ? asked
        : DashboardSection.overview;
    final console = ref.watch(consoleProvider);
    final view = console.whenOrNull(
      data: (c) => CenterView.of(c, center.centerId),
    );
    final width = MediaQuery.sizeOf(context).width;
    final content = _SectionBody(section: section, center: center);
    final badges = {
      DashboardSection.bookings: view?.pendingBookings ?? 0,
      DashboardSection.registrations: view?.pendingRegistrations ?? 0,
    };
    void open(int i) =>
        ref.read(dashboardSectionProvider.notifier).open(sections[i]);

    final phone = width < medium;
    final page = Column(
      children: [
        _TopBar(
          centers: centers,
          center: center,
          section: section,
          menu: phone,
        ),
        const Divider(height: 1),
        Expanded(child: content),
      ],
    );

    if (!phone) {
      return Scaffold(
        backgroundColor: context.appColors.surfaceMuted,
        body: Row(
          children: [
            // Scrollable when the sections do not fit the window's height.
            LayoutBuilder(
              builder: (context, constraint) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraint.maxHeight),
                  child: IntrinsicHeight(
                    child: NavigationRail(
                      extended: width >= wide,
                      minExtendedWidth: 248,
                      backgroundColor: Colors.white,
                      selectedIndex: sections.indexOf(section),
                      onDestinationSelected: open,
                      labelType: width >= wide
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      leading: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.s16,
                        ),
                        child: width >= wide
                            ? const SizedBox(
                                width: 216,
                                child: BrandMark(subtitle: 'Center Dashboard'),
                              )
                            : Icon(
                                Icons.menu_book_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                      ),
                      destinations: [
                        for (final s in sections)
                          NavigationRailDestination(
                            icon: _Badged(
                              count: badges[s] ?? 0,
                              child: Icon(s.icon),
                            ),
                            selectedIcon: _Badged(
                              count: badges[s] ?? 0,
                              child: Icon(s.selectedIcon),
                            ),
                            label: Text(s.label),
                          ),
                      ],
                    ),
                  ),
                ),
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
        selectedIndex: sections.indexOf(section),
        onDestinationSelected: (i) {
          open(i);
          Navigator.of(context).pop();
        },
        children: [
          const Padding(
            padding: EdgeInsets.all(AppSpacing.s24),
            child: BrandMark(subtitle: 'Center Dashboard'),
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
    required this.centers,
    required this.center,
    required this.section,
    required this.menu,
  });

  final List<CenterAccess> centers;
  final CenterAccess center;
  final DashboardSection section;

  /// Phone: a button that opens the sections drawer.
  final bool menu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(consoleProvider.notifier);
    ref.watch(consoleProvider);
    final updated = notifier.updatedAt;
    final accounts = ref.read(dashboardAccountRepositoryProvider);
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
                      if (centers.length == 1)
                        Text(
                          '${center.centerName} · ${center.roleLabel}',
                          style: context.appText.caption.copyWith(
                            color: context.appColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            // Wraps on a phone instead of running off the screen.
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.s4,
              children: [
                if (centers.length > 1)
                  DropdownButton<String>(
                    value: center.centerId,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final c in centers)
                        DropdownMenuItem(
                          value: c.centerId,
                          child: Text('${c.centerName} · ${c.roleLabel}'),
                        ),
                    ],
                    onChanged: (id) {
                      if (id != null) {
                        ref.read(selectedCenterProvider.notifier).select(id);
                      }
                    },
                  ),
                if (notifier.live)
                  Semantics(
                    label: 'Live updates on',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.circle,
                          size: 10,
                          color: context.appColors.success,
                        ),
                        const SizedBox(width: AppSpacing.s4),
                        Text(
                          'Live',
                          style: context.appText.caption.copyWith(
                            color: context.appColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (updated != null)
                  Text(
                    'Updated ${fmtInstant(updated).split(', ').last}',
                    style: context.appText.caption.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  // Everything shown is read again: requests and seats, and
                  // the classes, branches, teachers and staff of the center.
                  onPressed: () {
                    ref
                      ..invalidate(centerSetupProvider(center.centerId))
                      ..invalidate(centerTeamProvider(center.centerId));
                    unawaited(notifier.refresh());
                  },
                ),
                PopupMenuButton<String>(
                  tooltip: 'Account',
                  icon: const Icon(Icons.account_circle_outlined),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      enabled: false,
                      child: Text(accounts.email ?? 'Signed in'),
                    ),
                    const PopupMenuItem(
                      value: 'join',
                      child: Text('Join a center with a code'),
                    ),
                    const PopupMenuItem(
                      value: 'sign-out',
                      child: Text('Sign out'),
                    ),
                  ],
                  onSelected: (value) {
                    if (value == 'join') unawaited(joinCenterWithCode(context));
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

class _SectionBody extends ConsumerWidget {
  const _SectionBody({required this.section, required this.center});

  final DashboardSection section;
  final CenterAccess center;

  /// The pages that read the center's own record.
  static const _needRecord = {
    DashboardSection.teachers,
    DashboardSection.staff,
    DashboardSection.profile,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Not a connection problem, so no "try again": it could never succeed.
    if (center.hidden && _needRecord.contains(section)) {
      return const CenteredPanel(
        child: AppStateView(
          icon: Icons.visibility_off_outlined,
          title: 'Hidden test center',
          message:
              'This test record is hidden in real-catalog mode, so there is '
              'nothing to manage on this page.',
        ),
      );
    }
    final console = ref.watch(consoleProvider);
    return switch (console) {
      AsyncData(:final value) => switch (section) {
        DashboardSection.overview => OverviewPage(
          view: CenterView.of(value, center.centerId),
        ),
        DashboardSection.bookings => BookingRequestsPage(
          view: CenterView.of(value, center.centerId),
        ),
        DashboardSection.registrations => RegistrationsPage(
          view: CenterView.of(value, center.centerId),
          centerId: center.centerId,
          canEdit: center.role == 'center_owner',
        ),
        DashboardSection.students => StudentsPage(
          view: CenterView.of(value, center.centerId),
        ),
        DashboardSection.teachers => TeachersPage(center: center),
        DashboardSection.branches => BranchesPage(
          centerId: center.centerId,
          canEdit: center.role == 'center_owner',
        ),
        DashboardSection.classes => ClassesPage(
          centerId: center.centerId,
          view: CenterView.of(value, center.centerId),
        ),
        DashboardSection.schedule => SchedulePage(centerId: center.centerId),
        DashboardSection.attendance => AttendancePage(center: center),
        DashboardSection.reports => ReportsPage(centerId: center.centerId),
        DashboardSection.notifications => NotificationsPage(
          view: CenterView.of(value, center.centerId),
          now: value.now,
          onOpen: (kind) => ref
              .read(dashboardSectionProvider.notifier)
              .open(
                kind == ActivityKind.registrationSent ||
                        kind == ActivityKind.registrationCorrected
                    ? DashboardSection.registrations
                    : DashboardSection.bookings,
              ),
        ),
        DashboardSection.staff => StaffPage(center: center),
        DashboardSection.profile => ProfilePage(center: center),
      },
      AsyncError(:final error) => CenteredPanel(
        child: AppStateView(
          icon: Icons.cloud_off_outlined,
          title: error is LoadFailure && error.offline
              ? 'You\'re offline'
              : 'We couldn\'t load your center',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(consoleProvider),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
