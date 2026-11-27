import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/features/console/center_view.dart';
import 'package:thanawia_center_dashboard/ui/page_body.dart';

/// Each class period with the seats Thanawia can account for (the quota the
/// center gives Thanawia, minus confirmed bookings and live holds, computed by
/// the server at this moment).
class ClassesPage extends StatelessWidget {
  const ClassesPage({required this.view, super.key});

  final CenterView view;

  @override
  Widget build(BuildContext context) {
    if (view.periods.isEmpty) {
      return const PageBody(
        children: [
          AppStateView(
            icon: Icons.groups_outlined,
            title: 'No bookable class periods yet',
            message:
                'Class periods appear here once they are opened for booking.',
          ),
        ],
      );
    }
    return PageBody(
      children: [
        Text(
          'Seats shown are the places given to Thanawia for each period, '
          'after confirmed bookings and requests still on hold.',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        for (final row in view.periods) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.group.title, style: context.appText.titleMedium),
                Text(
                  row.group.whereLabel,
                  style: context.appText.bodyMedium.copyWith(
                    color: context.appColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                Wrap(
                  spacing: AppSpacing.s24,
                  runSpacing: AppSpacing.s8,
                  children: [
                    LabeledValue('Period', row.period.label),
                    LabeledValue(
                      'Sessions',
                      fmtSessions(row.period.sessions.length),
                    ),
                    LabeledValue('Times', fmtSlots(row.group.slots)),
                    LabeledValue('Seats', fmtSeats(row.availability)),
                    LabeledValue('Quota', '${row.period.quota}'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
      ],
    );
  }
}
