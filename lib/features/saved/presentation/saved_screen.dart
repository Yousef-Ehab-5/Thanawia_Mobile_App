import 'package:flutter/material.dart';

import 'package:thanawia/design_system/widgets/screen_placeholder.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Saved tab. **Placeholder**; favorites need accounts and are built in Phase 8.
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ScreenPlaceholder(
      title: l10n.navSaved,
      message: l10n.placeholderMessage,
    );
  }
}
