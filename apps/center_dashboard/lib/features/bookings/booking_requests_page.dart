import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_center_dashboard/features/console/center_view.dart';
import 'package:thanawia_center_dashboard/features/console/console_notifier.dart';
import 'package:thanawia_center_dashboard/ui/history_button.dart';
import 'package:thanawia_center_dashboard/ui/reason_dialog.dart';
import 'package:thanawia_center_dashboard/ui/status_badges.dart';
import 'package:thanawia_dashboard_kit/dashboard_router.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

final bookingFilterProvider =
    NotifierProvider<BookingFilter, ({BookingView? view, String query})>(
      BookingFilter.new,
    );

class BookingFilter extends Notifier<({BookingView? view, String query})> {
  // The status is part of the address; the search (it may hold a student's
  // name) stays in memory only.
  @override
  ({BookingView? view, String query}) build() {
    ref.listen(dashboardLocationProvider, (_, next) {
      if (next.section == 'bookings') {
        state = (view: _viewOf(next.params['filter']), query: state.query);
      }
    });
    final location = ref.read(dashboardLocationProvider);
    return (
      view: location.section == 'bookings'
          ? _viewOf(location.params['filter'])
          : BookingView.awaiting,
      query: '',
    );
  }

  static BookingView? _viewOf(String? name) => name == 'all'
      ? null
      : BookingView.values.asNameMap()[name] ?? BookingView.awaiting;

  /// The address value of the status shown now.
  String get param => state.view?.name ?? 'all';

  void show(BookingView? view) {
    state = (view: view, query: state.query);
    ref.read(dashboardLocationProvider.notifier).change({'filter': param});
  }

  void search(String query) => state = (view: state.view, query: query);
}

/// The center's booking requests (R6): pending first, each decided here
/// through the server (accept, or reject with a reason). The server holds the
/// seat while pending, re-checks the registration and the seats when
/// accepting, and refuses a second decision.
class BookingRequestsPage extends ConsumerWidget {
  const BookingRequestsPage({required this.view, super.key});

  final CenterView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(bookingFilterProvider);
    final q = filter.query.trim().toLowerCase();
    final shown = [
      for (final b in view.bookingsIn(filter.view))
        if (q.isEmpty ||
            b.studentName.toLowerCase().contains(q) ||
            b.classTitle.toLowerCase().contains(q))
          b,
    ];
    final notifier = ref.read(bookingFilterProvider.notifier);
    return PageBody(
      children: [
        StatusFilter<BookingView>(
          options: [
            FilterOption(
              BookingView.awaiting,
              'Pending',
              view.countBookings(BookingView.awaiting),
            ),
            FilterOption(
              BookingView.confirmed,
              'Confirmed',
              view.countBookings(BookingView.confirmed),
            ),
            FilterOption(
              BookingView.rejected,
              'Rejected',
              view.countBookings(BookingView.rejected),
            ),
            FilterOption(
              BookingView.canceled,
              'Canceled',
              view.countBookings(BookingView.canceled),
            ),
            FilterOption(
              BookingView.expired,
              'Expired',
              view.countBookings(BookingView.expired),
            ),
            FilterOption(null, 'All', view.bookings.length),
          ],
          selected: filter.view,
          onSelected: notifier.show,
        ),
        const SizedBox(height: AppSpacing.s12),
        TextFormField(
          initialValue: filter.query,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search by student or class',
          ),
          onChanged: notifier.search,
        ),
        const SizedBox(height: AppSpacing.s16),
        if (shown.isEmpty)
          AppStateView(
            icon: Icons.inbox_outlined,
            title: filter.view == BookingView.awaiting && q.isEmpty
                ? 'No booking requests waiting'
                : 'No booking requests here',
            message: filter.view == BookingView.awaiting && q.isEmpty
                ? 'New requests from the Thanawia app appear here on their '
                      'own.'
                : 'Try another status or search.',
          )
        else
          for (final b in shown) ...[
            BookingRequestCard(booking: b),
            const SizedBox(height: AppSpacing.s12),
          ],
      ],
    );
  }
}

class BookingRequestCard extends ConsumerWidget {
  const BookingRequestCard({required this.booking, super.key});

  final CenterBooking booking;

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(consoleProvider.notifier)
        .acceptBooking(booking.details.booking.id);
    if (context.mounted) {
      showDecisionMessage(
        context,
        ok: result.ok,
        message: result.ok
            ? 'Booking confirmed. ${booking.studentName} sees it in their '
                  'Schedule.'
            : result.message,
      );
    }
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final reason = await showReasonDialog(
      context: context,
      title: 'Reject this booking request?',
      explanation:
          '${booking.studentName} will see your reason, and the held seat is '
          'released at once.',
      fieldLabel: 'Reason for the student',
      confirmLabel: 'Reject request',
    );
    if (reason == null || !context.mounted) return;
    final result = await ref
        .read(consoleProvider.notifier)
        .rejectBooking(booking.details.booking.id, reason);
    if (context.mounted) {
      showDecisionMessage(
        context,
        ok: result.ok,
        message: result.ok
            ? 'Request rejected. The seat is free again.'
            : result.message,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(consoleProvider);
    final busy = ref
        .read(consoleProvider.notifier)
        .busy
        .contains(booking.details.booking.id.value);
    final b = booking.details.booking;
    final pending = booking.view == BookingView.awaiting;
    final details = [
      LabeledValue('Period', booking.details.period.label),
      LabeledValue('Requested', fmtInstant(b.requestedAt)),
      if (pending) LabeledValue('Held until', fmtInstant(b.holdEndsAt)),
      if (booking.details.registrationStatus != null)
        LabeledValue(
          'Registration',
          switch (booking.details.registrationStatus!.name) {
            'confirmed' => 'Confirmed',
            'pending' => 'Pending: confirm it first',
            final other => other[0].toUpperCase() + other.substring(1),
          },
        ),
      if (b.reason != null && !pending) LabeledValue('Reason', b.reason!),
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(booking.studentName, style: context.appText.titleMedium),
              BookingStatusBadge(booking.view),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${booking.classTitle} · ${booking.where}',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s8,
            children: details,
          ),
          if (pending) ...[
            const SizedBox(height: AppSpacing.s16),
            Wrap(
              spacing: AppSpacing.s12,
              runSpacing: AppSpacing.s8,
              children: [
                AppPrimaryButton(
                  label: 'Accept',
                  icon: Icons.check,
                  loading: busy,
                  onPressed: busy
                      ? null
                      : () => unawaited(_accept(context, ref)),
                ),
                AppSecondaryButton(
                  label: 'Reject',
                  onPressed: busy
                      ? null
                      : () => unawaited(_reject(context, ref)),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.s8),
          HistoryButton(
            entity: 'booking',
            id: b.id.value,
            subject: booking.studentName,
          ),
        ],
      ),
    );
  }
}
