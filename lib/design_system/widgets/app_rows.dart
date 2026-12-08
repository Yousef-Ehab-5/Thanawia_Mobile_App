import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

/// A meta row: 20-dp `textSecondary` icon + `bodyMedium` text, e.g. pin +
/// "Shoubra, Cairo" or laptop + "In-person & Online" (design system §7.8).
/// The text wraps and is never truncated.
class AppInfoRow extends StatelessWidget {
  const AppInfoRow({required this.icon, required this.text, super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = context.appColors.textSecondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Icon(icon, size: 20, color: color)),
        const SizedBox(width: AppSpacing.s8),
        Expanded(
          child: Text(
            text,
            style: context.appText.bodyMedium.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// Compact schedule rows in one card (teacher profile, design system §7.11):
/// each row is ≥ 44 dp with a 20-dp calendar icon and `bodyLarge` text such as
/// "Sunday · 6:00–8:00 PM", separated by 1-dp dividers.
class AppScheduleList extends StatelessWidget {
  const AppScheduleList({required this.rows, super.key});

  /// Display-ready rows, already sorted (Saturday first).
  final List<String> rows;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.calendar_today_outlined,
                        size: 20,
                        color: context.appColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: Text(rows[i], style: context.appText.bodyLarge),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A detailed schedule tile (center profile, design system §7.11): a 40-dp
/// `primarySoft` icon box, the time in `titleMedium` ("Sunday · 6:00–8:00 PM")
/// and details in `bodyMedium` secondary ("Physics · Omar Nabil").
class AppScheduleTile extends StatelessWidget {
  const AppScheduleTile({
    required this.title,
    required this.subtitle,
    super.key,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppCard(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: AppRadii.smallAll,
                ),
                child: Icon(
                  Icons.calendar_today_outlined,
                  size: 22,
                  color: colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.appText.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: context.appText.bodyMedium.copyWith(
                      color: colors.textSecondary,
                    ),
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

/// A teaching-location card (design system §7.10): a 28-dp icon, the title
/// (center name or "Online") in `titleMedium`, meta rows below, and a chevron
/// when it opens something (the center profile on that branch).
class AppLocationCard extends StatelessWidget {
  const AppLocationCard({
    required this.icon,
    required this.title,
    this.details = const [],
    this.onTap,
    this.semanticLabel,
    super.key,
  });

  /// `Icons.account_balance_outlined` for a branch, `Icons.laptop_outlined`
  /// for Online.
  final IconData icon;
  final String title;

  /// Meta rows, e.g. branch, address and mode.
  final List<AppInfoRow> details;
  final VoidCallback? onTap;

  /// e.g. "Open Horizon Learning Center, Shoubra branch".
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppCard(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(icon, size: 28, color: colors.textPrimary),
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.appText.titleMedium),
                  for (final row in details) ...[
                    const SizedBox(height: AppSpacing.s4),
                    row,
                  ],
                ],
              ),
            ),
            if (onTap != null)
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.s8),
                  child: Icon(Icons.chevron_right, color: colors.textPrimary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The line under a profile's content that says how current it is (S07 §4.10,
/// S08 §4.8): an `update` icon and a `caption` such as "Schedule and price last
/// verified 10 Nov 2026". It wraps and is never truncated.
class AppVerifiedLine extends StatelessWidget {
  const AppVerifiedLine({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = context.appColors.textSecondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Icon(Icons.update, size: 18, color: color)),
        const SizedBox(width: AppSpacing.s8),
        Expanded(
          child: Text(
            label,
            style: context.appText.caption.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
