import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Asset path of the Inter license (SIL Open Font License 1.1), declared in pubspec.yaml.
const String interLicenseAsset = 'assets/fonts/inter/LICENSE.txt';

/// Package name shown for the Inter entry on the open-source licenses page.
const String interLicensePackage = 'Inter';

/// Adds the bundled Inter license to Flutter's license registry, so it appears on the
/// open-source licenses page (`showLicensePage`) next to the packages' licenses.
///
/// The OFL requires the license to accompany the font. Call once at startup.
/// [bundle] can be overridden in tests.
void registerInterFontLicense({AssetBundle? bundle}) {
  LicenseRegistry.addLicense(() async* {
    final text = await (bundle ?? rootBundle).loadString(interLicenseAsset);
    yield LicenseEntryWithLineBreaks(const <String>[interLicensePackage], text);
  });
}
