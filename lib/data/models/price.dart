import 'package:thanawia/core/money.dart';
import 'package:thanawia/data/models/verification.dart';

/// What a price covers: "EGP 200 / session", "EGP 900 / month" or
/// "EGP 3,000 / course".
enum PriceUnit { perSession, perMonth, perCourse }

/// The verified price of one offering.
///
/// A price exists in the model **only with its own verification** (T-4): an
/// offering whose price is not independently verified has no [Price], and
/// screens show "Price not available". Nothing is estimated.
final class Price {
  const Price({
    required this.amount,
    required this.unit,
    required this.verification,
  });

  final Money amount;
  final PriceUnit unit;
  final Verification verification;

  @override
  bool operator ==(Object other) =>
      other is Price &&
      other.amount == amount &&
      other.unit == unit &&
      other.verification == verification;

  @override
  int get hashCode => Object.hash(amount, unit, verification);

  @override
  String toString() => 'Price($amount ${unit.name})';
}

/// The price to show for several offerings at once (cards and teacher rows),
/// derived on demand (ADR-001: derive, don't store).
///
/// Per-session prices are preferred; monthly prices are used only when none of
/// the offerings is priced per session (S04 §4.5, S05 §4.6). Cards show
/// "From EGP {lowest}" when [varies].
final class PriceSummary {
  const PriceSummary._({
    required this.unit,
    required this.lowest,
    required this.highest,
  });

  final PriceUnit unit;
  final Money lowest;
  final Money highest;

  /// True when the prices in the chosen unit differ ("From …").
  bool get varies => lowest != highest;

  /// Summarizes [prices]; `null` when there is no verified price at all.
  static PriceSummary? of(Iterable<Price?> prices) {
    final verified = prices.whereType<Price>().toList();
    for (final unit in PriceUnit.values) {
      final amounts = [
        for (final price in verified)
          if (price.unit == unit) price.amount,
      ];
      if (amounts.isNotEmpty) {
        amounts.sort();
        return PriceSummary._(
          unit: unit,
          lowest: amounts.first,
          highest: amounts.last,
        );
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is PriceSummary &&
      other.unit == unit &&
      other.lowest == lowest &&
      other.highest == highest;

  @override
  int get hashCode => Object.hash(unit, lowest, highest);

  @override
  String toString() => 'PriceSummary($lowest–$highest ${unit.name})';
}
