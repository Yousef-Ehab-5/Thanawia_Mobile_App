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
import 'package:thanawia/display/booking_notices.dart';
import 'package:thanawia/display/package_format.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia/features/booking/presentation/booking_notifiers.dart';

/// "Monthly package: December 2026" / "Single session: Mon 14 Dec".
String scopeTitle(BookingPeriod p) => packageTitle(p);

/// "EGP 450 for 3 sessions": never "per month", because the lectures decide it.
String priceLabel(BookingPeriod p) => packagePriceLabel(p);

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
    final notices = ref.watch(bookingNoticesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sectionGap),
        const AppSectionHeader(title: 'Book a class'),
        const SizedBox(height: AppSpacing.s8),
        if (demo) AppMessageBanner(message: notices.teacherBanner),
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
    final open = [
      for (final o in option.info.offers)
        if (o.canRequest) o,
    ];
    final cheapest = open.isEmpty
        ? null
        : open.reduce((a, b) => a.period.price <= b.period.price ? a : b);
    final price = cheapest == null
        ? null
        : 'From ${packagePriceLabel(cheapest.period)}';
    final types = {for (final o in open) o.period.kind}.toList()
      ..sort((a, b) => packageTypeOrder(a).compareTo(packageTypeOrder(b)));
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
          if (types.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'You can book: ${types.map((k) => packageTypeHeading(k).toLowerCase()).join(', ')}',
              style: context.appText.bodyMedium,
            ),
          ],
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
    final offers = [...option.info.offers]
      ..sort((a, b) {
        final byType = packageTypeOrder(
          a.period.kind,
        ).compareTo(packageTypeOrder(b.period.kind));
        return byType != 0
            ? byType
            : a.period.startsOn.compareTo(b.period.startsOn);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Choose what to book', style: context.appText.titleMedium),
        const SizedBox(height: AppSpacing.s8),
        if (offers.isEmpty)
          const AppMessageBanner(
            message: 'Nothing is open for booking in this group yet.',
          ),
        for (var i = 0; i < offers.length; i++) ...[
          if (i == 0 || offers[i].period.kind != offers[i - 1].period.kind) ...[
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s4),
              child: Text(
                packageTypeHeading(offers[i].period.kind),
                style: context.appText.labelLarge.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
          ],
          _PackageCard(
            offer: offers[i],
            selected: offers[i].period.id == periodId,
            onSelect: onSelect,
          ),
          const SizedBox(height: AppSpacing.s8),
        ],
      ],
    );
  }
}

/// One package a student can choose: its type, the lectures it includes, its
/// total, and the seats left (the fullest lecture decides).
class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.offer,
    required this.selected,
    required this.onSelect,
  });

  final PeriodOffer offer;
  final bool selected;
  final ValueChanged<PeriodId> onSelect;

  @override
  Widget build(BuildContext context) {
    final o = offer;
    final p = o.period;
    final saving = p.discount.piasters > 0 ? ' · you save ${p.discount}' : '';
    final headline = p.kind == PeriodKind.lecture
        ? '${fmtDate(p.firstSession.date)} · '
              '${fmtRange(p.firstSession.start, p.firstSession.end)}'
        : '${p.label} · ${fmtSessions(p.sessionCount)}';
    final seatsText = o.studentBookingId != null
        ? 'You have a booking for this'
        : fmtSeats(o.availability);
    return AppSelectCard(
      selected: selected,
      enabled: o.canRequest,
      onTap: () => onSelect(p.id),
      semanticLabel:
          '${packageTypeName(p.kind)}, $headline, ${packagePriceLabel(p)}$saving, '
          '$seatsText',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(headline, style: context.appText.labelLarge),
          const SizedBox(height: 2),
          if (p.kind != PeriodKind.lecture)
            Text(
              '${fmtDate(p.firstSession.date)} to ${fmtDate(p.lastSession.date)}',
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          Text('${packagePriceLabel(p)}$saving', style: context.appText.price),
          Text(seatsText, style: context.appText.bodyMedium),
          if (o.canRequest)
            Text(
              'Book until ${fmtInstant(p.effectiveJoinDeadline)}',
              style: context.appText.caption.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
        ],
      ),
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
          Text(packagePriceLabel(p), style: context.appText.price),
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
