import 'package:flutter/material.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';

/// One audit entry as a compact row.
class AuditTile extends StatelessWidget {
  const AuditTile(this.entry, {super.key});

  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final who = e.actor ?? 'Thanawia (system)';
    final where = e.centerName == null ? '' : ' · ${e.centerName}';
    return ListRow(
      title: auditAction(e.action, e.entity),
      pills: [
        if (e.outcome != null && e.outcome != 'done')
          StatusPill(words(e.outcome!), tone: PillTone.warn),
      ],
      subtitle: [
        '${when(e.at)} · $who$where',
        if (e.reason != null && e.reason!.isNotEmpty) 'Reason: ${e.reason}',
        ?e.details,
      ].join('\n'),
    );
  }
}
