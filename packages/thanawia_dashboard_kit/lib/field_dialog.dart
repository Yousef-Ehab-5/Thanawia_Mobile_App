import 'package:flutter/material.dart';

/// One field of [askForm]: text, or a choice when [choices] is given.
final class FormFieldSpec {
  const FormFieldSpec(
    this.key,
    this.label, {
    this.initial,
    this.choices,
    this.lines = 1,
  });

  final String key;
  final String label;
  final String? initial;
  final Map<String, String>? choices;
  final int lines;
}

/// A short form in a dialog; the typed values, or null when cancelled.
Future<Map<String, String>?> askForm(
  BuildContext context, {
  required String title,
  required List<FormFieldSpec> fields,
  String? message,
  String confirmLabel = 'Save',
}) => showDialog<Map<String, String>>(
  context: context,
  builder: (_) => _FieldDialog(title, message, fields, confirmLabel),
);

/// One typed value, or null when cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String message,
  required String label,
  required String confirmLabel,
}) async => (await askForm(
  context,
  title: title,
  message: message,
  confirmLabel: confirmLabel,
  fields: [FormFieldSpec('value', label)],
))?['value'];

class _FieldDialog extends StatefulWidget {
  const _FieldDialog(this.title, this.message, this.fields, this.confirmLabel);

  final String title;
  final String? message;
  final List<FormFieldSpec> fields;
  final String confirmLabel;

  @override
  State<_FieldDialog> createState() => _FieldDialogState();
}

class _FieldDialogState extends State<_FieldDialog> {
  late final _values = {
    for (final f in widget.fields)
      f.key: f.initial ?? (f.choices?.keys.first ?? ''),
  };

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.message != null) Text(widget.message!),
            for (final f in widget.fields)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: f.choices == null
                    ? TextFormField(
                        initialValue: _values[f.key],
                        maxLines: f.lines,
                        decoration: InputDecoration(labelText: f.label),
                        onChanged: (v) => _values[f.key] = v,
                      )
                    : DropdownButtonFormField<String>(
                        initialValue: _values[f.key],
                        isExpanded: true,
                        decoration: InputDecoration(labelText: f.label),
                        items: [
                          for (final c in f.choices!.entries)
                            DropdownMenuItem(
                              value: c.key,
                              child: Text(c.value),
                            ),
                        ],
                        onChanged: (v) => _values[f.key] = v ?? '',
                      ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_values),
        child: Text(widget.confirmLabel),
      ),
    ],
  );
}
