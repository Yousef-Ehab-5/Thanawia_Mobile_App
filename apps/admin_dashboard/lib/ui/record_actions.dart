import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';

/// The verification, listing and suspension buttons of a center or a
/// teacher. Only the changes allowed now are offered; the server checks them
/// again (suspension is for platform owners).
class RecordStateActions extends ConsumerWidget {
  const RecordStateActions({
    required this.kind,
    required this.name,
    required this.status,
    required this.verification,
    required this.suspended,
    required this.isDemo,
    required this.onAction,
    this.impact,
    super.key,
  });

  /// "center" or "teacher".
  final String kind;
  final String name;
  final String status;
  final String verification;
  final bool suspended;
  final bool isDemo;

  /// What a suspension touches, in words (centers).
  final String? impact;
  final Future<ActionResult> Function(String action, String? reason) onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(adminActionsProvider);
    final owner = ref.watch(identityProvider).isOwner;

    Future<void> act(
      String action, {
      String? title,
      String? message,
      bool reason = false,
      bool destructive = false,
    }) async {
      String? why;
      if (reason) {
        why = await askReason(
          context,
          title: title!,
          message: message!,
          confirmLabel: words(action),
          destructive: destructive,
        );
        if (why == null) return;
      } else if (title != null &&
          !await confirm(
            context,
            title: title,
            message: message!,
            confirmLabel: words(action),
          )) {
        return;
      }
      if (!context.mounted) return;
      await runAndShow(context, onAction(action, why));
    }

    final buttons = <Widget>[
      if (!suspended && verification != 'verified')
        FilledButton.icon(
          icon: const Icon(Icons.verified_outlined),
          label: const Text('Verify'),
          onPressed: busy
              ? null
              : () => unawaited(
                  act(
                    'verify',
                    title: 'Verify $name?',
                    message:
                        'Confirm you checked this $kind\'s identity and '
                        'details outside Thanawia. It can then be listed.',
                  ),
                ),
        ),
      if (!suspended && verification != 'rejected' && status != 'published')
        OutlinedButton(
          onPressed: busy
              ? null
              : () => unawaited(
                  act(
                    'reject',
                    title: 'Reject the verification?',
                    message:
                        'The $kind stays unlisted until it is verified. Say '
                        'why.',
                    reason: true,
                    destructive: true,
                  ),
                ),
          child: const Text('Reject verification'),
        ),
      if (!suspended && status != 'published')
        OutlinedButton.icon(
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('List for students'),
          onPressed: busy || (verification != 'verified' && !isDemo)
              ? null
              : () => unawaited(act('publish')),
        ),
      if (!suspended && status == 'published')
        OutlinedButton.icon(
          icon: const Icon(Icons.visibility_off_outlined),
          label: const Text('Unlist'),
          onPressed: busy
              ? null
              : () => unawaited(
                  act(
                    'unlist',
                    title: 'Unlist $name?',
                    message:
                        'Students no longer find it. Current bookings stay.',
                    reason: true,
                  ),
                ),
        ),
      if (owner && !suspended)
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          icon: const Icon(Icons.pause_circle_outline),
          label: const Text('Suspend'),
          onPressed: busy
              ? null
              : () => unawaited(
                  act(
                    'suspend',
                    title: 'Suspend $name?',
                    message:
                        'It is hidden from students and its classes take no '
                        'new booking requests. Current registrations and '
                        'bookings are NOT canceled.'
                        '${kind == 'teacher' ? ' The teacher\'s account loses Teacher Dashboard access.' : ''}'
                        '${impact == null ? '' : '\n\nThis touches: $impact'}',
                    reason: true,
                    destructive: true,
                  ),
                ),
        ),
      if (owner && suspended)
        FilledButton.icon(
          icon: const Icon(Icons.play_circle_outline),
          label: const Text('Reactivate'),
          onPressed: busy
              ? null
              : () => unawaited(
                  act(
                    'reactivate',
                    title: 'Reactivate $name?',
                    message: 'It gets back the status it had before.',
                    reason: true,
                  ),
                ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: buttons,
        ),
        if (!owner) ...[
          const SizedBox(height: AppSpacing.s8),
          const OwnerOnlyNote(
            'Suspending and reactivating are for platform owners.',
          ),
        ],
        if (!suspended &&
            status != 'published' &&
            verification != 'verified' &&
            !isDemo) ...[
          const SizedBox(height: AppSpacing.s8),
          const OwnerOnlyNote('Verify it before listing it for students.'),
        ],
      ],
    );
  }
}

/// Asks for the email, creates the invitation and shows its code once.
Future<void> inviteFlow(
  BuildContext context,
  WidgetRef ref, {
  required String role,
  required String? targetId,
  required String title,
  required String message,
}) async {
  final values = await askFields(
    context,
    title: title,
    message: message,
    fields: const [FieldSpec('Email of the person', hint: 'name@example.com')],
    confirmLabel: 'Create the invitation',
  );
  if (values == null || !context.mounted) return;
  final email = values.first.toLowerCase();
  final (result, invitation) = await ref
      .read(adminActionsProvider.notifier)
      .invite(role: role, targetId: targetId, email: email);
  if (!context.mounted) return;
  if (invitation == null) {
    showResult(context, result);
    return;
  }
  await showInvitationCode(
    context,
    invitation: invitation,
    who: email,
    expires: when(invitation.expiresAt),
  );
}

/// Asks for a phone number and its kind, then adds it as verified today.
Future<void> addPhoneFlow(
  BuildContext context,
  WidgetRef ref, {
  required String ownerKind,
  required String ownerId,
}) async {
  final values = await askFields(
    context,
    title: 'Add a verified phone number',
    message:
        'Add only a number you checked with the $ownerKind. It is shown to '
        'students as a contact (call), or as WhatsApp if you tick the box.',
    fields: const [FieldSpec('Phone number', hint: '+201001234567')],
    checkbox: 'This is a WhatsApp number',
    confirmLabel: 'Add',
  );
  if (values == null || !context.mounted) return;
  await runAndShow(
    context,
    ref
        .read(adminActionsProvider.notifier)
        .addContact(
          ownerKind: ownerKind,
          ownerId: ownerId,
          kind: values[1] == 'yes' ? 'whatsapp' : 'call',
          phone: values[0],
        ),
  );
}
