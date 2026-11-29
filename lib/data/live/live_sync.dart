import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/live/student_change_feed.dart';
import 'package:thanawia/data/profile/profile_repository.dart';

/// Where live updates stand (Phase 7D).
enum LiveStatus {
  /// No signed-in student, or no live connection in this build.
  off,

  /// Subscribing.
  connecting,

  /// Changes arrive as they happen.
  live,

  /// The connection is lost: the screens are read again every minute until
  /// it comes back (and once more when it does).
  polling,

  /// The app is in the background: nothing is listened to; everything is
  /// read again when it comes back.
  paused,
}

/// Keeps the signed-in student's screens current: a signal from the server
/// (their registration or booking decided or canceled, a lecture moved or
/// canceled, a booked period's seats or dates changed) makes every open
/// screen read again through its repository. In-app only: nothing is pushed
/// to the phone and nothing is stored on it.
///
/// * One subscription per signed-in student; signing out or another account
///   signing in closes it before anything else is heard (the account scope
///   rebuilds this notifier).
/// * Signals that arrive together are read once ([debounce]).
/// * A lost connection falls back to reading every [pollEvery]; connecting
///   again reads once, so nothing missed in between is lost.
/// * In the background the subscription is closed; on return everything is
///   read again.
/// * Notifications are built from the records themselves, so reading again
///   never shows one twice.
class LiveSync extends Notifier<LiveStatus> {
  static const debounce = Duration(milliseconds: 400);
  static const pollEvery = Duration(seconds: 60);

  StreamSubscription<LiveSignal>? _subscription;
  Timer? _debounceTimer;
  Timer? _pollTimer;
  bool _foreground = true;

  @override
  LiveStatus build() {
    final student = ref.watch(accountScopeProvider);
    final feed = ref.watch(studentChangeFeedProvider);
    ref.onDispose(_stop);
    if (student == null || feed == null) return LiveStatus.off;
    if (!_foreground) return LiveStatus.paused;
    _subscription = feed
        .watch(student)
        .listen(
          _on,
          onError: (Object _) => _on(LiveSignal.lost),
          onDone: () => _on(LiveSignal.lost),
        );
    return LiveStatus.connecting;
  }

  /// The app came to the foreground ([foreground] true) or left it.
  void setForeground(bool foreground) {
    if (foreground == _foreground) return;
    _foreground = foreground;
    if (foreground) {
      // Subscribes again (if someone is signed in) and catches up.
      ref.invalidateSelf();
      _refresh();
    } else {
      _stop();
      if (state != LiveStatus.off) state = LiveStatus.paused;
    }
  }

  void _on(LiveSignal signal) {
    if (!ref.mounted) return;
    switch (signal) {
      case LiveSignal.connected:
        _pollTimer?.cancel();
        _pollTimer = null;
        state = LiveStatus.live;
        // Whatever changed before the subscription was ready.
        _refresh();
      case LiveSignal.changed:
        _debounceTimer?.cancel();
        _debounceTimer = Timer(debounce, _refresh);
      case LiveSignal.lost:
        if (state == LiveStatus.polling) return;
        state = LiveStatus.polling;
        _pollTimer?.cancel();
        _pollTimer = Timer.periodic(pollEvery, (_) => _refresh());
    }
  }

  void _refresh() {
    if (!ref.mounted) return;
    ref.read(dataRevisionProvider.notifier).changed();
  }

  void _stop() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;
  }
}

/// Kept alive for the session; the app shell starts it.
final liveSyncProvider = NotifierProvider<LiveSync, LiveStatus>(LiveSync.new);
