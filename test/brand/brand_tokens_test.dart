import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/theme/app_theme_colors.dart';
import 'package:thanawia/design_system/tokens/app_colors.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

void main() {
  final json =
      jsonDecode(
            File('brand/design-tokens/thanawia_tokens.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  Color hex(String value) =>
      Color(0xFF000000 | int.parse(value.substring(1), radix: 16));

  test('both themes carry the manual\'s tokens', () {
    for (final t in (json['semantic'] as List).cast<Map<String, dynamic>>()) {
      final name = t['name'] as String;
      expect(ThanawiaColors.light.byName[name], hex(t['light'] as String));
      expect(ThanawiaColors.dark.byName[name], hex(t['dark'] as String));
    }
  });

  test('the compile-time light constants equal the light tokens', () {
    const t = ThanawiaColors.light;
    expect(AppColors.surface, t.bgSurface);
    expect(AppColors.canvas, t.bgCanvas);
    expect(AppColors.surfaceMuted, t.bgSubtle);
    expect(AppColors.navy, t.textPrimary);
    expect(AppColors.textSecondary, t.textSecondary);
    expect(AppColors.textTertiary, t.textTertiary);
    expect(AppColors.textDisabled, t.disabledFg);
    expect(AppColors.border, t.borderSubtle);
    expect(AppColors.borderStrong, t.borderStrong);
    expect(AppColors.primary, t.primaryDefault);
    expect(AppColors.primaryHover, t.primaryHover);
    expect(AppColors.primaryPressed, t.primaryPressed);
    expect(AppColors.primarySoft, t.primarySubtle);
    expect(AppColors.primaryOnDark, ThanawiaColors.dark.textLink);
    expect(AppColors.disabledSurface, t.disabledBg);
    expect(AppColors.success, t.successFg);
    expect(AppColors.successSoft, t.successBg);
    expect(AppColors.warning, t.warningFg);
    expect(AppColors.warningSoft, t.warningBg);
    expect(AppColors.error, t.errorFg);
    expect(AppColors.errorSoft, t.errorBg);
  });

  // Recalculated here from the implemented colors, not read from the manual.
  for (final (mode, theme) in [
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    final c = theme.extension<AppThemeColors>()!;
    final scheme = theme.colorScheme;
    final fill = theme.filledButtonTheme.style!.backgroundColor!;
    final onFill = theme.filledButtonTheme.style!.foregroundColor!;

    test('$mode: text pairs reach 4.5:1', () {
      final pairs = <String, (Color, Color)>{
        for (final (bgName, bg) in [
          ('surface', c.surface),
          ('canvas', c.canvas),
          ('raised', c.raised),
        ]) ...{
          'textPrimary on $bgName': (c.textPrimary, bg),
          'textSecondary on $bgName': (c.textSecondary, bg),
          'textTertiary on $bgName': (c.textTertiary, bg),
          'link on $bgName': (c.link, bg),
          'accent on $bgName': (scheme.primary, bg),
        },
        'onPrimarySoft on primarySoft': (c.onPrimarySoft, c.primarySoft),
        'textPrimary on primarySoft': (c.textPrimary, c.primarySoft),
        'textSecondary on primarySoft': (c.textSecondary, c.primarySoft),
        'accent on primarySoft': (scheme.primary, c.primarySoft),
        'success badge': (c.success, c.successSoft),
        'warning badge': (c.warning, c.warningSoft),
        'error badge': (c.error, c.errorSoft),
        'info badge': (c.info, c.infoSoft),
        'snackbar text': (c.onInverse, c.inverse),
        'snackbar action': (c.primaryOnDark, c.inverse),
        'filled button': (onFill.resolve({})!, fill.resolve({})!),
        'filled button hovered': (
          onFill.resolve({WidgetState.hovered})!,
          fill.resolve({WidgetState.hovered})!,
        ),
        'filled button pressed': (
          onFill.resolve({WidgetState.pressed})!,
          fill.resolve({WidgetState.pressed})!,
        ),
        'on accent fill': (scheme.onPrimary, scheme.primary),
        'on error fill': (scheme.onError, scheme.error),
        'Nile text': (c.nileText, c.surface),
      };
      final low = [
        for (final MapEntry(:key, value: (fg, bg)) in pairs.entries)
          if (contrast(fg, bg) < 4.5)
            '$key ${contrast(fg, bg).toStringAsFixed(2)}',
      ];
      expect(low, isEmpty);
    });

    test('$mode: control borders and focus rings reach 3:1', () {
      expect(contrast(c.borderStrong, c.surface), greaterThanOrEqualTo(3));
      expect(contrast(c.focus, c.surface), greaterThanOrEqualTo(3));
      expect(contrast(c.focus, c.canvas), greaterThanOrEqualTo(3));
      expect(contrast(fill.resolve({})!, c.surface), greaterThanOrEqualTo(3));
    });
  }

  test('the dark theme has no white surface', () {
    final theme = AppTheme.dark();
    for (final color in [
      theme.scaffoldBackgroundColor,
      theme.canvasColor,
      theme.colorScheme.surface,
      theme.cardTheme.color!,
      theme.dialogTheme.backgroundColor!,
      theme.bottomSheetTheme.backgroundColor!,
    ]) {
      expect(color.computeLuminance(), lessThan(0.1));
    }
  });
}
