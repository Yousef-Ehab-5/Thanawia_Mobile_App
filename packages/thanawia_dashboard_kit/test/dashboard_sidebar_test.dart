import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia_brand/thanawia_brand.dart';
import 'package:thanawia_dashboard_kit/dashboard_sidebar.dart';
import 'package:thanawia_dashboard_kit/sign_in_screen.dart';

const _destinations = [
  SidebarDestination(
    label: 'Overview',
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard,
  ),
  SidebarDestination(
    label: 'Bookings',
    icon: Icons.event_seat_outlined,
    selectedIcon: Icons.event_seat,
    badge: 3,
  ),
];

Future<void> _pump(
  WidgetTester tester, {
  required bool collapsed,
  required ValueChanged<int> onSelected,
  ThemeData? theme,
}) => tester.pumpWidget(
  MaterialApp(
    theme: theme ?? AppTheme.light(),
    home: Scaffold(
      body: Row(
        children: [
          DashboardSidebar(
            roleName: 'Center Dashboard',
            destinations: _destinations,
            selectedIndex: 0,
            onSelected: onSelected,
            collapsed: collapsed,
          ),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('expanded: Deep, the logo, the role and every section', (
    tester,
  ) async {
    final chosen = <int>[];
    await _pump(tester, collapsed: false, onSelected: chosen.add);
    expect(find.text('Center Dashboard'), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    final logo = tester.widget<ThanawiaLogo>(find.byType(ThanawiaLogo));
    expect(logo.layout, ThanawiaLogoLayout.horizontal);
    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(DashboardSidebar),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.color, ThanawiaPalette.deep);
    await tester.tap(find.text('Bookings'));
    expect(chosen, [1]);
  });

  testWidgets('collapsed: the symbol, and names as tooltips', (tester) async {
    final chosen = <int>[];
    await _pump(tester, collapsed: true, onSelected: chosen.add);
    expect(find.text('Overview'), findsNothing);
    expect(find.byTooltip('Bookings'), findsOneWidget);
    expect(
      tester.widget<ThanawiaLogo>(find.byType(ThanawiaLogo)).layout,
      ThanawiaLogoLayout.symbol,
    );
    await tester.tap(find.byTooltip('Bookings'));
    expect(chosen, [1]);
  });

  testWidgets('a section is chosen by keyboard, with a focus ring', (
    tester,
  ) async {
    final chosen = <int>[];
    await _pump(tester, collapsed: false, onSelected: chosen.add);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(find.byKey(const ValueKey('app-focus-ring')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(chosen, [0]);
  });

  for (final (name, width, split) in [
    ('wide', 1366.0, true),
    ('narrow', 500.0, false),
  ]) {
    testWidgets('sign-in, $name: light and dark theme', (tester) async {
      tester.view.physicalSize = Size(width, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: DashboardSignInScreen(
              title: 'Teacher Dashboard',
              intro: 'Sign in with your teacher account.',
              onSignIn: (_, _) async => SignInOutcome.failed,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.text('Sign in to the Teacher Dashboard'),
          split ? findsOneWidget : findsNothing,
        );
        expect(find.text('Teacher Dashboard'), findsOneWidget);
      }
    });
  }
}
