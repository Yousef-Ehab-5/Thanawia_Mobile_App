import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/booking/staff_repository.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/data/supabase/supabase_booking_repositories.dart';
import 'package:thanawia/data/supabase/supabase_staff_repository.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/environment_error_app.dart';
import 'package:thanawia_center_dashboard/app.dart';
import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/attendance_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/data/center_report_repository.dart';
import 'package:thanawia_center_dashboard/data/center_team_repository.dart';
import 'package:thanawia_center_dashboard/data/console_change_feed.dart';
import 'package:thanawia_center_dashboard/features/attendance/attendance_page.dart';
import 'package:thanawia_center_dashboard/features/attendance/ticket_scanner.dart';
import 'package:thanawia_center_dashboard/ui/browser_qr_scanner.dart';
import 'package:thanawia_dashboard_kit/browser_image_picker.dart';
import 'package:thanawia_dashboard_kit/browser_reload.dart';
import 'package:thanawia_dashboard_kit/fonts.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart'
    show MissingConfigurationApp;
import 'package:thanawia_dashboard_kit/startup.dart';

/// Composition root (ADR-002): Supabase with the publishable key only (from
/// `--dart-define-from-file=../../env/supabase.json`), the center console over
/// the same Supabase repositories as the student app.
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
  final accounts = SupabaseDashboardAccountRepository(client);
  runApp(
    ProviderScope(
      retry: dashboardRetry,
      overrides: [
        clockProvider.overrideWithValue(const SystemClock()),
        dashboardAccountRepositoryProvider.overrideWithValue(accounts),
        centerManagementRepositoryProvider.overrideWithValue(
          SupabaseCenterManagementRepository(client),
        ),
        centerTeamRepositoryProvider.overrideWithValue(
          SupabaseCenterTeamRepository(client),
        ),
        imageFilePickerProvider.overrideWithValue(const BrowserImagePicker()),
        serverCallProvider.overrideWithValue(supabaseServerCall(client)),
        centerReportRepositoryProvider.overrideWithValue(
          SupabaseCenterReportRepository(client),
        ),
        consoleChangeFeedProvider.overrideWithValue(
          SupabaseConsoleChangeFeed(client),
        ),
        attendanceChangeFeedProvider.overrideWithValue(
          SupabaseConsoleChangeFeed(
            client,
            tables: const ['attendance_records', 'payment_records'],
            name: 'center-attendance',
          ),
        ),
        attendanceRepositoryProvider.overrideWithValue(
          SupabaseAttendanceRepository(client),
        ),
        qrScannerProvider.overrideWithValue(BrowserQrScanner()),
        staffRepositoryProvider.overrideWith(
          (ref) => SupabaseStaffRepository(
            rest: client.rest,
            clock: ref.watch(clockProvider),
            accountId: () => client.auth.currentUser?.id,
            groups: SupabaseGroupDirectoryRepository(client.rest),
          ),
        ),
      ],
      child: const CenterDashboardApp(),
    ),
  );
}
