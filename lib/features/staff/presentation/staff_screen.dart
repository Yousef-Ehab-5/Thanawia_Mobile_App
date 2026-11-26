import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/booking_notices.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia/features/staff/presentation/staff_notifier.dart';

/// Center staff console (R6, **prototype**): the other side of the journey, so
/// the whole flow can be shown on one phone. Staff confirm or decline the
/// student's registration and booking requests, adjust the seats Thanawia may
/// sell, and move the demo clock to show holds expiring and reminders firing.
/// Not a real staff tool: the real one is server-side with staff accounts.
class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(staffProvider);
    final notifier = ref.read(staffProvider.notifier);
    final notices = ref.watch(bookingNoticesProvider);
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/profile');
      }
    }

    return AppPage(
      title: notices.staffTitle,
      onBack: back,
      children: switch (state) {
        StaffLoading() => const [
          AppLoadingRegion(
            semanticLabel: 'Loading',
            child: SizedBox(height: 240),
          ),
        ],
        StaffFailed() => [
          AppStateView(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'We couldn\'t load the staff console.',
            actionLabel: 'Try again',
            actionStyle: AppStateActionStyle.primary,
            onAction: () => unawaited(notifier.retry()),
          ),
        ],
        StaffLoaded() => _loaded(context, state, notifier, notices),
      },
    );
  }

  List<Widget> _loaded(
    BuildContext context,
    StaffLoaded state,
    StaffNotifier notifier,
    BookingNotices notices,
  ) {
    final c = state.console;
    final controls = notices.simulatedControls;
    final registrations = c.registrations;
    final bookings = c.bookings;
    return [
      AppHeading('Center staff', subtitle: notices.staffSubtitle),
      const SizedBox(height: AppSpacing.s12),
      AppMessageBanner(
        message: notices.staffExplainer,
        tone: AppBannerTone.warning,
      ),
      if (state.message != null) ...[
        const SizedBox(height: AppSpacing.s8),
        AppMessageBanner(
          message: state.message!,
          tone: state.ok ? AppBannerTone.success : AppBannerTone.error,
        ),
      ],
      const SizedBox(height: AppSpacing.s16),
      if (controls) _clockCard(context, c.now, notifier),
      const _H('Registrations'),
      if (registrations.isEmpty) const _Empty('No registrations yet.'),
      for (final r in registrations)
        _RegistrationCard(
          registration: r,
          center: c.centerNames[r.centerId] ?? 'Center',
          notifier: notifier,
          feeControl: controls,
        ),
      const _H('Booking requests'),
      if (bookings.isEmpty) const _Empty('No booking requests yet.'),
      for (final d in bookings)
        _BookingCard(
          details: d,
          title: c.groups[d.booking.groupId]?.title ?? 'Class',
          notifier: notifier,
        ),
      const _H('Seats given to Thanawia'),
      for (final row in c.periods)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
          child: AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${row.group.title} · ${row.period.label}',
                        style: context.appText.labelLarge,
                      ),
                      Text(
                        '${row.group.whereLabel}\n${fmtSeats(row.availability)} '
                        '(quota ${row.period.quota})',
                        style: context.appText.caption.copyWith(
                          color: context.appColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (controls) ...[
                  IconButton(
                    tooltip: 'Fewer seats',
                    onPressed: row.period.quota > 0
                        ? () => unawaited(
                            notifier.setQuota(
                              row.period.id,
                              row.period.quota - 1,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  IconButton(
                    tooltip: 'More seats',
                    onPressed: () => unawaited(
                      notifier.setQuota(row.period.id, row.period.quota + 1),
                    ),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ],
            ),
          ),
        ),
    ];
  }

  Widget _clockCard(BuildContext context, DateTime now, StaffNotifier n) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Demo clock', style: context.appText.titleMedium),
          Text(fmtInstant(now), style: context.appText.bodyLarge),
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              AppTonalButton(
                label: '+6 hours',
                onPressed: () => unawaited(n.advance(const Duration(hours: 6))),
              ),
              AppTonalButton(
                label: '+1 day',
                onPressed: () => unawaited(n.advance(const Duration(days: 1))),
              ),
              AppTonalButton(
                label: '+3 days',
                onPressed: () => unawaited(n.advance(const Duration(days: 3))),
              ),
              AppSecondaryButton(
                label: 'Reset demo data',
                onPressed: () => unawaited(n.reset()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _H extends StatelessWidget {
  const _H(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s24, bottom: AppSpacing.s8),
    child: Semantics(
      header: true,
      child: Text(text, style: context.appText.titleLarge),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
    child: Text(
      text,
      style: context.appText.bodyMedium.copyWith(
        color: context.appColors.textSecondary,
      ),
    ),
  );
}

Future<String?> _askText(BuildContext context, String title, String hint) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          child: const Text('Send'),
        ),
      ],
    ),
  );
}

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard({
    required this.registration,
    required this.center,
    required this.notifier,
    required this.feeControl,
  });

  final Registration registration;
  final String center;
  final StaffNotifier notifier;

  /// Marking the fee is part of the simulation only (payments are separate
  /// and out of scope on the server).
  final bool feeControl;

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final f = r.form;
    final pending = r.status == RegistrationStatus.pending;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    f.studentName,
                    style: context.appText.titleMedium,
                  ),
                ),
                AppStatusBadge(
                  label: registrationStatusLabel(r),
                  tone: switch (r.status) {
                    RegistrationStatus.confirmed => AppBadgeTone.success,
                    RegistrationStatus.rejected => AppBadgeTone.error,
                    RegistrationStatus.canceled => AppBadgeTone.neutral,
                    _ => AppBadgeTone.info,
                  },
                ),
              ],
            ),
            Text(
              '$center · guardian ${f.guardianName}, ${f.guardianPhone}',
              style: context.appText.bodyMedium,
            ),
            if (r.feeStatus == FeeStatus.due ||
                r.feeStatus == FeeStatus.received)
              Text(
                r.feeStatus == FeeStatus.received
                    ? 'Fee received'
                    : 'Fee ${r.feeAmount} due at the center',
                style: context.appText.caption,
              ),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                if (pending && !r.correctionRequested)
                  AppTonalButton(
                    label: 'Confirm',
                    onPressed: () =>
                        unawaited(notifier.confirmRegistration(r.id)),
                  ),
                if (pending && !r.correctionRequested)
                  AppSecondaryButton(
                    label: 'Ask for correction',
                    onPressed: () => unawaited(() async {
                      final text = await _askText(
                        context,
                        'What should the student fix?',
                        'For example: the guardian number is wrong',
                      );
                      if (text != null && text.isNotEmpty) {
                        await notifier.returnForCorrection(r.id, text);
                      }
                    }()),
                  ),
                if (pending)
                  AppSecondaryButton(
                    label: 'Reject',
                    onPressed: () => unawaited(() async {
                      final text = await _askText(
                        context,
                        'Reason for rejecting',
                        'The student will see this',
                      );
                      if (text != null && text.isNotEmpty) {
                        await notifier.rejectRegistration(r.id, text);
                      }
                    }()),
                  ),
                if (feeControl &&
                    r.status == RegistrationStatus.confirmed &&
                    r.feeStatus == FeeStatus.due)
                  AppTonalButton(
                    label: 'Fee received',
                    onPressed: () => unawaited(notifier.markFeeReceived(r.id)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.details,
    required this.title,
    required this.notifier,
  });

  final BookingDetails details;
  final String title;
  final StaffNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final d = details;
    final b = d.booking;
    final pending = d.view == BookingView.awaiting;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title, style: context.appText.titleMedium),
                ),
                AppStatusBadge(
                  label: bookingViewLabel(d.view),
                  tone: switch (d.view) {
                    BookingView.confirmed => AppBadgeTone.success,
                    BookingView.awaiting => AppBadgeTone.info,
                    BookingView.rejected => AppBadgeTone.error,
                    BookingView.expired => AppBadgeTone.warning,
                    _ => AppBadgeTone.neutral,
                  },
                ),
              ],
            ),
            Text(
              '${d.period.label} · requested ${fmtInstant(b.requestedAt)}',
              style: context.appText.bodyMedium,
            ),
            if (pending)
              Text(
                'Hold ends ${fmtInstant(b.holdEndsAt)}'
                '${d.awaitingRegistration ? " · registration not confirmed yet" : ""}',
                style: context.appText.caption,
              ),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                if (pending)
                  AppTonalButton(
                    label: 'Confirm',
                    onPressed: () => unawaited(notifier.confirmBooking(b.id)),
                  ),
                if (pending)
                  AppSecondaryButton(
                    label: 'Reject',
                    onPressed: () => unawaited(() async {
                      final text = await _askText(
                        context,
                        'Reason for rejecting',
                        'The student will see this',
                      );
                      if (text != null && text.isNotEmpty) {
                        await notifier.rejectBooking(b.id, text);
                      }
                    }()),
                  ),
                if (d.view == BookingView.confirmed)
                  AppSecondaryButton(
                    label: 'Cancel (center)',
                    onPressed: () => unawaited(() async {
                      final text = await _askText(
                        context,
                        'Reason for canceling',
                        'The student will see this',
                      );
                      if (text != null && text.isNotEmpty) {
                        await notifier.cancelBooking(b.id, text);
                      }
                    }()),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
