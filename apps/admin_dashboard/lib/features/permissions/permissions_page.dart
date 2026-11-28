import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/record_actions.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

final _tabProvider = NotifierProvider<_TabNotifier, int>(_TabNotifier.new);

class _TabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void choose(int i) => state = i;
}

/// Who may do what: every role grant (center owners and staff, teachers,
/// administrators) and every invitation. Nobody changes their own access;
/// only platform owners touch administrator grants; Thanawia always keeps a
/// platform owner (all checked by the server).
class PermissionsPage extends ConsumerWidget {
  const PermissionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(_tabProvider);
    final owner = ref.watch(identityProvider).isOwner;
    return PageBody(
      children: [
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Access')),
                ButtonSegment(value: 1, label: Text('Invitations')),
              ],
              selected: {tab},
              onSelectionChanged: (s) =>
                  ref.read(_tabProvider.notifier).choose(s.first),
            ),
            if (owner)
              FilledButton.icon(
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: const Text('Invite an administrator'),
                onPressed: () => unawaited(
                  inviteFlow(
                    context,
                    ref,
                    role: 'thanawia_admin',
                    targetId: null,
                    title: 'Invite an administrator',
                    message:
                        'The person joins as administrator staff (never as a '
                        'platform owner) after signing in with this email, '
                        'entering the code in the Admin Dashboard and setting '
                        'up two-step verification.',
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        if (!owner)
          const OwnerOnlyNote(
            'Administrator grants and invitations are for platform owners. '
            'You can revoke center and teacher access.',
          ),
        const SizedBox(height: AppSpacing.s12),
        if (tab == 0) const _Grants() else const _Invitations(),
      ],
    );
  }
}

class _RoleFilter extends ConsumerWidget {
  const _RoleFilter({required this.list, required this.roles});

  final AdminList list;
  final List<(String, String)> roles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(secondFilterProvider(list));
    return DropdownButton<String>(
      value: role,
      underline: const SizedBox.shrink(),
      items: [
        for (final (v, l) in roles) DropdownMenuItem(value: v, child: Text(l)),
      ],
      onChanged: (v) {
        if (v != null) ref.read(secondFilterProvider(list).notifier).choose(v);
      },
    );
  }
}

const _roles = [
  ('all', 'Every role'),
  ('thanawia_admin', 'Administrators'),
  ('center_owner', 'Center owners'),
  ('center_staff', 'Center staff'),
  ('teacher', 'Teachers'),
];

class _Grants extends ConsumerWidget {
  const _Grants();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(grantsProvider);
    final owner = ref.watch(identityProvider).isOwner;
    final busy = ref.watch(adminActionsProvider);
    final actions = ref.read(adminActionsProvider.notifier);

    Future<void> revoke(GrantRow g) async {
      final reason = await askReason(
        context,
        title: 'Revoke this access?',
        message:
            '${g.email} loses "${grantLabel(g.role, g.adminLevel)}"'
            '${g.centerName == null ? '' : ' at ${g.centerName}'}'
            '${g.teacherName == null ? '' : ' for ${g.teacherName}'} at its '
            'next request. Records stay.',
        confirmLabel: 'Revoke',
        destructive: true,
      );
      if (reason == null || !context.mounted) return;
      await runAndShow(context, actions.revokeGrant(g.id, reason));
    }

