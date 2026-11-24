import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/booking/booking_rules.dart' show RegistrationGate;
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_chips.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia/features/booking/presentation/booking_notifiers.dart';

/// "Monthly package: December 2026" / "Full course: Winter course".
String scopeTitle(BookingPeriod p) => switch (p.kind) {
  PeriodKind.month => 'Monthly package: ${p.label}',
  PeriodKind.course => 'Full course: ${p.label}',
  PeriodKind.lecture => 'One lecture: ${p.label}',
};

/// "EGP 700 / month".
String priceLabel(BookingPeriod p) => '${p.price} / ${fmtUnit(p.kind)}';

/// "8 sessions: Sun 6 Dec to Tue 29 Dec".
String sessionsLabel(BookingPeriod p) =>
    '${fmtSessions(p.sessions.length)}: ${fmtDate(p.firstSession.date)} to '
    '${fmtDate(p.lastSession.date)}';

/// The tone and words of a booking's view.
AppBadgeTone bookingTone(BookingView v) => switch (v) {
  BookingView.confirmed => AppBadgeTone.success,
  BookingView.awaiting => AppBadgeTone.info,
  BookingView.rejected => AppBadgeTone.error,
  BookingView.expired => AppBadgeTone.warning,
  BookingView.canceled || BookingView.completed => AppBadgeTone.neutral,
};

/// The "Book a class" section of the Teacher profile (R2, prototype): choose
/// in person or online, a group, a period; see exactly what is being booked;
/// then review and request. A labelled demo simulation.
class TeacherBookingSection extends ConsumerWidget {
  const TeacherBookingSection({
    required this.teacherId,
    this.groupId,
    super.key,
  });

  final TeacherId teacherId;

  /// The group to preselect, if the student came from a center's class list.
  final OfferingId? groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = TeacherBookingRequest(teacherId, groupId);
    final state = ref.watch(teacherBookingProvider(request));
    final notifier = ref.read(teacherBookingProvider(request).notifier);
    final demo = ref.watch(demoDataActiveProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sectionGap),
        const AppSectionHeader(title: 'Book a class'),
        const SizedBox(height: AppSpacing.s8),
        if (demo)
          const AppMessageBanner(
            message:
                'Demo: bookings here are simulated. Nothing is sent and no '
                'money is collected.',
          ),
        const SizedBox(height: AppSpacing.s12),
        switch (state) {
          TeacherBookingLoading() => const Padding(
            padding: EdgeInsets.all(AppSpacing.s16),
            child: Center(child: CircularProgressIndicator()),
          ),
          TeacherBookingFailed() => AppStateView(
            icon: Icons.error_outline,
            title: 'We couldn\'t load the classes',
            message: 'Check your connection and try again.',
            actionLabel: 'Try again',
            actionStyle: AppStateActionStyle.primary,
            onAction: () => unawaited(notifier.retry()),
          ),
          TeacherBookingLoaded() when state.groups.isEmpty =>
            const AppMessageBanner(
              message:
                  'No bookable classes yet. The schedule above is shown for '
                  'information: contact the teacher to ask about places.',
            ),
          TeacherBookingLoaded() => _loaded(context, state, notifier),
        },
      ],
    );
  }

  Widget _loaded(
    BuildContext context,
    TeacherBookingLoaded state,
    TeacherBookingNotifier notifier,
  ) {
    final group = state.selectedGroup;
    final offer = state.selectedPeriod;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.hasInPerson && state.hasOnline) ...[
          AppSegmentedControl<bool>(
            segments: const [
              AppSegment(value: false, label: 'In person'),
              AppSegment(value: true, label: 'Online'),
            ],
            selected: state.online,
            onChanged: (online) => notifier.selectFormat(online: online),
            semanticLabelBuilder: (label, pos, count) =>
                '$label, tab, $pos of $count',
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
        Text('Choose your group', style: context.appText.titleMedium),
        const SizedBox(height: AppSpacing.s8),
        if (state.inFormat.isEmpty)
          AppMessageBanner(
            message: state.online
                ? 'No online groups yet.'
                : 'No in-person groups yet.',
          ),
        for (final g in state.inFormat) ...[
          _GroupCard(
            option: g,
            selected: g.id == state.groupId,
            onTap: () => notifier.selectGroup(g.id),
          ),
          if (g.id == state.groupId) ...[
            const SizedBox(height: AppSpacing.s8),
            _Periods(
              option: g,
              periodId: state.periodId,
              onSelect: notifier.selectPeriod,
            ),
          ],
          const SizedBox(height: AppSpacing.s12),
        ],
        if (group != null && offer != null) ...[
          _Summary(option: group, offer: offer),
          const SizedBox(height: AppSpacing.s12),
          AppPrimaryButton(
            label: 'Review booking',
            icon: Icons.event_available_outlined,
            expand: true,
            onPressed: () => unawaited(
              context.push(
                RoutePaths.book(group.id.value, offer.period.id.value),
              ),
            ),
          ),
        ] else
          Text(
            group == null
                ? 'Choose a group to continue.'
                : 'Choose a period to continue.',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
      ],
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final GroupOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = option.summary;
    final first = option.info.offers.isEmpty ? null : option.info.offers.first;
    final price = first == null ? null : priceLabel(first.period);
    final label =
        '${s.whereLabel}. ${s.gradeNames}. ${fmtSlots(s.slots)}. '
        '${price ?? ""}${option.bookable ? "" : ". Booking isn't available yet"}';
    return AppSelectCard(
      selected: selected,
      enabled: option.bookable,
      onTap: onTap,
      semanticLabel: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.whereLabel, style: context.appText.titleMedium),
          if (s.groupLabel != null)
            Text(s.groupLabel!, style: context.appText.bodyMedium),
          const SizedBox(height: 4),
          Text(
            '${s.gradeNames} · ${fmtSlots(s.slots)}',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          if (price != null) ...[
            const SizedBox(height: 4),
            Text(price, style: context.appText.price),
          ],
          if (!option.bookable) ...[
            const SizedBox(height: 4),
            Text(
              'Booking isn\'t available for this class yet. Contact the '
              'center or teacher.',
              style: context.appText.caption,
            ),
          ],
        ],
      ),
    );
  }
}

