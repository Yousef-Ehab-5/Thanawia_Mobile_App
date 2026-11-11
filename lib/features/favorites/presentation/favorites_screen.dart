import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../centers/application/center_providers.dart';
import '../../centers/presentation/widgets/branch_card.dart';
import '../../teachers/presentation/widgets/teacher_card.dart';
import '../application/favorites_controller.dart';

/// Lists favorited teachers and centers.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final teachers = ref.watch(favoriteTeachersProvider);
    final centers = ref.watch(favoriteCentersProvider);
    final branchListings = ref.watch(branchListingsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.favoritesTitle)),
      body: AsyncValueView(
        value: teachers,
        onRetry: () => ref.invalidate(favoritesControllerProvider),
        data: (teacherList) => AsyncValueView(
          value: centers,
          onRetry: () => ref.invalidate(favoritesControllerProvider),
          data: (centerList) {
            if (teacherList.isEmpty && centerList.isEmpty) {
              return EmptyState(
                icon: Icons.favorite_outline,
                title: l10n.favoritesEmptyTitle,
                body: l10n.favoritesEmptyBody,
              );
            }
            final favoriteCenterIds = {for (final c in centerList) c.id};
            final favoriteBranches = (branchListings.value ?? const [])
                .where((b) => favoriteCenterIds.contains(b.center.id))
                .toList();

            return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (teacherList.isNotEmpty) ...[
                  SectionHeader(title: l10n.favoritesTeachers),
                  for (final t in teacherList)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: TeacherCard(teacher: t),
                    ),
                ],
                if (favoriteBranches.isNotEmpty) ...[
                  SectionHeader(title: l10n.favoritesCenters),
                  for (final b in favoriteBranches)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: BranchCard(listing: b),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
