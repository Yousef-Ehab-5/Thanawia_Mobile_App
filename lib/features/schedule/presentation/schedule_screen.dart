import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:thanawia/core/cairo_time.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/booking/notifications_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/group_summary.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_bell_button.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/booking_notices.dart';
import 'package:thanawia/display/notification_feed.dart';
import 'package:thanawia/display/proto_format.dart';
import 'package:thanawia/features/schedule/presentation/schedule_notifier.dart';

/// Schedule tab (R5, prototype): confirmed sessions by day, requests waiting
/// for the center, registrations to fix, and past or canceled bookings, with
/// the notification bell and the reminders switch. A labelled demo simulation.
class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scheduleNotifierProvider);
    final unread = ref.watch(unreadNotificationsProvider);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(scheduleNotifierProvider),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.pageMargin,
              AppSpacing.s8,
              AppSpacing.pageMargin,
              AppSpacing.pageMargin + bottomPadding,
            ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text('Schedule', style: context.appText.display),
                    ),
                  ),
                  AppBellButton(
                    count: unread,
                    onPressed: () =>
                        unawaited(context.push(RoutePaths.notificationsPath)),
                  ),
                ],
              ),
              if (state.showDemoBanner) ...[
                const SizedBox(height: AppSpacing.s8),
                AppMessageBanner(
                  message: ref.watch(bookingNoticesProvider).scheduleBanner,
                ),
              ],
              const SizedBox(height: AppSpacing.s16),
              switch (state) {
                ScheduleLoading() => const AppLoadingRegion(
                  semanticLabel: 'Loading your schedule',
                  child: SizedBox(height: 200),
                ),
                ScheduleFailed(:final offline) => AppStateView(
                  icon: offline ? Icons.wifi_off_outlined : Icons.error_outline,
                  title: offline
                      ? 'You\'re offline'
                      : 'We couldn\'t load your schedule.',
                  message: 'Check your connection and try again.',
                  actionLabel: 'Try again',
                  actionStyle: AppStateActionStyle.primary,
                  onAction: () => unawaited(
                    ref.read(scheduleNotifierProvider.notifier).retry(),
                  ),
                ),
                ScheduleLoaded() when state.isEmpty => AppStateView(
                  icon: Icons.calendar_today_outlined,
                  title: 'Nothing scheduled yet',
                  message:
                      'Find a teacher, register at their center and book a '
                      'class. Your confirmed sessions will appear here.',
                  actionLabel: 'Explore teachers',
                  actionStyle: AppStateActionStyle.primary,
                  onAction: () => context.go(RoutePaths.explore()),
                ),
                ScheduleLoaded() => _Loaded(state: state),
              },
            ],
          ),
        ),
      ),
    );
  }
}

class _Loaded extends ConsumerWidget {
  const _Loaded({required this.state});

  final ScheduleLoaded state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = state.snapshot;
    final clock = ref.watch(clockProvider);
    final today = cairoDateOf(clock.now());
    final reminders = ref.watch(remindersEnabledProvider);
    final selected = ref.watch(selectedDayProvider);
    final children = <Widget>[];

    // The week (Saturday first, as in Egypt) with a dot on the days that have
    // classes, and how many lectures it holds.
    final weekStart = today.addDays(-Weekday.values.indexOf(today.weekday));
    final week = [for (var i = 0; i < 7; i++) weekStart.addDays(i)];
    final perDay = <CalendarDate, int>{};
    for (final item in s.upcoming) {
      perDay[item.session.date] = (perDay[item.session.date] ?? 0) + 1;
    }
    final lecturesThisWeek = [
      for (final d in week) perDay[d] ?? 0,
    ].fold(0, (a, b) => a + b);
    if (!state.isEmpty) {
      children.add(
        _WeekStrip(
          week: week,
          today: today,
          selected: selected,
          perDay: perDay,
          lectures: lecturesThisWeek,
          onSelect: (d) => ref.read(selectedDayProvider.notifier).toggle(d),
        ),
      );
    }

    if (s.needsAttention.isNotEmpty) {
      children.add(const _Heading('Needs your attention'));
      for (final r in s.needsAttention) {
        children.add(
          _RegistrationTile(
            registration: r,
            center: state.centerNames[r.centerId] ?? 'Center',
          ),
        );
      }
    }

