import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/onboarding/onboarding_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Centers and teachers waiting for verification. Verifying confirms that
/// Thanawia checked them outside the app; listing is a separate step.
class ApprovalsPage extends ConsumerWidget {
  const ApprovalsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queues = ref.watch(queuesProvider);
    final actions = ref.read(adminActionsProvider.notifier);
    final busy = ref.watch(adminActionsProvider);

    void review(AdminSection section, AdminList list) {
      ref.read(listQueryProvider(list).notifier).filter('to_verify');
      ref.read(adminSectionProvider.notifier).open(section);
    }

    Future<void> verify(String kind, ReviewItem item) async {
      final ok = await confirm(
        context,
        title: 'Verify ${item.name}?',
        message:
            'Confirm you checked this $kind\'s identity and details outside '
            'Thanawia. Listing it for students is a separate step.',
        confirmLabel: 'Verify',
      );
      if (!ok || !context.mounted) return;
      await runAndShow(
        context,
        kind == 'center'
            ? actions.setCenterState(item.id, 'verify')
            : actions.setTeacherState(item.id, 'verify'),
      );
    }

    Widget item(String kind, ReviewItem i, AdminSection s, AdminList l) =>
        ListRow(
          title: i.name,
          pills: [
            StatusPill(listingLabel(i.status), tone: listingTone(i.status)),
            if (i.isDemo) const StatusPill('Demo'),
          ],
          subtitle: 'Added ${when(i.since)}',
          trailing: Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => review(s, l),
                child: const Text('Review'),
              ),
              FilledButton(
                onPressed: busy ? null : () => unawaited(verify(kind, i)),
                child: const Text('Verify'),
              ),
            ],
          ),
        );

    return AsyncBody(
      value: queues,
      what: 'the approvals',
      builder: (q) => PageBody(
        children: [
          Text(
            'Review opens the record with everything about it (owners, '
            'branches, classes). Rejecting a verification needs a reason and '
            'is done from the record.',
            style: context.appText.bodyMedium,
          ),
          SectionTitle('Centers to verify (${q.centersToVerify.length})'),
          if (q.centersToVerify.isEmpty)
            const EmptyNote(
              icon: Icons.task_alt,
              title: 'No center is waiting',
            ),
          for (final c in q.centersToVerify)
            item('center', c, AdminSection.centers, AdminList.centers),
          SectionTitle('Teachers to verify (${q.teachersToVerify.length})'),
          if (q.teachersToVerify.isEmpty)
            const EmptyNote(
              icon: Icons.task_alt,
              title: 'No teacher is waiting',
            ),
          for (final t in q.teachersToVerify)
            item('teacher', t, AdminSection.teachers, AdminList.teachers),
          const ProfileReviewsSection(),
        ],
      ),
    );
  }
}
