import 'package:flutter/services.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

/// Loads the brand fonts into the test engine.
///
/// Widget tests normally render text with a placeholder test font whose glyph
/// widths differ from Lexend. Layout that depends on real text width (such as
/// the bottom navigation's labelled / icon-only switch) must be tested with the
/// real fonts loaded.
Future<void> loadBrandFonts() async {
  const base = 'packages/thanawia_brand/assets/fonts';
  const families = {
    ThanawiaFonts.latin: '$base/lexend/Lexend',
    ThanawiaFonts.arabic: '$base/readex_pro/ReadexPro',
  };
  for (final MapEntry(key: family, value: path) in families.entries) {
    final loader = FontLoader(family);
    for (final weight in const ['Regular', 'Medium', 'SemiBold']) {
      loader.addFont(rootBundle.load('$path-$weight.ttf'));
    }
    await loader.load();
  }
}
