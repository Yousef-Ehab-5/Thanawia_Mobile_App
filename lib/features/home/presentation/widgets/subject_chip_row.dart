import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/subject.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../teachers/application/teacher_providers.dart';

/// Horizontally scrolling subject chips. Tapping one calls [onSelected].
class SubjectChipRow extends ConsumerWidget {
  const SubjectChipRow({required this.onSelected, this.selectedId, super.key});

  final void Function(Subject? subject) onSelected;
  final String? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final subjects = ref.watch(subjectsProvider).value ?? const <Subject>[];
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final subject in subjects)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(l10n.subjectLabel(subject)),
                selected: subject.id == selectedId,
                onSelected: (selected) => onSelected(selected ? subject : null),
              ),
            ),
        ],
      ),
    );
  }
}
