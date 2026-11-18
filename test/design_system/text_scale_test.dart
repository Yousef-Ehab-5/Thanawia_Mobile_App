import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';

// Android stores the 130% font scale as a 32-bit float, so the app receives
// 1.2999999523162842; that must still count as large text.

void main() {
  test('130% as Android reports it counts as large text', () {
    const androidOnePointThree = 1.2999999523162842;
    expect(androidOnePointThree < 1.3, isTrue, reason: 'the pitfall itself');
    expect(AppTextScale.isLargeScale(androidOnePointThree), isTrue);
  });

  test('130%, 150% and 200% are large; 100% and 115% are not', () {
    expect(AppTextScale.isLargeScale(1.3), isTrue);
    expect(AppTextScale.isLargeScale(1.5), isTrue);
    expect(AppTextScale.isLargeScale(2), isTrue);
    expect(AppTextScale.isLargeScale(1), isFalse);
    expect(AppTextScale.isLargeScale(1.15), isFalse);
  });
}
