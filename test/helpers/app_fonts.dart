import 'package:flutter/services.dart';

/// Loads the bundled Inter font into the test engine.
///
/// Widget tests normally render text with a placeholder test font whose glyph widths
/// differ from Inter. Layout that depends on real text width (such as the bottom
/// navigation's labelled / icon-only switch) must be tested with Inter loaded.
Future<void> loadInterFont() async {
  const weights = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'];
  final loader = FontLoader('Inter');
  for (final weight in weights) {
    loader.addFont(rootBundle.load('assets/fonts/inter/Inter-$weight.ttf'));
  }
  await loader.load();
}
