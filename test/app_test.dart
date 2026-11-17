import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/app.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';

void main() {
  testWidgets('app starts with the theme, router and English localization', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: ThanawiaApp()));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.light);
    expect(app.theme!.colorScheme.primary, AppColors.primary);
    expect(app.routerConfig, isNotNull);
    expect(app.supportedLocales, contains(const Locale('en')));

    // Strings come from the English ARB file.
    expect(find.text('This screen will be built in the next phase.'), findsOne);
  });
}
