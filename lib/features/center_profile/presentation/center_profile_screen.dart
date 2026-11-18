import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/design_system/widgets/detail_placeholder.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Center profile (S08). **Placeholder in Step 4.1**: the route, its
/// parameters and navigation are ready; the approved design is built in
/// Step 4.5.
class CenterProfileScreen extends StatelessWidget {
  const CenterProfileScreen({required this.centerId, this.branchId, super.key});

  final CenterId centerId;

  /// The branch to open on, if the link names one.
  final BranchId? branchId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DetailPlaceholder(
      title: l10n.centerProfileTitle,
      message: l10n.placeholderMessage,
      backLabel: l10n.back,
      onBack: () => context.pop(),
    );
  }
}
