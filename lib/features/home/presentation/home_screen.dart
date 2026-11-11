import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../centers/application/center_providers.dart';
import '../../centers/presentation/widgets/branch_card.dart';
import '../../teachers/application/teacher_providers.dart';
import '../../teachers/presentation/widgets/teacher_card.dart';
import 'widgets/subject_chip_row.dart';

/// Landing screen: search entry, subject chips, teachers and center branches.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _previewCount = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final teachers = ref.watch(homeTeachersProvider);
    final branches = ref.watch(branchListingsProvider);

    void openSearch({String? subjectId}) {
      final controller = ref.read(teacherSearchControllerProvider.notifier);
      controller.clear();
      controller.setSubject(subjectId);
      context.go(AppRoutes.search);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SearchBar(
              hintText: l10n.homeSearchHint,
              leading: const Icon(Icons.search),
              onTap: openSearch,
              onChanged: (_) => openSearch(),
            ),
          ),
          SectionHeader(title: l10n.homeSubjects),
          SubjectChipRow(
            onSelected: (subject) => openSearch(subjectId: subject?.id),
          ),
          SectionHeader(
            title: l10n.homeTeachers,
            actionLabel: l10n.homeSeeAll,
            onAction: openSearch,
          ),
          AsyncValueView(
            value: teachers,
            onRetry: () => ref.invalidate(homeTeachersProvider),
            data: (list) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (final t in list.take(_previewCount))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TeacherCard(teacher: t),
                    ),
                ],
              ),
            ),
          ),
          SectionHeader(title: l10n.homeCenters),
          AsyncValueView(
            value: branches,
            onRetry: () => ref.invalidate(branchListingsProvider),
            data: (list) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (final b in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: BranchCard(listing: b),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
