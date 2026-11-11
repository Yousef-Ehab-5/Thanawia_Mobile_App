import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../home/presentation/widgets/subject_chip_row.dart';
import '../application/teacher_providers.dart';
import 'widgets/teacher_card.dart';

/// Search teachers by name or subject, with a subject filter row.
class TeacherSearchScreen extends ConsumerStatefulWidget {
  const TeacherSearchScreen({super.key});

  @override
  ConsumerState<TeacherSearchScreen> createState() =>
      _TeacherSearchScreenState();
}

class _TeacherSearchScreenState extends ConsumerState<TeacherSearchScreen> {
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: ref.read(teacherSearchControllerProvider).text,
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = ref.watch(teacherSearchControllerProvider);
    final results = ref.watch(teacherSearchResultsProvider);
    final controller = ref.read(teacherSearchControllerProvider.notifier);

    // Keep the text field in sync when another screen changes the query.
    if (_textController.text != query.text) {
      _textController.value = TextEditingValue(
        text: query.text,
        selection: TextSelection.collapsed(offset: query.text.length),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.searchTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _textController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.searchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => controller.setText(''),
                      ),
              ),
              onChanged: controller.setText,
            ),
          ),
          SubjectChipRow(
            selectedId: query.subjectId,
            onSelected: (subject) => controller.setSubject(subject?.id),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: AsyncValueView(
              value: results,
              onRetry: () => ref.invalidate(teacherSearchResultsProvider),
              data: (teachers) {
                if (teachers.isEmpty) {
                  return EmptyState(
                    icon: Icons.person_search_outlined,
                    title: l10n.searchNoResults,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: teachers.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Text(
                        l10n.searchResultCount(teachers.length),
                        style: Theme.of(context).textTheme.labelLarge,
                      );
                    }
                    return TeacherCard(teacher: teachers[index - 1]);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
