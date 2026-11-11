import 'package:flutter/material.dart';

import '../../../../core/models/schedule_entry.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../l10n/app_localizations.dart';

/// One row of a schedule table: an entry plus optional context columns.
class ScheduleRow {
  const ScheduleRow({required this.entry, this.leading = const []});

  final ScheduleEntry entry;

  /// Extra cell values shown before day and time (e.g. teacher, subject).
  final List<String> leading;
}

/// Weekly schedule rendered as a simple table. Shows an empty message when
/// there are no current entries.
class ScheduleTable extends StatelessWidget {
  const ScheduleTable({
    required this.rows,
    this.leadingHeaders = const [],
    super.key,
  });

  final List<ScheduleRow> rows;
  final List<String> leadingHeaders;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          l10n.scheduleEmpty,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final headerStyle = theme.textTheme.labelLarge;
    final cellStyle = theme.textTheme.bodyMedium;

    return Table(
      columnWidths: const {0: IntrinsicColumnWidth()},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(
        horizontalInside: BorderSide(color: theme.dividerColor),
      ),
      children: [
        TableRow(
          children: [
            for (final h in leadingHeaders) _cell(Text(h, style: headerStyle)),
            _cell(Text(l10n.scheduleColumnDay, style: headerStyle)),
            _cell(Text(l10n.scheduleColumnTime, style: headerStyle)),
          ],
        ),
        for (final row in rows)
          TableRow(
            children: [
              for (final value in row.leading)
                _cell(Text(value, style: cellStyle)),
              _cell(Text(l10n.dayLabel(row.entry.day), style: cellStyle)),
              _cell(Text(row.entry.timeRange, style: cellStyle)),
            ],
          ),
      ],
    );
  }

  Widget _cell(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
    child: child,
  );
}
