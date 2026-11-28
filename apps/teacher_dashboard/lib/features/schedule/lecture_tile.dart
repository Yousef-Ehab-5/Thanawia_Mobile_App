import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_format.dart';

/// One lecture: time, class, place, and what the center changed (with its
/// reason). A canceled lecture stays visible, struck through.
class LectureTile extends StatelessWidget {
  const LectureTile(this.l, {this.showDate = false, super.key});

  final Lecture l;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final canceled = l.state == LectureState.canceled;
    final time = l.end == null ? fmtTime(l.start) : fmtRange(l.start, l.end!);
    final when = showDate ? '${fmtDate(l.date)}, $time' : time;
    final place = placeLabel(
      online: l.online,
      centerName: l.centerName,
      branchName: l.branchName,
      area: l.area,
    );
    final change = switch (l.state) {
      LectureState.moved =>
        'Moved from ${l.oldDate == null ? '' : fmtDate(l.oldDate!)}'
            '${l.oldStart == null ? '' : ', ${fmtTime(l.oldStart!)}'}'
            '${l.reason == null ? '' : '. Reason: ${l.reason}'}',
      LectureState.canceled =>
        'Canceled by the center${l.reason == null ? '' : '. Reason: ${l.reason}'}',
      LectureState.scheduled => null,
    };
    final muted = context.appColors.textSecondary;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: showDate ? 190 : 150,
              child: Text(
                when,
                style: context.appText.labelLarge.copyWith(
                  decoration: canceled ? TextDecoration.lineThrough : null,
                  color: canceled ? muted : null,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.s8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l.title,
                        style: context.appText.bodyLarge.copyWith(
                          decoration: canceled
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (l.state == LectureState.moved)
                        const AppStatusBadge(
                          label: 'Moved',
                          tone: AppBadgeTone.warning,
                        ),
                      if (canceled)
                        const AppStatusBadge(
                          label: 'Canceled',
                          tone: AppBadgeTone.error,
                        ),
                    ],
                  ),
                  Text(
                    '$place · ${l.periodLabel}',
                    style: context.appText.bodyMedium.copyWith(color: muted),
                  ),
                  if (change != null)
                    Text(
                      change,
                      style: context.appText.bodyMedium.copyWith(color: muted),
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
