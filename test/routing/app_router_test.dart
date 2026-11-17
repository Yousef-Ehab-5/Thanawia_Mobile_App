import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/app.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/routing/app_router.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

Future<ProviderContainer> _startApp(WidgetTester tester) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const ThanawiaApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

Finder _tab(String label, int position) =>
    find.bySemanticsLabel('$label, tab, $position of 4');

bool _isSelected(WidgetTester tester, Finder tab) =>
    tester.getSemantics(tab).flagsCollection.isSelected == Tristate.isTrue;

/// The page title is the only header in each placeholder page.
Finder _pageTitle(String title) => find.descendant(
  of: find.byType(Scaffold).first,
  matching: find.text(title),
);

void main() {
  setUpAll(loadInterFont);

  testWidgets('starts on Home with Home selected', (tester) async {
    setPhoneScreen(tester, widthDp: 393);
    final container = await _startApp(tester);

    expect(container.read(appRouterProvider).state.matchedLocation, '/home');
    expect(_isSelected(tester, _tab('Home', 1)), isTrue);
    expect(_pageTitle('Home'), findsWidgets);
  });

  testWidgets('switches between all four tabs', (tester) async {
    setPhoneScreen(tester, widthDp: 393);
    final container = await _startApp(tester);
    final router = container.read(appRouterProvider);

    const tabs = [
      ('Explore', 2, '/explore'),
      ('Saved', 3, '/saved'),
      ('Profile', 4, '/profile'),
      ('Home', 1, '/home'),
    ];
    for (final (label, position, path) in tabs) {
      await tester.tap(_tab(label, position));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, path);
      expect(_isSelected(tester, _tab(label, position)), isTrue);
    }
  });

  testWidgets('keeps each tab\'s scroll position when switching tabs', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393);
    await _startApp(tester);

    await tester.tap(_tab('Explore', 2));
    await tester.pumpAndSettle();
    final exploreList = find.byType(Scrollable).hitTestable();
    await tester.drag(exploreList.first, const Offset(0, -300));
    await tester.pumpAndSettle();
    final scrolled = tester
        .state<ScrollableState>(exploreList.first)
        .position
        .pixels;
    expect(scrolled, greaterThan(0));

    await tester.tap(_tab('Saved', 3));
    await tester.pumpAndSettle();
    await tester.tap(_tab('Explore', 2));
    await tester.pumpAndSettle();

    final restored = tester
        .state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
        .position
        .pixels;
    expect(restored, scrolled);
  });

  group('Android back button', () {
    testWidgets('on another tab goes back to Home', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      final container = await _startApp(tester);

      await tester.tap(_tab('Saved', 3));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(container.read(appRouterProvider).state.matchedLocation, '/home');
      expect(_isSelected(tester, _tab('Home', 1)), isTrue);
    });

    testWidgets('on Home leaves the app', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      final systemCalls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          systemCalls.add(call.method);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _startApp(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(systemCalls, contains('SystemNavigator.pop'));
    });
  });

  for (final scale in const [1.0, 2.0]) {
    testWidgets('the last item scrolls fully above the floating navigation '
        '(${(scale * 100).round()}% text)', (tester) async {
      setPhoneScreen(tester, widthDp: 360, heightDp: 640, textScale: scale);
      await _startApp(tester);

      final list = find.byType(Scrollable).hitTestable().first;
      // The bar floats over the content (G0-11): the list runs behind it...
      final barTop = tester.getRect(find.byType(AppBottomNavigation)).top;
      expect(tester.getRect(list).bottom, greaterThan(barTop));

      // ...and its bottom padding lets the last item scroll clear of it.
      await tester.fling(list, const Offset(0, -5000), 5000);
      await tester.pumpAndSettle();
      final lastItem = find
          .descendant(of: list, matching: find.byType(ExcludeSemantics))
          .last;
      expect(tester.getRect(lastItem).bottom, lessThanOrEqualTo(barTop));
    });
  }

  for (final (width, scale) in const [
    (393.0, 1.0),
    (393.0, 2.0),
    (360.0, 1.3),
    (360.0, 2.0),
    (320.0, 1.0),
    (320.0, 2.0),
  ]) {
    testWidgets('renders without overflow at $width dp, '
        '${(scale * 100).round()}% text', (tester) async {
      setPhoneScreen(tester, widthDp: width, heightDp: 640, textScale: scale);
      await _startApp(tester);

      for (final (label, position) in const [
        ('Explore', 2),
        ('Saved', 3),
        ('Profile', 4),
        ('Home', 1),
      ]) {
        await tester.tap(_tab(label, position));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('tabs work with a keyboard (Tab to move, Enter to select)', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393);
    final container = await _startApp(tester);
    // Start on a page with focusable content (Profile's licenses link). The
    // Home/Explore/Saved placeholders have nothing focusable, so keyboard
    // focus has nowhere to start there; real screens (Phase 4) do.
    await tester.tap(_tab('Profile', 4));
    await tester.pumpAndSettle();

    // Move focus forward until the Saved tab has it, then press Enter.
    var reached = false;
    for (var i = 0; i < 20 && !reached; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus?.context;
      reached =
          focused != null &&
          find
              .descendant(
                of: _tab('Saved', 3),
                matching: find.byElementPredicate((e) => e == focused),
              )
              .evaluate()
              .isNotEmpty;
    }
    expect(reached, isTrue, reason: 'the Saved tab is reachable by keyboard');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(container.read(appRouterProvider).state.matchedLocation, '/saved');
  });

  for (final (width, scale) in const [(393.0, 1.0), (320.0, 2.0)]) {
    testWidgets('the app shell meets the accessibility guidelines at '
        '${width.round()} dp, ${(scale * 100).round()}% text', (tester) async {
      setPhoneScreen(tester, widthDp: width, textScale: scale);
      await _startApp(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }

  testWidgets('unknown links show "Page not found" with a way home', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393);
    final container = await _startApp(tester);

    container.read(appRouterProvider).go('/does-not-exist');
    await tester.pumpAndSettle();
    expect(find.text('Page not found'), findsOneWidget);

    await tester.tap(find.text('Go to Home'));
    await tester.pumpAndSettle();
    expect(container.read(appRouterProvider).state.matchedLocation, '/home');
  });

  testWidgets('Profile links to the open-source licenses page', (tester) async {
    setPhoneScreen(tester, widthDp: 393);
    await _startApp(tester);

    await tester.tap(_tab('Profile', 4));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open-source licenses'));
    await tester.pumpAndSettle();

    expect(find.byType(LicensePage), findsOneWidget);
  });
}
