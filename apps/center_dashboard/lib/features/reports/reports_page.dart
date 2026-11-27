import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_report_repository.dart';
import 'package:thanawia_center_dashboard/ui/centered_panel.dart';
import 'package:thanawia_center_dashboard/ui/page_body.dart';

/// The range shown, in days back from today (Cairo), today included.
final reportDaysProvider = NotifierProvider<ReportDays, int>(ReportDays.new);

class ReportDays extends Notifier<int> {
  @override
  int build() => 30;

  void show(int days) => state = days;
}

/// The report of one center over the chosen range, from the server.
final centerReportProvider = FutureProvider.autoDispose
    .family<CenterReport, (String, int)>((ref, key) async {
      final (centerId, days) = key;
      ref.watch(accountIdProvider);
      final today = ref.read(clockProvider).today();
      final to = DateTime(today.year, today.month, today.day);
      final from = DateTime(to.year, to.month, to.day - (days - 1));
      final result = await ref
          .read(centerReportRepositoryProvider)
          .report(centerId, from, to);
      return switch (result) {
        Ok(:final value) => value,
        Err(:final failure) => throw LoadFailure(failure),
      };
    });

/// Reports (Phase 4E): requests and their outcomes, decision time,
/// registrations and the seat fill of each period, for a chosen range.
class ReportsPage extends ConsumerWidget {
  const ReportsPage({required this.centerId, super.key});

  final String centerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(reportDaysProvider);
    final report = ref.watch(centerReportProvider((centerId, days)));
    return PageBody(
      children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 7, label: Text('7 days')),
            ButtonSegment(value: 30, label: Text('30 days')),
            ButtonSegment(value: 90, label: Text('90 days')),
          ],
          selected: {days},
          onSelectionChanged: (v) =>
              ref.read(reportDaysProvider.notifier).show(v.first),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Requests and registrations sent in the range; seat fill of the '
          'current and upcoming periods. Computed on the server, Cairo dates.',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        switch (report) {
          AsyncData(:final value) => _Report(report: value),
          AsyncError(:final error) => CenteredPanel(
            child: AppStateView(
              icon: Icons.cloud_off_outlined,
              title: error is LoadFailure && error.offline
                  ? 'You\'re offline'
                  : 'We couldn\'t load the report',
              message: 'Check your connection and try again.',
              actionLabel: 'Try again',
              onAction: () =>
                  ref.invalidate(centerReportProvider((centerId, days))),
            ),
          ),
          _ => const Padding(
            padding: EdgeInsets.all(AppSpacing.s32),
            child: Center(child: CircularProgressIndicator()),
          ),
        },
      ],
    );
  }
}

class _Report extends StatelessWidget {
  const _Report({required this.report});

  final CenterReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final decided = r.confirmed + r.rejected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s12,
          children: [
            _Tile('Booking requests', '${r.requests}'),
            _Tile('Confirmed', '${r.confirmed}'),
            _Tile(
              'Accepted of decided',
              decided == 0 ? '—' : '${(100 * r.confirmed / decided).round()}%',
            ),
            _Tile('Median time to decide', _duration(r.medianDecisionHours)),
            _Tile('Students with a place', '${r.studentsConfirmed}'),
            _Tile('Registrations', '${r.registrations}'),
          ],
        ),
        const SizedBox(height: AppSpacing.s16),
        AppCard(
          child: Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s8,
            children: [
              LabeledValue('Rejected', '${r.rejected}'),
              LabeledValue('Still waiting', '${r.waiting}'),
              LabeledValue('Expired without a decision', '${r.expired}'),
              LabeledValue('Canceled by students', '${r.canceledByStudent}'),
              LabeledValue('Canceled by the center', '${r.canceledByCenter}'),
              LabeledValue(
                'Registrations confirmed',
                '${r.registrationsConfirmed}',
              ),
              LabeledValue(
                'Registrations waiting',
                '${r.registrationsPending}',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s24),
        Text('Seat fill by period', style: context.appText.titleMedium),
        const SizedBox(height: AppSpacing.s8),
        if (r.periods.isEmpty)
          const AppStateView(
            icon: Icons.event_seat_outlined,
            title: 'No current or upcoming periods',
            message: 'Add booking periods to your classes to see their seats.',
          )
        else
          AppCard(
            child: Column(
              children: [for (final p in r.periods) _FillRow(fill: p)],
            ),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$label: $value',
    excludeSemantics: true,
    child: SizedBox(
      width: 200,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: context.appText.display),
            Text(
              label,
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FillRow extends StatelessWidget {
  const _FillRow({required this.fill});

  final PeriodFill fill;

  @override
  Widget build(BuildContext context) {
    final f = fill;
    final taken = f.confirmed + f.held;
    final share = f.quota == 0 ? 0.0 : (taken / f.quota).clamp(0.0, 1.0);
    final text =
        '${f.confirmed} confirmed'
        '${f.held == 0 ? '' : ' + ${f.held} held'} of ${f.quota}';
    return Semantics(
      container: true,
      label: '${f.classTitle}, ${f.label}: $text',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${f.classTitle} · ${f.label}',
              style: context.appText.labelLarge,
            ),
            Text(
              f.branchName,
              style: context.appText.caption.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: share, minHeight: 8),
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Text(text, style: context.appText.bodyMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "45 min" under an hour, else "4.5 h"; a dash when nothing was decided.
String _duration(double? hours) {
  if (hours == null) return '—';
  if (hours < 1) return '${(hours * 60).round()} min';
  return '${hours.toStringAsFixed(1)} h';
}
