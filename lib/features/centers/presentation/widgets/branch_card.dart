import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/models/favorite_ref.dart';
import '../../../favorites/presentation/widgets/favorite_button.dart';
import '../../application/center_providers.dart';

/// Compact card for a center branch: center name, branch, district.
class BranchCard extends StatelessWidget {
  const BranchCard({required this.listing, super.key});

  final BranchListing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final branch = listing.branch;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.branch(branch.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              const CircleAvatar(child: Icon(Icons.apartment)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.center.name,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(branch.name, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 2),
                    Text(
                      branch.location.addressLine,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              FavoriteButton(target: FavoriteRef.center(listing.center.id)),
            ],
          ),
        ),
      ),
    );
  }
}
