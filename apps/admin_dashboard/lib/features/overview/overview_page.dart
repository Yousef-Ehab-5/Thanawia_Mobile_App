import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/audit_tile.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Platform figures counted by the server when the page is read, what needs
/// attention, and the latest recorded actions.
class OverviewPage extends ConsumerWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(overviewProvider);
    void open(AdminSection s) =>
        ref.read(adminSectionProvider.notifier).open(s);
    return AsyncBody(
      value: overview,
      what: 'the overview',
      builder: (o) {
        final m = o.metrics;
        final q = o.attention;
        return PageBody(
          children: [
            const AppMessageBanner(
              message:
                  'Every figure is counted by the server when this page is '
                  'read (Refresh reads again). Thanawia processes no '
                  'payments, so no money figures exist.${BuildEnvironment.fictionalToolsAvailable ? ' Fictional demo records are counted like the others.' : ' Only real records are counted.'}',
              tone: AppBannerTone.info,
            ),
            const SectionTitle('Needs attention'),
            Wrap(
              spacing: AppSpacing.s12,
              runSpacing: AppSpacing.s12,
              children: [
                _AttentionCard(
                  icon: Icons.apartment_outlined,
                  count: q.centersToVerify.length,
                  label: 'Centers to verify',
                  onOpen: () => open(AdminSection.approvals),
                ),
                _AttentionCard(
                  icon: Icons.person_outline,
                  count: q.teachersToVerify.length,
                  label: 'Teachers to verify',
                  onOpen: () => open(AdminSection.approvals),
                ),
                _AttentionCard(
                  icon: Icons.hourglass_bottom,
                  count: q.requestsWaiting.length,
                  label: 'Centers with requests waiting over a day',
                  onOpen: () => open(AdminSection.notifications),
                ),
                _AttentionCard(
                  icon: Icons.mail_outline,
                  count: q.invitationsExpiring.length,
                  label: 'Invitations ending within 48 hours',
                  onOpen: () => open(AdminSection.notifications),
                ),
              ],
            ),
            const SectionTitle('Students'),
            MetricTiles(
              metrics: m,
              items: const [
                (Metric.studentAccounts, Icons.school_outlined),
                (Metric.studentsSignedIn30, Icons.login),
                (Metric.studentsActive, Icons.event_available_outlined),
              ],
            ),
            const SectionTitle('Teachers, centers and classes'),
            MetricTiles(
              metrics: m,
              items: const [
                (Metric.teachers, Icons.person_outline),
                (Metric.teachersListed, Icons.visibility_outlined),
                (Metric.teachersLinked, Icons.link),
                (Metric.centers, Icons.apartment_outlined),
                (Metric.centersListed, Icons.visibility_outlined),
                (Metric.centersSuspended, Icons.pause_circle_outline),
                (Metric.branches, Icons.place_outlined),
                (Metric.branchesListed, Icons.visibility_outlined),
                (Metric.classesListed, Icons.groups_outlined),
              ],
            ),
            const SectionTitle('Registrations and bookings'),
            MetricTiles(
              metrics: m,
              items: const [
                (Metric.registrationsPending, Icons.assignment_outlined),
                (Metric.registrationsConfirmed, Icons.assignment_turned_in),
                (Metric.bookingsWaiting, Icons.hourglass_top),
                (Metric.bookingsConfirmed, Icons.check_circle_outline),
                (Metric.bookingsRejected, Icons.block),
                (Metric.bookingsCanceled, Icons.cancel_outlined),
                (Metric.bookingsExpired, Icons.timer_off_outlined),
              ],
            ),
            const SectionTitle('Seats'),
            MetricTiles(
              metrics: m,
              items: const [
                (Metric.seatsQuota, Icons.event_seat_outlined),
                (Metric.seatsConfirmed, Icons.event_seat),
                (Metric.seatsHeld, Icons.pending_outlined),
                (Metric.seatsAvailable, Icons.chair_outlined),
              ],
            ),
            const SectionTitle('Administration'),
            MetricTiles(
              metrics: m,
              items: const [
                (Metric.centersToVerify, Icons.fact_check_outlined),
                (Metric.teachersToVerify, Icons.fact_check_outlined),
                (Metric.invitationsPending, Icons.mail_outline),
                (Metric.accountsSuspended, Icons.lock_outline),
              ],
            ),
            SectionTitle(
              'Latest recorded actions',
              trailing: TextButton(
                onPressed: () => open(AdminSection.audit),
                child: const Text('Open the audit log'),
              ),
            ),
            if (o.recent.isEmpty)
              const EmptyNote(
                icon: Icons.history,
                title: 'Nothing recorded yet',
              )
            else
              for (final a in o.recent) AuditTile(a),
          ],
        );
      },
    );
  }
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({
    required this.icon,
    required this.count,
    required this.label,
    required this.onOpen,
  });

  final IconData icon;
  final int count;
  final String label;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return SizedBox(
      width: 250,
      child: AppCard(
        onTap: onOpen,
        semanticLabel: '$label: $count',
        child: Row(
          children: [
            Icon(
              icon,
              color: count == 0 ? colors.textSecondary : colors.warning,
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$count', style: context.appText.display),
                  Text(label, style: context.appText.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
