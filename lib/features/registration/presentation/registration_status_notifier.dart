import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/booking/group_directory_repository.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/history/lifecycle_history.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_repository.dart';
import 'package:thanawia/data/registration/registration_rules.dart';
import 'package:thanawia/display/history_lines.dart';

sealed class RegistrationStatusState {
  const RegistrationStatusState();
}

final class RegistrationStatusLoading extends RegistrationStatusState {
  const RegistrationStatusLoading();
}

final class RegistrationStatusFailed extends RegistrationStatusState {
  const RegistrationStatusFailed({required this.notFound});

  final bool notFound;
}

final class RegistrationStatusLoaded extends RegistrationStatusState {
  const RegistrationStatusLoaded({
    required this.registration,
    required this.centerName,
    this.busy = false,
    this.message,
    this.history,
  });

  final Registration registration;
  final String centerName;
  final bool busy;
  final String? message;

  /// The server's history of this registration; null while it is not kept
  /// (the local simulation) or could not be read.
  final HistoryView? history;
}

final registrationStatusProvider = NotifierProvider.autoDispose
    .family<
      RegistrationStatusNotifier,
      RegistrationStatusState,
      RegistrationId
    >(RegistrationStatusNotifier.new);

/// One registration's page: its status, what happens next, and cancel.
class RegistrationStatusNotifier extends Notifier<RegistrationStatusState> {
  RegistrationStatusNotifier(this.id);

  final RegistrationId id;

  @override
  RegistrationStatusState build() {
    ref.watch(dataRevisionProvider);
    unawaited(_load());
    return const RegistrationStatusLoading();
  }

  Future<void> retry() async {
    state = const RegistrationStatusLoading();
    await _load();
  }

  Future<void> _load() async {
    final directory = ref.read(groupDirectoryRepositoryProvider);
    final result = await ref.read(registrationRepositoryProvider).get(id);
    final names = await directory.centerNames();
    final history = result is Ok
        ? await ref
              .read(lifecycleHistoryRepositoryProvider)
              .history(HistoryEntity.registration, id.value)
        : null;
    if (!ref.mounted) return;
    switch (result) {
      case Err(:final failure):
        state = RegistrationStatusFailed(notFound: failure is NotFoundFailure);
      case Ok(:final value):
        state = RegistrationStatusLoaded(
          history: switch (history) {
            Ok(:final value) => historyView(value),
            _ => null,
          },
          registration: value,
          centerName: switch (names) {
            Ok(value: final n) => n[value.centerId] ?? 'the center',
            Err() => 'the center',
          },
        );
    }
  }

  /// Cancels the registration (its bookings are canceled with it).
  Future<void> cancel() async {
    final s = state;
    if (s is! RegistrationStatusLoaded || s.busy) return;
    state = RegistrationStatusLoaded(
      registration: s.registration,
      centerName: s.centerName,
      busy: true,
      history: s.history,
    );
    final result = await ref.read(registrationRepositoryProvider).cancel(id);
    if (!ref.mounted) return;
    final failed =
        result is Err ||
        (result is Ok<RegistrationOutcome> &&
            result.value is RegistrationRefused);
    if (failed) {
      state = RegistrationStatusLoaded(
        registration: s.registration,
        centerName: s.centerName,
        history: s.history,
        message: 'We couldn\'t cancel it. Please try again.',
      );
      return;
    }
    ref.read(dataRevisionProvider.notifier).changed();
  }
}

final myRegistrationsProvider =
    NotifierProvider.autoDispose<
      MyRegistrationsNotifier,
      AsyncValue<List<(Registration, String)>>
    >(MyRegistrationsNotifier.new);

/// All of the student's registrations with their center names.
class MyRegistrationsNotifier
    extends Notifier<AsyncValue<List<(Registration, String)>>> {
  @override
  AsyncValue<List<(Registration, String)>> build() {
    ref.watch(dataRevisionProvider);
    unawaited(_load());
    return const AsyncLoading();
  }

  Future<void> _load() async {
    final directory = ref.read(groupDirectoryRepositoryProvider);
    final mine = await ref.read(registrationRepositoryProvider).mine();
    final names = await directory.centerNames();
    if (!ref.mounted) return;
    switch (mine) {
      case Err():
        state = const AsyncError<List<(Registration, String)>>(
          'failed',
          StackTrace.empty,
        );
      case Ok(:final value):
        final n = names is Ok<Map<CenterId, String>>
            ? names.value
            : const <CenterId, String>{};
        state = AsyncData([
          for (final r in value) (r, n[r.centerId] ?? 'Center'),
        ]);
    }
  }
}
