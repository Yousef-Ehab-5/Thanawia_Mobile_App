import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';

/// The history of one registration or booking of this center (Phase 7B),
/// read through `center_lifecycle_history` (members of the center only).
final centerHistoryProvider = FutureProvider.autoDispose
    .family<DashboardHistory, (String, String)>((ref, key) async {
      final result = await ref
          .read(centerManagementRepositoryProvider)
          .history(key.$1, key.$2);
      return switch (result) {
        Ok(:final value) => value,
        Err(:final failure) => throw LoadFailure(failure),
      };
    });

/// "History": opens the record's timeline in a dialog.
class HistoryButton extends StatelessWidget {
  const HistoryButton({
    required this.entity,
    required this.id,
    required this.subject,
    super.key,
  });

  /// "registration" or "booking".
  final String entity;
  final String id;

  /// Whose record, for the dialog title (the student's name).
  final String subject;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.history, size: 18),
    label: const Text('History'),
    onPressed: () => showDashboardHistoryDialog(
      context,
      title: 'History · $subject',
      body: Consumer(
        builder: (context, ref, _) => DashboardHistoryView(
          history: ref.watch(centerHistoryProvider((entity, id))),
          onRetry: () => ref.invalidate(centerHistoryProvider((entity, id))),
        ),
      ),
    ),
  );
}
