import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Student accounts with the minimum needed to support them: no birth date,
/// guardian, contact or registration form details. Opening one is recorded
/// in the audit log. Accounts are suspended, never deleted, here.
class StudentsPage extends ConsumerWidget {
  const StudentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(studentsProvider);
    return PageBody(
      children: [
        const ListToolbar(
          list: AdminList.students,
          searchHint: 'Name, or the exact email',
          filters: [
            ('all', 'All'),
            ('booked', 'With a place now'),
            ('suspended', 'Suspended'),
            ('never_signed_in', 'Never signed in'),
          ],
        ),
        ...inlineAsync(
          value: page,
          what: 'the students',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(
                icon: Icons.school_outlined,
                title: 'No student matches',
                message: 'Change the search or the filter.',
              ),
            for (final s in p.rows)
              ListRow(
                title: s.name,
                pills: [
                  if (s.suspended)
                    const StatusPill('Suspended', tone: PillTone.bad),
                  if (s.activeBookings > 0)
                    StatusPill(
                      countLine(s.activeBookings, 'place', 'places'),
                      tone: PillTone.good,
                    ),
                ],
                subtitle:
                    '${s.grade} · ${s.system} · ${s.area}\n'
                    'Joined ${when(s.joined)} · last sign-in '
                    '${s.lastSignIn == null ? 'never' : when(s.lastSignIn)} · '
                    '${countLine(s.registrations, 'registration', 'registrations')}',
                onTap: () => unawaited(
                  showDetail(
                    context,
                    title: s.name,
                    child: StudentDetailView(id: s.id),
                  ),
                ),
              ),
            Pager(list: AdminList.students, total: p.total),
          ],
        ),
      ],
    );
  }
}

class StudentDetailView extends ConsumerWidget {
  const StudentDetailView({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(studentDetailProvider(id));
    final busy = ref.watch(adminActionsProvider);
    Future<void> suspend(StudentDetail s) async {
      final reason = await askReason(
        context,
        title: s.suspended
            ? 'Reactivate this account?'
            : 'Suspend this account?',
        message: s.suspended
            ? 'The student can sign in again. Their records were kept.'
            : 'The student can no longer sign in, their sessions end and '
                  'every role check refuses the account. Registrations and '
                  'bookings are kept. Nothing is deleted.',
        confirmLabel: s.suspended ? 'Reactivate' : 'Suspend',
        destructive: !s.suspended,
      );
      if (reason == null || !context.mounted) return;
      final r = await ref
          .read(adminActionsProvider.notifier)
          .setSuspension(s.id, suspend: !s.suspended, reason: reason);
      if (context.mounted) showResult(context, r);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: inlineAsync(
        value: detail,
        what: 'this student',
        builder: (s) => [
          const AppMessageBanner(
            message:
                'Opening a student\'s details is recorded in the audit log. '
                'Birth date, guardian and contact details are not shown.',
            tone: AppBannerTone.info,
          ),
          const SizedBox(height: AppSpacing.s16),
          FactWrap([
            ('Email', s.email ?? '—'),
            ('Grade', s.grade),
            ('Education system', s.system),
            ('Track', s.track ?? '—'),
            ('Area', s.area),
            ('Joined', when(s.joined)),
            (
              'Last sign-in',
              s.lastSignIn == null ? 'Never' : when(s.lastSignIn),
            ),
            (
              'Roles',
              s.roles.isEmpty
                  ? 'Student only'
                  : s.roles.map(roleLabel).join(', '),
            ),
          ]),
          if (s.suspended) ...[
            const SizedBox(height: AppSpacing.s16),
            AppMessageBanner(
              message:
                  'Suspended ${when(s.suspendedAt)}: ${s.suspensionReason ?? ''}',
              tone: AppBannerTone.warning,
            ),
          ],
          const SizedBox(height: AppSpacing.s16),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              icon: Icon(s.suspended ? Icons.lock_open : Icons.lock_outline),
              label: Text(
                s.suspended ? 'Reactivate the account' : 'Suspend the account',
              ),
              onPressed: busy ? null : () => unawaited(suspend(s)),
            ),
          ),
          const SectionTitle('Registrations'),
          if (s.registrations.isEmpty)
            Text('None.', style: context.appText.bodyMedium)
          else
            for (final r in s.registrations)
              ListRow(
                title: '${r.center} · ${r.year}',
                pills: [
                  StatusPill(
                    registrationLabel(r.status),
                    tone: outcomeTone(r.status),
                  ),
                ],
                subtitle:
                    'Sent ${when(r.submittedAt)}'
                    '${r.decidedAt == null ? '' : ' · decided ${when(r.decidedAt)}'}',
              ),
          const SectionTitle('Bookings'),
          if (s.bookings.isEmpty)
            Text('None.', style: context.appText.bodyMedium)
          else
            for (final b in s.bookings)
              ListRow(
                title: b.classTitle,
                pills: [
                  StatusPill(
                    bookingLabel(b.status),
                    tone: outcomeTone(b.status),
                  ),
                ],
                subtitle:
                    '${b.center ?? 'Online'} · ${b.period}\n'
                    'Requested ${when(b.requestedAt)}'
                    '${b.decidedAt == null ? '' : ' · decided ${when(b.decidedAt)}'}',
              ),
        ],
      ),
    );
  }
}
