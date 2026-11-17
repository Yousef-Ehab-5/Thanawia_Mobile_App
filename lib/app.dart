import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// The root widget: theme, localization and (from Step 5) the router.
class ThanawiaApp extends StatelessWidget {
  const ThanawiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: AppTheme.light(),
      // Light theme only in V1 (decision G0-5).
      themeMode: ThemeMode.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      home: const _FoundationPlaceholder(),
    );
  }
}

/// Temporary start screen for Phase 3 only. It shows that the theme, the Inter font
/// and localization work, and links to the licenses page. Step 5 replaces it with
/// the router and the Home / Explore / Saved / Profile shell. Not a product screen.
class _FoundationPlaceholder extends StatelessWidget {
  const _FoundationPlaceholder();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.appTitle, style: context.appText.brand),
                const SizedBox(height: AppSpacing.s8),
                TextButton(
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: l10n.appTitle,
                  ),
                  child: Text(l10n.openSourceLicenses),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
