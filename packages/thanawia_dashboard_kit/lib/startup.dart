import 'dart:async';

import 'package:flutter/material.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

/// Connects the dashboard to its server, with a limit. Returns what went
/// wrong in plain words, or null when it is ready. A failure is shown to the
/// user: it never leaves the loading screen up for ever.
Future<String?> startUp(
  Future<void> Function() connect, {
  Duration limit = const Duration(seconds: 20),
}) async {
  try {
    await connect().timeout(limit);
    return null;
  } on TimeoutException {
    return 'The server did not answer in time. Check your connection and try '
        'again.';
  } on Object {
    return 'Check your connection and try again. If this continues, check '
        'the address and settings this dashboard was started with.';
  }
}

/// Shown instead of the dashboard when it could not start.
class StartupFailureApp extends StatelessWidget {
  const StartupFailureApp({
    required this.theme,
    required this.message,
    required this.onRetry,
    super.key,
  });

  final ThemeData theme;
  final String message;

  /// In the browser: load the page again.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: AppStateView(
            icon: Icons.cloud_off_outlined,
            title: 'The dashboard couldn\'t start',
            message: message,
            actionLabel: 'Try again',
            onAction: onRetry,
          ),
        ),
      ),
    ),
  );
}
