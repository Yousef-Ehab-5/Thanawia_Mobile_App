import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/models/ids.dart';

sealed class StaffState {
  const StaffState();
}

final class StaffLoading extends StaffState {
  const StaffLoading();
}

final class StaffFailed extends StaffState {
  const StaffFailed();
}

final class StaffLoaded extends StaffState {
  const StaffLoaded({required this.console, this.message, this.ok = true});

  final StaffConsole console;

  /// What the last action did.
  final String? message;
  final bool ok;
}

final staffProvider = NotifierProvider.autoDispose<StaffNotifier, StaffState>(
  StaffNotifier.new,
);

/// The simulated center-staff console's ViewModel (R6, prototype). Every action
/// goes through [StaffRepository], then the whole app is told something changed.
class StaffNotifier extends Notifier<StaffState> {
  @override
  StaffState build() {
    unawaited(_load());
    return const StaffLoading();
  }

  Future<void> retry() async {
    state = const StaffLoading();
    await _load();
  }

  Future<void> _load({String? message, bool ok = true}) async {
    final result = await ref.read(staffRepositoryProvider).console();
    if (!ref.mounted) return;
    state = switch (result) {
      Err() => const StaffFailed(),
      Ok(:final value) => StaffLoaded(console: value, message: message, ok: ok),
    };
  }

  Future<void> _run(
    Future<Result<StaffResult>> Function(StaffRepository) act,
  ) async {
    final result = await act(ref.read(staffRepositoryProvider));
    if (!ref.mounted) return;
    switch (result) {
      case Err():
        await _load(message: 'Something went wrong.', ok: false);
      case Ok(:final value):
        ref.read(dataRevisionProvider.notifier).changed();
        await _load(message: value.message, ok: value.ok);
    }
  }

  Future<void> confirmRegistration(RegistrationId id) =>
      _run((r) => r.confirmRegistration(id));

  Future<void> rejectRegistration(RegistrationId id, String reason) =>
      _run((r) => r.rejectRegistration(id, reason));

  Future<void> returnForCorrection(RegistrationId id, String message) =>
      _run((r) => r.returnForCorrection(id, message));

  Future<void> markFeeReceived(RegistrationId id) =>
      _run((r) => r.markFeeReceived(id));

  Future<void> confirmBooking(BookingId id) =>
      _run((r) => r.confirmBooking(id));

  Future<void> rejectBooking(BookingId id, String reason) =>
      _run((r) => r.rejectBooking(id, reason));

  Future<void> cancelBooking(BookingId id, String reason) =>
      _run((r) => r.cancelBooking(id, reason));

  Future<void> setQuota(PeriodId id, int quota) =>
      _run((r) => r.setQuota(id, quota));

  Future<void> advance(Duration by) => _run((r) => r.advanceClock(by));

  Future<void> reset() => _run((r) => r.reset());
}