    final shownSessions = [
      for (final item in s.upcoming)
        if (selected == null || item.session.date == selected) item,
    ];
    if (selected != null && shownSessions.isEmpty) {
      children.add(const _Heading('Upcoming sessions'));
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'No classes on ${fmtDate(selected)}.',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ),
      );
    }
    if (shownSessions.isNotEmpty) {
      children.add(
        _Heading(
          selected == null
              ? 'Upcoming sessions'
              : 'Sessions on ${fmtDate(selected)}',
        ),
      );
      CalendarDate? last;
      for (final item in shownSessions) {
        final date = item.session.date;
        if (date != last) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: Text(
                fmtDayHeading(date, today),
                style: context.appText.labelLarge.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
            ),
          );
          last = date;
        }
        final g = state.groups[item.groupId];
        children.add(
          _Tile(
            onTap: () => context.push(RoutePaths.booking(item.bookingId.value)),
            semanticLabel:
                '${g?.title ?? "Class"}, ${fmtRange(item.session.start, item.session.end)}',
            title: g?.title ?? 'Class',
            line1:
                '${fmtRange(item.session.start, item.session.end)} · '
                '${g?.whereLabel ?? ""}',
            line2: item.periodLabel,
            badge: const AppStatusBadge(
              label: 'Confirmed',
              tone: AppBadgeTone.success,
            ),
            action: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.push(
                  RoutePaths.ticket(
                    item.bookingId.value,
                    item.session.date,
                    item.session.start,
                  ),
                ),
                icon: const Icon(Icons.qr_code_2, size: 20),
                label: const Text('My ticket'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
              ),
            ),
          ),
        );
      }
    }

    if (s.awaiting.isNotEmpty || s.awaitingRegistrations.isNotEmpty) {
      children.add(const _Heading('Awaiting confirmation'));
      for (final r in s.awaitingRegistrations) {
        children.add(
          _RegistrationTile(
            registration: r,
            center: state.centerNames[r.centerId] ?? 'Center',
          ),
        );
      }
      for (final d in s.awaiting) {
        children.add(_BookingTile(details: d, groups: state.groups));
      }
    }

    if (s.pastAndCanceled.isNotEmpty || s.past.isNotEmpty) {
      children.add(const _Heading('Past and canceled'));
      if (s.past.isNotEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '${fmtSessions(s.past.length)} finished. Open one to see how '
              'the center recorded your attendance.',
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          ),
        );
        // The most recent finished lectures; each opens its ticket, which
        // shows the result the center or teacher recorded (the server's
        // record, not a guess).
        for (final item in s.past.take(10)) {
          final g = state.groups[item.groupId];
          children.add(
            _Tile(
              onTap: () => context.push(
                RoutePaths.ticket(
                  item.bookingId.value,
                  item.session.date,
                  item.session.start,
                ),
              ),
              semanticLabel:
                  '${g?.title ?? "Class"}, ${fmtDate(item.session.date)}, '
                  '${fmtRange(item.session.start, item.session.end)}, '
                  'finished. Show attendance',
              title: g?.title ?? 'Class',
              line1:
                  '${fmtDate(item.session.date)} · '
                  '${fmtRange(item.session.start, item.session.end)}',
              line2: item.periodLabel,
              badge: const AppStatusBadge(
                label: 'Finished',
                tone: AppBadgeTone.neutral,
              ),
              action: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.push(
                    RoutePaths.ticket(
                      item.bookingId.value,
                      item.session.date,
                      item.session.start,
                    ),
                  ),
                  icon: const Icon(Icons.fact_check_outlined, size: 20),
                  label: const Text('See attendance'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                ),
              ),
            ),
          );
        }
      }
      for (final d in s.pastAndCanceled) {
        children.add(_BookingTile(details: d, groups: state.groups));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...children,
        const SizedBox(height: AppSpacing.s16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: reminders,
          onChanged: (v) =>
              ref.read(remindersEnabledProvider.notifier).set(enabled: v),
          title: Text('Lecture reminders', style: context.appText.labelLarge),
          subtitle: Text(
            ref.watch(demoDataActiveProvider)
                ? 'Shows a reminder in your notifications before a confirmed '
                      'lecture. (Demo: nothing is scheduled on your phone.)'
                : 'Shows a reminder in your notifications before a confirmed '
                      'lecture. Reminders stay in the app; nothing is sent to '
                      'your phone.',
            style: context.appText.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

/// The seven days of this week as a row of tappable cells, with the number of
/// lectures this week above them.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.week,
    required this.today,
    required this.selected,
    required this.perDay,
    required this.lectures,
    required this.onSelect,
  });

  final List<CalendarDate> week;
  final CalendarDate today;
  final CalendarDate? selected;
  final Map<CalendarDate, int> perDay;
  final int lectures;
  final ValueChanged<CalendarDate> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final primary = Theme.of(context).colorScheme.primary;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lectures == 0
              ? 'No lectures this week'
              : 'This week: ${lectures == 1 ? "1 lecture" : "$lectures lectures"}',
          style: context.appText.titleMedium,
        ),
        const SizedBox(height: AppSpacing.s8),
        _WeekRow(
          large: AppTextScale.isLarge(context),
          days: [
            for (final day in week)
              Semantics(
                button: true,
                selected: day == selected,
                label:
                    '${fmtDate(day)}, ${perDay[day] ?? 0} classes'
                    '${day == today ? ", today" : ""}',
                excludeSemantics: true,
                onTap: () => onSelect(day),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelect(day),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 64),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: day == selected
                          ? primary
                          : (day == today ? colors.primarySoft : null),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: day == today && day != selected
                            ? primary
                            : colors.border,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          fmtWeekdayShort(day),
                          style: context.appText.caption.copyWith(
                            color: day == selected
                                ? onPrimary
                                : colors.textSecondary,
                          ),
                        ),
                        Text(
                          '${day.day}',
                          style: context.appText.labelLarge.copyWith(
                            color: day == selected ? onPrimary : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Icon(
                          Icons.circle,
                          size: 6,
                          color: (perDay[day] ?? 0) > 0
                              ? (day == selected ? onPrimary : primary)
                              : Colors.transparent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
      ],
    );
  }
}

