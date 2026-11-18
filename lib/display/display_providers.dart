import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// The app's strings for ViewModels, which have no `BuildContext`. English only
/// in V1 (PRD §3); when Arabic is added this provider will follow the chosen
/// locale and everything built on it updates.
final appLocalizationsProvider = Provider<AppLocalizations>(
  (ref) => lookupAppLocalizations(const Locale('en')),
);

/// Formatters for display-ready values (prices, times, areas, …).
final displayFormattersProvider = Provider<DisplayFormatters>(
  (ref) => DisplayFormatters(ref.watch(appLocalizationsProvider)),
);
