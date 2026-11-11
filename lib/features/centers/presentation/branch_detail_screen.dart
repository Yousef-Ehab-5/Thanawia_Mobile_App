import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/analytics/kpi_logger.dart';
import '../../../core/app_providers.dart';
import '../../../core/models/favorite_ref.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/labels.dart';
import '../../../core/widgets/last_updated_chip.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../favorites/presentation/widgets/favorite_button.dart';
import '../../schedules/presentation/widgets/schedule_table.dart';
import '../../teachers/application/teacher_providers.dart';
import '../application/center_providers.dart';

/// A center branch: address, teachers who teach there, and its schedule.
class BranchDetailScreen extends ConsumerStatefulWidget {
  const BranchDetailScreen({required this.branchId, super.key});

  final String branchId;

  @override
  ConsumerState<BranchDetailScreen> createState() => _BranchDetailScreenState();
}

class _BranchDetailScreenState extends ConsumerState<BranchDetailScreen> {
  @override
  void initState() {
    super.initState();
    ref.read(kpiLoggerProvider).log(BranchViewed(widget.branchId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final detail = ref.watch(branchDetailProvider(widget.branchId));
    final subjects = ref.watch(subjectByIdProvider).value ?? const {};

    return Scaffold(
      appBar: AppBar(
        title: Text(detail.value?.center.name ?? ''),
        actions: [
          if (detail.value case final d?)
            FavoriteButton(target: FavoriteRef.center(d.center.id)),
        ],
      ),
      body: AsyncValueView(
        value: detail,
        onRetry: () => ref.invalidate(branchDetailProvider(widget.branchId)),
        data: (data) {
          if (data == null) {
            return EmptyState(
              icon: Icons.location_off_outlined,
              title: l10n.branchNotFound,
            );
          }
          final scheduleRows =
              [
                for (final row in data.rows)
                  for (final e in row.entries)
                    ScheduleRow(
                      entry: e,
                      leading: [
                        row.teacher.fullName,
                        l10n.subjectLabel(
                          subjects[row.assignment.subjectId],
                          fallbackId: row.assignment.subjectId,
                        ),
                      ],
                    ),
              ]..sort((a, b) {
                final byDay = a.entry.day.index.compareTo(b.entry.day.index);
                return byDay != 0
                    ? byDay
                    : a.entry.startTime.compareTo(b.entry.startTime);
              });

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.center.name,
                      style: theme.textTheme.headlineSmall,
                    ),
                    Text(data.branch.name, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    LastUpdatedChip(
                      lastUpdated: data.center.lastUpdated,
                      verificationStatus: data.center.verificationStatus,
                    ),
                  ],
                ),
              ),
              SectionHeader(title: l10n.branchAddress),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.place_outlined, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(data.branch.location.addressLine)),
                  ],
                ),
              ),
              SectionHeader(title: l10n.branchAbout),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(data.center.description),
              ),
              SectionHeader(title: l10n.branchTeachers),
              if (data.rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(l10n.branchNoTeachers),
                )
              else
                for (final row in data.rows)
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(row.teacher.fullName),
                    subtitle: Text(
                      '${l10n.subjectLabel(subjects[row.assignment.subjectId], fallbackId: row.assignment.subjectId)}'
                      ' · ${l10n.gradeLabel(row.assignment.grade)}'
                      ' · ${l10n.pricePerSession(row.assignment.priceRegular.format())}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        context.push(AppRoutes.teacher(row.teacher.id)),
                  ),
              SectionHeader(title: l10n.branchSchedule),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ScheduleTable(
                  rows: scheduleRows,
                  leadingHeaders: [
                    l10n.scheduleColumnTeacher,
                    l10n.scheduleColumnSubject,
                  ],
                ),
              ),
              if (data.otherBranches.isNotEmpty) ...[
                SectionHeader(
                  title: l10n.branchOtherBranches(data.center.name),
                ),
                for (final other in data.otherBranches)
                  ListTile(
                    leading: const Icon(Icons.apartment_outlined),
                    title: Text(other.name),
                    subtitle: Text(other.location.addressLine),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.branch(other.id)),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
