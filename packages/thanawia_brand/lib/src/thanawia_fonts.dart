import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The identity's typefaces. The names carry the package prefix, so they work
/// in every app that depends on this package.
abstract final class ThanawiaFonts {
  /// Lexend: Latin text.
  static const String latin = 'packages/thanawia_brand/Lexend';

  /// Readex Pro: Arabic text (Lexend has no Arabic letters).
  static const String arabic = 'packages/thanawia_brand/ReadexPro';

  /// Put on every text style next to [latin].
  static const List<String> fallback = [arabic];

  static const Map<String, String> licenseAssets = {
    'Lexend': 'packages/thanawia_brand/assets/fonts/lexend/OFL.txt',
    'Readex Pro': 'packages/thanawia_brand/assets/fonts/readex_pro/OFL.txt',
  };
}

/// Adds the fonts' licenses to the open-source licenses page; the OFL requires
/// the license to accompany the font. Call once at start.
void registerThanawiaFontLicenses({AssetBundle? bundle}) {
  LicenseRegistry.addLicense(() async* {
    for (final MapEntry(:key, :value) in ThanawiaFonts.licenseAssets.entries) {
      yield LicenseEntryWithLineBreaks(<String>[
        key,
      ], await (bundle ?? rootBundle).loadString(value));
    }
  });
}
