import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_center_dashboard/features/console/center_view.dart';
import 'package:thanawia_center_dashboard/features/students/student_directory.dart';
import 'package:thanawia_center_dashboard/ui/status_badges.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

final studentQueryProvider = NotifierProvider<StudentQuery, String>(
  StudentQuery.new,
);

class StudentQuery extends Notifier<String> {
  @override
  String build() => '';

  void search(String text) => state = text;
}

/// Students (Phase 4C): everyone who registered at the center or asked for a
/// place in one of its classes, with their registration and bookings. Only
/// this center's records reach this page (RLS on the server).
class StudentsPage extends ConsumerWidget {
  const StudentsPage({required this.view, super.key});

  final CenterView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(studentQueryProvider);
    final all = studentDirectory(view);
    final shown = studentDirectory(view, query: query);
    return PageBody(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: TextFormField(
            initialValue: query,
            decoration: const InputDecoration(
              labelText: 'Search by name or mobile',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: ref.read(studentQueryProvider.notifier).search,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          '${all.length} students',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        if (shown.isEmpty)
          AppStateView(
            icon: Icons.school_outlined,
            title: all.isEmpty ? 'No students yet' : 'No student matches',
            message: all.isEmpty
                ? 'Students appear here when they register at your center or '
                      'ask for a place in a class.'
                : 'Check the spelling or search by mobile number.',
          )
        else
          for (final s in shown) ...[
            _StudentCard(student: s),
            const SizedBox(height: AppSpacing.s12),
          ],
      ],
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.student});

  final StudentRow student;

  @override
  Widget build(BuildContext context) {
    final s = student;
    final f = s.registration?.form;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(s.name, style: context.appText.titleMedium),
              if (s.registration != null)
                RegistrationStatusBadge(s.registration!),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s8,
            children: [
              if (f != null) ...[
                LabeledValue('Guardian', f.guardianName),
                LabeledValue('Guardian mobile', f.guardianPhone),
                if ((f.studentPhone ?? '').isNotEmpty)
                  LabeledValue('Student mobile', f.studentPhone!),
              ],
              LabeledValue(
                'Bookings',
                '${s.count(BookingView.confirmed)} confirmed · '
                    '${s.count(BookingView.awaiting)} waiting',
              ),
            ],
          ),
          if (s.bookings.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            for (final b in s.bookings)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s4),
                child: Wrap(
                  spacing: AppSpacing.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${b.classTitle} · ${b.where}',
                      style: context.appText.bodyMedium,
                    ),
                    BookingStatusBadge(b.view),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