/// The seven days: shared out across the width, or (large text, where a day
/// name no longer fits in a seventh of a small phone) a row of readable days
/// that scrolls sideways.
class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.large, required this.days});

  final bool large;
  final List<Widget> days;

  @override
  Widget build(BuildContext context) {
    if (!large) {
      return Row(children: [for (final d in days) Expanded(child: d)]);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [for (final d in days) SizedBox(width: 88, child: d)],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s16, bottom: AppSpacing.s8),
    child: Semantics(
      header: true,
      child: Text(text, style: context.appText.titleLarge),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.onTap,
    required this.semanticLabel,
    required this.title,
    required this.line1,
    required this.line2,
    required this.badge,
    this.action,
  });

  final VoidCallback onTap;
  final String semanticLabel;
  final String title;
  final String line1;
  final String line2;
  final Widget badge;

  /// An extra action under the text (the ticket button of a confirmed
  /// session).
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: AppCard(
        onTap: onTap,
        semanticLabel: semanticLabel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTitleWithBadge(title: title, badge: badge),
            const SizedBox(height: 4),
            Text(line1, style: context.appText.bodyMedium),
            Text(
              line2,
              style: context.appText.caption.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

class _BookingTile extends StatelessWidget {
  const _BookingTile({required this.details, required this.groups});

  final BookingDetails details;
  final Map<OfferingId, GroupSummary> groups;

  @override
  Widget build(BuildContext context) {
    final b = details.booking;
    final g = groups[b.groupId];
    final title = g?.title ?? 'Class';
    final where = g?.whereLabel ?? '';
    final view = details.view;
    final line2 = switch (view) {
      BookingView.awaiting when details.underReview =>
        'Class under review · kept until ${fmtInstant(b.holdEndsAt)}',
      BookingView.awaiting =>
        details.awaitingRegistration
            ? 'Waiting for your registration to be approved'
            : 'Place held until ${fmtInstant(b.holdEndsAt)}',
      BookingView.expired => 'The request expired; the seat was released',
      _ => b.reason ?? sessionsLabelShort(details.period),
    };
    return _Tile(
      onTap: () => context.push(RoutePaths.booking(b.id.value)),
      semanticLabel:
          '$title, ${details.period.label}, '
          '${details.underReview ? 'Under review' : bookingViewLabel(view)}',
      title: title,
      line1: '${details.period.label} · $where',
      line2: line2,
      badge: AppStatusBadge(
        label: details.underReview ? 'Under review' : bookingViewLabel(view),
        tone: switch (view) {
          _ when details.underReview => AppBadgeTone.warning,
          BookingView.confirmed => AppBadgeTone.success,
          BookingView.awaiting => AppBadgeTone.info,
          BookingView.rejected => AppBadgeTone.error,
          BookingView.expired => AppBadgeTone.warning,
          _ => AppBadgeTone.neutral,
        },
      ),
    );
  }
}

String sessionsLabelShort(BookingPeriod p) =>
    '${fmtSessions(p.sessions.length)} · ${fmtDate(p.firstSession.date)} to '
    '${fmtDate(p.lastSession.date)}';

class _RegistrationTile extends StatelessWidget {
  const _RegistrationTile({required this.registration, required this.center});

  final Registration registration;
  final String center;

  @override
  Widget build(BuildContext context) {
    final r = registration;
    return _Tile(
      onTap: () => context.push(RoutePaths.registration(r.id.value)),
      semanticLabel: '$center registration, ${registrationStatusLabel(r)}',
      title: '$center registration',
      line1: r.correctionRequested
          ? (r.correctionMessage ?? 'The center asked for a correction')
          : (r.status == RegistrationStatus.rejected
                ? (r.decisionReason ?? 'Not approved')
                : 'Waiting for the center to review it'),
      line2: 'Annual registration',
      badge: AppStatusBadge(
        label: registrationStatusLabel(r),
        tone: switch (r.status) {
          RegistrationStatus.rejected => AppBadgeTone.error,
          RegistrationStatus.pending when r.correctionRequested =>
            AppBadgeTone.warning,
          _ => AppBadgeTone.info,
        },
      ),
    );
  }
}
