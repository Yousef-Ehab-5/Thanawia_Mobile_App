import 'package:flutter/widgets.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// English strings without a `BuildContext`, as ViewModels get them.
AppLocalizations get testL10n => lookupAppLocalizations(const Locale('en'));

/// Formatters over the English strings.
DisplayFormatters get testFormatters => DisplayFormatters(testL10n);
