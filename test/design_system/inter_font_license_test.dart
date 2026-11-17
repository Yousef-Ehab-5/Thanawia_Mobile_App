import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/fonts/inter_font_license.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(LicenseRegistry.reset);

  test('registers the bundled Inter OFL license', () async {
    registerInterFontLicense();

    final entries = await LicenseRegistry.licenses.toList();
    final inter = entries.where(
      (entry) => entry.packages.contains(interLicensePackage),
    );

    expect(inter, hasLength(1));
    final text = inter.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
    expect(text, contains('The Inter Project Authors'));
  });
}
