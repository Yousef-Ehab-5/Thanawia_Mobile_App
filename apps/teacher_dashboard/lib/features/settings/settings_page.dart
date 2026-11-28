import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_account_repository.dart';
import 'package:thanawia_teacher_dashboard/features/settings/password_form.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

/// The account: who is signed in, the password, how updates arrive, and
/// signing out.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.read(teacherAccountRepositoryProvider);
    final teacher = ref.watch(selectedTeacherProvider);
    final sync = ref.watch(teacherSyncProvider);
    final muted = context.appColors.textSecondary;
    return PageBody(
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Account'),
              Wrap(
                spacing: AppSpacing.s24,
                runSpacing: AppSpacing.s8,
                children: [
                  LabeledValue('Signed in as', accounts.email ?? '—'),
                  LabeledValue('Teacher profile', teacher?.teacherName ?? '—'),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Your account is linked to your teacher profile by Thanawia.',
                style: context.appText.caption.copyWith(color: muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle('Change your password'),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: const PasswordForm(),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Updates and notifications'),
              Text(
                sync.live
                    ? 'Live: changes from centers arrive as they happen.'
                    : 'Not live: the dashboard checks for changes every 20 '
                          'seconds.',
                style: context.appText.bodyMedium,
              ),
              if (sync.updatedAt != null)
                Text(
                  'Last updated ${fmtInstant(sync.updatedAt!)}',
                  style: context.appText.caption.copyWith(color: muted),
                ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Notifications are shown in this dashboard only. No email or '
                'push notification is sent yet.',
                style: context.appText.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        Align(
          alignment: Alignment.centerLeft,
          child: AppSecondaryButton(
            label: 'Sign out',
            icon: Icons.logout,
            onPressed: () => unawaited(accounts.signOut()),
          ),
        ),
      ],
    );
  }
}
