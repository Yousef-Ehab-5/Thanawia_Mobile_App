import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/data/auth/auth_repository.dart';
import 'package:thanawia/data/live/live_sync.dart';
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

  /// Live updates listen only while the app is in the foreground (Phase 7D).
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final live = ref.read(liveSyncProvider.notifier);
        switch (state) {
          case AppLifecycleState.resumed:
            live.setForeground(true);
          case AppLifecycleState.hidden ||
              AppLifecycleState.paused ||
              AppLifecycleState.detached:
            live.setForeground(false);
          // A system dialog or the app switcher: still on screen.
          case AppLifecycleState.inactive:
            break;
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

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
    // Starts live updates for the signed-in student (off without one).
    ref.listen(liveSyncProvider, (_, _) {});
    ref.listen(authLinkEventsProvider, (_, next) {
      final event = next.value;
      if (event != null) _showLinkMessage(event);
    });
    return MaterialApp.router(
      scaffoldMessengerKey: _messenger,
      routerConfig: ref.watch(appRouterProvider),
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      // Light only in V1 (decision G0-5): the dark theme is prepared and
      // tested, but there is no theme setting.
      themeMode: ThemeMode.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      // Around every page, so the bottom navigation stays reachable by
      // keyboard even from pages with nothing focusable.
      // Status-bar icons that read on the theme's pages; Home's Deep header
      // overrides this for itself.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).appBarTheme.systemOverlayStyle!,
        child: AppKeyboardTraversal(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
