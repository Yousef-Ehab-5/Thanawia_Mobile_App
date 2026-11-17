import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/tokens/app_typography.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

const _labels = ['Home', 'Explore', 'Saved', 'Profile'];

const _items = [
  AppBottomNavigationItem(
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    label: 'Home',
  ),
  AppBottomNavigationItem(
    icon: Icons.search,
    selectedIcon: Icons.search,
    label: 'Explore',
  ),
  AppBottomNavigationItem(
    icon: Icons.bookmark_border,
    selectedIcon: Icons.bookmark,
    label: 'Saved',
  ),
  AppBottomNavigationItem(
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    label: 'Profile',
  ),
];

Widget _bar({required int selected, required ValueChanged<int> onSelected}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: const SizedBox.expand(),
      bottomNavigationBar: AppBottomNavigation(
        items: _items,
        selectedIndex: selected,
        onSelected: onSelected,
        semanticLabelBuilder: (label, position, count) =>
            '$label, tab, $position of $count',
      ),
    ),
  );
}

void main() {
  setUpAll(loadInterFont);

  group('adaptive mode (G0-8) with Inter', () {
    AppBottomNavigationMode modeFor(double widthDp, double textScale) {
      return AppBottomNavigation.resolveMode(
        labels: _labels,
        labelStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w600),
        textScaler: TextScaler.linear(textScale),
        textDirection: TextDirection.ltr,
        slotWidth: widthDp / _labels.length,
      );
    }

    // Same results as the approved Gate 0 preview.
    const expected = <(double, double, AppBottomNavigationMode)>[
      (393, 1, AppBottomNavigationMode.labelled),
      (393, 1.3, AppBottomNavigationMode.labelled),
      (393, 2, AppBottomNavigationMode.labelled),
      (360, 1, AppBottomNavigationMode.labelled),
      (360, 1.3, AppBottomNavigationMode.labelled),
      (360, 2, AppBottomNavigationMode.iconOnly),
      (320, 1, AppBottomNavigationMode.labelled),
      (320, 1.3, AppBottomNavigationMode.labelled),
      (320, 2, AppBottomNavigationMode.iconOnly),
    ];

    for (final (width, scale, mode) in expected) {
      test('$width dp at ${(scale * 100).round()}% text -> ${mode.name}', () {
        expect(modeFor(width, scale), mode);
      });
    }
  });

  testWidgets('shows labels, marks the selected tab and reports taps', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393);
    final taps = <int>[];
    await tester.pumpWidget(_bar(selected: 1, onSelected: taps.add));

    for (final label in _labels) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.tap(find.text('Saved'));
    expect(taps, [2]);

    final explore = tester.getSemantics(
      find.bySemanticsLabel('Explore, tab, 2 of 4'),
    );
    expect(explore.flagsCollection.isSelected, Tristate.isTrue);
    final home = tester.getSemantics(
      find.bySemanticsLabel('Home, tab, 1 of 4'),
    );
    expect(home.flagsCollection.isSelected, Tristate.isFalse);
  });

  testWidgets('switches to icon-only at 320 dp and 200% text, keeping labels '
      'for screen readers and large tap targets', (tester) async {
    setPhoneScreen(tester, widthDp: 320, textScale: 2);
    final taps = <int>[];
    await tester.pumpWidget(_bar(selected: 0, onSelected: taps.add));

    for (final label in _labels) {
      expect(find.text(label), findsNothing, reason: 'labels hidden');
    }
    expect(find.bySemanticsLabel('Saved, tab, 3 of 4'), findsOneWidget);
    expect(find.byTooltip('Saved'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Profile, tab, 4 of 4'));
    expect(taps, [3]);
    expect(tester.takeException(), isNull);
  });

  for (final (width, scale) in const [(393.0, 1.0), (320.0, 2.0)]) {
    testWidgets('meets tap-target and label guidelines at $width dp, '
        '${(scale * 100).round()}% text', (tester) async {
      setPhoneScreen(tester, widthDp: width, textScale: scale);
      await tester.pumpWidget(_bar(selected: 0, onSelected: (_) {}));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
