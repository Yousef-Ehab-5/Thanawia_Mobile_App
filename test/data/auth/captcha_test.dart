import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/auth/captcha.dart';

void main() {
  test(
    'without a Turnstile site key there is no CAPTCHA and no token',
    () async {
      const captcha = NoCaptcha();
      expect(captcha.enabled, isFalse);
      for (final action in CaptchaAction.values) {
        expect(await captcha.solve(action), isNull);
      }
    },
  );
}
