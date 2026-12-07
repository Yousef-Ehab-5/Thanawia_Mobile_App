import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia_center_dashboard/data/account_repository.dart';

void main() {
  test('a hidden test record is named as one only in real-catalog mode', () {
    expect(
      unreadableName('center', realCatalog: true),
      'Test center (hidden in real-catalog mode)',
    );
    expect(unreadableName('center', realCatalog: false), 'Center');
  });
}
