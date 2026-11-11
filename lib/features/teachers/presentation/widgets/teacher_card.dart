import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../core/models/favorite_ref.dart';
import '../../../../core/models/teacher.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../favorites/presentation/widgets/favorite_button.dart';
import '../../application/teacher_providers.dart';

/// Compact teacher listing card: name, subjects, teaching mode, experience.
class TeacherCard extends ConsumerWidget {
  const TeacherCard({required this.teacher, super.key});

  final Teacher teacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final subjects = ref.watch(subjectByIdProvider).value ?? const {};
    final subjectText = teacher.subjectIds
        .map((id) => l10n.subjectLabel(subjects[id], fallbackId: id))
        .join(', ');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.teacher(teacher.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              CircleAvatar(child: Text(_initials(teacher.fullName))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(teacher.fullName, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(subjectText, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${l10n.teachingModesLabel(teacher.teachingModes)} · '
                      '${l10n.teacherExperienceValue(teacher.yearsOfExperience)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FavoriteButton(target: FavoriteRef.teacher(teacher.id)),
            ],
          ),
        ),
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final letters = parts.take(2).map((p) => p.isEmpty ? '' : p[0]);
    return letters.join().toUpperCase();
  }
}
