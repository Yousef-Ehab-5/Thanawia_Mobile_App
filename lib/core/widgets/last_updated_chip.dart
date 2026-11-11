import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../models/verification_status.dart';
import 'labels.dart';

/// Shows when a listing was last updated and, only when an admin has verified
/// it, a "Verified listing" badge. Demo data never shows the badge.
class LastUpdatedChip extends StatelessWidget {
  const LastUpdatedChip({
    required this.lastUpdated,
    this.verificationStatus = VerificationStatus.unverified,
    super.key,
  });

  final DateTime lastUpdated;
  final VerificationStatus verificationStatus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.update,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              l10n.lastUpdatedLabel(lastUpdated),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        if (verificationStatus == VerificationStatus.verified)
          Chip(
            avatar: const Icon(Icons.verified, size: 16),
            label: Text(l10n.verifiedListing),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}
