import 'package:flutter/services.dart';

/// Registers the student app's Inter files under the family name the design
/// system uses ("Inter"). They are bundled with the thanawia package (as
/// `packages/thanawia/...`), so the dashboard ships no second copy.
Future<void> loadInter() async {
  const base = 'packages/thanawia/assets/fonts/inter/Inter-';
  final loader = FontLoader('Inter');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    loader.addFont(rootBundle.load('$base$weight.ttf'));
  }
  try {
    await loader.load();
  } on Object {
    // The platform's sans-serif is used instead; nothing else depends on it.
  }
}
