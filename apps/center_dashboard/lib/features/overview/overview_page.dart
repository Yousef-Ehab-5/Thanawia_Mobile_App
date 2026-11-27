import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/features/console/center_view.dart';
import 'package:thanawia_center_dashboard/features/shell/dashboard_shell.dart';
import 'package:thanawia_center_dashboard/ui/page_body.dart';
import 'package:thanawia_center_dashboard/ui/status_badges.dart';

/// What needs the center now, from the server's own records (no invented
/// figures): requests and registrations waiting, confirmed bookings, seats.
class OverviewPage extends ConsumerWidget {
  const OverviewPage({required this.view, super.key});

  final CenterView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open(DashboardSection s) =>
        ref.read(dashboardSectionProvider.notifier).open(s);
    final seats = [
      for (final p in view.periods)
        if (p.availability case SeatsAvailable(:final count)) count,
    ].fold<int>(0, (a, b) => a + b);
    final waiting = view.bookingsIn(BookingView.awaiting).take(5).toList();
    return PageBody(
      children: [
        Wrap(
          spacing: AppSpacing.s16,
          runSpacing: AppSpacing.s16,
          children: [
            _Stat(
              label: 'Booking requests waiting',
              value: view.pendingBookings,
              icon: Icons.event_seat_outlined,
              onTap: () => open(DashboardSection.bookings),
            ),
            _Stat(
              label: 'Registrations waiting',
              value: view.pendingRegistrations,
              icon: Icons.assignment_ind_outlined,
              onTap: () => open(DashboardSection.registrations),
            ),
            _Stat(
              label: 'Confirmed bookings',
              value: view.countBookings(BookingView.confirmed),
              icon: Icons.check_circle_outline,
            ),
            _Stat(
              label: 'Seats available through Thanawia',
              value: seats,
              icon: Icons.groups_outlined,
              onTap: () => open(DashboardSection.classes),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s24),
        Text('Needs your decision', style: context.appText.titleMedium),
        const SizedBox(height: AppSpacing.s8),
        if (waiting.isEmpty)
          Text(
            'Nothing is waiting. New requests appear here on their own.',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          )
        else
          AppCard(
            child: Column(
              children: [
                for (final b in waiting)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(b.studentName),
                    subtitle: Text(
                      '${b.classTitle} · ${b.details.period.label} · '
                      'requested ${fmtInstant(b.details.booking.requestedAt)}',
                    ),
                    trailing: BookingStatusBadge(b.view),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: AppSecondaryButton(
                    label: 'Review booking requests',
                    onPressed: () => open(DashboardSection.bookings),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.icon,
    this.onTap,
  });

  final String label;
  final int value;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: AppCard(
        onTap: onTap,
        semanticLabel: '$label: $value',
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 32),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$value', style: context.appText.display),
                  Text(
                    label,
                    style: context.appText.bodyMedium.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
