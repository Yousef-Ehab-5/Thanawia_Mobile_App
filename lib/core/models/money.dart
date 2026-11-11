/// An amount of Egyptian pounds stored as integer piastres.
///
/// Never use floating point for prices; 1 EGP == 100 piastres.
class Money implements Comparable<Money> {
  const Money.piastres(this.piastres);

  const Money.egp(int pounds) : piastres = pounds * 100;

  final int piastres;

  static const Money zero = Money.piastres(0);

  int get wholePounds => piastres ~/ 100;

  int get remainderPiastres => piastres % 100;

  Money operator +(Money other) => Money.piastres(piastres + other.piastres);

  Money operator -(Money other) => Money.piastres(piastres - other.piastres);

  Money operator *(int factor) => Money.piastres(piastres * factor);

  bool operator <(Money other) => piastres < other.piastres;

  bool operator >(Money other) => piastres > other.piastres;

  /// Formats as `250 EGP` or `250.50 EGP`.
  String format() {
    if (remainderPiastres == 0) {
      return '$wholePounds EGP';
    }
    final cents = remainderPiastres.toString().padLeft(2, '0');
    return '$wholePounds.$cents EGP';
  }

  @override
  int compareTo(Money other) => piastres.compareTo(other.piastres);

  @override
  bool operator ==(Object other) =>
      other is Money && other.piastres == piastres;

  @override
  int get hashCode => piastres.hashCode;

  @override
  String toString() => 'Money(${format()})';
}
