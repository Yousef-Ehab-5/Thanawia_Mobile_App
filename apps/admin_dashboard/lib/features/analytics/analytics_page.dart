import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Platform analytics counted by the server (admin_report). Students and
/// enrollments are counted apart: one student can hold several places.
class AnalyticsPage extends ConsumerWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(reportRangeProvider);
    final report = ref.watch(reportProvider);
    return PageBody(
      children: [
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            for (final d in const [30, 90, 180, 365])
              ChoiceChip(
                label: Text('Last $d days'),
                selected: d == days,
                onSelected: (_) =>
                    ref.read(reportRangeProvider.notifier).choose(d),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        const AppMessageBanner(
          message:
              'Definitions. Requests: booking requests sent in the range. '
              'Approval rate: confirmed ÷ (confirmed + rejected) of those. '
              'Cancellation rate: canceled (by a student, a center or '
              'Thanawia; ended holds are counted as expired) ÷ requests. '
              'Enrollment: a confirmed booking of a period that has not '
              'ended (today, whatever the range). No payment figures exist.',
          tone: AppBannerTone.info,
        ),
        ...inlineAsync(
          value: report,
          what: 'the analytics',
          builder: (r) => [
            SectionTitle('Booking requests, ${dateRange(r.from, r.to)}'),
            _RequestTiles(r.requests),
            const SectionTitle('Active enrollments now'),
            Wrap(
              spacing: AppSpacing.s12,
              runSpacing: AppSpacing.s12,
              children: [
                StatTile(
                  icon: Icons.event_seat,
                  value: '${r.active.enrollments}',
                  label: 'Enrollments',
                  note: 'Confirmed places in periods that have not ended.',
                ),
                StatTile(
                  icon: Icons.school_outlined,
                  value: '${r.active.uniqueStudents}',
                  label: 'Unique students',
                  note: 'Each student counted once.',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            Wrap(
              spacing: AppSpacing.s12,
              runSpacing: AppSpacing.s12,
              children: [
                _BreakdownCard('By center', r.active.byCenter),
                _BreakdownCard('By teacher', r.active.byTeacher),
                _BreakdownCard('By subject', r.active.bySubject),
                _BreakdownCard('By area', r.active.byArea),
              ],
            ),
            const SectionTitle('Growth per week (new records)'),
            _GrowthTable(r.weeks),
            const SectionTitle(
              'Occupancy of listed periods that have not ended',
            ),
            if (r.occupancy.isEmpty)
              const EmptyNote(
                icon: Icons.event_seat_outlined,
                title: 'No current period in a listed class',
              ),
            for (final o in r.occupancy)
              Semantics(
                container: true,
                label:
                    '${o.title}, ${o.period}: ${o.confirmed} confirmed, '
                    '${o.held} waiting, quota ${o.quota}',
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${o.title} · ${o.period}',
                              style: context.appText.bodyMedium,
                            ),
                          ),
                          Text(
                            '${o.confirmed}'
                            '${o.held > 0 ? ' + ${o.held}' : ''} / ${o.quota}',
                            style: context.appText.labelLarge,
                          ),
                        ],
                      ),
                      if (o.center != null)
                        Text(
                          o.center!,
                          style: context.appText.caption.copyWith(
                            color: context.appColors.textSecondary,
                          ),
                        ),
                      const SizedBox(height: AppSpacing.s4),
                      FillBar(
                        quota: o.quota,
                        confirmed: o.confirmed,
                        held: o.held,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _RequestTiles extends StatelessWidget {
  const _RequestTiles(this.r);

  final RequestFigures r;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.s12,
    runSpacing: AppSpacing.s12,
    children: [
      StatTile(
        icon: Icons.send_outlined,
        value: '${r.requests}',
        label: 'Requests',
        note: 'From ${r.uniqueStudents} unique students.',
      ),
      StatTile(
        icon: Icons.check_circle_outline,
        value: percent(r.approvalRate),
        label: 'Approval rate',
        note: '${r.confirmed} confirmed, ${r.rejected} rejected.',
      ),
      StatTile(
        icon: Icons.cancel_outlined,
        value: percent(r.cancellationRate),
        label: 'Cancellation rate',
        note: '${r.canceled} canceled.',
      ),
      StatTile(
        icon: Icons.timer_off_outlined,
        value: '${r.expired}',
        label: 'Expired holds',
        note: '${r.waiting} still waiting.',
      ),
    ],
  );
}

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard(this.title, this.rows);

  final String title;
  final List<Breakdown> rows;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 360,
    child: AppCard(
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.appText.labelLarge),
          const SizedBox(height: AppSpacing.s8),
          if (rows.isEmpty)
            Text('No enrollment now.', style: context.appText.bodyMedium)
          else
            Table(
              columnWidths: const {
                0: FlexColumnWidth(),
                1: IntrinsicColumnWidth(),
                2: IntrinsicColumnWidth(),
              },
              children: [
                TableRow(
                  children: [
                    const SizedBox.shrink(),
                    _cell(context, 'Places', header: true),
                    _cell(context, 'Students', header: true),
                  ],
                ),
                for (final b in rows)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(b.name, style: context.appText.bodyMedium),
                      ),
                      _cell(context, '${b.enrollments}'),
                      _cell(context, '${b.students}'),
                    ],
                  ),
              ],
            ),
        ],
      ),
    ),
  );

  Widget _cell(BuildContext context, String text, {bool header = false}) =>
      Padding(
        padding: const EdgeInsets.only(left: AppSpacing.s16, top: 4, bottom: 4),
        child: Text(
          text,
          textAlign: TextAlign.right,
          style: header
              ? context.appText.caption.copyWith(
                  color: context.appColors.textSecondary,
                )
              : context.appText.labelLarge,
        ),
      );
}

class _GrowthTable extends StatelessWidget {
  const _GrowthTable(this.weeks);

  final List<GrowthWeek> weeks;

  @override
  Widget build(BuildContext context) {
    if (weeks.isEmpty) {
      return const EmptyNote(icon: Icons.insights, title: 'No week in range');
    }
    const heads = [
      'Week of',
      'Students',
      'Teachers',
      'Centers',
      'Registrations',
      'Booking requests',
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingTextStyle: context.appText.caption.copyWith(
          color: context.appColors.textSecondary,
        ),
        columns: [
          for (final (i, h) in heads.indexed)
            DataColumn(label: Text(h), numeric: i > 0),
        ],
        rows: [
          for (final w in weeks.reversed)
            DataRow(
              cells: [
                DataCell(Text(day(w.weekStart))),
                DataCell(Text('${w.students}')),
                DataCell(Text('${w.teachers}')),
                DataCell(Text('${w.centers}')),
                DataCell(Text('${w.registrations}')),
                DataCell(Text('${w.bookings}')),
              ],
            ),
        ],
      ),
    );
  }
}
