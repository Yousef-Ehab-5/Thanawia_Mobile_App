import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/notification_rules.dart';
import 'package:thanawia/data/booking/notifications_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';

/// The in-app notification feed, newest first, honoring the reminders switch.
final notificationFeedProvider =
    NotifierProvider.autoDispose<
      NotificationFeedNotifier,
      AsyncValue<List<AppNotification>>
    >(NotificationFeedNotifier.new);

class NotificationFeedNotifier
    extends Notifier<AsyncValue<List<AppNotification>>> {
  @override
  AsyncValue<List<AppNotification>> build() {
    ref.watch(dataRevisionProvider);
    final reminders = ref.watch(remindersEnabledProvider);
    unawaited(_load(reminders));
    return const AsyncLoading();
  }

  Future<void> _load(bool reminders) async {
    final result = await ref.read(notificationsRepositoryProvider).feed();
    if (!ref.mounted) return;
    state = switch (result) {
      Err() => const AsyncError('failed', StackTrace.empty),
      Ok(:final value) => AsyncData([
        for (final n in value)
          if (reminders || n.kind != NotificationKind.lectureReminder) n,
      ]),
    };
  }
}

/// How many notifications are new since the student last opened the feed.
final unreadNotificationsProvider = Provider.autoDispose<int>((ref) {
  final feed = ref.watch(notificationFeedProvider).value;
  final seen = ref.watch(seenNotificationsProvider);
  if (feed == null) return 0;
  final unread = feed.length - seen;
  return unread < 0 ? 0 : unread;
});
