import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_dashboard_kit/brand_mark.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_account_repository.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/features/analytics/analytics_page.dart';
import 'package:thanawia_teacher_dashboard/features/attendance/attendance_page.dart';
import 'package:thanawia_teacher_dashboard/features/centers/centers_page.dart';
import 'package:thanawia_teacher_dashboard/features/centers/invitations_page.dart';
import 'package:thanawia_teacher_dashboard/features/classes/classes_page.dart';
import 'package:thanawia_teacher_dashboard/features/notifications/notifications_page.dart';
import 'package:thanawia_teacher_dashboard/features/overview/overview_page.dart';
import 'package:thanawia_teacher_dashboard/features/profile/profile_page.dart';
import 'package:thanawia_teacher_dashboard/features/schedule/schedule_page.dart';
import 'package:thanawia_teacher_dashboard/features/settings/settings_page.dart';
import 'package:thanawia_teacher_dashboard/features/students/students_page.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';

enum TeacherSection {
  overview('Overview', Icons.dashboard_outlined, Icons.dashboard),
  classes('My classes', Icons.groups_outlined, Icons.groups),
  schedule('Schedule', Icons.calendar_month_outlined, Icons.calendar_month),
  students('My students', Icons.school_outlined, Icons.school),
  attendance('Attendance', Icons.how_to_reg_outlined, Icons.how_to_reg),
  centers('My centers', Icons.apartment_outlined, Icons.apartment),
  invitations('Invitations', Icons.mail_outline, Icons.mail),
  analytics('Analytics', Icons.insights_outlined, Icons.insights),
  notifications(
    'Notifications',
    Icons.notifications_none_outlined,
    Icons.notifications,
  ),
  profile('My profile', Icons.badge_outlined, Icons.badge),
  settings('Settings', Icons.settings_outlined, Icons.settings);

  const TeacherSection(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

final teacherSectionProvider =
    NotifierProvider<TeacherSectionNotifier, TeacherSection>(
      TeacherSectionNotifier.new,
    );

class TeacherSectionNotifier extends Notifier<TeacherSection> {
  @override
  TeacherSection build() => TeacherSection.overview;

  void open(TeacherSection section) => state = section;
}

/// Desktop and tablet: a sidebar with labels (it scrolls on short windows).
/// Phone: a drawer.
class TeacherShell extends ConsumerWidget {
  const TeacherShell({required this.teachers, super.key});

  final List<TeacherAccess> teachers;

  static const double wide = 1100;
  static const double medium = 720;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(teacherSectionProvider);
    final width = MediaQuery.sizeOf(context).width;
    final waiting = ref
        .watch(centersProvider)
        .whenOrNull(data: (c) => c.where((a) => a.isPending).length);
    final badges = {TeacherSection.invitations: waiting ?? 0};
    const sections = TeacherSection.values;
    void open(int i) =>
        ref.read(teacherSectionProvider.notifier).open(sections[i]);
    final phone = width < medium;
    final page = Column(
      children: [
        _TopBar(teachers: teachers, section: section, menu: phone),
        const Divider(height: 1),
        Expanded(
          child: _SectionBody(
            section: section,
            hidden:
                (ref.watch(selectedTeacherProvider) ?? teachers.first).hidden,
          ),
        ),
      ],
    );
    if (!phone) {
      return Scaffold(
        backgroundColor: context.appColors.surfaceMuted,
        body: Row(
          children: [
            // Eleven sections: the rail scrolls on short windows.
            _ScrollingRail(
              child: NavigationRail(
                extended: true,
                minExtendedWidth: width >= wide ? 248 : 220,
                backgroundColor: Colors.white,
                selectedIndex: section.index,
                onDestinationSelected: open,
                leading: const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.s16),
                  child: SizedBox(
                    width: 196,
                    child: BrandMark(subtitle: 'Teacher Dashboard'),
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
            child: BrandMark(subtitle: 'Teacher Dashboard'),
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
    required this.teachers,
    required this.section,
    required this.menu,
  });

  final List<TeacherAccess> teachers;
  final TeacherSection section;
  final bool menu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(teacherSyncProvider);
    final teacher = ref.watch(selectedTeacherProvider) ?? teachers.first;
    final accounts = ref.read(teacherAccountRepositoryProvider);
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
                      if (teachers.length == 1)
                        Text(
                          teacher.teacherName,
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
                if (teachers.length > 1)
                  DropdownButton<String>(
                    value: teacher.teacherId,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final t in teachers)
                        DropdownMenuItem(
                          value: t.teacherId,
                          child: Text(t.teacherName),
                        ),
                    ],
                    onChanged: (id) {
                      final t = teachers.where((x) => x.teacherId == id);
                      if (t.isNotEmpty) {
                        ref
                            .read(selectedTeacherProvider.notifier)
                            .choose(t.first);
                      }
                    },
                  ),
                if (sync.live)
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
                else if (sync.updatedAt != null)
                  Text(
                    'Updated ${fmtInstant(sync.updatedAt!).split(', ').last}',
                    style: context.appText.caption.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: () =>
                      ref.read(teacherSyncProvider.notifier).refresh(),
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
                          .read(teacherSectionProvider.notifier)
                          .open(TeacherSection.settings);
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
  const _SectionBody({required this.section, required this.hidden});

  final TeacherSection section;

  /// The selected teacher's record cannot be read (a test record).
  final bool hidden;

  @override
  Widget build(BuildContext context) => switch (section) {
    // Not a connection problem, so no "try again": it could never succeed.
    TeacherSection.profile when hidden => const CenteredPanel(
      child: AppStateView(
        icon: Icons.visibility_off_outlined,
        title: 'Hidden test teacher',
        message:
            'This test record is hidden in real-catalog mode, so there is no '
            'profile to edit.',
      ),
    ),
    TeacherSection.overview => const OverviewPage(),
    TeacherSection.classes => const ClassesPage(),
    TeacherSection.schedule => const SchedulePage(),
    TeacherSection.students => const StudentsPage(),
    TeacherSection.attendance => const AttendancePage(),
    TeacherSection.centers => const CentersPage(),
    TeacherSection.invitations => const InvitationsPage(),
    TeacherSection.analytics => const AnalyticsPage(),
    TeacherSection.notifications => const NotificationsPage(),
    TeacherSection.profile => const ProfilePage(),
    TeacherSection.settings => const SettingsPage(),
  };
}
