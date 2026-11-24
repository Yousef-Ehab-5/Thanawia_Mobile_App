import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';
import 'package:thanawia/routing/app_keyboard_traversal.dart';
import 'package:thanawia/routing/app_router.dart';

/// The root widget: theme, localization and the router.
class ThanawiaApp extends ConsumerStatefulWidget {
  const ThanawiaApp({super.key});

  @override
  ConsumerState<ThanawiaApp> createState() => _ThanawiaAppState();
}

class _ThanawiaAppState extends ConsumerState<ThanawiaApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  /// Tells the student what an email link did. Shown over whatever screen is
  /// open, because the link can arrive at any moment.
  void _showLinkMessage(AuthLinkEvent event) {
    final text = switch (event) {
      AuthLinkEvent.emailConfirmed => 'Your email is confirmed. Welcome!',
      AuthLinkEvent.linkFailed =>
        'That link could not be used. It may have expired or been used '
            'already, or it was opened on a different phone. Request a new '
            'one, or sign in if your email is already confirmed.',
    };
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authLinkEventsProvider, (_, next) {
      final event = next.value;
      if (event != null) _showLinkMessage(event);
    });
    return MaterialApp.router(
      scaffoldMessengerKey: _messenger,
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
