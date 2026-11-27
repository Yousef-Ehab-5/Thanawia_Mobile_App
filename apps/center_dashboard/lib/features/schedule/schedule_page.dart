import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/features/classes/class_dialogs.dart';
import 'package:thanawia_center_dashboard/features/schedule/schedule_week.dart';
import 'package:thanawia_center_dashboard/features/setup/setup_notifier.dart';
import 'package:thanawia_center_dashboard/ui/centered_panel.dart';
import 'package:thanawia_center_dashboard/ui/page_body.dart';

/// Weeks from the current one (0), negative for past weeks.
final scheduleWeekProvider = NotifierProvider<ScheduleWeek, int>(
  ScheduleWeek.new,
);

class ScheduleWeek extends Notifier<int> {
  @override
  int build() => 0;

  void previous() => state = state - 1;
  void next() => state = state + 1;
  void current() => state = 0;
}

final scheduleBranchProvider = NotifierProvider<ScheduleBranch, String?>(
  ScheduleBranch.new,
);

class ScheduleBranch extends Notifier<String?> {
  @override
  String? build() => null;

  void show(String? branchId) => state = branchId;
}

/// Schedule (Phase 4B): the center's lectures week by week (Cairo time), with
/// moving or canceling a single lecture. A change reaches the booked students'
/// Schedule through the same period sessions, with the reason they see.
class SchedulePage extends ConsumerWidget {
  const SchedulePage({required this.centerId, super.key});

  final String centerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(centerSetupProvider(centerId));
    return switch (setup) {
      AsyncData(:final value) => _Week(centerId: centerId, setup: value),
      AsyncError(:final error) => CenteredPanel(
        child: AppStateView(
          icon: Icons.cloud_off_outlined,
          title: error is LoadFailure && error.offline
              ? 'You\'re offline'
              : 'We couldn\'t load your schedule',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(centerSetupProvider(centerId)),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _Week extends ConsumerWidget {
  const _Week({required this.centerId, required this.setup});

  final String centerId;
  final CenterSetup setup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offset = ref.watch(scheduleWeekProvider);
    final branch = ref.watch(scheduleBranchProvider);
    final week = ref.read(scheduleWeekProvider.notifier);
    final cairo = ref.read(clockProvider).today();
    final today = DateTime(cairo.year, cairo.month, cairo.day);
    final thisWeek = weekStartOf(today);
    final start = DateTime(
      thisWeek.year,
      thisWeek.month,
      thisWeek.day + 7 * offset,
    );
    final last = DateTime(start.year, start.month, start.day + 6);
    final entries = weekEntries(setup, start, branchId: branch);
    final days = {for (final e in entries) e.date}.toList();
    final notifier = ref.read(centerSetupProvider(centerId).notifier);

    return PageBody(
      children: [
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: 'Previous week',
              icon: const Icon(Icons.chevron_left),
              onPressed: week.previous,
            ),
            Semantics(
              header: true,
              child: Text(
                '${formatDate(start)} to ${formatDate(last)}',
                style: context.appText.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Next week',
              icon: const Icon(Icons.chevron_right),
              onPressed: week.next,
            ),
            if (offset != 0)
              TextButton(
                onPressed: week.current,
                child: const Text('This week'),
              ),
            if (setup.branches.length > 1)
              DropdownButton<String?>(
                value: branch,
                underline: const SizedBox.shrink(),
                items: [
                  const DropdownMenuItem(child: Text('All branches')),
                  for (final b in setup.branches)
                    DropdownMenuItem(value: b.id, child: Text(b.name)),
                ],
                onChanged: ref.read(scheduleBranchProvider.notifier).show,
              ),
          ],
        ),
        Text(
          'Cairo time. Lectures come from each class\'s booking periods.',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        if (entries.isEmpty)
          const AppStateView(
            icon: Icons.event_busy_outlined,
            title: 'No lectures this week',
            message:
                'Lectures appear here once a class has a booking period with '
                'sessions in this week.',
          )
        else
          for (final day in days) ...[
            Text(
              '${dayLabel(_weekdayName(day))}, ${formatDate(day)}',
              style: context.appText.labelLarge,
            ),
            const SizedBox(height: AppSpacing.s8),
            AppCard(
              child: Column(
                children: [
                  for (final e in entries.where((e) => e.date == day))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Text(
                        '${e.start}–${e.end}',
                        style: context.appText.labelLarge,
                      ),
                      title: Text(e.item.title),
                      subtitle: Text(
                        '${e.item.branchName} · ${e.period.label}',
                      ),
                      trailing: day.isBefore(today)
                          ? null
                          : TextButton(
                              onPressed: () => unawaited(() async {
                                final change = await showSessionChangeDialog(
                                  context,
                                  date: e.date,
                                  start: e.start,
                                  end: e.end,
                                  today: today,
                                );
                                if (change == null) return;
                                final r = await notifier.run(
                                  (repo) => repo.rescheduleSession(
                                    periodId: e.period.id,
                                    oldDate: e.date,
                                    oldStart: '${e.start}:00',
                                    newDate: change.date,
                                    newStart: change.start,
                                    newEnd: change.end,
                                    reason: change.reason,
                                  ),
                                );
                                if (!context.mounted) return;
                                showDecisionMessage(
                                  context,
                                  ok: r.ok,
                                  message: !r.ok
                                      ? r.message
                                      : change.date == null
                                      ? 'Lecture canceled. Booked students see '
                                            'it in their Schedule.'
                                      : 'Lecture moved. Booked students see the '
                                            'new time in their Schedule.',
                                );
                              }()),
                              child: const Text('Change'),
                            ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
          ],
        if (setup.changes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s8),
          Text('Recent changes', style: context.appText.titleMedium),
          const SizedBox(height: AppSpacing.s8),
          AppCard(
            child: Column(
              children: [
                for (final c in setup.changes.take(10))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      c.newDate == null
                          ? Icons.event_busy_outlined
                          : Icons.update,
                    ),
                    title: Text(
                      classOfPeriod(setup, c.periodId)?.title ?? 'A class',
                    ),
                    subtitle: Text(
                      c.newDate == null
                          ? 'Canceled ${formatDate(c.oldDate)}, ${c.oldStart} · '
                                '${c.reason}'
                          : 'Moved ${formatDate(c.oldDate)}, ${c.oldStart} to '
                                '${formatDate(c.newDate!)}, ${c.newStart} · '
                                '${c.reason}',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

String _weekdayName(DateTime d) => const [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
][d.weekday - 1];
