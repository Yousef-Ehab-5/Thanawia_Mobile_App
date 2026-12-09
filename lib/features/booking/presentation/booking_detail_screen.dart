import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/class_access_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/launch/external_launcher.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_dialog.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/design_system/widgets/app_timeline.dart';
import 'package:thanawia/display/package_format.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia/features/booking/presentation/booking_notifiers.dart';
import 'package:thanawia/features/booking/presentation/booking_widgets.dart';

/// One booking (R4/R5, prototype): its status in words, the period's sessions,
/// what happens next, and cancel where the rules allow it.
class BookingDetailScreen extends ConsumerWidget {
  const BookingDetailScreen({required this.bookingId, super.key});

  final BookingId bookingId;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/schedule');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bookingDetailProvider(bookingId));
    final notifier = ref.read(bookingDetailProvider(bookingId).notifier);
    return switch (state) {
      BookingDetailLoading() => AppPage(
        title: 'Booking',
        onBack: () => _back(context),
        children: const [
          AppLoadingRegion(
            semanticLabel: 'Loading booking',
            child: SizedBox(height: 240),
          ),
        ],
      ),
      BookingDetailFailed(:final notFound) => AppPage(
        title: 'Booking',
        onBack: () => _back(context),
        children: [
          AppStateView(
            icon: Icons.error_outline,
            title: notFound ? 'Booking not found' : 'Something went wrong',
            message: 'We couldn\'t load this booking.',
            actionLabel: notFound ? 'Back' : 'Try again',
            actionStyle: AppStateActionStyle.primary,
            onAction: notFound
                ? () => _back(context)
                : () => unawaited(notifier.retry()),
          ),
        ],
      ),
      BookingDetailLoaded() => _loaded(
        context,
        state,
        notifier,
        state.details.view == BookingView.confirmed
            ? ref.watch(bookingAccessProvider(bookingId)).value
            : null,
        ref.read(externalLauncherProvider),
      ),
    };
  }

  Widget _loaded(
    BuildContext context,
    BookingDetailLoaded state,
    BookingDetailNotifier notifier,
    ClassAccess? access,
    ExternalLauncher launcher,
  ) {
    final d = state.details;
    final b = d.booking;
    final p = d.period;
    final s = state.summary;
    final decider = s?.decider ?? 'the center';
    final (text, tone) = switch (d.view) {
      BookingView.awaiting when d.underReview => (
        'On hold: Thanawia is reviewing this class. Your request is kept until '
            '${fmtInstant(b.holdEndsAt)} and expires then if it has not been '
            'confirmed. You can cancel it at any time.',
        AppBannerTone.warning,
      ),
      BookingView.awaiting => (
        d.awaitingRegistration
            ? 'Waiting for your registration to be approved, then $decider '
                  'decides on this booking.'
            : '${_capital(decider)} will confirm your booking. Your place is '
                  'held until ${fmtInstant(b.holdEndsAt)}.',
        AppBannerTone.info,
      ),
      BookingView.confirmed => (
        'Confirmed. Your sessions are in your Schedule.',
        AppBannerTone.success,
      ),
      BookingView.rejected => (
        b.reason ?? '${_capital(decider)} did not approve this booking.',
        AppBannerTone.error,
      ),
      BookingView.canceled => (
        b.reason ?? 'This booking was canceled.',
        AppBannerTone.warning,
      ),
      BookingView.expired => (
        '${_capital(decider)} didn\'t answer in time, so the request expired '
            'and the seat was released. You can request again if seats remain.',
        AppBannerTone.warning,
      ),
      BookingView.completed => ('This period is complete.', AppBannerTone.info),
    };
    final cancelable =
        d.view == BookingView.awaiting || d.view == BookingView.confirmed;
    return AppPage(
      title: 'Booking',
      onBack: () => _back(context),
      children: [
        AppHeading(s?.title ?? 'Your class', subtitle: s?.whereLabel),
        const SizedBox(height: AppSpacing.s12),
        Align(
          alignment: Alignment.centerLeft,
          child: AppStatusBadge(
            label: d.underReview ? 'Under review' : bookingViewLabel(d.view),
            tone: d.underReview ? AppBadgeTone.warning : bookingTone(d.view),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        AppMessageBanner(message: text, tone: tone),
        const SizedBox(height: AppSpacing.s12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(scopeTitle(p), style: context.appText.titleMedium),
              const SizedBox(height: AppSpacing.s8),
              AppKeyValue('Sessions', sessionsLabel(p)),
              if (s != null)
                AppKeyValue('Days and times', fmtSlotLines(s.slots)),
              // Kept here: a class that leaves the listings has no profile page.
              if (s?.address case final address? when !s!.isOnline)
                AppKeyValue('Address', address),
              AppKeyValue('Booking type', packageTypeName(p.kind)),
              if (b.agreedPrice case final agreed?)
                AppKeyValue(
                  'Agreed price',
                  '$agreed for ${fmtSessions(b.agreedSessionCount ?? d.sessions.length)}',
                )
              else
                AppKeyValue('Price', priceLabel(p)),
              AppKeyValue('Requested', fmtInstant(b.requestedAt)),
              if (cancelable)
                AppKeyValue(
                  'Cancel in the app until',
                  fmtInstant(d.cancelDeadline),
                ),
              Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    'See all ${d.sessions.length} sessions',
                    style: context.appText.labelLarge,
                  ),
                  children: [
                    for (final session in d.sessions)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            '${fmtDate(session.date)} · '
                            '${fmtRange(session.start, session.end)}',
                            style: context.appText.bodyMedium,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (access != null) ...[
          const SizedBox(height: AppSpacing.s12),
          _AccessCard(access: access, launcher: launcher),
        ],
        if (state.history case final history?) ...[
          const SizedBox(height: AppSpacing.s12),
          AppTimeline(
            title: 'History',
            note: history.note,
            entries: [
              for (final line in history.lines)
                AppTimelineEntry(
                  title: line.title,
                  when: line.when,
                  detail: line.reason,
                ),
            ],
          ),
        ],
        if (state.message != null) ...[
          const SizedBox(height: AppSpacing.s12),
          AppMessageBanner(
            message: state.message!,
            tone: AppBannerTone.warning,
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        if (s != null)
          AppSecondaryButton(
            label: 'View teacher',
            expand: true,
            onPressed: () =>
                unawaited(context.push(RoutePaths.teacher(s.teacherId.value))),
          ),
        if (cancelable) ...[
          const SizedBox(height: AppSpacing.s12),
          AppPrimaryButton(
            label: d.view == BookingView.awaiting
                ? 'Cancel request'
                : 'Cancel booking',
            expand: true,
            destructive: true,
            loading: state.busy,
            onPressed: () => unawaited(
              _confirmCancel(
                context,
                period: p.label,
                pending: d.view == BookingView.awaiting,
                onConfirmed: notifier.cancel,
              ),
            ),
          ),
        ],
        if (d.view == BookingView.expired ||
            d.view == BookingView.canceled ||
            d.view == BookingView.rejected) ...[
          const SizedBox(height: AppSpacing.s12),
          AppPrimaryButton(
            label: 'Book again',
            expand: true,
            onPressed: () => unawaited(
              context.push(RoutePaths.book(b.groupId.value, b.periodId.value)),
            ),
          ),
        ],
      ],
    );
  }
}

String _capital(String text) => text[0].toUpperCase() + text.substring(1);

/// What the teacher shares with confirmed students only.
class _AccessCard extends StatelessWidget {
  const _AccessCard({required this.access, required this.launcher});

  final ClassAccess access;
  final ExternalLauncher launcher;

  @override
  Widget build(BuildContext context) {
    final link = access.joinLink;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('From your teacher', style: context.appText.titleMedium),
          const SizedBox(height: AppSpacing.s8),
          if (access.venueAddress != null)
            AppKeyValue('Address', access.venueAddress!),
          if (access.onlinePlatform != null)
            AppKeyValue('Online on', access.onlinePlatform!),
          if (access.linkWithheld)
            Text(
              'The joining link is not shown while this class is under review.',
              style: context.appText.bodyMedium,
            ),
          if (access.paymentInstructions != null) ...[
            AppKeyValue('Payment', access.paymentInstructions!),
            Text(
              'Paid to the teacher directly. Thanawia does not take or '
              'record this payment.',
              style: context.appText.caption,
            ),
          ],
          if (link != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Text('Opens ${link.host}', style: context.appText.caption),
            AppSecondaryButton(
              label: 'Open class link',
              expand: true,
              onPressed: () => unawaited(_open(context, link.url)),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, Uri url) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await launcher.openLink(url);
    if (result is Err) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't open the link.")),
      );
    }
  }
}

/// Canceling always asks first and states its effect (R4 §6).
Future<void> _confirmCancel(
  BuildContext context, {
  required String period,
  required bool pending,
  required Future<void> Function() onConfirmed,
}) async {
  final yes = await showAppConfirmDialog(
    context: context,
    title: pending ? 'Cancel this request?' : 'Cancel this booking?',
    message:
        'Your place for $period will be released. Fees and refunds are '
        'handled by the center, not in the app.',
    confirmLabel: pending ? 'Cancel request' : 'Cancel booking',
    keepLabel: pending ? 'Keep request' : 'Keep booking',
  );
  if (yes) await onConfirmed();
}
