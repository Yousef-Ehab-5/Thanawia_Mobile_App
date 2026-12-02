import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/calendar_math.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_attendance.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

/// The day shown (Cairo) and the lecture opened from it, if any.
final class AttendanceView {
  const AttendanceView({required this.day, this.lecture});

  final CalendarDate day;
  final AttendanceSession? lecture;
}

final attendanceViewProvider =
    NotifierProvider.autoDispose<AttendanceViewNotifier, AttendanceView>(
      AttendanceViewNotifier.new,
    );

class AttendanceViewNotifier extends Notifier<AttendanceView> {
  @override
  AttendanceView build() => AttendanceView(day: ref.read(todayProvider));

  void shift(int days) => state = AttendanceView(day: state.day.addDays(days));
  void today() => state = AttendanceView(day: ref.read(todayProvider));
  void open(AttendanceSession lecture) =>
      state = AttendanceView(day: state.day, lecture: lecture);
  void close() => state = AttendanceView(day: state.day);
}

AppBadgeTone _tone(String status) => switch (status) {
  'present' => AppBadgeTone.success,
  'late' => AppBadgeTone.warning,
  'absent' => AppBadgeTone.error,
  _ => AppBadgeTone.info,
};

/// Attendance (migrations 31 and 33): the teacher's lectures of a day with
/// live counts, then one lecture's students. Students are checked in at the
/// center by QR ticket or typed code; the teacher sees the result as it
/// happens and can mark or correct a student by hand, with a reason. Cash is
/// the center's business and is not shown here.
class AttendancePage extends ConsumerWidget {
  const AttendancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(attendanceViewProvider);
    final notifier = ref.read(attendanceViewProvider.notifier);
    final lecture = view.lecture;
    if (lecture != null) {
      return _LectureView(lecture: lecture, onBack: notifier.close);
    }
    final day = view.day;
    final sessions = ref.watch(attendanceDayProvider(day));
    final today = ref.watch(todayProvider);
    return PageBody(
      children: [
        Text(
          'Read-only. Students check in at the center with their QR ticket and '
          'you see it here as it happens (Cairo time). Attendance is recorded '
          'and corrected by the center; ask the center to change a record.',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        Wrap(
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: 'Previous day',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => notifier.shift(-1),
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                fmtDayHeading(day, today),
                style: context.appText.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Next day',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => notifier.shift(1),
            ),
            if (day != today)
              AppSecondaryButton(label: 'Today', onPressed: notifier.today),
          ],
        ),
        const SizedBox(height: AppSpacing.s16),
        AsyncBody(
          value: sessions,
          what: 'your lectures',
          onRetry: () => ref.invalidate(attendanceDayProvider(day)),
          builder: (rows) => rows.isEmpty
              ? const EmptyNote(
                  icon: Icons.event_available_outlined,
                  title: 'No lectures on this day',
                  message:
                      'Your lectures at every center appear here on the days '
                      'they are scheduled.',
                )
              : Column(
                  children: [
                    for (final s in rows)
                      _SessionCard(session: s, onOpen: () => notifier.open(s)),
                  ],
                ),
        ),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, required this.onOpen});

  final AttendanceSession session;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final muted = context.appColors.textSecondary;
    final place = [s.center, if (s.branch != null) s.branch!].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: AppCard(
        onTap: onOpen,
        semanticLabel:
            '${s.classTitle}, ${s.start} to ${s.end}, ${s.recorded} of '
            '${s.expected} recorded',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Text(
                '${s.start}–${s.end}',
                style: context.appText.labelLarge,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.classTitle, style: context.appText.titleMedium),
                  Text(
                    place,
                    style: context.appText.caption.copyWith(color: muted),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Wrap(
                    spacing: AppSpacing.s8,
                    runSpacing: AppSpacing.s8,
                    children: [
                      AppStatusBadge(
                        label: '${s.expected} booked',
                        tone: AppBadgeTone.neutral,
                        showDot: false,
                      ),
                      if (s.present > 0)
                        AppStatusBadge(
                          label: '${s.present} present',
                          tone: AppBadgeTone.success,
                        ),
                      if (s.late > 0)
                        AppStatusBadge(
                          label: '${s.late} late',
                          tone: AppBadgeTone.warning,
                        ),
                      if (s.absent > 0)
                        AppStatusBadge(
                          label: '${s.absent} absent',
                          tone: AppBadgeTone.error,
                        ),
                      if (s.excused > 0)
                        AppStatusBadge(
                          label: '${s.excused} excused',
                          tone: AppBadgeTone.info,
                        ),
                      if (s.notRecorded > 0)
                        AppStatusBadge(
                          label: '${s.notRecorded} not recorded',
                          tone: AppBadgeTone.neutral,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class _LectureView extends ConsumerWidget {
  const _LectureView({required this.lecture, required this.onBack});

  final AttendanceSession lecture;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(attendanceRosterProvider(lecture.key));
    return PageBody(
      children: [
        Text(lecture.classTitle, style: context.appText.titleLarge),
        Text(
          '${fmtDate(lecture.date)} · ${lecture.start}–${lecture.end} · '
          '${lecture.center}',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back),
            label: const Text('All lectures of the day'),
          ),
        ),
        AsyncBody(
          value: roster,
          what: 'this lecture\'s students',
          onRetry: () => ref.invalidate(attendanceRosterProvider(lecture.key)),
          builder: (rows) => rows.isEmpty
              ? const EmptyNote(
                  icon: Icons.groups_outlined,
                  title: 'No confirmed students',
                  message:
                      'Students appear here once a center confirms their '
                      'booking.',
                )
              : Column(
                  children: [for (final s in rows) _StudentRow(student: s)],
                ),
        ),
      ],
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({required this.student});

  final AttendanceStudent student;

  @override
  Widget build(BuildContext context) {
    final r = student.record;
    final muted = context.appColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: AppCard(
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s8,
          children: [
            SizedBox(
              width: 240,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(student.name, style: context.appText.titleMedium),
                  if (student.grade != null)
                    Text(
                      student.grade!,
                      style: context.appText.caption.copyWith(color: muted),
                    ),
                ],
              ),
            ),
            SizedBox(
              width: 280,
              child: r == null
                  ? const AppStatusBadge(
                      label: 'Not recorded',
                      tone: AppBadgeTone.neutral,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppStatusBadge(
                          label: attendanceStatusLabel(r.status),
                          tone: _tone(r.status),
                        ),
                        Text(
                          [
                            attendanceMethodLabel(r.method),
                            attendanceRoleLabel(r.role),
                            fmtInstant(r.at),
                          ].where((p) => p.isNotEmpty).join(' · '),
                          style: context.appText.caption.copyWith(color: muted),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
