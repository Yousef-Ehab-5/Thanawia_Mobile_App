import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/display_providers.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Profile tab (feature `account`). Phase 5 adds the **Study preferences** row
/// (S03 §6.4); the account screens are built in Phase 8. It keeps the open-source
/// licenses link (Inter OFL), which will move to Profile > About.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final text = context.appText;
    final summary = ref.watch(studySummaryProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.pageMargin,
            AppSpacing.pageMargin,
            AppSpacing.pageMargin,
            AppSpacing.pageMargin + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Semantics(
              header: true,
              child: Text(l10n.navProfile, style: text.display),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
            AppCard(
              onTap: () => context.push(RoutePaths.studyPreferencesPath),
              semanticLabel: [l10n.studyPreferencesTitle, ?summary].join('. '),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(Icons.school_outlined, color: colors.navy),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.studyPreferencesTitle,
                          style: text.titleMedium,
                        ),
                        if (summary != null) ...[
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            summary,
                            style: text.bodyMedium.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(
              l10n.placeholderMessage,
              style: text.bodyMedium.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.s8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: l10n.appTitle,
                ),
                child: Text(l10n.openSourceLicenses),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
