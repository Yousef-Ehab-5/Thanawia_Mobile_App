import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/features/schedule/lecture_tile.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_format.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

/// The teacher's day at a glance, all from the server (teacher_overview).
/// Students are unique accounts; enrollments are confirmed bookings.
class OverviewPage extends ConsumerWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(overviewProvider);
    return AsyncBody(
      value: overview,
      what: 'your overview',
      onRetry: () => ref.invalidate(overviewProvider),
      builder: (o) => PageBody(
        children: [
          Wrap(
            spacing: AppSpacing.s16,
            runSpacing: AppSpacing.s16,
            children: [
              StatTile(
                icon: Icons.school_outlined,
                value: '${o.activeStudents}',
                label: 'Confirmed students',
                note: 'Unique students in current and upcoming periods',
              ),
              StatTile(
                icon: Icons.event_seat_outlined,
                value: '${o.activeEnrollments}',
                label: 'Confirmed enrollments',
                note: 'One per student and booking period',
              ),
              StatTile(
                icon: Icons.groups_outlined,
                value: '${o.groupsListed}',
                label: 'Groups listed',
              ),
              StatTile(
                icon: Icons.apartment_outlined,
                value: '${o.centersActive}',
                label: 'Centers',
              ),
              StatTile(
                icon: Icons.mail_outline,
                value: '${o.invitationsPending}',
                label: 'Center requests waiting',
              ),
              StatTile(
                icon: Icons.calendar_month_outlined,
                value: '${o.lecturesNext7Days}',
                label: 'Lectures in the next 7 days',
              ),
            ],
          ),
          const SectionTitle('Upcoming lectures'),
          AppCard(
            child: o.nextLectures.isEmpty
                ? const Text('No lectures in the next two weeks.')
                : Column(
                    children: [
                      for (final l in o.nextLectures.take(6))
                        LectureTile(l, showDate: true),
                    ],
                  ),
          ),
          const SectionTitle('Class occupancy'),
          AppCard(
            child: o.periods.isEmpty
                ? const Text('No current or upcoming booking periods.')
                : Column(
                    children: [for (final p in o.periods) PeriodFillRow(p)],
                  ),
          ),
          const SectionTitle('New enrollments, last 8 weeks'),
          AppCard(child: TrendBars(o.trend)),
          const SectionTitle('Recent notifications'),
          AppCard(
            child: o.recent.isEmpty
                ? const Text('Nothing new yet.')
                : Column(
                    children: [
                      for (final e in o.recent)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(eventText(e).$1),
                          subtitle: Text(eventText(e).$2),
                          trailing: Text(
                            fmtInstant(e.at),
                            style: context.appText.caption.copyWith(
                              color: context.appColors.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
