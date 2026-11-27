import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/models/ids.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';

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
  @override
  String? build() => null;

  void select(String centerId) => state = centerId;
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
  final Set<String> _busy = {};

  /// Items with a decision in flight: their buttons are disabled so the same
  /// decision is never sent twice from this screen (the server refuses a
  /// second one anyway: `not_pending`).
  Set<String> get busy => Set.unmodifiable(_busy);

  DateTime? _updatedAt;
  DateTime? get updatedAt => _updatedAt;

  @override
  Future<StaffConsole> build() async {
    ref.watch(accountIdProvider);
    final every = ref.watch(consoleRefreshIntervalProvider);
    _timer?.cancel();
    if (every != null) {
      _timer = Timer.periodic(every, (_) => unawaited(refresh()));
    }
    ref.onDispose(() => _timer?.cancel());
    final repo = ref.read(staffRepositoryProvider);
    final result = await repo.console();
    return switch (result) {
      Ok(:final value) => _stamp(value),
      Err(:final failure) => throw LoadFailure(failure),
    };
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
