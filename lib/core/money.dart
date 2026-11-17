/// An amount of Egyptian pounds, stored as whole **piasters** (1 EGP = 100
/// piasters) so no floating-point rounding can occur (CLAUDE.md).
///
/// Amounts are never negative (PRD FR-2). Formatting for display ("EGP 1,250")
/// belongs to the ViewModels, not here.
final class Money implements Comparable<Money> {
  /// An amount in piasters. Throws [ArgumentError] if [piasters] is negative.
  Money.piasters(this.piasters) {
    if (piasters < 0) {
      throw ArgumentError.value(piasters, 'piasters', 'must not be negative');
    }
  }

  /// A whole number of pounds, e.g. `Money.pounds(200)` for EGP 200.
  factory Money.pounds(int pounds) {
    if (pounds < 0) {
      throw ArgumentError.value(pounds, 'pounds', 'must not be negative');
    }
    return Money.piasters(pounds * 100);
  }

  /// ISO 4217 code of the only currency used in V1.
  static const String currencyCode = 'EGP';

  final int piasters;

  /// Whole pounds, rounded down.
  int get wholePounds => piasters ~/ 100;

  /// True when there are no leftover piasters (e.g. EGP 200, not EGP 200.50).
  bool get isWholePounds => piasters % 100 == 0;

  bool operator <(Money other) => piasters < other.piasters;
  bool operator <=(Money other) => piasters <= other.piasters;
  bool operator >(Money other) => piasters > other.piasters;
  bool operator >=(Money other) => piasters >= other.piasters;

  @override
  int compareTo(Money other) => piasters.compareTo(other.piasters);

  @override
  bool operator ==(Object other) =>
      other is Money && other.piasters == piasters;

  @override
  int get hashCode => piasters.hashCode;

  @override
  String toString() {
    final pounds = '$currencyCode $wholePounds';
    if (isWholePounds) return pounds;
    return '$pounds.${(piasters % 100).toString().padLeft(2, '0')}';
  }
}
