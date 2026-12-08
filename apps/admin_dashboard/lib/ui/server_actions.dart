import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

export 'package:thanawia_dashboard_kit/field_dialog.dart';

/// Runs a change and says what happened. True when it was done.
Future<bool> runAndSay(
  BuildContext context,
  WidgetRef ref,
  String function,
  Map<String, Object?> params,
  String done,
) async {
  final messenger = ScaffoldMessenger.of(context);
  // Taken before the wait: the panel may be gone when the server answers.
  final container = ProviderScope.containerOf(context, listen: false);
  final refusal = await runServer(ref, function, params);
  // The lists, queues and records behind this panel are read again too.
  if (refusal == null) container.read(refreshTickProvider.notifier).refresh();
  final result = ActionResult(
    refusal == null,
    refusal == null ? done : _explain(refusal),
  );
  if (context.mounted) {
    showResult(context, result);
  } else {
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
  }
  return result.ok;
}

String _explain(ServerRefusal refusal) {
  final reasons = refusal.data['block_reasons'] ?? refusal.data['blockers'];
  if (reasons is! List || reasons.isEmpty) {
    return independenceMessage(refusal.reason);
  }
  final label = refusal.data['blockers'] != null
      ? teacherDeleteBlocker
      : bookingBlockLabel;
  return '${independenceMessage(refusal.reason)} '
      '${reasons.map((r) => label(r! as String)).join('; ')}.';
}

/// Asks for the reason, then runs the change with it.
Future<bool> askAndRun(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String message,
  required String confirmLabel,
  required String function,
  required Map<String, Object?> Function(String reason) params,
  required String done,
  int minLength = 3,
}) async {
  final reason = await askReason(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    minLength: minLength,
  );
  if (reason == null || !context.mounted) return false;
  return runAndSay(context, ref, function, params(reason), done);
}
