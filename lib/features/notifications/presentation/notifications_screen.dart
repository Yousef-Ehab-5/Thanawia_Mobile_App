import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/notification_rules.dart';
import 'package:thanawia/data/booking/notifications_repository.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/notification_feed.dart';
import 'package:thanawia/display/proto_format.dart';

/// The in-app notification feed (R5, prototype): decisions on registrations and
/// bookings, holds about to end, and lecture reminders. Demo: nothing is pushed
/// to the phone; this list is all there is.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  void _markSeen(int count) {
    // Opening the feed marks what is in it as seen (after this frame).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(seenNotificationsProvider.notifier).seen(count);
    });
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(notificationFeedProvider);
    final reminders = ref.watch(remindersEnabledProvider);
    return AppPage(
      title: 'Notifications',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/schedule');
        }
      },
      children: [
        const AppHeading('Notifications'),
        const SizedBox(height: AppSpacing.s8),
        const AppMessageBanner(
          message:
              'Demo: these are in-app only. No push notification is sent to '
              'your phone.',
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: reminders,
          onChanged: (v) =>
              ref.read(remindersEnabledProvider.notifier).set(enabled: v),
          title: Text('Lecture reminders', style: context.appText.labelLarge),
        ),
        const SizedBox(height: AppSpacing.s8),
        switch (feed) {
          AsyncLoading() => const AppLoadingRegion(
            semanticLabel: 'Loading notifications',
            child: SizedBox(height: 160),
          ),
          AsyncError() => const AppStateView(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'We couldn\'t load your notifications.',
          ),
          AsyncData(value: final items) when items.isEmpty =>
            const AppStateView(
              icon: Icons.notifications_none,
              title: 'No notifications yet',
              message:
                  'When a center confirms or declines a registration or a '
                  'booking, you\'ll see it here.',
            ),
          AsyncData(value: final items) => Builder(
            builder: (context) {
              _markSeen(items.length);
              return Column(
                children: [
                  for (final n in items) ...[
                    AppCard(
                      onTap: () => unawaited(_open(context, n)),
                      semanticLabel: '${n.title}. ${n.body}',
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(_icon(n.kind), color: _color(context, n.kind)),
                          const SizedBox(width: AppSpacing.s12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n.title,
                                  style: context.appText.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(n.body, style: context.appText.bodyMedium),
                                const SizedBox(height: 4),
                                Text(
                                  fmtInstant(n.at),
                                  style: context.appText.caption.copyWith(
                                    color: context.appColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                  ],
                ],
              );
            },
          ),
        },
      ],
    );
  }

  Future<void> _open(BuildContext context, AppNotification n) async {
    final booking = n.bookingId;
    final registration = n.registrationId;
    if (booking != null) {
      await context.push(RoutePaths.booking(booking.value));
    } else if (registration != null) {
      await context.push(RoutePaths.registration(registration.value));
    }
  }

  IconData _icon(NotificationKind k) => switch (k) {
    NotificationKind.registrationConfirmed ||
    NotificationKind.bookingConfirmed => Icons.check_circle_outline,
    NotificationKind.registrationRejected ||
    NotificationKind.bookingRejected => Icons.cancel_outlined,
    NotificationKind.registrationCorrection => Icons.edit_note_outlined,
    NotificationKind.bookingCanceled => Icons.event_busy_outlined,
    NotificationKind.holdEnding => Icons.hourglass_bottom_outlined,
    NotificationKind.lectureReminder => Icons.alarm_outlined,
  };

  Color _color(BuildContext context, NotificationKind k) => switch (k) {
    NotificationKind.registrationConfirmed ||
    NotificationKind.bookingConfirmed => context.appColors.success,
    NotificationKind.registrationRejected ||
    NotificationKind.bookingRejected ||
    NotificationKind.bookingCanceled => Theme.of(context).colorScheme.error,
    NotificationKind.registrationCorrection ||
    NotificationKind.holdEnding => context.appColors.warning,
    NotificationKind.lectureReminder => Theme.of(context).colorScheme.primary,
  };
}
