import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

import 'package:thanawia_teacher_dashboard/data/teacher_account_repository.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';

/// Linking this account to a teacher with an invitation code from Thanawia
/// (migration 16). The server accepts the code only for the confirmed email it
/// was sent to; afterwards the account's teacher grants are read again.
final joinTeacherProvider = NotifierProvider<JoinTeacherNotifier, bool>(
  JoinTeacherNotifier.new,
);

/// The state is `true` while a code is being sent.
class JoinTeacherNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  Future<ActionResult> accept(String code) async {
    state = true;
    final outcome = await ref
        .read(teacherAccountRepositoryProvider)
        .acceptInvitation(code.trim());
    if (!ref.mounted) return outcome;
    state = false;
    if (outcome.ok) ref.invalidate(teacherAccessProvider);
    return outcome;
  }
}

/// Asks for the code; shows the result as a message.
Future<void> joinTeacherWithCode(BuildContext context) async {
  final outcome = await showDialog<ActionResult>(
    context: context,
    builder: (_) => const JoinTeacherDialog(),
  );
  if (outcome == null || !context.mounted) return;
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(outcome.message)));
}

class JoinTeacherDialog extends ConsumerStatefulWidget {
  const JoinTeacherDialog({super.key});

  @override
  ConsumerState<JoinTeacherDialog> createState() => _JoinTeacherDialogState();
}

class _JoinTeacherDialogState extends ConsumerState<JoinTeacherDialog> {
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
        .read(joinTeacherProvider.notifier)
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
    final busy = ref.watch(joinTeacherProvider);
    final email = ref.read(teacherAccountRepositoryProvider).email;
    return AlertDialog(
      title: const Text('Link your teacher profile'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter the invitation code Thanawia gave you. It works only '
              'for the email it was sent to'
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
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Link'),
        ),
      ],
    );
  }
}
