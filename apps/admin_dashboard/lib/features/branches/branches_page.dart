import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Every branch, for review. Branches are added and changed by their center
/// in the Center Dashboard; a center's suspension hides them all.
class BranchesPage extends ConsumerWidget {
  const BranchesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(branchesProvider);
    return PageBody(
      children: [
        const AppMessageBanner(
          message:
              'Branches are managed by their centers. Review them here; to '
              'stop a center\'s branches being shown, unlist or suspend the '
              'center.',
          tone: AppBannerTone.info,
        ),
        const SizedBox(height: AppSpacing.s16),
        const ListToolbar(
          list: AdminList.branches,
          searchHint: 'Branch, center or area',
        ),
        ...inlineAsync(
          value: page,
          what: 'the branches',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(
                icon: Icons.place_outlined,
                title: 'No branch matches',
              ),
            for (final b in p.rows)
              ListRow(
                title: '${b.name} · ${b.centerName}',
                pills: [
                  StatusPill(
                    listingLabel(b.status),
                    tone: listingTone(b.status),
                  ),
                  if (b.isDemo) const StatusPill('Demo'),
                ],
                subtitle: [
                  b.area,
                  ?b.address,
                  countLine(b.classesListed, 'class listed', 'classes listed'),
                  'details checked ${day(b.verifiedOn)}',
                ].join(' · '),
              ),
            Pager(list: AdminList.branches, total: p.total),
          ],
        ),
      ],
    );
  }
}
