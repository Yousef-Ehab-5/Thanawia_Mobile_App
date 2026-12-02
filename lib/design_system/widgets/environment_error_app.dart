import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';

/// What every Thanawia application shows instead of starting when its build
/// configuration is not safe (`verifyBuildConfiguration` refused it): a
/// production build that points at the development project, a release build
/// with no environment, and so on. Nothing connects to anything. The
/// [problems] are for the person who built the app; a student only sees the
/// first lines and the instruction to update the app.
class EnvironmentErrorApp extends StatelessWidget {
  const EnvironmentErrorApp({required this.problems, super.key});

  final List<String> problems;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Thanawia',
      theme: AppTheme.light(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(24),
                shrinkWrap: true,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 48,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    child: Text(
                      'This app cannot start',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'This build is not configured correctly, so it was stopped '
                    'to keep real data safe. Please update the app or contact '
                    'support.',
                  ),
                  const SizedBox(height: 16),
                  for (final p in problems)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('•  $p'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
