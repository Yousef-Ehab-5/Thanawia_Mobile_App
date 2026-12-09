import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/booking_rules.dart' show RegistrationGate;
import 'package:thanawia/data/booking/conflict_rules.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/booking_notices.dart';
import 'package:thanawia/display/package_format.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia/features/booking/presentation/booking_notifiers.dart';
import 'package:thanawia/features/booking/presentation/booking_widgets.dart';

/// Review and request one period of one group (R4, prototype): exactly what is
/// being booked, what is still needed, and the honest next step. A request is
/// **pending** until the center decides. A labelled demo simulation.
class BookingReviewScreen extends ConsumerWidget {
  const BookingReviewScreen({
    required this.groupId,
    required this.periodId,
    super.key,
  });

  final OfferingId groupId;
  final PeriodId periodId;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.homePath);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = BookingTarget(groupId, periodId);
    final state = ref.watch(bookingReviewProvider(target));
    final notifier = ref.read(bookingReviewProvider(target).notifier);
    final demo = ref.watch(demoDataActiveProvider);
    final notices = ref.watch(bookingNoticesProvider);
    return switch (state) {
      BookingReviewLoading() => AppPage(
        title: 'Review booking',
        onBack: () => _back(context),
        children: const [
          AppLoadingRegion(
            semanticLabel: 'Loading booking',
            child: SizedBox(height: 240),
          ),
        ],
      ),
      BookingReviewFailed() => AppPage(
        title: 'Review booking',
        onBack: () => _back(context),
        children: [
          AppStateView(
            icon: Icons.error_outline,
            title: 'We couldn\'t load this class',
            message: 'It may no longer be listed.',
            actionLabel: 'Try again',
            actionStyle: AppStateActionStyle.primary,
            onAction: () => unawaited(notifier.retry()),
          ),
        ],
      ),
      BookingReviewReady(:final requested?) => _requested(
        context,
        state,
        requested.id.value,
        demo ? notices.requestedNote : null,
      ),
      BookingReviewReady() => _ready(
        context,
        state,
        notifier,
        demo ? notices.reviewBanner : null,
      ),
    };
  }

  Widget _requested(
    BuildContext context,
    BookingReviewReady state,
    String bookingId,
    String? note,
  ) {
    final hold = state.requested!.holdEndsAt;
    return AppPage(
      title: 'Booking requested',
      onBack: () => _back(context),
      children: [
        const SizedBox(height: AppSpacing.s24),
        Icon(
          Icons.hourglass_top_outlined,
          size: 56,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: AppSpacing.s16),
        Text(
          'Your request is pending',
          style: context.appText.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          '${state.summary.title}, ${state.offer.period.label}.\n\n'
          '${state.summary.centerId == null ? 'The teacher' : 'The center'} '
          'confirms your booking. Until then your place is held until '
          '${fmtInstant(hold)}.${note == null ? '' : '\n\n$note'}',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s24),
        AppPrimaryButton(
          label: 'View in Schedule',
          expand: true,
          onPressed: () => context.go('/schedule'),
        ),
        const SizedBox(height: AppSpacing.s12),
        AppSecondaryButton(
          label: 'View booking',
          expand: true,
          onPressed: () =>
              context.pushReplacement(RoutePaths.booking(bookingId)),
        ),
      ],
    );
  }

  Widget _ready(
    BuildContext context,
    BookingReviewReady state,
    BookingReviewNotifier notifier,
    String? banner,
  ) {
    final p = state.offer.period;
    final s = state.summary;
    final gate = state.info.registrationGate;
    final center = s.centerName ?? 'the center';
    final year = state.info.registrationPolicy?.year.label ?? '';
    final canRequest =
        state.offer.canRequest && !state.needsRegistration && !state.hasOverlap;
    return AppPage(
      title: 'Review booking',
      onBack: () => _back(context),
      children: [
        AppHeading(s.title, subtitle: s.whereLabel),
        const SizedBox(height: AppSpacing.s12),
        if (banner != null) AppMessageBanner(message: banner),
        const SizedBox(height: AppSpacing.s12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('You are booking', style: context.appText.titleMedium),
              const SizedBox(height: AppSpacing.s8),
              Text(scopeTitle(p), style: context.appText.labelLarge),
              const SizedBox(height: 4),
              AppKeyValue('Booking type', packageTypeName(p.kind)),
              AppKeyValue('Sessions', sessionsLabel(p)),
              AppKeyValue('Days and times', fmtSlotLines(s.slots)),
              AppKeyValue('Grade', s.gradeNames),
              for (final line in priceBreakdown(p))
                AppKeyValue(line.label, line.value),
              if (state.info.registrationPolicy?.fee != null)
                const AppKeyValue(
                  'Registration fee',
                  'Paid at the center, not in the app',
                ),
              AppKeyValue(
                'Payment',
                'Paid directly to ${s.centerId == null ? 'the teacher' : 'the center'}. '
                    'Nothing is charged in the app.',
              ),
              AppKeyValue('Seats', _seatsText(p, state.offer.availability)),
              AppKeyValue(
                'Cancel in the app until',
                fmtInstant(state.offer.cancelDeadline),
              ),
              AppKeyValue(
                'Your place is held for',
                '${state.offer.holdHours} hours after you request '
                    '(never beyond ${fmtInstant(p.effectiveJoinDeadline)})',
              ),
              AppKeyValue(
                'Confirmation',
                'Pending until ${s.decider} confirms it. It is not yours until then.',
              ),
              Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    'See all ${p.sessions.length} sessions',
                    style: context.appText.labelLarge,
                  ),
                  children: [
                    for (final session in p.sessions)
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
        const SizedBox(height: AppSpacing.s12),
        _registrationCard(context, gate, center, year, state),
        ..._conflictBanners(state),
        if (state.message != null) ...[
          const SizedBox(height: AppSpacing.s12),
          AppMessageBanner(message: state.message!, tone: AppBannerTone.error),
        ],
        const SizedBox(height: AppSpacing.s16),
        if (state.needsRegistration && s.centerId != null)
          AppPrimaryButton(
            label: 'Register at $center first',
            expand: true,
            onPressed: () =>
                unawaited(context.push(RoutePaths.register(s.centerId!.value))),
          )
        else
          AppPrimaryButton(
            label: 'Request this booking',
            expand: true,
            loading: state.submitting,
            onPressed: canRequest ? () => unawaited(notifier.request()) : null,
          ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          canRequest || state.needsRegistration
              ? 'Your request is pending until ${s.decider} confirms it. It '
                    'is not a reservation or a payment.'
              : (state.offer.studentBookingId != null
                    ? 'You already have a booking for this period.'
                    : fmtSeats(state.offer.availability)),
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      ],
    );
  }

  /// A package's seats are those of its fullest lecture.
  String _seatsText(BookingPeriod p, SeatAvailability a) =>
      a is SeatsAvailable && p.sessionCount > 1
      ? '${fmtSeats(a)} (every lecture of this package has at least that many)'
      : fmtSeats(a);

  /// The clash messages: an overlap blocks the booking, back-to-back warns.
  List<Widget> _conflictBanners(BookingReviewReady state) {
    String one(SessionConflict c) {
      final title = state.conflictTitles[c.otherBookingId] ?? 'another class';
      return '$title, ${fmtDate(c.other.date)}, '
          '${fmtRange(c.other.start, c.other.end)}';
    }

    final overlaps = [
      for (final c in state.conflicts)
        if (c.kind == ConflictKind.overlap) c,
    ];
    final tight = [
      for (final c in state.conflicts)
        if (c.kind == ConflictKind.backToBack) c,
    ];
    return [
      if (overlaps.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.s12),
        AppMessageBanner(
          message:
              'You can\'t book this: it meets at the same time as ${one(overlaps.first)}'
              '${overlaps.length > 1 ? " (and ${overlaps.length - 1} more clash)" : ""}. '
              'Choose another group or period.',
          tone: AppBannerTone.error,
        ),
      ],
      if (tight.isNotEmpty && overlaps.isEmpty) ...[
        const SizedBox(height: AppSpacing.s12),
        AppMessageBanner(
          message:
              'Heads up: it is close to ${one(tight.first)}. Check you can get '
              'from one to the other in time.'
              '${tight.length > 1 ? " (${tight.length} sessions are close.)" : ""}',
          tone: AppBannerTone.warning,
        ),
      ],
    ];
  }

  Widget _registrationCard(
    BuildContext context,
    RegistrationGate gate,
    String center,
    String year,
    BookingReviewReady state,
  ) {
    if (gate == RegistrationGate.notRequired) return const SizedBox.shrink();
    final (label, tone, text) = switch (gate) {
      RegistrationGate.confirmed => (
        'Registered',
        AppBadgeTone.success,
        'You\'re registered at $center for $year.',
      ),
      RegistrationGate.pending => (
        'Registration pending',
        AppBadgeTone.info,
        'Your booking will wait until $center approves your registration.',
      ),
      RegistrationGate.rejected => (
        'Registration not approved',
        AppBadgeTone.error,
        '$center did not approve your registration.',
      ),
      _ => (
        'Registration needed',
        AppBadgeTone.warning,
        'Booking needs your registration at $center for $year. You do it '
            'once a year.',
      ),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppStatusBadge(label: label, tone: tone),
          const SizedBox(height: AppSpacing.s8),
          Text(text, style: context.appText.bodyMedium),
        ],
      ),
    );
  }
}
