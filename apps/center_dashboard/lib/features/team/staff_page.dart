import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/features/team/team_notifier.dart';
import 'package:thanawia_center_dashboard/ui/centered_panel.dart';
import 'package:thanawia_center_dashboard/ui/page_body.dart';

/// Staff (Phase 4D, owners only): who can use this dashboard for the center.
/// The owner adds an existing Thanawia account as staff and removes staff.
/// Staff can handle requests, registrations, classes and the schedule; only
/// owners manage branches, teachers, staff and the center's profile. Owners
/// are added or removed only by Thanawia.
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
              label: 'Add staff',
              icon: Icons.person_add_alt,
              onPressed: () => unawaited(() async {
                final email = await _askEmail(context);
                if (email == null) return;
                final r = await ref
                    .read(centerTeamProvider(center.centerId).notifier)
                    .run((repo) => repo.addStaff(center.centerId, email));
                if (context.mounted) {
                  showDecisionMessage(
                    context,
                    ok: r.ok,
                    message: r.ok
                        ? 'Added as staff. They see this center the next time '
                              'they sign in.'
                        : r.message,
                  );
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
      setState(() => error = 'Enter the email of their Thanawia account.');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add staff'),
    content: SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'The person needs a Thanawia account. They get staff access to '
            'this center only.',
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
      FilledButton(onPressed: _save, child: const Text('Add staff')),
    ],
  );
}
