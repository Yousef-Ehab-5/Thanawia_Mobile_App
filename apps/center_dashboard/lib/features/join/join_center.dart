import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';

/// Joining a center with a staff invitation code (migration 14). The server
/// accepts the code only for the email it was sent to; afterwards the
/// account's centers are read again, so the dashboard opens the new center.
final joinCenterProvider = NotifierProvider<JoinCenterNotifier, bool>(
  JoinCenterNotifier.new,
);

/// The state is `true` while a code is being sent.
class JoinCenterNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  Future<JoinOutcome> accept(String code) async {
    state = true;
    final outcome = await ref
        .read(dashboardAccountRepositoryProvider)
        .acceptInvitation(code.trim());
    if (!ref.mounted) return outcome;
    state = false;
    if (outcome.ok) ref.invalidate(centerAccessProvider);
    return outcome;
  }
}

/// Asks for the code; shows the result as a message.
Future<void> joinCenterWithCode(BuildContext context) async {
  final outcome = await showDialog<JoinOutcome>(
    context: context,
    builder: (_) => const JoinCenterDialog(),
  );
  if (outcome == null || !context.mounted) return;
  final text = outcome.alreadyMember
      ? 'You are already a member of ${outcome.centerName}.'
      : outcome.role == 'center_owner'
      ? 'You are now an owner of ${outcome.centerName}.'
      : 'You joined ${outcome.centerName} as staff.';
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));
}

class JoinCenterDialog extends ConsumerStatefulWidget {
  const JoinCenterDialog({super.key});

  @override
  ConsumerState<JoinCenterDialog> createState() => _JoinCenterDialogState();
}

class _JoinCenterDialogState extends ConsumerState<JoinCenterDialog> {
  final code = TextEditingController();
  String? error;

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  void _join() => unawaited(() async {
    if (code.text.trim().isEmpty) {
      setState(() => error = 'Enter the code from your invitation.');
      return;
    }
    final outcome = await ref
        .read(joinCenterProvider.notifier)
        .accept(code.text);
    if (!mounted) return;
    if (outcome.ok) {
      Navigator.of(context).pop(outcome);
    } else {
      setState(() => error = outcome.message);
    }
  }());

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(joinCenterProvider);
    final email = ref.read(dashboardAccountRepositoryProvider).email;
    return AlertDialog(
      title: const Text('Join a center'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter the invitation code from the center owner, or the owner '
              'invitation from Thanawia. It works '
              'only for the email it was sent to'
              '${email == null ? '' : ' ($email)'}.',
              style: context.appText.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.s12),
            TextField(
              controller: code,
              autofocus: true,
              enabled: !busy,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Invitation code',
                hintText: 'XXXXX-XXXXX-XXXXX-XXXXX',
                errorText: error,
                errorMaxLines: 4,
              ),
              onSubmitted: (_) => _join(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : _join,
          child: Text(busy ? 'Joining…' : 'Join'),
        ),
      ],
    );
  }
}
