import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';

import 'package:thanawia_dashboard_kit/browser_image_picker.dart';
import 'package:thanawia_dashboard_kit/fonts.dart';
import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart'
    show MissingConfigurationApp;
import 'package:thanawia_teacher_dashboard/app.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_account_repository.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_change_feed.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_repository.dart';

/// Composition root (ADR-002): Supabase with the publishable key only (from
/// `--dart-define-from-file=../../env/supabase.json`); the teacher server
/// functions of migration 15 behind the repositories.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (url.isEmpty || key.isEmpty) {
    runApp(MissingConfigurationApp(theme: AppTheme.light()));
    return;
  }
  await (loadInter(), Supabase.initialize(url: url, publishableKey: key)).wait;
  final client = Supabase.instance.client;
  runApp(
    ProviderScope(
      retry: dashboardRetry,
      overrides: [
        clockProvider.overrideWithValue(const SystemClock()),
        teacherAccountRepositoryProvider.overrideWithValue(
          SupabaseTeacherAccountRepository(
            client,
            // A reset link brings the browser back to this dashboard.
            resetRedirect: Uri.base.replace(query: '', fragment: '').toString(),
          ),
        ),
        teacherRepositoryProvider.overrideWithValue(
          SupabaseTeacherRepository(client),
        ),
        imageFilePickerProvider.overrideWithValue(const BrowserImagePicker()),
        teacherChangeFeedProvider.overrideWithValue(
          SupabaseTeacherChangeFeed(client),
        ),
      ],
      child: const TeacherDashboardApp(),
    ),
  );
}
