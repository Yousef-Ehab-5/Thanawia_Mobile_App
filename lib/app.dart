import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';
import 'package:thanawia/routing/app_keyboard_traversal.dart';
import 'package:thanawia/routing/app_router.dart';

/// The root widget: theme, localization and the router.
class ThanawiaApp extends ConsumerWidget {
  const ThanawiaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      routerConfig: ref.watch(appRouterProvider),
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: AppTheme.light(),
      // Light theme only in V1 (decision G0-5).
      themeMode: ThemeMode.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      // Around every page, so the bottom navigation stays reachable by
      // keyboard even from pages with nothing focusable.
      builder: (context, child) =>
          AppKeyboardTraversal(child: child ?? const SizedBox.shrink()),
    );
  }
}
