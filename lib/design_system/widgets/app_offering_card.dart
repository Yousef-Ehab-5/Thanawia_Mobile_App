import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_price_unavailable.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

/// One class (offering) as a single card (F8 §4.2): the teacher with "Demo" and a
/// chevron, the subject in `primary`, the grades, the group, one row per current
/// slot (or "Schedule not available"), the verified price (or "Price not
/// available"), and the verified line.
///
/// It takes display-ready values only and never formats or decides. The whole
/// card is one tap target and one screen-reader item described by
/// [semanticLabel]; every line wraps and is never truncated.
class AppOfferingCard extends StatelessWidget {
  const AppOfferingCard({
    required this.teacherName,
    required this.subject,
    required this.scheduleRows,
    required this.semanticLabel,
    required this.onTap,
    this.scheduleUnavailableLabel,
    this.gradesLabel,
    this.groupLabel,
    this.price,
    this.priceUnavailableLabel,
    this.verifiedLabel,
    this.demoLabel,
    super.key,
  });

  final String teacherName;

  /// The offering's subject.
  final String subject;

  /// `null` leaves the grades line out.
  final String? gradesLabel;

  /// `null` leaves the group line out.
  final String? groupLabel;

  /// One row per current slot, Saturday first.
  final List<String> scheduleRows;

  /// Shown, as the only schedule row, when [scheduleRows] is empty.
  final String? scheduleUnavailableLabel;

  /// A verified price; `null` shows [priceUnavailableLabel] when that is set, and
  /// no price line otherwise.
  final AppPriceValue? price;

  /// "Price not available".
  final String? priceUnavailableLabel;

  /// "Schedule and price last verified 8 Nov 2026"; `null` hides the line.
  final String? verifiedLabel;
  final String? demoLabel;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = context.appText;
    final colors = context.appColors;
    final price = this.price;
    final grades = gradesLabel;
    final group = groupLabel;
    final unavailableSchedule = scheduleRows.isEmpty
        ? scheduleUnavailableLabel
        : null;
    final verified = verifiedLabel;
    return AppCard(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(teacherName, style: text.titleMedium),
                    if (demoLabel != null) AppDemoBadge(label: demoLabel!),
                  ],
                ),
              ),
              ExcludeSemantics(
                child: Icon(Icons.chevron_right, color: colors.textPrimary),
              ),
            ],
          ),
          Text(
            subject,
            style: text.bodyLarge.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          if (grades != null) ...[
            const SizedBox(height: AppSpacing.s8),
            AppInfoRow(icon: Icons.school_outlined, text: grades),
          ],
          if (group != null) ...[
            const SizedBox(height: AppSpacing.s4),
            AppInfoRow(icon: Icons.groups_outlined, text: group),
          ],
          for (final row in scheduleRows) ...[
            const SizedBox(height: AppSpacing.s4),
            AppInfoRow(icon: Icons.calendar_today_outlined, text: row),
          ],
          if (unavailableSchedule != null) ...[
            const SizedBox(height: AppSpacing.s4),
            AppInfoRow(
              icon: Icons.event_busy_outlined,
              text: unavailableSchedule,
            ),
          ],
          if (price != null) ...[
            const SizedBox(height: AppSpacing.s8),
            AppPriceTag(
              amount: price.amount,
              unit: price.unit,
              semanticLabel: price.semanticLabel,
            ),
          ] else if (priceUnavailableLabel != null) ...[
            const SizedBox(height: AppSpacing.s8),
            ExcludeSemantics(
              child: AppPriceUnavailable(label: priceUnavailableLabel!),
            ),
          ],
          if (verified != null) ...[
            const SizedBox(height: AppSpacing.s8),
            AppVerifiedLine(label: verified),
          ],
        ],
      ),
    );
  }
}
