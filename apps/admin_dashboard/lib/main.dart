import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/environment_error_app.dart';

import 'package:thanawia_admin_dashboard/app.dart';
import 'package:thanawia_admin_dashboard/data/admin_account_repository.dart';
import 'package:thanawia_admin_dashboard/data/admin_repository.dart';
import 'package:thanawia_admin_dashboard/data/onboarding_repository.dart';
import 'package:thanawia_dashboard_kit/browser_image_picker.dart';
import 'package:thanawia_dashboard_kit/browser_reload.dart';
import 'package:thanawia_dashboard_kit/fonts.dart';
import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_dashboard_kit/reset_redirect.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart'
    show MissingConfigurationApp;
import 'package:thanawia_dashboard_kit/startup.dart';

/// Composition root (ADR-002): Supabase with the publishable key only (from
/// `--dart-define-from-file=../../env/supabase.json`); the admin server
/// functions of migration 17 behind the repositories. No service-role key,
/// management credential or log access exists in this application.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Phase 8: a build that is not safe for its environment (a production build
  // pointed at the development project, a release build with no environment,
  // a development-only switch in production) shows a plain refusal and
  // connects to nothing.
  final verdict = BuildEnvironment.verdict;
  if (verdict is EnvironmentRefused) {
    runApp(EnvironmentErrorApp(problems: verdict.problems));
    return;
  }
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (url.isEmpty || key.isEmpty) {
    runApp(MissingConfigurationApp(theme: AppTheme.light()));
    return;
  }
  registerThanawiaFontLicenses();
  final failure = await startUp(
    () => Supabase.initialize(
      url: url,
      publishableKey: key,
      // Real-catalog mode: the database leaves fictional records out of
      // everything this dashboard reads (migration 38).
      headers: BuildEnvironment.catalogHeaders,
    ),
  );
  if (failure != null) {
    runApp(
      StartupFailureApp(
        theme: AppTheme.light(),
        message: failure,
        onRetry: reloadPage,
      ),
    );
    return;
  }
  final client = Supabase.instance.client;
  runApp(
    ProviderScope(
      retry: dashboardRetry,
      overrides: [
        clockProvider.overrideWithValue(const SystemClock()),
        adminAccountRepositoryProvider.overrideWithValue(
          SupabaseAdminAccountRepository(
            client,
            // A reset link brings the browser back to this dashboard.
            resetRedirect: passwordResetRedirect(Uri.base),
          ),
        ),
        adminRepositoryProvider.overrideWithValue(
          SupabaseAdminRepository(client),
        ),
        onboardingRepositoryProvider.overrideWithValue(
          SupabaseOnboardingRepository(client),
        ),
        imageFilePickerProvider.overrideWithValue(const BrowserImagePicker()),
        serverCallProvider.overrideWithValue(supabaseServerCall(client)),
      ],
      child: const AdminDashboardApp(),
    ),
  );
}
