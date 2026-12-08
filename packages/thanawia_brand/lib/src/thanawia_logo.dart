import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The supplied lockups. Nothing else may stand for the brand.
enum ThanawiaLogoLayout {
  /// The Tha symbol alone.
  symbol(minWidth: 16),

  /// Symbol beside the wordmark.
  horizontal(minWidth: 96),

  /// Symbol above the wordmark.
  vertical(minWidth: 64),

  /// The wordmark alone.
  wordmark(minWidth: 72);

  const ThanawiaLogoLayout({required this.minWidth});

  /// The manual's smallest allowed width, in logical pixels.
  final double minWidth;
}

/// Which colorway to draw. [light] goes on white or Paper, [dark] on Deep,
/// [white] on Royal or photography.
enum ThanawiaLogoTone { light, dark, black, white }

/// The language of the wordmark.
enum ThanawiaLogoLanguage { english, arabic }

/// A supplied Thanawia logo file, drawn from the SVG without changes.
///
/// The symbol is never mirrored, also in right-to-left layouts: it is a letter.
class ThanawiaLogo extends StatelessWidget {
  const ThanawiaLogo({
    required this.width,
    this.layout = ThanawiaLogoLayout.horizontal,
    this.language = ThanawiaLogoLanguage.english,
    this.tone,
    this.semanticLabel,
    this.decorative = false,
    super.key,
  });

  /// The symbol alone.
  const ThanawiaLogo.symbol({
    required this.width,
    this.tone,
    this.semanticLabel,
    this.decorative = false,
    super.key,
  }) : layout = ThanawiaLogoLayout.symbol,
       language = ThanawiaLogoLanguage.english;

  final double width;
  final ThanawiaLogoLayout layout;
  final ThanawiaLogoLanguage language;

  /// `null` follows the theme: [ThanawiaLogoTone.light] or
  /// [ThanawiaLogoTone.dark].
  final ThanawiaLogoTone? tone;

  /// `null`: "Thanawia", or "ثانوية" for the Arabic lockups.
  final String? semanticLabel;

  /// True where the name is already read out next to the logo.
  final bool decorative;

  /// At this width and below the symbol uses its small-size drawing.
  static const double smallSymbolMaxWidth = 24;

  bool get _small =>
      layout == ThanawiaLogoLayout.symbol && width <= smallSymbolMaxWidth;

  /// Width divided by height of the supplied file.
  double get aspectRatio {
    final english = language == ThanawiaLogoLanguage.english;
    return switch (layout) {
      ThanawiaLogoLayout.symbol => _small ? 86 / 66.94 : 81 / 56.62,
      ThanawiaLogoLayout.horizontal =>
        english ? 593.373 / 100.886 : arabicHorizontalRatio,
      ThanawiaLogoLayout.vertical =>
        english ? 375.649 / 197.396 : arabicVerticalRatio,
      ThanawiaLogoLayout.wordmark => english ? 4610 / 778 : arabicWordmarkRatio,
    };
  }

  static const double arabicHorizontalRatio = 440.289 / 124.8;
  static const double arabicVerticalRatio = 234.812 / 231.456;
  static const double arabicWordmarkRatio = 2552.3 / 1059.3;

  /// The asset key (without the package prefix) of the file drawn in [theme].
  String assetFor(ThanawiaLogoTone theme) {
    final mode = (tone ?? theme).name;
    final lang = language == ThanawiaLogoLanguage.english ? 'en' : 'ar';
    return switch (layout) {
      ThanawiaLogoLayout.symbol =>
        'assets/svg/symbol/thanawia_symbol_${_small ? 'small_' : ''}$mode.svg',
      ThanawiaLogoLayout.wordmark =>
        'assets/svg/wordmark/thanawia_wordmark_${lang}_$mode.svg',
      _ => 'assets/svg/logo/thanawia_logo_${layout.name}_${lang}_$mode.svg',
    };
  }

  @override
  Widget build(BuildContext context) {
    assert(
      width >= layout.minWidth,
      'The ${layout.name} logo may not be narrower than ${layout.minWidth}.',
    );
    final theme = Theme.of(context).brightness == Brightness.dark
        ? ThanawiaLogoTone.dark
        : ThanawiaLogoTone.light;
    final height = width / aspectRatio;
    final picture = SvgPicture.asset(
      assetFor(theme),
      package: 'thanawia_brand',
      width: width,
      height: height,
      excludeFromSemantics: true,
    );
    final box = SizedBox(width: width, height: height, child: picture);
    if (decorative) return ExcludeSemantics(child: box);
    return Semantics(
      container: true,
      image: true,
      label:
          semanticLabel ??
          (language == ThanawiaLogoLanguage.english ? 'Thanawia' : 'ثانوية'),
      child: box,
    );
  }
}
