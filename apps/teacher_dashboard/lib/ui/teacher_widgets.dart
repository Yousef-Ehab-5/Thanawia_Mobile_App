import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_dashboard_kit/centered_panel.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_format.dart';

/// Loading, error (with Try again) and data states of a server read. While a
/// read runs again, the last answer stays on screen.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    required this.value,
    required this.what,
    required this.onRetry,
    required this.builder,
    super.key,
  });

  final AsyncValue<T> value;

  /// "your classes": used in "We couldn't load your classes".
  final String what;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    final v = value;
    if (v.hasValue) return builder(v.requireValue);
    if (v.hasError) {
      final e = v.error;
      final offline = e is LoadFailure && e.offline;
      return CenteredPanel(
        child: AppStateView(
          icon: offline ? Icons.cloud_off_outlined : Icons.error_outline,
          title: offline ? 'You\'re offline' : 'We couldn\'t load $what',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: onRetry,
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}

/// A quiet empty state inside a page.
class EmptyNote extends StatelessWidget {
  const EmptyNote({
    required this.icon,
    required this.title,
    this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.s32),
    child: AppStateView(icon: icon, title: title, message: message ?? ''),
  );
}

/// A figure with its label, read as one phrase ("Students: 12").
class StatTile extends StatelessWidget {
  const StatTile({
    required this.icon,
    required this.value,
    required this.label,
    this.note,
    super.key,
  });

  final IconData icon;
  final String value;
  final String label;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: Semantics(
        container: true,
        label: '$label: $value',
        excludeSemantics: true,
        child: AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: context.appText.display),
                    Text(label, style: context.appText.bodyMedium),
                    if (note != null)
                      Text(
                        note!,
                        style: context.appText.caption.copyWith(
                          color: context.appColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A section title inside a page.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.s24, bottom: AppSpacing.s8),
    child: Semantics(
      header: true,
      child: Text(text, style: context.appText.titleMedium),
    ),
  );
}

/// Confirmed and held seats of a period against its quota.
class FillBar extends StatelessWidget {
  const FillBar({
    required this.quota,
    required this.confirmed,
    required this.held,
    super.key,
  });

  final int quota;
  final int confirmed;
  final int held;

  @override
  Widget build(BuildContext context) {
    final total = quota <= 0 ? 1 : quota;
    final c = (confirmed / total).clamp(0.0, 1.0);
    final h = ((confirmed + held) / total).clamp(0.0, 1.0);
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: Stack(
          children: [
            Container(color: context.appColors.surfaceMuted),
            FractionallySizedBox(
              widthFactor: h,
              child: Container(color: colors.primary.withValues(alpha: 0.35)),
            ),
            FractionallySizedBox(
              widthFactor: c,
              child: Container(color: colors.primary),
            ),
          ],
        ),
      ),
    );
  }
}

/// One period's occupancy as a row: words for screen readers, a bar for eyes.
class PeriodFillRow extends StatelessWidget {
  const PeriodFillRow(this.p, {super.key});

  final PeriodFill p;

  @override
  Widget build(BuildContext context) {
    final words =
        '${p.title}${p.centerName == null ? '' : ' · ${p.centerName}'}, '
        '${p.label}: ${p.confirmed} confirmed'
        '${p.held > 0 ? ' + ${p.held} waiting' : ''} of ${p.quota}';
    return Semantics(
      container: true,
      label: words,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${p.title} · ${p.label}',
                    style: context.appText.bodyMedium,
                  ),
                ),
                Text(
                  '${p.confirmed}${p.held > 0 ? ' + ${p.held}' : ''} / ${p.quota}',
                  style: context.appText.labelLarge,
                ),
              ],
            ),
            if (p.centerName != null)
              Text(
                '${p.centerName} · ${dateRange(p.startsOn, p.endsOn)}',
                style: context.appText.caption.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
            const SizedBox(height: AppSpacing.s4),
            FillBar(quota: p.quota, confirmed: p.confirmed, held: p.held),
          ],
        ),
      ),
    );
  }
}

/// New enrollments per week as bars, with a sentence for screen readers.
class TrendBars extends StatelessWidget {
  const TrendBars(this.points, {super.key});

  final List<TrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final max = points.fold<int>(
      0,
      (m, p) => p.enrollments > m ? p.enrollments : m,
    );
    final words = points.isEmpty
        ? 'No weeks in this range.'
        : points
              .map((p) => 'week of ${fmtDate(p.weekStart)}: ${p.enrollments}')
              .join(', ');
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: 'New enrollments per week: $words',
      excludeSemantics: true,
      child: SizedBox(
        height: 140,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final p in points)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text('${p.enrollments}', style: context.appText.caption),
                      const SizedBox(height: 2),
                      Container(
                        height: max == 0 ? 2 : 2 + 90 * p.enrollments / max,
                        decoration: BoxDecoration(
                          color: p.enrollments == 0
                              ? context.appColors.border
                              : colors.primary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // One line in a narrow column: shrunk, never wrapped.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${p.weekStart.day}/${p.weekStart.month}',
                          style: context.appText.caption.copyWith(
                            color: context.appColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The states of a server read as page children (for pages whose controls
/// stay on screen while the figures load).
abstract final class InlineAsync {
  static List<Widget> children<T>({
    required AsyncValue<T> value,
    required String what,
    required VoidCallback onRetry,
    required List<Widget> Function(T data) builder,
  }) {
    if (value.hasValue) return builder(value.requireValue);
    if (value.hasError) {
      final e = value.error;
      final offline = e is LoadFailure && e.offline;
      return [
        AppStateView(
          icon: offline ? Icons.cloud_off_outlined : Icons.error_outline,
          title: offline ? 'You\'re offline' : 'We couldn\'t load $what',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: onRetry,
        ),
      ];
    }
    return const [
      Padding(
        padding: EdgeInsets.all(AppSpacing.s32),
        child: Center(child: CircularProgressIndicator()),
      ),
    ];
  }
}
