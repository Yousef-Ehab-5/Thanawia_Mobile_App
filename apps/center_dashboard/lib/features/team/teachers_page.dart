import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_management_repository.dart';
import 'package:thanawia_center_dashboard/data/center_team_repository.dart';
import 'package:thanawia_center_dashboard/features/team/team_notifier.dart';
import 'package:thanawia_center_dashboard/ui/centered_panel.dart';
import 'package:thanawia_center_dashboard/ui/page_body.dart';

/// Teachers (Phase 4C): the teachers assigned to the center. The owner asks
/// for a teacher listed on Thanawia; the assignment becomes active only when
/// the teacher (or Thanawia) accepts it, so a center cannot claim a teacher
/// who does not work there.
class TeachersPage extends ConsumerWidget {
  const TeachersPage({required this.center, super.key});

  final CenterAccess center;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(centerTeamProvider(center.centerId));
    return switch (team) {
      AsyncData(:final value) => _Teachers(center: center, team: value),
      AsyncError(:final error) => CenteredPanel(
        child: AppStateView(
          icon: Icons.cloud_off_outlined,
          title: error is LoadFailure && error.offline
              ? 'You\'re offline'
              : 'We couldn\'t load your teachers',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(centerTeamProvider(center.centerId)),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _Teachers extends ConsumerWidget {
  const _Teachers({required this.center, required this.team});

  final CenterAccess center;
  final CenterTeam team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(centerTeamProvider(center.centerId).notifier);
    final owner = center.role == 'center_owner';
    final current = [
      for (final a in team.assignments)
        if (a.status != 'ended') a,
    ];
    Future<void> act(
      Future<ManageResult> Function(CenterTeamRepository) change,
      String done,
    ) async {
      final r = await notifier.run(change);
      if (context.mounted) {
        showDecisionMessage(
          context,
          ok: r.ok,
          message: r.ok ? done : r.message,
        );
      }
    }

    return PageBody(
      children: [
        if (owner)
          Align(
            alignment: Alignment.centerLeft,
            child: AppPrimaryButton(
              label: 'Ask for a teacher',
              icon: Icons.person_add_alt,
              onPressed: () => unawaited(() async {
                final picked = await showTeacherSearchDialog(context);
                if (picked == null) return;
                await act(
                  (repo) => repo.requestTeacher(center.centerId, picked.id),
                  'Request sent. ${picked.name} is assigned once they accept.',
                );
              }()),
            ),
          )
        else
          Text(
            'Only the center\'s owner asks for or ends teacher assignments.',
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        const SizedBox(height: AppSpacing.s16),
        if (current.isEmpty)
          const AppStateView(
            icon: Icons.co_present_outlined,
            title: 'No teachers assigned',
            message:
                'Ask for the teachers who teach at your center. Classes can '
                'be created for assigned teachers only.',
          )
        else
          AppCard(
            child: Column(
              children: [
                for (final a in current)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(a.name),
                    subtitle: a.subject == null ? null : Text(a.subject!),
                    trailing: Wrap(
                      spacing: AppSpacing.s8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        AppStatusBadge(
                          label: a.status == 'active'
                              ? 'Assigned'
                              : 'Waiting for the teacher',
                          tone: a.status == 'active'
                              ? AppBadgeTone.success
                              : AppBadgeTone.info,
                        ),
                        if (owner)
                          TextButton(
                            onPressed: () => unawaited(() async {
                              final pending = a.status == 'pending';
                              final sure = await _confirm(
                                context,
                                pending
                                    ? 'Withdraw the request for ${a.name}?'
                                    : 'End ${a.name}\'s assignment?',
                                pending
                                    ? 'You can ask again later.'
                                    : 'Their classes must be archived first. '
                                          'Students keep their confirmed '
                                          'bookings.',
                              );
                              if (!sure) return;
                              await act(
                                (repo) => repo.endTeacher(
                                  center.centerId,
                                  a.teacherId,
                                ),
                                pending
                                    ? 'Request withdrawn.'
                                    : 'Assignment ended.',
                              );
                            }()),
                            child: Text(
                              a.status == 'pending' ? 'Withdraw' : 'End',
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

Future<bool> _confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Yes, continue'),
          ),
        ],
      ),
    ) ??
    false;

/// Searches the teachers listed on Thanawia by name.
Future<TeacherCandidate?> showTeacherSearchDialog(BuildContext context) =>
    showDialog<TeacherCandidate>(
      context: context,
      builder: (_) => const _TeacherSearch(),
    );

class _TeacherSearch extends ConsumerStatefulWidget {
  const _TeacherSearch();

  @override
  ConsumerState<_TeacherSearch> createState() => _TeacherSearchState();
}

class _TeacherSearchState extends ConsumerState<_TeacherSearch> {
  final query = TextEditingController();
  List<TeacherCandidate>? results;
  String? error;
  bool searching = false;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (query.text.trim().length < 2) {
      setState(() => error = 'Type at least two letters of the name.');
      return;
    }
    setState(() {
      searching = true;
      error = null;
    });
    final found = await ref
        .read(centerTeamRepositoryProvider)
        .findTeachers(query.text);
    if (!mounted) return;
    setState(() {
      searching = false;
      switch (found) {
        case Ok(:final value):
          results = value;
        case Err():
          error = 'The search did not work. Check your connection.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = results;
    return AlertDialog(
      title: const Text('Ask for a teacher'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Search the teachers listed on Thanawia. The teacher accepts '
              'the assignment before you can give them classes.',
              style: context.appText.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.s12),
            TextField(
              controller: query,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Teacher name',
                suffixIcon: IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.search),
                  onPressed: () => unawaited(_search()),
                ),
              ),
              onSubmitted: (_) => unawaited(_search()),
            ),
            if (searching)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.s16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s8),
                child: Text(
                  error!,
                  style: context.appText.bodyMedium.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            if (list != null && !searching)
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.s12),
                  child: Text('No listed teacher has this name.'),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final t in list)
                        ListTile(
                          title: Text(t.name),
                          subtitle: t.subject == null ? null : Text(t.subject!),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).pop(t),
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
