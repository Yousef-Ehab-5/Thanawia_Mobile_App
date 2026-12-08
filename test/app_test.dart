import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/app.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

import 'helpers/app_harness.dart';

void main() {
  testWidgets('app starts with the theme, router and English localization', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(overrides: demoOverrides(), child: const ThanawiaApp()),
    );
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.light);
    expect(app.theme!.colorScheme.primary, AppColors.primary);
    expect(app.routerConfig, isNotNull);
    expect(app.supportedLocales, contains(const Locale('en')));

    // Strings come from the English ARB file: Home's brand bar and search.
    expect(find.byType(ThanawiaLogo), findsOneWidget);
    expect(find.text('Teacher, subject, or center'), findsOneWidget);
    // Light status-bar icons over Home's Deep header, dark ones elsewhere.
    SystemUiOverlayStyle style() => SystemChrome.latestStyle!;
    expect(style().statusBarIconBrightness, Brightness.light);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(style().statusBarIconBrightness, Brightness.dark);
  });
}
