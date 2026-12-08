import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/features/classes/independent_panel.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_format.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

final class ClassFilter with ValueEquality {
  const ClassFilter({
    this.text = '',
    this.centerId,
    this.subject,
    this.grade,
    this.status,
  });

  final String text;
  final String? centerId;
  final String? subject;
  final String? grade;
  final String? status;

  bool matches(TeacherClass c) {
    final q = text.trim().toLowerCase();
    return (q.isEmpty ||
            '${c.title} ${c.centerName ?? ''} ${c.branchName ?? ''}'
                .toLowerCase()
                .contains(q)) &&
        (centerId == null || c.centerId == centerId) &&
        (subject == null || c.subject == subject) &&
        (grade == null || c.grades.contains(grade)) &&
        (status == null || c.status == status);
  }

  @override
  List<Object?> get props => [text, centerId, subject, grade, status];
}

final classFilterProvider = NotifierProvider<ClassFilterNotifier, ClassFilter>(
  ClassFilterNotifier.new,
);

class ClassFilterNotifier extends Notifier<ClassFilter> {
  @override
  ClassFilter build() => const ClassFilter();

  void search(String text) => state = ClassFilter(
    text: text,
    centerId: state.centerId,
    subject: state.subject,
    grade: state.grade,
    status: state.status,
  );

  void set({
    Object? centerId = _keep,
    Object? subject = _keep,
    Object? grade = _keep,
    Object? status = _keep,
  }) => state = ClassFilter(
    text: state.text,
    centerId: centerId == _keep ? state.centerId : centerId as String?,
    subject: subject == _keep ? state.subject : subject as String?,
    grade: grade == _keep ? state.grade : grade as String?,
    status: status == _keep ? state.status : status as String?,
  );

  void clear() => state = const ClassFilter();
}

const _keep = Object();

/// The teacher's groups at every center. Prices, seats, periods and status are
/// the center's: shown here, changed only in the Center Dashboard.
class ClassesPage extends ConsumerWidget {
  const ClassesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classes = ref.watch(classesProvider);
    final filter = ref.watch(classFilterProvider);
    final notifier = ref.read(classFilterProvider.notifier);
    return AsyncBody(
      value: classes,
      what: 'your classes',
      onRetry: () => ref.invalidate(classesProvider),
      builder: (everything) {
        // Independent classes have their own section above.
        final all = [
          for (final c in everything)
            if (!c.independent) c,
        ];
        final centers = <String, String>{
          for (final c in all)
            if (c.centerId != null) c.centerId!: c.centerName ?? '',
        };
        final subjects = {for (final c in all) c.subject}.toList()..sort();
        final grades = {for (final c in all) ...c.grades}.toList()..sort();
        final shown = [
          for (final c in all)
            if (filter.matches(c)) c,
        ];
        return PageBody(
          children: [
            const IndependentClassesPanel(),
            if (everything.isEmpty)
              const EmptyNote(
                icon: Icons.groups_outlined,
                title: 'No classes yet',
                message:
                    'Classes appear here when a center creates them or when '
                    'you create an independent class.',
              ),
            if (all.isNotEmpty) ...[
              Text(
                'For center classes, prices, seats, booking periods and listing '
                'are set by the center. Send a proposal or ask the center.',
                style: context.appText.bodyMedium.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              Wrap(
                spacing: AppSpacing.s12,
                runSpacing: AppSpacing.s12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    child: TextFormField(
                      initialValue: filter.text,
                      decoration: const InputDecoration(
                        labelText: 'Search classes',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: notifier.search,
                    ),
                  ),
                  _Pick(
                    label: 'Center',
                    value: filter.centerId,
                    options: {for (final e in centers.entries) e.key: e.value},
                    onChanged: (v) => notifier.set(centerId: v),
                  ),
                  _Pick(
                    label: 'Subject',
                    value: filter.subject,
                    options: {for (final s in subjects) s: s},
                    onChanged: (v) => notifier.set(subject: v),
                  ),
                  _Pick(
                    label: 'Grade',
                    value: filter.grade,
                    options: {for (final g in grades) g: g},
                    onChanged: (v) => notifier.set(grade: v),
                  ),
                  _Pick(
                    label: 'Status',
                    value: filter.status,
                    options: const {
                      'published': 'Listed',
                      'draft': 'Draft',
                      'unlisted': 'Archived',
                    },
                    onChanged: (v) => notifier.set(status: v),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
              if (shown.isEmpty)
                EmptyNote(
                  icon: Icons.filter_alt_off_outlined,
                  title: 'No class matches these filters',
                  message:
                      'Clear the filters to see all ${all.length} classes.',
                )
              else
                for (final c in shown) ...[
                  _ClassCard(c),
                  const SizedBox(height: AppSpacing.s16),
                ],
            ],
          ],
        );
      },
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final Map<String, String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    child: DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        const DropdownMenuItem<String?>(child: Text('All')),
        for (final e in options.entries)
          DropdownMenuItem<String?>(value: e.key, child: Text(e.value)),
      ],
      onChanged: onChanged,
    ),
  );
}

class _ClassCard extends ConsumerWidget {
  const _ClassCard(this.c);

