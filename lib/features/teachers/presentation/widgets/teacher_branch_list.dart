import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../schedules/presentation/widgets/schedule_table.dart';
import '../../application/teacher_providers.dart';

/// Where a teacher teaches: one card per branch assignment, with prices and
/// that branch's current schedule.
class TeacherBranchList extends StatelessWidget {
  const TeacherBranchList({required this.locations, super.key});

  final List<TeacherLocation> locations;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (locations.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(l10n.teacherNoLocations),
      );
    }
    return Column(
      children: [
        for (final location in locations)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _LocationCard(location: location),
          ),
      ],
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.location});

  final TeacherLocation location;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final a = location.assignment;
    final prices = <(String, String)>[
      (l10n.priceRegular, a.priceRegular.format()),
      if (a.priceRevision != null)
        (l10n.priceRevision, a.priceRevision!.format()),
      if (a.priceOnline != null) (l10n.priceOnline, a.priceOnline!.format()),
    ];

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: const Icon(Icons.apartment),
            title: Text(location.center.name),
            subtitle: Text(
              '${location.branch.name} · ${l10n.gradeLabel(a.grade)} · '
              '${a.groupLabel}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.branch(location.branch.id)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.teacherPrices, style: theme.textTheme.labelLarge),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final (label, amount) in prices)
                      Chip(
                        label: Text('$label: ${l10n.pricePerSession(amount)}'),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.teacherWeeklySchedule,
                  style: theme.textTheme.labelLarge,
                ),
                ScheduleTable(
                  rows: [
                    for (final e in location.entries) ScheduleRow(entry: e),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
