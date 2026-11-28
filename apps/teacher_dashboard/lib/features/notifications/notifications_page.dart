import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/features/shell/section_links.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_format.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

/// What happened to the teacher's centers, classes, students and lectures
/// (the server's event feed). In the dashboard only: no email or push.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(notificationsProvider);
    return AsyncBody(
      value: events,
      what: 'your notifications',
      onRetry: () => ref.invalidate(notificationsProvider),
      builder: (all) => PageBody(
        children: [
          Text(
            'Shown here only, as they happen. Thanawia sends no email or push '
            'notification for these yet.',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          if (all.isEmpty)
            const EmptyNote(
              icon: Icons.notifications_none_outlined,
              title: 'Nothing yet',
              message:
                  'Center requests, confirmed students and lecture changes '
                  'appear here.',
            )
          else
            AppCard(
              child: Column(
                children: [
                  for (final e in all)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(_icon(e)),
                      title: Text(eventText(e).$1),
                      subtitle: Text('${eventText(e).$2}\n${fmtInstant(e.at)}'),
                      isThreeLine: true,
                      onTap: () => openSectionFor(ref, e.kind),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  IconData _icon(TeacherEvent e) => switch (e.kind) {
    'affiliation_requested' => Icons.mail_outline,
    'affiliation_accepted' ||
    'affiliation_ended' ||
    'affiliation_declined' ||
    'affiliation_withdrawn' => Icons.apartment_outlined,
    'enrollment_confirmed' => Icons.person_add_alt,
    'enrollment_canceled' => Icons.person_remove_outlined,
    'lecture_moved' => Icons.update,
    'lecture_canceled' => Icons.event_busy_outlined,
    _ => Icons.groups_outlined,
  };
}
