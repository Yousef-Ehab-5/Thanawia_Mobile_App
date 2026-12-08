import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia_dashboard_kit/reset_redirect.dart';

void main() {
  test('the reset link returns to the plain dashboard address', () {
    String of(String url) => passwordResetRedirect(Uri.parse(url));

    expect(of('http://localhost:8082/'), 'http://localhost:8082/');
    expect(of('http://localhost:8082/?code=a#x'), 'http://localhost:8082/');
    expect(of('https://teacher.example.org/'), 'https://teacher.example.org/');
    expect(
      of('https://example.org/teacher/?x=1'),
      'https://example.org/teacher/',
    );
  });
}
