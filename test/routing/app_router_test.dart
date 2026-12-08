import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';
import 'package:thanawia/features/center_profile/presentation/center_profile_screen.dart';
import 'package:thanawia/features/teacher_profile/presentation/teacher_profile_screen.dart';
import 'package:thanawia/routing/app_router.dart';

import '../helpers/app_fonts.dart';
import '../helpers/app_harness.dart';
import '../helpers/screen_size.dart';

Future<ProviderContainer> _startApp(WidgetTester tester) =>
    startThanawia(tester);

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
  setUpAll(loadBrandFonts);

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
      ('Schedule', 3, '/schedule'),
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

    await tester.tap(_tab('Schedule', 3));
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

      await tester.tap(_tab('Schedule', 3));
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
        ('Schedule', 3),
        ('Profile', 4),
        ('Home', 1),
      ]) {
        await tester.tap(_tab(label, position));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }

  group('keyboard access to the navigation', () {
    const tabs = [
      ('Home', 1, '/home'),
      ('Explore', 2, '/explore'),
      ('Schedule', 3, '/schedule'),
      ('Profile', 4, '/profile'),
    ];

    /// The tab that has keyboard focus, or `null`.
    String? focusedTab(WidgetTester tester) {
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null) return null;
      for (final (label, position, _) in tabs) {
        final inTab = find.descendant(
          of: _tab(label, position),
          matching: find.byElementPredicate((e) => e == focused),
        );
        if (inTab.evaluate().isNotEmpty) return label;
      }
      return null;
    }

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }

    /// Opens Schedule, a page with nothing focusable, with no focus anywhere.
    Future<void> startOnEmptyPage(WidgetTester tester) async {
      await tester.tap(_tab('Schedule', 3));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
    }

    Future<void> shiftTab(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
    }

    /// Presses Tab until a navigation tab has focus; returns the presses used.
    Future<int> tabIntoNavigation(WidgetTester tester) async {
      for (var presses = 1; presses <= 40; presses++) {
        await press(tester, LogicalKeyboardKey.tab);
        if (focusedTab(tester) != null) return presses;
      }
      return -1;
    }

    // Schedule has one button; Home and Explore have their own controls and
    // Profile has two links. The navigation must be reachable from all of them.
    for (final (label, position, path) in tabs) {
      testWidgets('Tab reaches the navigation from $label', (tester) async {
        setPhoneScreen(tester, widthDp: 393);
        final container = await _startApp(tester);
        await tester.tap(_tab(label, position));
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();

        final presses = await tabIntoNavigation(tester);
        expect(presses, greaterThan(0), reason: 'navigation reachable');
        if (label == 'Home' || label == 'Explore') {
          expect(
            presses,
            greaterThan(1),
            reason: "The page's own controls come first, then the tabs",
          );
        } else {
          expect(
            presses,
            switch (label) {
              'Profile' => 8,
              'Schedule' => 3,
              _ => 1,
            },
            reason:
                'page content first (Profile: its six rows and the licenses link; '
                'Schedule: the bell and its Explore teachers button), then the '
                'tabs',
          );
        }
        expect(
          focusedTab(tester),
          'Home',
          reason: 'Tab enters at the first tab',
        );
        expect(container.read(appRouterProvider).state.matchedLocation, path);
      });

      testWidgets('Shift+Tab reaches the navigation from $label', (
        tester,
      ) async {
        setPhoneScreen(tester, widthDp: 393);
        await _startApp(tester);
        await tester.tap(_tab(label, position));
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();

        String? reached;
        for (var i = 0; i < 6 && reached == null; i++) {
          await shiftTab(tester);
          reached = focusedTab(tester);
        }
        expect(reached, 'Profile', reason: 'Shift+Tab enters at the last tab');
      });
    }

    testWidgets('Tab and Shift+Tab move through the tabs in order', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await _startApp(tester);
      await startOnEmptyPage(tester);
      await tabIntoNavigation(tester);
      final forward = <String?>[focusedTab(tester)];
      for (var i = 0; i < 3; i++) {
        await press(tester, LogicalKeyboardKey.tab);
        forward.add(focusedTab(tester));
      }
      expect(forward, ['Home', 'Explore', 'Schedule', 'Profile']);

      final backward = <String?>[];
      for (var i = 0; i < 3; i++) {
        await shiftTab(tester);
        backward.add(focusedTab(tester));
      }
      expect(backward, ['Schedule', 'Explore', 'Home']);
    });

    for (final (keyName, key) in [
      ('Enter', LogicalKeyboardKey.enter),
      ('Space', LogicalKeyboardKey.space),
    ]) {
      testWidgets('$keyName activates the focused tab, from an empty page', (
        tester,
      ) async {
        setPhoneScreen(tester, widthDp: 393);
        final container = await _startApp(tester);
        await startOnEmptyPage(tester);
        await tabIntoNavigation(tester); // Home tab
        await press(tester, LogicalKeyboardKey.tab); // Explore
        await press(tester, LogicalKeyboardKey.tab); // Schedule
        expect(focusedTab(tester), 'Schedule');
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(
          container.read(appRouterProvider).state.matchedLocation,
          '/schedule',
        );
        expect(_isSelected(tester, _tab('Schedule', 3)), isTrue);
      });
    }

    testWidgets('screen readers are told which tab has keyboard focus', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await _startApp(tester);
      await startOnEmptyPage(tester);
      await tabIntoNavigation(tester); // Home
      await press(tester, LogicalKeyboardKey.tab); // Explore
      final explore = tester.getSemantics(_tab('Explore', 2)).flagsCollection;
      expect(explore.isFocused, Tristate.isTrue);
      expect(
        tester.getSemantics(_tab('Home', 1)).flagsCollection.isFocused,
        Tristate.isFalse,
      );
    });

    testWidgets('the focused tab shows the focus ring', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      await _startApp(tester);
      await startOnEmptyPage(tester);
      await tabIntoNavigation(tester);
      await tester.pump();
      final ring = find.descendant(
        of: _tab('Home', 1),
        matching: find.byKey(const ValueKey('app-focus-ring')),
      );
      expect(ring, findsOneWidget);
      // The ring stays inside the floating bar, so nothing clips it.
      final bar = tester.getRect(
        find.descendant(
          of: find.byType(AppBottomNavigation),
          matching: find.byType(Material),
        ),
      );
      final ringRect = tester.getRect(ring);
      expect(bar.contains(ringRect.topLeft), isTrue);
      expect(bar.contains(ringRect.bottomRight), isTrue);
    });

    testWidgets('dialogs and sheets above the tabs keep focus to themselves', (
      tester,
    ) async {
      setPhoneScreen(tester, widthDp: 393);
      await _startApp(tester);
      // A dialog on the root navigator covers the tab bar (as profiles and
      // sheets will in Phase 4).
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(Scaffold).last),
          builder: (context) => AlertDialog(
            content: const Text('Dialog'),
            actions: [
              TextButton(onPressed: () {}, child: const Text('One')),
              TextButton(onPressed: () {}, child: const Text('Two')),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dialog'), findsOneWidget);

      for (var i = 0; i < 8; i++) {
        await press(tester, LogicalKeyboardKey.tab);
        expect(
          focusedTab(tester),
          isNull,
          reason: 'focus never jumps to the hidden tab bar',
        );
      }
    });

    testWidgets('Android back still works after keyboard use', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      final container = await _startApp(tester);
      await startOnEmptyPage(tester);
      await tabIntoNavigation(tester);
      await press(tester, LogicalKeyboardKey.tab); // Explore
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(
        container.read(appRouterProvider).state.matchedLocation,
        '/explore',
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(container.read(appRouterProvider).state.matchedLocation, '/home');
    });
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

  group('teacher and center pages above the tabs', () {
    testWidgets('a teacher link opens above the tab bar with its location, '
        'and back returns to the same tab', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      final container = await _startApp(tester);
      final router = container.read(appRouterProvider);
      await tester.tap(_tab('Explore', 2));
      await tester.pumpAndSettle();

      unawaited(
        router.push(
          RoutePaths.teacher('demo-teacher-omar-nabil', location: 'online'),
        ),
      );
      await tester.pumpAndSettle();

      final screen = tester.widget<TeacherProfileScreen>(
        find.byType(TeacherProfileScreen),
      );
      expect(screen.teacherId, const TeacherId('demo-teacher-omar-nabil'));
      expect(screen.location, const OnlineLocation());
      expect(find.text('Omar Nabil'), findsOneWidget);
      expect(
        find.byType(AppBottomNavigation),
        findsNothing,
        reason: 'profiles open above the tab bar',
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(TeacherProfileScreen), findsNothing);
      expect(find.byType(AppBottomNavigation), findsOneWidget);
      expect(router.state.matchedLocation, '/explore');
      expect(_isSelected(tester, _tab('Explore', 2)), isTrue);
    });

    testWidgets('the on-screen back button also returns', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      final container = await _startApp(tester);
      unawaited(
        container.read(appRouterProvider).push(RoutePaths.center('c1')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CenterProfileScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(CenterProfileScreen), findsNothing);
      expect(_isSelected(tester, _tab('Home', 1)), isTrue);
    });

    testWidgets('a center link carries the branch to select', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      final container = await _startApp(tester);
      container
          .read(appRouterProvider)
          .go(RoutePaths.center('c1', branch: 'demo-branch-horizon-ain-shams'));
      await tester.pumpAndSettle();
      final screen = tester.widget<CenterProfileScreen>(
        find.byType(CenterProfileScreen),
      );
      expect(screen.centerId, const CenterId('c1'));
      expect(screen.branchId, const BranchId('demo-branch-horizon-ain-shams'));
    });

    testWidgets('links without a selection open with none', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      final container = await _startApp(tester);
      container.read(appRouterProvider).go(RoutePaths.teacher('t1'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TeacherProfileScreen>(find.byType(TeacherProfileScreen))
            .location,
        isNull,
      );
    });

    testWidgets('the placeholders show no raw IDs', (tester) async {
      setPhoneScreen(tester, widthDp: 393);
      final container = await _startApp(tester);
      container
          .read(appRouterProvider)
          .go(RoutePaths.teacher('secret-internal-id'));
      await tester.pumpAndSettle();
      expect(find.textContaining('secret-internal-id'), findsNothing);
      expect(find.text('This teacher is no longer listed'), findsOneWidget);
    });
  });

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
    setPhoneScreen(tester, widthDp: 393, heightDp: 1600);
    await _startApp(tester);

    await tester.tap(_tab('Profile', 4));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open-source licenses'));
    await tester.pumpAndSettle();

    expect(find.byType(LicensePage), findsOneWidget);
  });
}
