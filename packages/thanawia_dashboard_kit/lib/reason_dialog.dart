import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

/// Asks for the reason of a rejection or a correction. The confirming button
/// stays disabled until a reason is written (the server refuses an empty one
/// too: `reason_required`). Returns the trimmed reason, or `null` when the
/// staff member kept things as they were.
Future<String?> showReasonDialog({
  required BuildContext context,
  required String title,
  required String explanation,
  required String fieldLabel,
  required String confirmLabel,
  bool destructive = true,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _ReasonDialog(
      title: title,
      explanation: explanation,
      fieldLabel: fieldLabel,
      confirmLabel: confirmLabel,
      destructive: destructive,
    ),
  );
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.explanation,
    required this.fieldLabel,
    required this.confirmLabel,
    required this.destructive,
  });

  final String title;
  final String explanation;
  final String fieldLabel;
  final String confirmLabel;
  final bool destructive;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ready = _reason.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.explanation, style: context.appText.bodyMedium),
            const SizedBox(height: AppSpacing.s16),
            TextField(
              controller: _reason,
              autofocus: true,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(labelText: widget.fieldLabel),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Keep as it is'),
        ),
        TextButton(
          style: widget.destructive
              ? TextButton.styleFrom(foregroundColor: colors.error)
              : null,
          onPressed: ready
              ? () => Navigator.of(context).pop(_reason.text.trim())
              : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
