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
  /// requests depend on it).
  Future<ManageResult> run(
    Future<ManageResult> Function(CenterManagementRepository repo) change,
  ) async {
    final result = await change(ref.read(centerManagementRepositoryProvider));
    if (!ref.mounted) return result;
    if (result.ok) {
      await reload();
      await ref.read(consoleProvider.notifier).refresh();
    }
    return result;
  }
}
