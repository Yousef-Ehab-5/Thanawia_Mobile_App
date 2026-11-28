import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_team_repository.dart';
import 'package:thanawia_center_dashboard/features/team/team_notifier.dart';
import 'package:thanawia_center_dashboard/ui/centered_panel.dart';
import 'package:thanawia_center_dashboard/ui/page_body.dart';

/// Staff (Phase 4D, owners only): who can use this dashboard for the center.
/// The owner invites a person by email and removes staff. An invitation gives
/// a one-time code (shown once; no email is sent in development) that the
/// person enters while signed in with that email; it ends after 7 days or
/// when revoked. Staff can handle requests, registrations, classes and the
/// schedule; only owners manage branches, teachers, staff and the center's
/// profile. Owners are added or removed only by Thanawia.
class StaffPage extends ConsumerWidget {
  const StaffPage({required this.center, super.key});

  final CenterAccess center;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(centerTeamProvider(center.centerId));
    return switch (team) {
      AsyncData(:final value) => PageBody(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: AppPrimaryButton(
              label: 'Invite staff',
              icon: Icons.person_add_alt,
              onPressed: () => unawaited(() async {
                final email = await _askEmail(context);
                if (email == null) return;
                final r = await ref
                    .read(centerTeamProvider(center.centerId).notifier)
                    .invite(email);
                if (!context.mounted) return;
                if (r.ok) {
                  await _showCode(context, email, r);
                } else {
                  showDecisionMessage(context, ok: false, message: r.message);
                }
              }()),
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'Staff handle booking requests, registrations, classes and the '
            'schedule. Only owners manage branches, teachers, staff and the '
            'center profile.',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          AppCard(
            child: Column(
              children: [
                for (final m in value.members)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.isMe ? '${m.email} (you)' : m.email),
                    subtitle: Text('Since ${fmtInstant(m.since)}'),
                    trailing: Wrap(
                      spacing: AppSpacing.s8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        AppStatusBadge(
                          label: m.isOwner ? 'Owner' : 'Staff',
                          tone: m.isOwner
                              ? AppBadgeTone.info
                              : AppBadgeTone.neutral,
                        ),
                        if (!m.isOwner)
                          TextButton(
                            onPressed: () => unawaited(() async {
                              final r = await ref
                                  .read(
                                    centerTeamProvider(
                                      center.centerId,
                                    ).notifier,
                                  )
                                  .run(
                                    (repo) => repo.removeStaff(
                                      center.centerId,
                                      m.grantId,
                                    ),
                                  );
                              if (context.mounted) {
                                showDecisionMessage(
                                  context,
                                  ok: r.ok,
                                  message: r.ok
                                      ? '${m.email} no longer has access.'
                                      : r.message,
                                );
                              }
                            }()),
                            child: const Text('Remove'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (value.invitations.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s24),
            Text('Invitations', style: context.appText.titleMedium),
            const SizedBox(height: AppSpacing.s8),
            AppCard(
              child: Column(
                children: [
                  for (final i in value.invitations)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(i.email),
                      subtitle: Text(
                        i.isPending
                            ? 'Sent ${fmtInstant(i.createdAt)} · ends '
                                  '${fmtInstant(i.expiresAt)}'
                            : 'Sent ${fmtInstant(i.createdAt)}',
                      ),
                      trailing: Wrap(
                        spacing: AppSpacing.s8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppStatusBadge(
                            label: _statusLabel(i.status),
                            tone: switch (i.status) {
                              'pending' => AppBadgeTone.warning,
                              'accepted' => AppBadgeTone.success,
                              _ => AppBadgeTone.neutral,
                            },
                          ),
                          if (i.isPending)
                            TextButton(
                              onPressed: () => unawaited(() async {
                                final r = await ref
                                    .read(
                                      centerTeamProvider(
                                        center.centerId,
                                      ).notifier,
                                    )
                                    .run(
                                      (repo) => repo.revokeInvitation(
                                        center.centerId,
                                        i.id,
                                      ),
                                    );
                                if (context.mounted) {
                                  showDecisionMessage(
                                    context,
                                    ok: r.ok,
                                    message: r.ok
                                        ? 'The invitation for ${i.email} '
                                              'was revoked.'
                                        : r.message,
                                  );
                                }
                              }()),
                              child: const Text('Revoke'),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
      AsyncError(:final error) => CenteredPanel(
        child: AppStateView(
          icon: Icons.cloud_off_outlined,
          title: error is LoadFailure && error.offline
              ? 'You\'re offline'
              : 'We couldn\'t load your staff',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(centerTeamProvider(center.centerId)),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

Future<String?> _askEmail(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _EmailDialog());

class _EmailDialog extends StatefulWidget {
  const _EmailDialog();

  @override
  State<_EmailDialog> createState() => _EmailDialogState();
}

class _EmailDialogState extends State<_EmailDialog> {
  final email = TextEditingController();
  String? error;

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  void _save() {
    final value = email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
      setState(() => error = 'Enter a valid email address.');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Invite staff'),
    content: SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You get a one-time code to give them. They sign in to this '
            'dashboard with this email (or create a Thanawia account with it) '
            'and enter the code. They get staff access to this center only. '
            'The code ends after 7 days.',
            style: context.appText.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.s12),
          TextField(
            controller: email,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(labelText: 'Email', errorText: error),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Create invitation')),
    ],
  );
}

String _statusLabel(String status) => switch (status) {
  'pending' => 'Waiting',
  'accepted' => 'Accepted',
  'revoked' => 'Revoked',
  'expired' => 'Expired',
  _ => status,
};

/// Shows the invitation code once, with a copy button.
Future<void> _showCode(
  BuildContext context,
  String email,
  StaffInviteResult invite,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Invitation created'),
    content: SizedBox(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Give this code to $email. It is shown only once and works only '
            'for that email, until ${fmtInstant(invite.expiresAt!)}.',
            style: context.appText.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.s16),
          Semantics(
            label: 'Invitation code ${invite.code}',
            excludeSemantics: true,
            child: SelectableText(
              invite.code!,
              style: context.appText.titleLarge.copyWith(letterSpacing: 1),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'Development: Thanawia does not send invitation emails yet. Send '
            'the code yourself, for example by message.',
            style: context.appText.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () =>
            unawaited(Clipboard.setData(ClipboardData(text: invite.code!))),
        child: const Text('Copy code'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Done'),
      ),
    ],
  ),
);
