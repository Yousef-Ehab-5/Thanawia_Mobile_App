import 'package:flutter/material.dart';

import 'package:thanawia/design_system/widgets/screen_placeholder.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Home tab. **Placeholder in Phase 3**; the approved design (S04) is built in Phase 4.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ScreenPlaceholder(
      title: l10n.navHome,
      message: l10n.placeholderMessage,
    );
  }
}
