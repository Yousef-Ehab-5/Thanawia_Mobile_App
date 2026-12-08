import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/models/ids.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/console_change_feed.dart';
import 'package:thanawia_dashboard_kit/dashboard_router.dart';

/// How often the dashboard asks the server again on its own, so a request a
/// student sends from the phone appears without a manual refresh. `null`
/// turns it off (tests).
final consoleRefreshIntervalProvider = Provider<Duration?>(
  (ref) => const Duration(seconds: 20),
);

/// The center being looked at (the account may work for several).
final selectedCenterProvider = NotifierProvider<SelectedCenter, String?>(
  SelectedCenter.new,
);

class SelectedCenter extends Notifier<String?> {
  // The address names the center; the shell uses only one this account has.
  @override
  String? build() =>
      ref.watch(dashboardLocationProvider.select((l) => l.params['center']));

  void select(String centerId) =>
      ref.read(dashboardLocationProvider.notifier).change({'center': centerId});
}

/// The staff console of the signed-in account: every registration, booking
/// and period of its centers, read through the same repository and server
/// functions as the student app's prototype console (no second booking
/// engine). Decisions go through the server, which re-checks the grant, the
/// status, the version and the seats; the console is read again after each.
final consoleProvider = AsyncNotifierProvider<ConsoleNotifier, StaffConsole>(
  ConsoleNotifier.new,
);

class ConsoleNotifier extends AsyncNotifier<StaffConsole> {
  Timer? _timer;
  Timer? _debounce;
  StreamSubscription<LiveEvent>? _live;
  Duration? _every;
  bool _isLive = false;
  final Set<String> _busy = {};

  /// Whether changes arrive live (Realtime connected). While live, polling
  /// continues three times slower as a safety net; when the connection is
  /// lost, polling returns to its normal pace.
  bool get live => _isLive;

  /// Items with a decision in flight: their buttons are disabled so the same
  /// decision is never sent twice from this screen (the server refuses a
  /// second one anyway: `not_pending`).
  Set<String> get busy => Set.unmodifiable(_busy);

  DateTime? _updatedAt;
  DateTime? get updatedAt => _updatedAt;

  @override
  Future<StaffConsole> build() async {
    ref.watch(accountIdProvider);
    _every = ref.watch(consoleRefreshIntervalProvider);
    final feed = ref.watch(consoleChangeFeedProvider);
    _isLive = false;
    _restartTimer();
    unawaited(_live?.cancel());
    _live = feed?.watch().listen(_onLive);
    ref.onDispose(() {
      _timer?.cancel();
      _debounce?.cancel();
      unawaited(_live?.cancel());
    });
    final repo = ref.read(staffRepositoryProvider);
    final result = await repo.console();
    return switch (result) {
      Ok(:final value) => _stamp(value),
      Err(:final failure) => throw LoadFailure(failure),
    };
  }

  void _restartTimer() {
    _timer?.cancel();
    final every = _every;
    if (every == null) return;
    _timer = Timer.periodic(
      _isLive ? every * 3 : every,
      (_) => unawaited(refresh()),
    );
  }

  void _onLive(LiveEvent event) {
    switch (event) {
      case LiveEvent.connected || LiveEvent.lost:
        final live = event == LiveEvent.connected;
        if (live == _isLive) return;
        _isLive = live;
        _restartTimer();
        ref.notifyListeners();
      case LiveEvent.changed:
        // Several rows often change together (a decision, its seat): one read.
        _debounce?.cancel();
        _debounce = Timer(
          const Duration(milliseconds: 600),
          () => unawaited(refresh()),
        );
    }
  }

  StaffConsole _stamp(StaffConsole console) {
    _updatedAt = console.now;
    return console;
  }

  /// Reads the console again. A failed background read keeps what is shown
  /// (stale but usable); with nothing shown yet, the error is shown.
  Future<void> refresh() async {
    final repo = ref.read(staffRepositoryProvider);
    final result = await repo.console();
    if (!ref.mounted) return;
    switch (result) {
      case Ok(:final value):
        state = AsyncData(_stamp(value));
      case Err(:final failure):
        if (!state.hasValue) {
          state = AsyncError(LoadFailure(failure), StackTrace.current);
        }
    }
  }

  Future<StaffResult> _decide(
    String key,
    Future<Result<StaffResult>> Function(StaffRepository repo) run,
  ) async {
    if (_busy.contains(key)) {
      return const StaffResult(ok: false, message: 'Already being saved.');
    }
    final repo = ref.read(staffRepositoryProvider);
    _busy.add(key);
    ref.notifyListeners();
    final result = await run(repo);
    _busy.remove(key);
    if (!ref.mounted) {
      return const StaffResult(ok: false, message: 'Closed.');
    }
    await refresh();
    return switch (result) {
      Ok(:final value) => value,
      Err(:final failure) => StaffResult(
        ok: false,
        message: failure is OfflineFailure
            ? 'You\'re offline. Nothing was changed.'
            : 'Something went wrong. Nothing was changed.',
      ),
    };
  }

  Future<StaffResult> acceptBooking(BookingId id) =>
      _decide(id.value, (r) => r.confirmBooking(id));

  Future<StaffResult> rejectBooking(BookingId id, String reason) =>
      _decide(id.value, (r) => r.rejectBooking(id, reason));

  Future<StaffResult> confirmRegistration(RegistrationId id) =>
      _decide(id.value, (r) => r.confirmRegistration(id));

  Future<StaffResult> rejectRegistration(RegistrationId id, String reason) =>
      _decide(id.value, (r) => r.rejectRegistration(id, reason));

  Future<StaffResult> returnForCorrection(RegistrationId id, String message) =>
      _decide(id.value, (r) => r.returnForCorrection(id, message));
}
