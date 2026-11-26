import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';

/// Asks before an action that cannot be undone and states its effect (R4 §6):
/// [title] is the question, [message] the consequence. The confirming action is
/// drawn in `error` when [destructive] (design system D10); keeping things as
/// they are is always the other choice and the safe default (back, scrim tap).
/// Returns `true` only when the student confirmed.
Future<bool> showAppConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  required String keepLabel,
  bool destructive = true,
}) async {
  // Do not hand the keyboard back to a text field on close (as for sheets).
  FocusManager.instance.primaryFocus?.unfocus();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      final colors = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: Text(message, style: context.appText.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(keepLabel),
          ),
          TextButton(
            style: destructive
                ? TextButton.styleFrom(foregroundColor: colors.error)
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}
