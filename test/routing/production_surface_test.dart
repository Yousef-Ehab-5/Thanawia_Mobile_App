import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';
import 'package:thanawia/routing/app_router.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/screen_size.dart';

/// What a production build wires (bootstrap `_backendOverrides`): no demo
/// content, no study books. The repositories here are the demo fakes only so
/// the screens have something to read; the test is about what the app
/// *offers*, not where the data comes from.
List<Override> _productionLike() => [
  ...demoOverrides(demoContent: false, prototypeSections: true),
  booksEnabledProvider.overrideWithValue(false),
];

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('Profile offers no books, no prototype tools, no Demo label', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393);
    final container = await startThanawia(tester, overrides: _productionLike());
    container.read(appRouterProvider).go('/profile');
    await tester.pumpAndSettle();

    expect(find.text('Study books'), findsNothing);
    expect(find.text('Prototype tools'), findsNothing);
    expect(find.text('Center staff console'), findsNothing);
    expect(find.text('Demo account'), findsNothing);
    expect(find.textContaining('Demo'), findsNothing);
  });

  testWidgets('the books and staff-console routes do not exist', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393);
    final container = await startThanawia(tester, overrides: _productionLike());
    final router = container.read(appRouterProvider);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).first),
    );

    for (final path in [
      RoutePaths.booksPath,
      '/books/anything',
      RoutePaths.staffPath,
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(
        find.text(l10n.pageNotFoundTitle),
        findsOneWidget,
        reason: '$path must not exist in a production build',
      );
    }
  });

  testWidgets('Home has no books card', (tester) async {
    setPhoneScreen(tester, widthDp: 393);
    await startThanawia(tester, overrides: _productionLike());
    // (The demo fakes behind this test still label their own records "Demo";
    // what is checked here is the books card.)
    expect(find.textContaining('book'), findsNothing);
  });

  testWidgets('the development app still offers them (control)', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393);
    final container = await startThanawia(
      tester,
      overrides: demoOverrides(prototypeSections: true),
    );
    expect(find.textContaining('book'), findsWidgets);
    container.read(appRouterProvider).go('/profile');
    await tester.pumpAndSettle();
    expect(find.text('Study books'), findsOneWidget);
    expect(find.text('Prototype tools'), findsOneWidget);
  });
}
