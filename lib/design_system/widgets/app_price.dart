import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

/// Joins a price's amount and unit so the line can break **only between
/// them**: "From EGP 1,250" and "/ session" each stay together (design system
/// §7.12).
///
/// Spaces inside each part become non-breaking spaces. Unicode line breaking
/// never breaks before "/", even after a space, so a zero-width space marks
/// the one allowed break point.
String priceLineText(String amount, String unit) {
  const nbsp = '\u00A0';
  const breakHere = '\u200B';
  return '${amount.replaceAll(' ', nbsp)}$breakHere '
      '${unit.replaceAll(' ', nbsp)}';
}

/// A price handed to a card: the amount and unit stay separate so the line
/// breaks only between them, plus the spoken form.
@immutable
final class AppPriceValue {
  const AppPriceValue({
    required this.amount,
    required this.unit,
    required this.semanticLabel,
  });

  /// "EGP 200" or "From EGP 200".
  final String amount;

  /// "/ session" or "/ month".
  final String unit;

  /// e.g. "200 Egyptian pounds per session".
  final String semanticLabel;
}

/// A price in `primary` (design system §7.12), e.g. "EGP 200 / session" or
/// "From EGP 200 / session". The ViewModel provides the formatted [amount] and
/// [unit] and the spoken [semanticLabel] ("from 200 Egyptian pounds per
/// session").
///
/// With [showIcon] (list and row cards) a 20-dp coin icon leads; grid cards
/// show the text only.
class AppPriceTag extends StatelessWidget {
  const AppPriceTag({
    required this.amount,
    required this.unit,
    required this.semanticLabel,
    this.showIcon = true,
    super.key,
  });

  final String amount;
  final String unit;
  final String semanticLabel;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    final style = context.appText.price;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showIcon) ...[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.toll_outlined, size: 20, color: style.color),
            ),
            const SizedBox(width: AppSpacing.s4),
          ],
          Flexible(child: Text(priceLineText(amount, unit), style: style)),
        ],
      ),
    );
  }
}

/// The price banner on the teacher profile (design system §7.12): 48 dp min,
/// `primarySoft`, radius 12, a 24-dp coin icon and the price in `priceLarge`.
class AppPriceBanner extends StatelessWidget {
  const AppPriceBanner({
    required this.amount,
    required this.unit,
    required this.semanticLabel,
    super.key,
  });

  final String amount;
  final String unit;

  /// e.g. "Price: 200 Egyptian pounds per session".
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final style = context.appText.priceLarge;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        padding: const EdgeInsets.all(AppSpacing.s12),
        decoration: BoxDecoration(
          color: context.appColors.primarySoft,
          borderRadius: AppRadii.mediumAll,
        ),
        child: Row(
          children: [
            Icon(Icons.toll_outlined, size: 24, color: style.color),
            const SizedBox(width: AppSpacing.s8),
            Expanded(child: Text(priceLineText(amount, unit), style: style)),
          ],
        ),
      ),
    );
  }
}
