import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';
import 'package:thanawia/design_system/tokens/app_shadows.dart';
import 'package:thanawia/design_system/tokens/app_typography.dart';
import 'package:thanawia/design_system/widgets/app_bottom_navigation.dart';

import '../helpers/app_fonts.dart';
import '../helpers/screen_size.dart';

const _labels = ['Home', 'Explore', 'Schedule', 'Profile'];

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
    icon: Icons.calendar_today_outlined,
    selectedIcon: Icons.calendar_today_outlined,
    label: 'Schedule',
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
  setUpAll(loadBrandFonts);

  group('adaptive mode (G0-8) with Lexend', () {
    AppBottomNavigationMode modeFor(double widthDp, double textScale) {
      return AppBottomNavigation.resolveMode(
        labels: _labels,
        labelStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w600),
        textScaler: TextScaler.linear(textScale),
        textDirection: TextDirection.ltr,
        slotWidth: widthDp / _labels.length,
      );
    }

    // The Gate 0 preview results, with "Schedule" in place of "Saved".
    const expected = <(double, double, AppBottomNavigationMode)>[
      (393, 1, AppBottomNavigationMode.labelled),
      (393, 1.3, AppBottomNavigationMode.labelled),
      // "Schedule" is longer than the old "Saved" label, so at 200% text it
      // no longer fits on one line and the bar uses its accessible icon-only mode.
      (393, 2, AppBottomNavigationMode.iconOnly),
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

    await tester.tap(find.text('Schedule'));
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
    expect(find.bySemanticsLabel('Schedule, tab, 3 of 4'), findsOneWidget);
    expect(find.byTooltip('Schedule'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Profile, tab, 4 of 4'));
    expect(taps, [3]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('floating style: inset rounded white bar with border and '
      'shadow, soft blue pill behind the selected tab only (G0-11)', (
    tester,
  ) async {
    setPhoneScreen(tester, widthDp: 393);
    await tester.pumpWidget(_bar(selected: 1, onSelected: (_) {}));

    final barRect = tester.getRect(
      find.descendant(
        of: find.byType(AppBottomNavigation),
        matching: find.byType(Material),
      ),
    );
    expect(barRect.left, AppBottomNavigation.sideMargin);
    expect(barRect.right, 393 - AppBottomNavigation.sideMargin);
    expect(barRect.height, greaterThanOrEqualTo(AppBottomNavigation.barHeight));

    final material = tester.widget<Material>(
      find.descendant(
        of: find.byType(AppBottomNavigation),
        matching: find.byType(Material),
      ),
    );
    expect(material.color, AppColors.surface);
    expect((material.shape! as StadiumBorder).side.color, AppColors.border);
    final shadow = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(AppBottomNavigation),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((shadow.decoration as BoxDecoration).boxShadow, AppShadows.subtle);

    // Exactly one pill, behind the selected tab (Explore).
    final pills = tester
        .widgetList<Ink>(find.byType(Ink))
        .where((ink) => ink.decoration != null)
        .toList();
    expect(pills, hasLength(1));
    expect(
      (pills.single.decoration! as BoxDecoration).color,
      AppColors.primarySoft,
    );
    expect(
      tester.getRect(find.byWidget(pills.single)).center.dx,
      closeTo(tester.getCenter(find.text('Explore')).dx, 1),
    );

    // Selected: primary icon and label; others: secondary outlined icons.
    Color iconColor(IconData icon) =>
        tester.widget<Icon>(find.byIcon(icon)).color!;
    expect(iconColor(Icons.search), AppColors.primary);
    expect(iconColor(Icons.home_outlined), AppColors.textSecondary);
    expect(
      tester.widget<Text>(find.text('Explore')).style!.color,
      AppColors.primary,
    );
    expect(
      tester.widget<Text>(find.text('Home')).style!.color,
      AppColors.textSecondary,
    );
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