  final TeacherClass c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = context.appColors.textSecondary;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(c.title, style: context.appText.titleMedium),
              AppStatusBadge(
                label: classStatusLabel(c.status),
                tone: switch (c.status) {
                  'published' => AppBadgeTone.success,
                  'unlisted' => AppBadgeTone.neutral,
                  _ => AppBadgeTone.warning,
                },
              ),
              if (c.status == 'published')
                AppStatusBadge(
                  label: bookingStateLabel(c),
                  tone: switch (bookingStateLabel(c)) {
                    'Taking bookings' => AppBadgeTone.info,
                    'Bookings paused' => AppBadgeTone.warning,
                    _ => AppBadgeTone.neutral,
                  },
                ),
              if (c.isDemo) const AppDemoBadge(label: 'Demo'),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s8,
            children: [
              LabeledValue(
                'Center',
                placeLabel(
                  online: c.online,
                  centerName: c.centerName,
                  branchName: c.branchName,
                  area: c.area,
                ),
              ),
              LabeledValue(
                'Mode',
                c.online
                    ? 'Online'
                    : c.hybrid
                    ? 'In person and online'
                    : 'In person',
              ),
              LabeledValue('Subject', c.subject),
              LabeledValue('Group', c.groupLabel ?? 'Main group'),
              LabeledValue(
                'Grades',
                c.grades.isEmpty ? 'Not set' : c.grades.join(', '),
              ),
              LabeledValue(
                'For',
                c.classification ?? 'Not classified yet by the center',
              ),
              LabeledValue('Weekly times', timesLabel(c.times)),
              LabeledValue('Price', priceLabel(c.pricePiasters, c.priceUnit)),
            ],
          ),
          if (c.centerId != null) ...[
            const SizedBox(height: AppSpacing.s8),
            OutlinedButton.icon(
              icon: const Icon(Icons.edit_note_outlined),
              label: const Text('Propose a change'),
              onPressed: () =>
                  unawaited(proposeClassChange(context, ref, c.id)),
            ),
          ],
          const SizedBox(height: AppSpacing.s12),
          if (c.periods.isEmpty)
            Text(
              'No booking period yet.',
              style: context.appText.bodyMedium.copyWith(color: muted),
            )
          else
            for (final p in c.periods)
              Semantics(
                container: true,
                label:
                    '${p.label}, ${dateRange(p.startsOn, p.endsOn)}: '
                    '${seatsLine(p)}',
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p.label} · ${dateRange(p.startsOn, p.endsOn)} · '
                        '${p.lectures == 1 ? '1 lecture' : '${p.lectures} lectures'}'
                        '${p.bookingsOpen ? '' : ' · not taking bookings'}',
                        style: context.appText.bodyMedium,
                      ),
                      Text(
                        seatsLine(p),
                        style: context.appText.caption.copyWith(color: muted),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      FillBar(
                        quota: p.quota,
                        confirmed: p.confirmed,
                        held: p.held,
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
