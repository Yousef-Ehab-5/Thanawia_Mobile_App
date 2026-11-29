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
import 'package:thanawia_dashboard_kit/lifecycle_history.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Every booking, as the server reads it now (an ended hold reads as
/// expired). Centers decide bookings; administrators never write a status,
/// except a platform owner's exceptional cancellation (a reason, audited,
/// the seat freed under the same lock as every booking change).
class BookingsPage extends ConsumerWidget {
  const BookingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(bookingsProvider);
    return PageBody(
      children: [
        const ListToolbar(
          list: AdminList.bookings,
          searchHint: 'Student, class or center',
          filters: [
            ('all', 'All'),
            ('waiting', 'Waiting'),
            ('confirmed', 'Confirmed'),
            ('rejected', 'Rejected'),
            ('canceled', 'Canceled'),
            ('expired', 'Expired'),
          ],
        ),
        ...inlineAsync(
          value: page,
          what: 'the bookings',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(
                icon: Icons.event_seat_outlined,
                title: 'No booking matches',
              ),
            for (final b in p.rows)
              ListRow(
                title: '${b.studentName} · ${b.classTitle}',
                pills: [
                  StatusPill(
                    bookingLabel(b.status),
                    tone: outcomeTone(b.status),
                  ),
                ],
                subtitle:
                    '${b.centerName ?? 'Online'} · ${b.period}\n'
                    'Requested ${when(b.requestedAt)}'
                    '${b.decidedAt == null ? '' : ' · decided ${when(b.decidedAt)}'}'
                    '${b.status == 'canceled' ? ' · by ${endedByLabel(b.endedBy)}' : ''}',
                onTap: () => unawaited(
                  showDetail(
                    context,
                    title: 'Booking',
                    child: BookingDetailView(id: b.id),
                  ),
                ),
              ),
            Pager(list: AdminList.bookings, total: p.total),
          ],
        ),
      ],
    );
  }
}

class BookingDetailView extends ConsumerWidget {
  const BookingDetailView({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(bookingDetailProvider(id));
    final owner = ref.watch(identityProvider).isOwner;
    final busy = ref.watch(adminActionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: inlineAsync(
        value: detail,
        what: 'this booking',
        builder: (b) => [
          const AppMessageBanner(
            message: 'Opening a booking is recorded in the audit log.',
            tone: AppBannerTone.info,
          ),
          const SizedBox(height: AppSpacing.s16),
          Wrap(
            spacing: AppSpacing.s8,
            children: [
              StatusPill(bookingLabel(b.status), tone: outcomeTone(b.status)),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          FactWrap([
            ('Student', b.studentName),
            ('Class', b.classTitle),
            ('Center', [?b.centerName, ?b.branch].join(' · ')),
            (
              'Period',
              '${b.period} (${dateRange(b.periodStarts, b.periodEnds)})',
            ),
            ('Requested', when(b.requestedAt)),
            ('Hold ends', when(b.holdEndsAt)),
            ('Decided', when(b.decidedAt)),
            ('Decided by', b.decidedBy ?? '—'),
            ('Reason', b.reason ?? '—'),
            if (b.status == 'canceled')
              ('Canceled by', endedByLabel(b.endedBy)),
            ('Payment', paymentLabel(b.paymentStatus)),
            (
              'Seats left in the period',
              b.seatsLeft == null
                  ? 'Not counted (quota not confirmed)'
                  : '${b.seatsLeft} of ${b.quota}',
            ),
          ]),
          const SectionTitle('Lifecycle history'),
          Consumer(
            builder: (context, ref, _) => DashboardHistoryView(
              history: ref.watch(lifecycleHistoryProvider(('booking', id))),
              onRetry: () =>
                  ref.invalidate(lifecycleHistoryProvider(('booking', id))),
              showActorIds: true,
            ),
          ),
          const SectionTitle('Administrator actions on this booking'),
          if (b.history.isEmpty)
            Text(
              "None. The request and the center's or student's decision "
              'are the facts above.',
              style: context.appText.bodyMedium,
            )
          else
            for (final h in b.history)
              ListRow(
                title: words(h.action),
                subtitle:
                    '${when(h.at)} · ${h.actor ?? 'Thanawia (system)'}'
                    '${h.reason == null ? '' : '\nReason: ${h.reason}'}',
              ),
          const SectionTitle('Exceptional intervention'),
          if (!owner)
            const OwnerOnlyNote(
              'Only a platform owner can cancel a booking, with a reason. '
              'Ask the center to handle it in the Center Dashboard.',
            )
          else if (!b.cancelable)
            Text(
              'Only a waiting or confirmed booking can be canceled.',
              style: context.appText.bodyMedium,
            )
          else ...[
            Text(
              'Use only when the center cannot act (for example a duplicate '
              'account). The student and the center see the cancellation; '
              'the seat is freed at once.',
              style: context.appText.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.s8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Cancel this booking'),
                onPressed: busy
                    ? null
                    : () => unawaited(_cancel(context, ref, b)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    BookingDetail b,
  ) async {
    final reason = await askReason(
      context,
      title: 'Cancel this booking?',
      message:
          '${b.studentName} loses the place in ${b.classTitle} (${b.period}). '
          'This cannot be undone: the student would request again. Write '
          'why (at least 10 characters).',
      confirmLabel: 'Cancel the booking',
      minLength: 10,
      destructive: true,
    );
    if (reason == null || !context.mounted) return;
    await runAndShow(
      context,
      ref.read(adminActionsProvider.notifier).cancelBooking(b.id, reason),
    );
  }
}
