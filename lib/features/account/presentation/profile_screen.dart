import 'package:flutter/material.dart';

import 'package:thanawia/design_system/widgets/screen_placeholder.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Profile tab (feature `account`). **Placeholder**; the account screens are built
/// in Phase 8. It keeps the open-source licenses link (Inter OFL), which will move
/// to Profile > About.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ScreenPlaceholder(
      title: l10n.navProfile,
      message: l10n.placeholderMessage,
      footer: TextButton(
        onPressed: () =>
            showLicensePage(context: context, applicationName: l10n.appTitle),
        child: Text(l10n.openSourceLicenses),
      ),
    );
  }
}
