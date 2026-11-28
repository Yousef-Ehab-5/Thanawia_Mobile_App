import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

/// The centers the teacher works with, and the history of their requests
/// (teacher_affiliations). New requests are answered under Invitations.
class CentersPage extends ConsumerWidget {
  const CentersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final centers = ref.watch(centersProvider);
    return AsyncBody(
      value: centers,
      what: 'your centers',
      onRetry: () => ref.invalidate(centersProvider),
      builder: (all) {
        final active = [
          for (final c in all)
            if (c.isActive) c,
        ];
        final past = [
          for (final c in all)
            if (c.status == 'ended') c,
        ];
        final waiting = all.where((c) => c.isPending).length;
        return PageBody(
          children: [
            if (waiting > 0)
              AppCard(
                child: Text(
                  waiting == 1
                      ? 'A center is waiting for your answer under Invitations.'
                      : '$waiting centers are waiting for your answer under '
                            'Invitations.',
                  style: context.appText.bodyMedium,
                ),
              ),
            const SectionTitle('Centers you teach at'),
            if (active.isEmpty)
              const EmptyNote(
                icon: Icons.apartment_outlined,
                title: 'No center yet',
                message:
                    'When a center asks you to teach there, accept it under '
                    'Invitations.',
              )
            else
              for (final c in active) ...[
                CenterCard(c),
                const SizedBox(height: AppSpacing.s12),
              ],
            if (past.isNotEmpty) ...[
              const SectionTitle('History'),
              for (final c in past) ...[
                CenterCard(c),
                const SizedBox(height: AppSpacing.s12),
              ],
            ],
          ],
        );
      },
    );
  }
}

/// A center, its status and its dates.
class CenterCard extends StatelessWidget {
  const CenterCard(this.c, {this.actions, super.key});

  final CenterAffiliation c;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.textSecondary;
    final (label, tone) = switch (c.status) {
      'pending' => ('Waiting for your answer', AppBadgeTone.warning),
      'active' => ('You teach here', AppBadgeTone.success),
      _ => (c.decidedByMe ? 'You declined' : 'Ended', AppBadgeTone.neutral),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(c.centerName, style: context.appText.titleMedium),
              AppStatusBadge(label: label, tone: tone),
              if (c.isDemo) const AppDemoBadge(label: 'Demo'),
            ],
          ),
          if (c.areas.isNotEmpty)
            Text(
              c.areas.join(' · '),
              style: context.appText.bodyMedium.copyWith(color: muted),
            ),
          if (c.about != null && c.about!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(c.about!, style: context.appText.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s8,
            children: [
              LabeledValue('Requested', fmtInstant(c.requestedAt)),
              if (c.decidedAt != null)
                LabeledValue(
                  c.status == 'active' ? 'Accepted' : 'Decided',
                  fmtInstant(c.decidedAt!),
                ),
              LabeledValue(
                'Your classes here',
                c.classes == 0
                    ? 'None yet'
                    : '${c.classes} (${c.listedClasses} listed)',
              ),
            ],
          ),
          if (actions != null) ...[
            const SizedBox(height: AppSpacing.s12),
            actions!,
          ],
        ],
      ),
    );
  }
}
