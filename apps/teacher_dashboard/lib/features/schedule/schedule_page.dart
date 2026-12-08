import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/features/schedule/lecture_tile.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_format.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

enum ScheduleMode { week, day }

final class ScheduleView with ValueEquality {
  const ScheduleView({
    required this.weekStart,
    required this.day,
    this.mode = ScheduleMode.week,
    this.centerId,
    this.offeringId,
  });

  final CalendarDate weekStart;
  final CalendarDate day;
  final ScheduleMode mode;
  final String? centerId;
  final String? offeringId;

  ScheduleView copy({
    CalendarDate? weekStart,
    CalendarDate? day,
    ScheduleMode? mode,
    Object? centerId = _keep,
    Object? offeringId = _keep,
  }) => ScheduleView(
    weekStart: weekStart ?? this.weekStart,
    day: day ?? this.day,
    mode: mode ?? this.mode,
    centerId: centerId == _keep ? this.centerId : centerId as String?,
    offeringId: offeringId == _keep ? this.offeringId : offeringId as String?,
  );

  bool shows(Lecture l) =>
      (centerId == null || l.centerId == centerId) &&
      (offeringId == null || l.offeringId == offeringId);

  @override
  List<Object?> get props => [weekStart, day, mode, centerId, offeringId];
}

const _keep = Object();

final scheduleViewProvider =
    NotifierProvider.autoDispose<ScheduleViewNotifier, ScheduleView>(
      ScheduleViewNotifier.new,
    );

class ScheduleViewNotifier extends Notifier<ScheduleView> {
  @override
  ScheduleView build() {
    final today = ref.read(todayProvider);
    return ScheduleView(weekStart: weekStartOf(today), day: today);
  }

  void week(int delta) {
    final start = state.weekStart.addDays(7 * delta);
    state = state.copy(weekStart: start, day: start);
  }

  void thisWeek() {
    final today = ref.read(todayProvider);
    state = state.copy(weekStart: weekStartOf(today), day: today);
  }

  void mode(ScheduleMode m) => state = state.copy(mode: m);
  void day(CalendarDate d) =>
      state = state.copy(day: d, mode: ScheduleMode.day);
  void center(String? id) => state = state.copy(centerId: id, offeringId: null);
  void offering(String? id) => state = state.copy(offeringId: id);
}

/// One teaching schedule across every center, Saturday to Friday, in Cairo
/// time. Built from the same lectures students book (period sessions), with
/// the centers' moves and cancellations and their reasons.
class SchedulePage extends ConsumerWidget {
  const SchedulePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(scheduleViewProvider);
    final notifier = ref.read(scheduleViewProvider.notifier);
    final lectures = ref.watch(scheduleProvider(view.weekStart));
    final classes = ref.watch(classesProvider).value ?? const [];
    final today = ref.watch(todayProvider);
    final centers = <String, String>{
      for (final c in classes)
        if (c.centerId != null) c.centerId!: c.centerName ?? '',
    };
    final days = [for (var i = 0; i < 7; i++) view.weekStart.addDays(i)];
    final controls = Wrap(
      spacing: AppSpacing.s12,
      runSpacing: AppSpacing.s12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        IconButton(
          tooltip: 'Previous week',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => notifier.week(-1),
        ),
        Semantics(
          liveRegion: true,
          child: Text(
            '${fmtDateYear(days.first)} to ${fmtDateYear(days.last)}',
            style: context.appText.titleMedium,
          ),
        ),
        IconButton(
          tooltip: 'Next week',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => notifier.week(1),
        ),
        TextButton(
          onPressed: notifier.thisWeek,
          child: const Text('This week'),
        ),
        SegmentedButton<ScheduleMode>(
          segments: const [
            ButtonSegment(value: ScheduleMode.week, label: Text('Week')),
            ButtonSegment(value: ScheduleMode.day, label: Text('Day')),
          ],
          selected: {view.mode},
          onSelectionChanged: (s) => notifier.mode(s.first),
        ),
        SizedBox(
          width: 200,
          child: DropdownButtonFormField<String?>(
            initialValue: view.centerId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Center'),
            items: [
              const DropdownMenuItem<String?>(child: Text('All centers')),
              for (final e in centers.entries)
                DropdownMenuItem<String?>(value: e.key, child: Text(e.value)),
            ],
            onChanged: notifier.center,
          ),
        ),
        SizedBox(
          width: 240,
          child: DropdownButtonFormField<String?>(
            key: ValueKey(view.centerId),
            initialValue: view.offeringId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Class'),
            items: [
              const DropdownMenuItem<String?>(child: Text('All classes')),
              for (final c in classes)
                if (view.centerId == null || c.centerId == view.centerId)
                  DropdownMenuItem<String?>(
                    value: c.id,
                    child: Text(
                      c.centerName == null
                          ? c.title
                          : '${c.title} · ${c.centerName}',
                    ),
                  ),
            ],
            onChanged: notifier.offering,
          ),
        ),
      ],
    );
    return PageBody(
      children: [
        controls,
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Cairo time. Changes made by a center appear here with their '
          'reason.',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        ...InlineAsync.children(
          value: lectures,
          what: 'your schedule',
          onRetry: () => ref.invalidate(scheduleProvider(view.weekStart)),
          builder: (all) {
            final shown = [
              for (final l in all)
                if (view.shows(l)) l,
            ];
            final byDay = {
              for (final d in days)
                d: [
                  for (final l in shown)
                    if (l.date == d) l,
                ],
            };
            return [
              if (view.mode == ScheduleMode.day) ...[
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  children: [
                    for (final d in days)
                      ChoiceChip(
                        label: Text(
                          '${fmtDate(d)} (${byDay[d]!.length})'
                          '${d == today ? ' · today' : ''}',
                        ),
                        selected: d == view.day,
                        onSelected: (_) => notifier.day(d),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s16),
                _DayCard(
                  day: view.day,
                  today: today,
                  lectures: byDay[view.day] ?? const [],
                ),
              ] else
                LayoutBuilder(
                  builder: (context, box) => box.maxWidth >= 1000
                      ? _WeekGrid(days: days, byDay: byDay, today: today)
                      : Column(
                          children: [
                            for (final d in days)
                              if (byDay[d]!.isNotEmpty) ...[
                                _DayCard(
                                  day: d,
                                  today: today,
                                  lectures: byDay[d]!,
                                ),
                                const SizedBox(height: AppSpacing.s12),
                              ],
                            if (shown.isEmpty)
                              const EmptyNote(
                                icon: Icons.event_available_outlined,
                                title: 'No lectures this week',
                              ),
                          ],
                        ),
                ),
            ];
          },
        ),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.today,
    required this.lectures,
  });

  final CalendarDate day;
  final CalendarDate today;
  final List<Lecture> lectures;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            '${fmtDate(day)}${day == today ? ' · today' : ''}',
            style: context.appText.titleMedium,
          ),
        ),
        if (lectures.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.s8),
            child: Text('No lectures this day.'),
          )
        else
          for (final l in lectures) LectureTile(l),
      ],
    ),
  );
}

