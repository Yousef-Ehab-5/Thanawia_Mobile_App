import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Every center registration, read only: centers decide registrations
/// (hard rule 10); administrators never write their status.
class RegistrationsPage extends ConsumerWidget {
  const RegistrationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(registrationsProvider);
    return PageBody(
      children: [
        const AppMessageBanner(
          message:
              'Read only. Each center confirms, returns or rejects its own '
              'registrations in the Center Dashboard.',
          tone: AppBannerTone.info,
        ),
        const SizedBox(height: AppSpacing.s16),
        const ListToolbar(
          list: AdminList.registrations,
          searchHint: 'Student or center',
          filters: [
            ('all', 'All'),
            ('pending', 'Waiting'),
            ('confirmed', 'Confirmed'),
            ('rejected', 'Rejected'),
            ('canceled', 'Canceled'),
          ],
        ),
        ...inlineAsync(
          value: page,
          what: 'the registrations',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(
                icon: Icons.assignment_outlined,
                title: 'No registration matches',
              ),
            for (final r in p.rows)
              ListRow(
                title: '${r.studentName} · ${r.centerName}',
                pills: [
                  StatusPill(
                    registrationLabel(r.status),
                    tone: outcomeTone(r.status),
                  ),
                ],
                subtitle:
                    'Year ${r.year} · version ${r.version} · sent '
                    '${when(r.submittedAt)}'
                    '${r.decidedAt == null ? '' : ' · decided ${when(r.decidedAt)}'}',
                onTap: () => unawaited(
                  showDetail(
                    context,
                    title: 'Registration',
                    child: RegistrationHistoryView(
                      id: r.id,
                      title: '${r.studentName} · ${r.centerName}',
                    ),
                  ),
                ),
              ),
            Pager(list: AdminList.registrations, total: p.total),
          ],
        ),
      ],
    );
  }
}

/// The registration's lifecycle history (opening it is audited).
class RegistrationHistoryView extends ConsumerWidget {
  const RegistrationHistoryView({
    required this.id,
    required this.title,
    super.key,
  });

  final String id;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AppMessageBanner(
        message: 'Opening a history is recorded in the audit log.',
        tone: AppBannerTone.info,
      ),
      const SizedBox(height: AppSpacing.s16),
      Text(title, style: context.appText.titleMedium),
      const SizedBox(height: AppSpacing.s12),
      DashboardHistoryView(
        history: ref.watch(lifecycleHistoryProvider(('registration', id))),
        onRetry: () =>
            ref.invalidate(lifecycleHistoryProvider(('registration', id))),
        showActorIds: true,
      ),
    ],
  );
}
