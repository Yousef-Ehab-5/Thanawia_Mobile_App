import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

/// One entry of [AppTimeline]: display-ready text only.
final class AppTimelineEntry {
  const AppTimelineEntry({
    required this.title,
    required this.when,
    this.detail,
  });

  final String title;
  final String when;

  /// A quoted reason or note under the title.
  final String? detail;
}

/// A card listing what happened to a record, oldest first, each entry with a
/// dot on a line (Phase 7B history). [note] is shown under the title.
class AppTimeline extends StatelessWidget {
  const AppTimeline({
    required this.title,
    required this.entries,
    this.note,
    this.emptyText = 'Nothing recorded yet.',
    super.key,
  });

  final String title;
  final List<AppTimelineEntry> entries;
  final String? note;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: context.appText.titleMedium),
          ),
          if (note != null) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(note!, style: context.appText.caption),
          ],
          const SizedBox(height: AppSpacing.s8),
          if (entries.isEmpty)
            Text(emptyText, style: context.appText.bodyMedium)
          else
            for (final (i, e) in entries.indexed)
              MergeSemantics(
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 20,
                        child: Column(
                          children: [
                            const SizedBox(height: 6),
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: i == entries.length - 1
                                    ? Theme.of(context).colorScheme.primary
                                    : colors.border,
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (i < entries.length - 1)
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color: colors.border,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.s12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.title, style: context.appText.labelLarge),
                              Text(e.when, style: context.appText.caption),
                              if (e.detail != null)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.s4,
                                  ),
                                  child: Text(
                                    '“${e.detail}”',
                                    style: context.appText.bodyMedium,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
