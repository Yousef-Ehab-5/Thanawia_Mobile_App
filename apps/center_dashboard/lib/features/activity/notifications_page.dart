import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/features/activity/center_activity.dart';
import 'package:thanawia_center_dashboard/features/console/center_view.dart';
import 'package:thanawia_center_dashboard/ui/page_body.dart';

/// Notifications (Phase 4E): what happened at the center in the last 14 days,
/// newest first, from the same records as the other pages. Items that need a
/// decision open the page where it is taken.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({
    required this.view,
    required this.now,
    required this.onOpen,
    super.key,
  });

  final CenterView view;
  final DateTime now;

  /// Opens the page where [ActivityKind] is decided.
  final ValueChanged<ActivityKind> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = centerActivity(view, now: now);
    return PageBody(
      children: [
        Text(
          'The last 14 days. Requests and registrations that need a '
          'decision open their page.',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        if (items.isEmpty)
          const AppStateView(
            icon: Icons.notifications_none_outlined,
            title: 'Nothing new',
            message:
                'New requests, registrations and cancellations appear here.',
          )
        else
          AppCard(
            child: Column(
              children: [
                for (final a in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _icon(a.kind),
                      color: switch (a.kind) {
                        ActivityKind.holdEndingSoon ||
                        ActivityKind.holdExpired => context.appColors.warning,
                        _ => Theme.of(context).colorScheme.primary,
                      },
                    ),
                    title: Text(a.title),
                    subtitle: Text('${a.detail}\n${fmtInstant(a.at)}'),
                    isThreeLine: true,
                    trailing: a.needsAction
                        ? const Icon(Icons.chevron_right)
                        : null,
                    onTap: a.needsAction ? () => onOpen(a.kind) : null,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

IconData _icon(ActivityKind kind) => switch (kind) {
  ActivityKind.bookingRequested => Icons.event_seat_outlined,
  ActivityKind.holdEndingSoon => Icons.hourglass_bottom_outlined,
  ActivityKind.holdExpired => Icons.timer_off_outlined,
  ActivityKind.bookingCanceledByStudent => Icons.event_busy_outlined,
  ActivityKind.registrationSent => Icons.assignment_ind_outlined,
  ActivityKind.registrationCorrected => Icons.edit_note_outlined,
  ActivityKind.registrationCanceled => Icons.assignment_return_outlined,
};
