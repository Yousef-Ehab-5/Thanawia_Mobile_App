import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';

// Every refusal that protects booked terms (migrations 49 and 50) is explained,
// never shown as a code.
void main() {
  test('each protected term has its own sentence', () {
    const reasons = [
      'branch_committed',
      'capacity_below_used',
      'classification_committed',
      'delivery_committed',
      'location_committed',
      'teacher_committed',
      'times_committed',
      'dates_committed',
      'price_committed',
      'terms_committed',
      'cancel_terms_committed',
    ];
    final sentences = {
      for (final r in reasons) manageMessage({'reason': r}),
    };
    expect(sentences, hasLength(reasons.length));
    for (final sentence in sentences) {
      expect(sentence, isNot(contains('_')));
      expect(sentence, isNot(startsWith('This did not work')));
      expect(sentence, isNot(startsWith('The server refused')));
    }
  });
}
