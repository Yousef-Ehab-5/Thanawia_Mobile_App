import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia_dashboard_kit/field_dialog.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';

const _modes = ['in_person', 'online', 'hybrid'];

/// Optional professional facts and the teacher's own public links. Nothing is
/// filled in for them.
class ProfileExtrasPanel extends ConsumerWidget {
  const ProfileExtrasPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teacherId = ref.watch(selectedTeacherProvider)?.teacherId;
    if (teacherId == null) return const SizedBox.shrink();
    return AppCard(
      child: ServerPanel(
        query: ServerQuery('teacher_profile_extras', {
          'p_teacher_id': teacherId,
        }),
        message: independenceMessage,
        builder: (context, data) {
          final extras = (data['extras']! as Map).cast<String, Object?>();
          final links = {
            for (final l in rowsOf(extras['links'])) l['kind']! as String: l,
          };
          final modes = {
            ...?(extras['delivery_modes'] as List<Object?>?)?.cast<String>(),
          };
          final text = context.appText.bodyMedium;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Experience and qualifications',
                style: context.appText.titleMedium,
              ),
              Text(
                'Optional. Students see only what you fill in.',
                style: context.appText.caption,
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Experience: ${textOf(extras['experience']) ?? 'not stated'}',
                style: text,
              ),
              Text(
                'Qualifications: '
                '${textOf(extras['qualifications']) ?? 'not stated'}',
                style: text,
              ),
              Text(
                'Delivery: ${modes.isEmpty ? 'not stated' : modes.map(deliveryModeLabel).join(', ')}',
                style: text,
              ),
              TextButton.icon(
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
                onPressed: () => unawaited(
                  _editDetails(context, ref, teacherId, extras, modes),
                ),
              ),
              const Divider(),
              Text('Your public links', style: context.appText.titleMedium),
              Text(
                'Thanawia reviews a new or changed link before students see '
                'it. Never enter a password: Thanawia does not need one.',
                style: context.appText.caption,
              ),
              for (final kind in teacherLinkKinds)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${teacherLinkKind(kind)}'
                    '${links[kind]?['label'] == null ? '' : ' · ${links[kind]!['label']}'}',
                  ),
                  subtitle: Text(_linkLine(links[kind])),
                  trailing: TextButton(
                    onPressed: () => unawaited(
                      _editLink(context, ref, teacherId, kind, links[kind]),
                    ),
                    child: Text(links[kind] == null ? 'Add' : 'Change'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String _linkLine(Map<String, Object?>? link) {
    if (link == null) return 'Not added';
    final state = switch (link['status']) {
      'approved' => 'Public',
      'hidden' => 'Hidden by Thanawia',
      _ => 'Waiting for review',
    };
    final note = link['review_note'] == null ? '' : ': ${link['review_note']}';
    final platform = learningPlatforms[link['platform']];
    final on = platform == null ? '' : ' · $platform';
    return '${link['url']}\n$state$on$note';
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    String function,
    Map<String, Object?> params,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final refusal = await runServer(ref, function, params);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          refusal == null ? 'Saved.' : independenceMessage(refusal.reason),
        ),
      ),
    );
  }

  Future<void> _editDetails(
    BuildContext context,
    WidgetRef ref,
    String teacherId,
    Map<String, Object?> extras,
    Set<String> modes,
  ) async {
    final v = await askForm(
      context,
      title: 'Experience and qualifications',
      message: 'State only what is true. Leave empty to show nothing.',
      fields: [
        FormFieldSpec(
          'experience',
          'Teaching experience',
          initial: textOf(extras['experience']),
          lines: 3,
        ),
        FormFieldSpec(
          'qualifications',
          'Academic qualifications',
          initial: textOf(extras['qualifications']),
          lines: 3,
        ),
        for (final mode in _modes)
          FormFieldSpec(
            mode,
            deliveryModeLabel(mode),
            initial: modes.contains(mode) ? 'yes' : 'no',
            choices: const {'yes': 'I teach this way', 'no': 'Not stated'},
          ),
      ],
    );
    if (v == null || !context.mounted) return;
    await _save(context, ref, 'teacher_save_details', {
      'p_teacher_id': teacherId,
      'p_experience': v['experience'],
      'p_qualifications': v['qualifications'],
      'p_modes': [
        for (final mode in _modes)
          if (v[mode] == 'yes') mode,
      ],
    });
  }

  Future<void> _editLink(
    BuildContext context,
    WidgetRef ref,
    String teacherId,
    String kind,
    Map<String, Object?>? current,
  ) async {
    final named = kind == 'lms' || kind == 'other';
    final v = await askForm(
      context,
      title: teacherLinkKind(kind),
      message: 'Leave the address empty to remove the link.',
      fields: [
        if (kind == 'lms')
          FormFieldSpec(
            'platform',
            'Platform',
            initial: current?['platform'] as String? ?? '',
            choices: learningPlatforms,
          ),
        if (named)
          FormFieldSpec(
            'label',
            kind == 'lms' ? 'Platform name' : 'Link name',
            initial: current?['label'] as String?,
          ),
        FormFieldSpec(
          'url',
          kind == 'whatsapp'
              ? 'Professional WhatsApp number or wa.me link'
              : 'Address (https)',
          initial: current?['url'] as String?,
        ),
      ],
    );
    if (v == null || !context.mounted) return;
    await _save(context, ref, 'teacher_save_link', {
      'p_teacher_id': teacherId,
      'p_kind': kind,
      'p_label': v['label'],
      'p_url': v['url'],
      ...platformParam(
        kind: kind,
        chosen: v['platform'],
        stored: current?['platform'],
      ),
    });
  }
}
