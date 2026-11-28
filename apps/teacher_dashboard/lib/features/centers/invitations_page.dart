import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/features/centers/centers_page.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

/// Centers' requests to have the teacher. Accepting lets the center give the
/// teacher classes; declining ends the request. The answer goes through
/// decide_teacher_assignment, which only this teacher's account may call for
/// this teacher, and only once.
class InvitationsPage extends ConsumerWidget {
  const InvitationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final centers = ref.watch(centersProvider);
    final busy = ref.watch(teacherActionsProvider);
    return AsyncBody(
      value: centers,
      what: 'your invitations',
      onRetry: () => ref.invalidate(centersProvider),
      builder: (all) {
        final pending = [
          for (final c in all)
            if (c.isPending) c,
        ];
        return PageBody(
          children: [
            Text(
              'A center can give you classes only after you accept its '
              'request. You can be at several centers at once.',
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            if (pending.isEmpty)
              const EmptyNote(
                icon: Icons.mark_email_read_outlined,
                title: 'No requests waiting',
                message: 'New requests from centers appear here.',
              )
            else
              for (final c in pending) ...[
                CenterCard(
                  c,
                  actions: Wrap(
                    spacing: AppSpacing.s8,
                    children: [
                      AppPrimaryButton(
                        label: 'Accept',
                        icon: Icons.check,
                        loading: busy.contains('center:${c.centerId}'),
                        onPressed: () =>
                            unawaited(_answer(context, ref, c, accept: true)),
                      ),
                      AppSecondaryButton(
                        label: 'Decline',
                        onPressed: busy.contains('center:${c.centerId}')
                            ? null
                            : () => unawaited(
                                _answer(context, ref, c, accept: false),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
              ],
          ],
        );
      },
    );
  }

  Future<void> _answer(
    BuildContext context,
    WidgetRef ref,
    CenterAffiliation c, {
    required bool accept,
  }) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          accept ? 'Teach at ${c.centerName}?' : 'Decline ${c.centerName}?',
        ),
        content: Text(
          accept
              ? '${c.centerName} will be able to give you classes and list '
                    'them for students. You can see your classes and students '
                    'here.'
              : 'The request ends. ${c.centerName} can ask you again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(accept ? 'Accept' : 'Decline'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    final r = await ref
        .read(teacherActionsProvider.notifier)
        .decide(c.centerId, accept: accept);
    if (context.mounted) {
      showDecisionMessage(
        context,
        ok: r.ok,
        message: r.ok
            ? accept
                  ? 'You now teach at ${c.centerName}.'
                  : 'You declined ${c.centerName}.'
            : r.message,
      );
    }
  }
}
