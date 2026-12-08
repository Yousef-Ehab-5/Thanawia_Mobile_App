import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/display/proto_format.dart';

import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

final class RosterFilter with ValueEquality {
  const RosterFilter({this.text = '', this.offeringId});

  final String text;
  final String? offeringId;

  @override
  List<Object?> get props => [text, offeringId];
}

final rosterFilterProvider =
    NotifierProvider.autoDispose<RosterFilterNotifier, RosterFilter>(
      RosterFilterNotifier.new,
    );

class RosterFilterNotifier extends Notifier<RosterFilter> {
  @override
  RosterFilter build() => const RosterFilter();

  void search(String text) =>
      state = RosterFilter(text: text, offeringId: state.offeringId);
  void offering(String? id) =>
      state = RosterFilter(text: state.text, offeringId: id);
}

/// The students with a CONFIRMED place in the teacher's own groups, for
/// periods that have not ended: name, grade, group and confirmation date only
/// (teacher_roster). Requests, cancellations and expired holds are not here;
/// decisions are the center's.
class StudentsPage extends ConsumerWidget {
  const StudentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(rosterProvider);
    final filter = ref.watch(rosterFilterProvider);
    final notifier = ref.read(rosterFilterProvider.notifier);
    return AsyncBody(
      value: roster,
      what: 'your students',
      onRetry: () => ref.invalidate(rosterProvider),
      builder: (all) {
        final q = filter.text.trim().toLowerCase();
        final shown = [
          for (final r in all)
            if ((q.isEmpty || r.studentName.toLowerCase().contains(q)) &&
                (filter.offeringId == null ||
                    r.offeringId == filter.offeringId))
              r,
        ];
        final classes = <String, String>{
          for (final r in all)
            r.offeringId: r.centerName == null
                ? r.classTitle
                : '${r.classTitle} · ${r.centerName}',
        };
        final groups = <String, List<RosterEntry>>{};
        for (final r in shown) {
          groups.putIfAbsent('${r.offeringId}|${r.periodId}', () => []).add(r);
        }
        return PageBody(
          children: [
            Text(
              'Students with a confirmed place in your groups (current and '
              'upcoming periods). Centers confirm, move or cancel bookings; '
              'contact details stay with the center.',
              style: context.appText.bodyMedium.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Wrap(
              spacing: AppSpacing.s16,
              runSpacing: AppSpacing.s12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: 'Search students by name',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: notifier.search,
                  ),
                ),
                SizedBox(
                  width: 300,
                  child: DropdownButtonFormField<String?>(
                    initialValue: filter.offeringId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Class'),
                    items: [
                      const DropdownMenuItem<String?>(
                        child: Text('All classes'),
                      ),
                      for (final e in classes.entries)
                        DropdownMenuItem<String?>(
                          value: e.key,
                          child: Text(e.value),
                        ),
                    ],
                    onChanged: notifier.offering,
                  ),
                ),
                Text(
                  all.length == 1
                      ? '1 confirmed enrollment'
                      : '${all.length} confirmed enrollments',
                  style: context.appText.labelLarge,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            if (all.isEmpty)
              const EmptyNote(
                icon: Icons.school_outlined,
                title: 'No confirmed students yet',
                message:
                    'A student appears here once a center confirms their '
                    'booking in one of your groups.',
              )
            else if (shown.isEmpty)
              const EmptyNote(
                icon: Icons.search_off,
                title: 'No student matches',
              )
            else
              for (final g in groups.values) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${g.first.classTitle} · ${g.first.periodLabel}',
                        style: context.appText.titleMedium,
                      ),
                      Text(
                        '${g.first.centerName ?? 'Independent class'} · '
                        '${g.length == 1 ? '1 student' : '${g.length} students'}',
                        style: context.appText.caption.copyWith(
                          color: context.appColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      for (final r in g)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.person_outline),
                          title: Text(r.studentName),
                          subtitle: Text(
                            '${r.grade}'
                            '${r.confirmedAt == null ? '' : ' · confirmed ${fmtInstant(r.confirmedAt!)}'}',
                          ),
                          trailing: const AppStatusBadge(
                            label: 'Confirmed',
                            tone: AppBadgeTone.success,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
              ],
          ],
        );
      },
    );
  }
}