    Future<void> level(GrantRow g) async {
      final toOwner = g.adminLevel != 'owner';
      final reason = await askReason(
        context,
        title: toOwner
            ? 'Make ${g.email} a platform owner?'
            : 'Make ${g.email} administrator staff?',
        message: toOwner
            ? 'Platform owners can invite and remove administrators, suspend '
                  'accounts with roles, change the catalog and cancel '
                  'bookings in exceptional cases.'
            : 'They keep routine administration and lose owner-only work.',
        confirmLabel: toOwner ? 'Make owner' : 'Make staff',
        destructive: !toOwner,
      );
      if (reason == null || !context.mounted) return;
      await runAndShow(
        context,
        actions.setAdminLevel(g.id, toOwner ? 'owner' : 'staff', reason),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ListToolbar(
          list: AdminList.grants,
          searchHint: 'Email, center or teacher',
          filters: [
            ('active', 'Active'),
            ('revoked', 'Revoked'),
            ('all', 'All'),
          ],
          extra: _RoleFilter(list: AdminList.grants, roles: _roles),
        ),
        ...inlineAsync(
          value: page,
          what: 'the access list',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(
                icon: Icons.admin_panel_settings_outlined,
                title: 'No access matches',
              ),
            for (final g in p.rows)
              ListRow(
                title: g.email + (g.isMe ? ' (you)' : ''),
                pills: [
                  StatusPill(
                    grantLabel(g.role, g.adminLevel),
                    tone: PillTone.info,
                  ),
                  if (g.status != 'active')
                    StatusPill(words(g.status), tone: PillTone.neutral),
                  if (g.suspended)
                    const StatusPill('Account suspended', tone: PillTone.bad),
                ],
                subtitle: [
                  ?g.centerName,
                  ?g.teacherName,
                  'since ${when(g.createdAt)}',
                  if (g.grantedBy != null) 'by ${g.grantedBy}',
                  if (g.revokedAt != null) 'revoked ${when(g.revokedAt)}',
                ].join(' · '),
                trailing: g.status != 'active' || g.isMe
                    ? null
                    : Wrap(
                        spacing: AppSpacing.s4,
                        children: [
                          if (owner && g.role == 'thanawia_admin')
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => unawaited(level(g)),
                              child: Text(
                                g.adminLevel == 'owner'
                                    ? 'Make staff'
                                    : 'Make owner',
                              ),
                            ),
                          if (owner || g.role != 'thanawia_admin')
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => unawaited(revoke(g)),
                              child: const Text('Revoke'),
                            ),
                        ],
                      ),
              ),
            Pager(list: AdminList.grants, total: p.total),
          ],
        ),
      ],
    );
  }
}

class _Invitations extends ConsumerWidget {
  const _Invitations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(invitationsProvider);
    final owner = ref.watch(identityProvider).isOwner;
    final busy = ref.watch(adminActionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppMessageBanner(
          message:
              'Codes are never shown again after they are made and never '
              'stored in readable form. Center staff invitations are made '
              'and revoked by each center\'s owner.',
          tone: AppBannerTone.info,
        ),
        const SizedBox(height: AppSpacing.s12),
        const ListToolbar(
          list: AdminList.invitations,
          filters: [
            ('all', 'All'),
            ('pending', 'Open'),
            ('accepted', 'Accepted'),
            ('expired', 'Expired'),
            ('revoked', 'Revoked'),
          ],
          extra: _RoleFilter(list: AdminList.invitations, roles: _roles),
        ),
        ...inlineAsync(
          value: page,
          what: 'the invitations',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(icon: Icons.mail_outline, title: 'No invitation'),
            for (final i in p.rows)
              ListRow(
                title: i.email,
                pills: [
                  StatusPill(roleLabel(i.role), tone: PillTone.info),
                  StatusPill(
                    invitationLabel(i.status),
                    tone: outcomeTone(i.status),
                  ),
                ],
                subtitle: [
                  ?i.target,
                  'made ${when(i.createdAt)}',
                  if (i.invitedBy != null) 'by ${i.invitedBy}',
                  if (i.status == 'pending') 'ends ${when(i.expiresAt)}',
                  if (i.decidedAt != null)
                    '${words(i.status)} ${when(i.decidedAt)}',
                ].join(' · '),
                trailing: i.revocable && (owner || i.role != 'thanawia_admin')
                    ? TextButton(
                        onPressed: busy
                            ? null
                            : () => unawaited(
                                runAndShow(
                                  context,
                                  ref
                                      .read(adminActionsProvider.notifier)
                                      .revokeInvitation(i.id),
                                ),
                              ),
                        child: const Text('Revoke'),
                      )
                    : null,
              ),
            Pager(list: AdminList.invitations, total: p.total),
          ],
        ),
        Text(
          'Invitation emails are not sent yet (a production dependency): '
          'give each code to its person privately.',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
