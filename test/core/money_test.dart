import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/models/money.dart';

void main() {
  group('Money', () {
    test('stores pounds as piastres', () {
      expect(const Money.egp(250).piastres, 25000);
      expect(const Money.piastres(25050).wholePounds, 250);
      expect(const Money.piastres(25050).remainderPiastres, 50);
    });

    test('formats whole and fractional amounts', () {
      expect(const Money.egp(250).format(), '250 EGP');
      expect(const Money.piastres(25050).format(), '250.50 EGP');
      expect(const Money.piastres(5).format(), '0.05 EGP');
    });

    test('supports arithmetic without floating point', () {
      final total = const Money.egp(199) * 3 + const Money.piastres(1);
      expect(total, const Money.piastres(59701));
      expect(const Money.egp(300) - const Money.egp(50), const Money.egp(250));
      expect(const Money.egp(1) > Money.zero, isTrue);
    });

    test('compares and hashes by value', () {
      final sorted = [
        const Money.egp(300),
        const Money.egp(100),
        const Money.egp(200),
      ]..sort();
      expect(sorted.first, const Money.egp(100));
      const a = Money.egp(5);
      const b = Money.piastres(500);
      expect(a == b, isTrue);
      expect(a.hashCode, b.hashCode);
    });
  });
}
