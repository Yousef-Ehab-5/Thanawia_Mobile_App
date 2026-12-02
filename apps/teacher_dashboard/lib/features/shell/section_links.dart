import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia_teacher_dashboard/features/shell/teacher_shell.dart';

/// Opens the section where a notification of [kind] can be acted on.
void openSectionFor(WidgetRef ref, String kind) =>
    ref.read(teacherSectionProvider.notifier).open(switch (kind) {
      'affiliation_requested' => TeacherSection.invitations,
      final k when k.startsWith('affiliation_') => TeacherSection.centers,
      final k when k.startsWith('enrollment_') => TeacherSection.students,
      final k when k.startsWith('lecture_') => TeacherSection.schedule,
      'attendance_recorded' => TeacherSection.attendance,
      _ => TeacherSection.classes,
    });
