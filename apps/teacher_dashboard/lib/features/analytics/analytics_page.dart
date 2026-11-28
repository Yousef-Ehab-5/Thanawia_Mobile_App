import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

final class AnalyticsChoice with ValueEquality {
  const AnalyticsChoice({this.days = 30, this.centerId});

  final int days;
  final String? centerId;

  @override
  List<Object?> get props => [days, centerId];
}

final analyticsChoiceProvider =
    NotifierProvider.autoDispose<AnalyticsChoiceNotifier, AnalyticsChoice>(
      AnalyticsChoiceNotifier.new,
    );

class AnalyticsChoiceNotifier extends Notifier<AnalyticsChoice> {
  @override
  AnalyticsChoice build() => const AnalyticsChoice();

  void days(int d) =>
      state = AnalyticsChoice(days: d, centerId: state.centerId);
  void center(String? id) =>
      state = AnalyticsChoice(days: state.days, centerId: id);
}

/// Enrollment figures from the server (teacher_report): no payments, payroll
/// or revenue.
class AnalyticsPage extends ConsumerWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(analyticsChoiceProvider);
    final notifier = ref.read(analyticsChoiceProvider.notifier);
    final today = ref.watch(todayProvider);
    final query = ReportQuery(
      today.addDays(-(choice.days - 1)),
      today,
      choice.centerId,
    );
    final report = ref.watch(reportProvider(query));
    final centers = ref.watch(centersProvider).value ?? const [];
    return PageBody(
      children: [
        Wrap(
          spacing: AppSpacing.s16,
          runSpacing: AppSpacing.s12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 30, label: Text('30 days')),
                ButtonSegment(value: 90, label: Text('90 days')),
                ButtonSegment(value: 365, label: Text('12 months')),
              ],
              selected: {choice.days},
              onSelectionChanged: (s) => notifier.days(s.first),
            ),
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String?>(
                initialValue: choice.centerId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Center'),
                items: [
                  const DropdownMenuItem<String?>(child: Text('All centers')),
                  for (final c in centers)
                    if (c.status != 'pending')
                      DropdownMenuItem<String?>(
                        value: c.centerId,
                        child: Text(c.centerName),
                      ),
                ],
                onChanged: notifier.center,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'An enrollment is a confirmed booking (one student, one booking '
          'period). Students are counted once each. New enrollments are dated '
          'by the day the center confirmed them; cancellations after '
          'confirming are counted from 28 Nov 2026.',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        ...InlineAsync.children(
          value: report,
          what: 'your analytics',
          onRetry: () => ref.invalidate(reportProvider(query)),
          builder: (r) => [
            Wrap(
              spacing: AppSpacing.s16,
              runSpacing: AppSpacing.s16,
              children: [
                StatTile(
                  icon: Icons.school_outlined,
                  value: '${r.activeStudents}',
                  label: 'Active students',
                  note: 'Unique, in current and upcoming periods',
                ),
                StatTile(
                  icon: Icons.event_seat_outlined,
                  value: '${r.activeEnrollments}',
                  label: 'Active enrollments',
                ),
                StatTile(
                  icon: Icons.trending_up,
                  value: '${r.newEnrollments}',
                  label: 'New enrollments in range',
                  note: '${r.newStudents} unique students',
                ),
                StatTile(
                  icon: Icons.event_busy_outlined,
                  value: '${r.canceledAfterConfirming}',
                  label: 'Canceled after confirming',
                ),
                StatTile(
                  icon: Icons.calendar_month_outlined,
                  value: '${r.lecturesNext7Days}',
                  label: 'Lectures in the next 7 days',
                ),
              ],
            ),
            const SectionTitle('New enrollments per week'),
            AppCard(child: TrendBars(r.trend)),
            const SectionTitle('Active enrollments by center'),
            AppCard(
              child: r.byCenter.isEmpty
                  ? const Text('No active enrollments.')
                  : Column(
                      children: [
                        for (final c in r.byCenter)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(c.name),
                            trailing: Text(
                              '${c.enrollments} enrollments · '
                              '${c.students} students',
                            ),
                          ),
                      ],
                    ),
            ),
            const SectionTitle('Active enrollments by class'),
            AppCard(
              child: r.byClass.isEmpty
                  ? const Text('No active enrollments.')
                  : Column(
                      children: [
                        for (final c in r.byClass)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(c.title),
                            subtitle: c.centerName == null
                                ? null
                                : Text(c.centerName!),
                            trailing: Text('${c.enrollments}'),
                          ),
                      ],
                    ),
            ),
            const SectionTitle('Group occupancy (current and upcoming)'),
            AppCard(
              child: r.periods.isEmpty
                  ? const Text('No current or upcoming booking periods.')
                  : Column(
                      children: [for (final p in r.periods) PeriodFillRow(p)],
                    ),
            ),
          ],
        ),
      ],
    );
  }
}
