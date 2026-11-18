import 'package:thanawia/core/money.dart';

/// Groups digits in thousands with commas, e.g. 1250 → "1,250" (design system
/// §10: Western digits, comma separator).
String groupThousands(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// The number part of a price: "1,250", or "1,250.50" when there are
/// piasters ("no decimals unless non-zero", design system §10).
String formatPoundsAmount(Money amount) {
  final pounds = groupThousands(amount.wholePounds);
  if (amount.isWholePounds) return pounds;
  final piasters = (amount.piasters % 100).toString().padLeft(2, '0');
  return '$pounds.$piasters';
}
