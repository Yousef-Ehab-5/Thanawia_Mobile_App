import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/notification_rules.dart';

/// The student's in-app notification feed (prototype: nothing is pushed).
abstract interface class NotificationsRepository {
  Future<Result<List<AppNotification>>> feed();
}

/// The notifications repository. Throws until overridden (ADR-001).
final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => throw UnimplementedError(
    'notificationsRepositoryProvider must be overridden in bootstrap.dart or '
    'in the test.',
  ),
);

/// Whether the student wants lecture reminders in the in-app feed (prototype:
/// kept in memory for the session, nothing is scheduled on the device).
final remindersEnabledProvider = NotifierProvider<RemindersEnabled, bool>(
  RemindersEnabled.new,
);

class RemindersEnabled extends Notifier<bool> {
  @override
  bool build() => true;

  void set({required bool enabled}) => state = enabled;
}

/// How many feed entries the student has already opened the feed for, so the
/// bell can show what is new.
final seenNotificationsProvider = NotifierProvider<SeenNotifications, int>(
  SeenNotifications.new,
);

class SeenNotifications extends Notifier<int> {
  @override
  int build() => 0;

  void seen(int count) => state = count;
}