/// Seven columns, one per day; each lecture as a compact block.
class _WeekGrid extends StatelessWidget {
  const _WeekGrid({
    required this.days,
    required this.byDay,
    required this.today,
  });

  final List<CalendarDate> days;
  final Map<CalendarDate, List<Lecture>> byDay;
  final CalendarDate today;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final d in days)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s8),
                    decoration: BoxDecoration(
                      color: d == today
                          ? colors.primary
                          : context.appColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: context.appColors.border),
                    ),
                    child: Semantics(
                      header: true,
                      child: Text(
                        fmtDate(d),
                        textAlign: TextAlign.center,
                        style: context.appText.labelLarge.copyWith(
                          color: d == today ? colors.onPrimary : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  for (final l in byDay[d]!) _Block(l),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Block extends StatelessWidget {
  const _Block(this.l);

  final Lecture l;

  @override
  Widget build(BuildContext context) {
    final canceled = l.state == LectureState.canceled;
    final moved = l.state == LectureState.moved;
    final colors = context.appColors;
    final time = l.end == null ? fmtTime(l.start) : fmtRange(l.start, l.end!);
    final note = canceled
        ? 'Canceled${l.reason == null ? '' : ': ${l.reason}'}'
        : moved
        ? 'Moved${l.reason == null ? '' : ': ${l.reason}'}'
        : null;
    return Semantics(
      container: true,
      label:
          '${lectureWhen(l)}, ${l.title}, ${placeLabel(online: l.online, centerName: l.centerName, branchName: l.branchName)}'
          '${note == null ? '' : '. $note'}',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.s8),
        padding: const EdgeInsets.all(AppSpacing.s8),
        decoration: BoxDecoration(
          color: canceled
              ? colors.surfaceMuted
              : Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border(
            left: BorderSide(
              width: 3,
              color: canceled
                  ? colors.textSecondary
                  : moved
                  ? colors.warning
                  : Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              time,
              style: context.appText.labelLarge.copyWith(
                decoration: canceled ? TextDecoration.lineThrough : null,
              ),
            ),
            Text(l.title, style: context.appText.bodyMedium),
            Text(
              l.online ? 'Online' : (l.centerName ?? 'Private group'),
              style: context.appText.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
            if (note != null)
              Text(
                note,
                style: context.appText.caption.copyWith(
                  color: canceled ? colors.textSecondary : colors.warning,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
