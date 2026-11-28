import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/features/settings/password_form.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// The administrator's own account, and a basic status of the backend as
/// the database reports it. Logs, keys and infrastructure stay in the
/// Supabase console; none of them is reachable from this dashboard.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(identityProvider);
    final status = ref.watch(systemStatusProvider);
    return PageBody(
      children: [
        const SectionTitle('Your account'),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: FactWrap([
            ('Email', identity.email ?? '—'),
            ('Level', identity.levelLabel),
            ('Two-step verification', 'On (authenticator app)'),
          ]),
        ),
        const SectionTitle('Change your password'),
        const Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 480, child: PasswordForm()),
        ),
        const SectionTitle('System status'),
        ...inlineAsync(
          value: status,
          what: 'the system status',
          builder: (s) {
            final skew = s.rulesTime.difference(s.databaseTime).inMinutes.abs();
            return [
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: FactWrap([
                  ('Database time', when(s.databaseTime)),
                  (
                    'Booking rules clock',
                    skew < 2 ? 'Same as the database' : when(s.rulesTime),
                  ),
                  ('Latest migration', s.latestMigration ?? 'Unknown'),
                  ('Migrations recorded', '${s.migrationsRecorded ?? '—'}'),
                  (
                    'Tables without row security',
                    s.tablesWithoutRls == 0
                        ? 'None'
                        : '${s.tablesWithoutRls} (check now)',
                  ),
                  ('Live update tables', s.realtimeTables.join(', ')),
                  ('Last audit entry', when(s.lastAuditEntry)),
                  ('Holds running now', '${s.holdsLive}'),
                ]),
              ),
              const SizedBox(height: AppSpacing.s12),
              const AppMessageBanner(
                message:
                    'This is what the database reports about itself. Uptime, '
                    'error logs, backups, email delivery and security '
                    'advisories are checked in the Supabase console; this '
                    'dashboard does not monitor them.',
                tone: AppBannerTone.info,
              ),
            ];
          },
        ),
        const SectionTitle('Session'),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
            onPressed: () =>
                unawaited(ref.read(adminAccountRepositoryProvider).signOut()),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Sessions stay signed in in this browser until you sign out. A '
          'revoked or suspended administrator is refused by the server at '
          'the next request.',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
