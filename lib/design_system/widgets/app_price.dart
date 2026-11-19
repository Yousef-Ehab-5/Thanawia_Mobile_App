import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

const String _nbsp = '\u00A0';

/// The amount of a price with its number glued to the currency: the last space
/// becomes non-breaking, so "EGP 200" and "From EGP 200" can never leave the
/// number alone or split it (design system §7.12).
///
/// A line may still break after "From" if the whole amount is wider than the
/// space available (never inside the number).
String priceAmountText(String amount) {
  final i = amount.lastIndexOf(' ');
  if (i < 0) return amount;
  return '${amount.substring(0, i)}$_nbsp${amount.substring(i + 1)}';
}

/// The unit of a price ("/ session") kept together as one unbreakable piece.
String priceUnitText(String unit) => unit.replaceAll(' ', _nbsp);

/// The amount and the unit as two pieces of one line: the unit moves to the
/// next line when it does not fit beside the amount; the amount stays whole
/// whenever it fits on a line by itself.
///
/// If even the glued amount ("From EGP 1,250.50") is wider than the space, its
/// words may break (after "From", or between "EGP" and the number), but the
/// number itself never splits. Pass [adaptive] `false` where intrinsic sizes
/// are needed (a `LayoutBuilder` cannot give them): the amount then always
/// stays glued.
class _PriceText extends StatelessWidget {
  const _PriceText({
    required this.amount,
    required this.unit,
    required this.style,
    this.adaptive = true,
  });

  final String amount;
  final String unit;
  final TextStyle style;
  final bool adaptive;

  @override
  Widget build(BuildContext context) {
    if (!adaptive) return _wrap(priceAmountText(amount));
    return LayoutBuilder(
      builder: (context, constraints) {
        final glued = priceAmountText(amount);
        final fits =
            !constraints.maxWidth.isFinite ||
            _width(context, glued) <= constraints.maxWidth;
        return _wrap(fits ? glued : amount);
      },
    );
  }

  double _width(BuildContext context, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _wrap(String amountText) => Wrap(
    spacing: AppSpacing.s4,
    children: [
      Text(amountText, style: style),
      Text(priceUnitText(unit), style: style),
    ],
  );
}

/// A price handed to a card: the amount and unit stay separate so the unit can
/// move to the next line while the number stays whole, plus the spoken form.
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
///
/// **Narrow space:** the number never splits. The unit ("/ session") wraps to
/// its own line when needed. If the amount cannot fit on one line beside the
/// coin icon, the icon is dropped (it is decorative) so the amount keeps its
/// full line; only if it is still too wide does the line break after "From".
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
    final text = _PriceText(
      amount: amount,
      unit: unit,
      style: style,
      adaptive: showIcon,
    );
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      // Without an icon there is nothing to adapt (and grid cards need
      // intrinsic sizes, which a LayoutBuilder cannot give).
      child: showIcon ? _withIcon(context, style, text) : text,
    );
  }

  static const double _iconSpace = 20 + AppSpacing.s4;

  Widget _withIcon(BuildContext context, TextStyle style, Widget text) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: priceAmountText(amount), style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final amountWidth = painter.width;
        painter.dispose();
        final fits =
            !constraints.maxWidth.isFinite ||
            amountWidth + _iconSpace <= constraints.maxWidth;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (fits) ...[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.toll_outlined, size: 20, color: style.color),
              ),
              const SizedBox(width: AppSpacing.s4),
            ],
            Flexible(child: text),
          ],
        );
      },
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
      // Its own node, so a screen reader stops on the price instead of reading
      // it together with the lines around it.
      container: true,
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
            Expanded(
              child: _PriceText(amount: amount, unit: unit, style: style),
            ),
          ],
        ),
      ),
    );
  }
}
