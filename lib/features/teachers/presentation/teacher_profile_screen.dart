import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/kpi_logger.dart';
import '../../../core/app_providers.dart';
import '../../../core/models/favorite_ref.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/info_row.dart';
import '../../../core/widgets/labels.dart';
import '../../../core/widgets/last_updated_chip.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../favorites/presentation/widgets/favorite_button.dart';
import '../application/teacher_providers.dart';
import 'widgets/teacher_branch_list.dart';

/// Full teacher listing: facts, teaching locations, prices and schedules.
class TeacherProfileScreen extends ConsumerStatefulWidget {
  const TeacherProfileScreen({required this.teacherId, super.key});

  final String teacherId;

  @override
  ConsumerState<TeacherProfileScreen> createState() =>
      _TeacherProfileScreenState();
}

class _TeacherProfileScreenState extends ConsumerState<TeacherProfileScreen> {
  @override
  void initState() {
    super.initState();
    ref.read(kpiLoggerProvider).log(TeacherProfileViewed(widget.teacherId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(teacherProfileProvider(widget.teacherId));
    final subjects = ref.watch(subjectByIdProvider).value ?? const {};

    return Scaffold(
      appBar: AppBar(
        title: Text(profile.value?.teacher.fullName ?? ''),
        actions: [
          FavoriteButton(target: FavoriteRef.teacher(widget.teacherId)),
        ],
      ),
      body: AsyncValueView(
        value: profile,
        onRetry: () => ref.invalidate(teacherProfileProvider(widget.teacherId)),
        data: (data) {
          if (data == null) {
            return EmptyState(
              icon: Icons.person_off_outlined,
              title: l10n.teacherNotFound,
            );
          }
          final t = data.teacher;
          final subjectText = t.subjectIds
              .map((id) => l10n.subjectLabel(subjects[id], fallbackId: id))
              .join(', ');
          final gradeText = [
            for (final g in t.grades) l10n.gradeLabel(g),
            for (final track in t.tracks) l10n.trackLabel(track),
          ].join(', ');

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.fullName,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subjectText,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    LastUpdatedChip(
                      lastUpdated: t.lastUpdated,
                      verificationStatus: t.verificationStatus,
                    ),
                  ],
                ),
              ),
              SectionHeader(title: l10n.teacherInformation),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    InfoRow(label: l10n.teacherSubject, value: subjectText),
                    InfoRow(label: l10n.teacherGrades, value: gradeText),
                    InfoRow(
                      label: l10n.teacherTeachingMode,
                      value: l10n.teachingModesLabel(t.teachingModes),
                    ),
                    InfoRow(
                      label: l10n.teacherExperience,
                      value: l10n.teacherExperienceValue(t.yearsOfExperience),
                    ),
                    InfoRow(
                      label: l10n.teacherLanguages,
                      value: t.languages.join(' / '),
                    ),
                  ],
                ),
              ),
              SectionHeader(title: l10n.teacherAbout),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(t.bio),
              ),
              SectionHeader(title: l10n.teacherLocations),
              TeacherBranchList(locations: data.locations),
            ],
          );
        },
      ),
    );
  }
}
