import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/features/console/console_notifier.dart';

/// The selected center's setup (classes, branches, teachers), read again after
/// every change. Changes go through the server functions; nothing is changed
/// here before the server has saved it.
final centerSetupProvider =
    AsyncNotifierProvider.family<CenterSetupNotifier, CenterSetup, String>(
      CenterSetupNotifier.new,
    );

class CenterSetupNotifier extends AsyncNotifier<CenterSetup> {
  CenterSetupNotifier(this.centerId);

  final String centerId;

  @override
  Future<CenterSetup> build() async {
    ref.watch(accountIdProvider);
    final result = await ref
        .read(centerManagementRepositoryProvider)
        .setup(centerId);
    return switch (result) {
      Ok(:final value) => value,
      Err(:final failure) => throw LoadFailure(failure),
    };
  }

  Future<void> reload() async {
    final result = await ref
        .read(centerManagementRepositoryProvider)
        .setup(centerId);
    if (!ref.mounted) return;
    if (result case Ok(:final value)) state = AsyncData(value);
  }

  /// Runs a change, then reads the setup and the console again (the seats and
  /// requests depend on it). The new setup is shown only once the console is
  /// read too, so a new quota never appears next to the old seat count.
  Future<ManageResult> run(
    Future<ManageResult> Function(CenterManagementRepository repo) change,
  ) async {
    final repo = ref.read(centerManagementRepositoryProvider);
    final result = await change(repo);
    if (!ref.mounted || !result.ok) return result;
    final setup = repo.setup(centerId);
    await ref.read(consoleProvider.notifier).refresh();
    final fresh = await setup;
    if (!ref.mounted) return result;
    if (fresh case Ok(:final value)) state = AsyncData(value);
    return result;
  }
}
