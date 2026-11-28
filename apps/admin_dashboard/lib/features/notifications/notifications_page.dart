import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/audit_tile.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// In-app review notices, read from the server every minute while the
/// dashboard is open. No email, SMS or push is sent.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queues = ref.watch(queuesProvider);
    void open(AdminSection s) =>
        ref.read(adminSectionProvider.notifier).open(s);
    return AsyncBody(
      value: queues,
      what: 'the notifications',
      builder: (q) => PageBody(
        children: [
          const AppMessageBanner(
            message:
                'In-app only: no email, SMS or push notification is sent. The '
                'dashboard reads these again every minute while it is open.',
            tone: AppBannerTone.info,
          ),
          SectionTitle(
            'Booking requests waiting over a day',
            trailing: TextButton(
              onPressed: () => open(AdminSection.bookings),
              child: const Text('Open bookings'),
            ),
          ),
          if (q.requestsWaiting.isEmpty)
            const EmptyNote(
              icon: Icons.task_alt,
              title: 'No center has requests waiting over a day',
            ),
          for (final w in q.requestsWaiting)
            ListRow(
              title: w.centerName,
              pills: [
                StatusPill(
                  countLine(w.waiting, 'request', 'requests'),
                  tone: PillTone.warn,
                ),
              ],
              subtitle:
                  'Oldest sent ${when(w.oldest)}. The center decides in its '
                  'dashboard; contact it if this is unusual.',
            ),
          SectionTitle(
            'Invitations ending within 48 hours',
            trailing: TextButton(
              onPressed: () => open(AdminSection.permissions),
              child: const Text('Open permissions'),
            ),
          ),
          if (q.invitationsExpiring.isEmpty)
            const EmptyNote(
              icon: Icons.task_alt,
              title: 'No open invitation ends soon',
            ),
          for (final i in q.invitationsExpiring)
            ListRow(
              title: i.email,
              pills: [StatusPill(roleLabel(i.kind), tone: PillTone.info)],
              subtitle: '${i.target ?? ''} · ends ${when(i.expiresAt)}',
            ),
          SectionTitle(
            'Access and security changes (14 days)',
            trailing: TextButton(
              onPressed: () => open(AdminSection.audit),
              child: const Text('Open the audit log'),
            ),
          ),
          if (q.securityEvents.isEmpty)
            const EmptyNote(
              icon: Icons.shield_outlined,
              title: 'No change of access in the last 14 days',
            ),
          for (final e in q.securityEvents) AuditTile(e),
        ],
      ),
    );
  }
}