class _Periods extends StatelessWidget {
  const _Periods({
    required this.option,
    required this.periodId,
    required this.onSelect,
  });

  final GroupOption option;
  final PeriodId? periodId;
  final ValueChanged<PeriodId> onSelect;

  @override
  Widget build(BuildContext context) {
    final offers = option.info.offers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Choose a period', style: context.appText.titleMedium),
        const SizedBox(height: AppSpacing.s8),
        if (offers.isEmpty)
          const AppMessageBanner(
            message: 'No periods are open for this group.',
          ),
        for (final o in offers) ...[
          AppSelectCard(
            selected: o.period.id == periodId,
            enabled: o.canRequest,
            onTap: () => onSelect(o.period.id),
            semanticLabel:
                '${o.period.label}, ${fmtSessions(o.period.sessions.length)}, '
                '${o.studentBookingId != null ? "you have booked this" : fmtSeats(o.availability)}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${o.period.label} · ${fmtSessions(o.period.sessions.length)}',
                  style: context.appText.labelLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  o.studentBookingId != null
                      ? 'You have a booking for this period'
                      : fmtSeats(o.availability),
                  style: context.appText.bodyMedium,
                ),
                if (o.canRequest)
                  Text(
                    'Book until ${fmtInstant(o.period.effectiveJoinDeadline)}',
                    style: context.appText.caption.copyWith(
                      color: context.appColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
        ],
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.option, required this.offer});

  final GroupOption option;
  final PeriodOffer offer;

  @override
  Widget build(BuildContext context) {
    final p = offer.period;
    final gate = option.info.registrationGate;
    final center = option.summary.centerName ?? 'the center';
    final year = option.info.registrationPolicy?.year.label;
    final need = switch (gate) {
      RegistrationGate.notRequired => null,
      RegistrationGate.confirmed => 'Registered at $center for $year',
      RegistrationGate.pending =>
        'Registration pending: your booking will wait for approval',
      _ => 'Needs your registration at $center for $year',
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your booking', style: context.appText.titleMedium),
          const SizedBox(height: AppSpacing.s8),
          Text(scopeTitle(p), style: context.appText.labelLarge),
          Text(sessionsLabel(p), style: context.appText.bodyMedium),
          Text(
            '${fmtSlots(option.summary.slots)} · ${option.summary.whereLabel}',
            style: context.appText.bodyMedium,
          ),
          Text(priceLabel(p), style: context.appText.price),
          if (need != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(need, style: context.appText.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.s8),
          Text(
            'You can cancel in the app until ${fmtInstant(offer.cancelDeadline)}.',
            style: context.appText.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
