import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/audit_tile.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// The append-only audit log: every administrator change with its reason,
/// the centers' and teachers' recorded decisions, and views of a student's
/// or a booking's details. Passwords, tokens and invitation codes are never
/// recorded; entries cannot be edited or deleted (database trigger).
class AuditPage extends ConsumerWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(auditProvider);
    final entity = ref.watch(secondFilterProvider(AdminList.audit));
    return PageBody(
      children: [
        const AppMessageBanner(
          message:
              'Append-only: entries cannot be changed or deleted. Passwords, '
              'tokens and invitation codes are never recorded.',
          tone: AppBannerTone.info,
        ),
        const SizedBox(height: 16),
        ListToolbar(
          list: AdminList.audit,
          searchHint: 'Email, record id, center or reason',
          filters: const [
            ('all', 'Every action'),
            ('create', 'Create'),
            ('update', 'Update'),
            ('verify', 'Verify'),
            ('publish', 'List'),
            ('unlist', 'Unlist'),
            ('suspend', 'Suspend'),
            ('reactivate', 'Reactivate'),
            ('invite', 'Invite'),
            ('accept', 'Accept'),
            ('revoke', 'Revoke'),
            ('cancel', 'Cancel'),
            ('view', 'View'),
          ],
          extra: DropdownButton<String>(
            value: entity,
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem(value: 'all', child: Text('Every record')),
              DropdownMenuItem(value: 'center', child: Text('Centers')),
              DropdownMenuItem(value: 'teacher', child: Text('Teachers')),
              DropdownMenuItem(value: 'account', child: Text('Accounts')),
              DropdownMenuItem(value: 'student', child: Text('Students')),
              DropdownMenuItem(value: 'booking', child: Text('Bookings')),
              DropdownMenuItem(value: 'role_grant', child: Text('Access')),
              DropdownMenuItem(
                value: 'role_invitation',
                child: Text('Invitations'),
              ),
              DropdownMenuItem(
                value: 'staff_invitation',
                child: Text('Staff invitations'),
              ),
              DropdownMenuItem(value: 'catalog_area', child: Text('Areas')),
              DropdownMenuItem(
                value: 'catalog_subject',
                child: Text('Subjects'),
              ),
            ],
            onChanged: (v) {
              if (v != null) {
                ref
                    .read(secondFilterProvider(AdminList.audit).notifier)
                    .choose(v);
              }
            },
          ),
        ),
        ...inlineAsync(
          value: page,
          what: 'the audit log',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(icon: Icons.history, title: 'No entry matches'),
            for (final e in p.rows) AuditTile(e),
            Pager(list: AdminList.audit, total: p.total),
          ],
        ),
      ],
    );
  }
}
