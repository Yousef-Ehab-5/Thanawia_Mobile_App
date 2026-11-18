import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/design_system/widgets/detail_placeholder.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

/// Teacher profile (S07). **Placeholder in Step 4.1**: the route, its
/// parameters and navigation are ready; the approved design is built in
/// Step 4.4.
class TeacherProfileScreen extends StatelessWidget {
  const TeacherProfileScreen({
    required this.teacherId,
    this.location,
    super.key,
  });

  final TeacherId teacherId;

  /// The location to open on (a branch or Online), if the link names one.
  final TeachingLocation? location;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DetailPlaceholder(
      title: l10n.teacherProfileTitle,
      message: l10n.placeholderMessage,
      backLabel: l10n.back,
      onBack: () => context.pop(),
    );
  }
}
