// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Thanawia';

  @override
  String get openSourceLicenses => 'Open-source licenses';

  @override
  String get navHome => 'Home';

  @override
  String get navExplore => 'Explore';

  @override
  String get navSaved => 'Saved';

  @override
  String get navProfile => 'Profile';

  @override
  String navTabA11y(String label, int position, int count) {
    return '$label, tab, $position of $count';
  }

  @override
  String get placeholderMessage =>
      'This screen will be built in the next phase.';

  @override
  String get pageNotFoundTitle => 'Page not found';

  @override
  String get pageNotFoundBody =>
      'This page doesn\'t exist or is no longer available.';

  @override
  String get goToHome => 'Go to Home';
}
