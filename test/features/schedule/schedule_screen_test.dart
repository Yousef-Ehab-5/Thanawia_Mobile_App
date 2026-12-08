import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/routing/app_router.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/app_harness.dart';
import '../../helpers/screen_size.dart';

// The Schedule tab (R5, prototype): the honest empty state, the demo label, and
// the tab being reachable. The booking flow that fills it is covered by
// test/journeys/prototype_journey_test.dart.

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('shows an honest empty state and the demo label', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1200);
    final container = await startThanawia(tester);
    container.read(appRouterProvider).go('/schedule');
    await tester.pumpAndSettle();
    expect(find.text('Schedule'), findsWidgets);
    expect(find.text('Nothing scheduled yet'), findsOneWidget);
    expect(find.byType(AppStateView), findsOneWidget);
    expect(find.textContaining('Demo:'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
  });

  testWidgets('the Schedule tab is the third tab', (tester) async {
    setPhoneScreen(tester, widthDp: 393, heightDp: 1200);
    await startThanawia(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNavigation),
        matching: find.text('Schedule'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nothing scheduled yet'), findsOneWidget);
  });
}
