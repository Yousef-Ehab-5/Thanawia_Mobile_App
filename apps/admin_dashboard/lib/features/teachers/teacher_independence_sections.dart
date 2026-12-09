import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/server_actions.dart';
import 'package:thanawia_dashboard_kit/independence_words.dart';
import 'package:thanawia_dashboard_kit/server_calls.dart';

/// The login account and the marketplace profile, each ended on its own:
/// disconnect, archive, restore and (only without history) delete.
class TeacherLifecycleSection extends ConsumerWidget {
  const TeacherLifecycleSection({
    required this.teacherId,
    required this.teacherName,
    super.key,
  });

  final String teacherId;
  final String teacherName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(identityProvider).isOwner;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Account and profile lifecycle'),
        ServerPanel(
          query: ServerQuery('admin_teacher_lifecycle', {
            'p_teacher_id': teacherId,
          }),
          message: independenceMessage,
          builder: (context, data) {
            final account = data['account'] as String? ?? 'none';
            final archived = data['archived_at'] != null;
            final dependencies =
                (data['dependencies'] as Map?)?.cast<String, Object?>() ??
                const <String, Object?>{};
            final blockers = [
              for (final b
                  in dependencies['blockers'] as List<Object?>? ?? const [])
                b! as String,
            ];
            int count(String key) => (dependencies[key] as num?)?.toInt() ?? 0;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s4,
                  children: [
                    StatusPill(
                      switch (account) {
                        'linked' => 'A login account is linked',
                        'invited' => 'Invited, not linked yet',
                        _ => 'No login account',
                      },
                      tone: account == 'linked'
                          ? PillTone.info
                          : PillTone.neutral,
                    ),
                    if (archived)
                      const StatusPill('Archived', tone: PillTone.warn),
                  ],
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  'Deleting a login account does not delete the profile. '
                  'History kept with this profile: ${count('classes')} '
                  'classes, ${count('bookings')} bookings, '
                  '${count('attendance')} attendance records, '
                  '${count('receipts')} cash receipts, '
                  '${count('affiliations')} center relations.',
                  style: context.appText.bodyMedium,
                ),
                if (archived && data['archive_reason'] != null)
                  Text(
                    'Archive reason: ${data['archive_reason']}',
                    style: context.appText.bodyMedium,
                  ),
                const SizedBox(height: AppSpacing.s8),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  children: [
                    if (account != 'none')
                      OutlinedButton.icon(
                        icon: const Icon(Icons.link_off),
                        label: const Text('Disconnect the account'),
                        onPressed: () => unawaited(
                          askAndRun(
                            context,
                            ref,
                            title: 'Disconnect the account?',
                            message:
                                'The account loses teacher access for '
                                '$teacherName at its next request. The '
                                'account, the profile and all history stay.',
                            confirmLabel: 'Disconnect',
                            function: 'admin_disconnect_teacher_account',
                            params: (reason) => {
                              'p_teacher_id': teacherId,
                              'p_reason': reason,
                            },
                            done: 'Account disconnected.',
                          ),
                        ),
                      ),
                    OutlinedButton.icon(
                      icon: Icon(
                        archived
                            ? Icons.unarchive_outlined
                            : Icons.archive_outlined,
                      ),
                      label: Text(
                        archived ? 'Restore (unlisted)' : 'Archive the profile',
                      ),
                      onPressed: () => unawaited(
                        askAndRun(
                          context,
                          ref,
                          title: archived
                              ? 'Restore $teacherName?'
                              : 'Archive $teacherName?',
                          message: archived
                              ? 'The profile returns unlisted. Publishing it '
                                    'is a separate step.'
                              : 'Students no longer see the profile or its '
                                    'classes, and nothing new can be added. '
                                    'No history is removed.',
                          confirmLabel: archived ? 'Restore' : 'Archive',
                          function: 'admin_archive_teacher',
                          params: (reason) => {
                            'p_teacher_id': teacherId,
                            'p_archive': !archived,
                            'p_reason': reason,
                          },
                          done: archived
                              ? 'Profile restored, unlisted.'
                              : 'Profile archived.',
                        ),
                      ),
                    ),
                    if (isOwner && blockers.isEmpty)
                      TextButton.icon(
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: const Text('Delete permanently'),
                        onPressed: () => unawaited(_delete(context, ref)),
                      ),
                  ],
                ),
                if (blockers.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'Permanent deletion is not available: '
                    '${blockers.map(teacherDeleteBlocker).join('; ')}.',
                    style: context.appText.caption,
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final typed = await askText(
      context,
      title: 'Delete $teacherName permanently?',
      message:
          'This cannot be undone. Type the teacher\'s name exactly to confirm.',
      label: 'Teacher name',
      confirmLabel: 'Continue',
    );
    if (typed == null || !context.mounted) return;
    final done = await askAndRun(
      context,
      ref,
      title: 'Reason for deleting',
      message: 'It is kept in the audit log.',
      confirmLabel: 'Delete permanently',
      function: 'admin_delete_teacher',
      params: (reason) => {
        'p_teacher_id': teacherId,
        'p_confirm_name': typed,
        'p_reason': reason,
      },
      done: 'Profile deleted.',
    );
    if (done) openAdminRecord(ref, null);
  }
}

/// Experience, qualifications, teaching modes and the public links, with their
/// review. Nothing here is verified by Thanawia and none of it is invented.
class TeacherLinksSection extends ConsumerWidget {
  const TeacherLinksSection({required this.teacherId, super.key});

  final String teacherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionTitle('Professional profile and links'),
      ServerPanel(
        query: ServerQuery('admin_teacher_extras', {'p_teacher_id': teacherId}),
        message: independenceMessage,
        builder: (context, data) {
          final extras = (data['extras']! as Map).cast<String, Object?>();
          final links = rowsOf(extras['links']);
          final modes = [
            for (final m
                in extras['delivery_modes'] as List<Object?>? ?? const [])
              deliveryModeLabel(m! as String),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Experience: ${textOf(extras['experience']) ?? 'not stated'}\n'
                'Qualifications: '
                '${textOf(extras['qualifications']) ?? 'not stated'}\n'
                'Delivery: ${modes.isEmpty ? 'not stated' : modes.join(', ')}',
                style: context.appText.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.s8),
              if (links.isEmpty)
                Text('No links.', style: context.appText.bodyMedium)
              else
                for (final link in links) _linkRow(context, ref, link),
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.add_link),
                    label: const Text('Add or change a link'),
                    onPressed: () => unawaited(_addLink(context, ref)),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit experience and qualifications'),
                    onPressed: () => unawaited(_edit(context, ref, extras)),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );

  Widget _linkRow(
    BuildContext context,
    WidgetRef ref,
    Map<String, Object?> link,
  ) {
    final status = link['status']! as String;
    Future<void> review({required bool approve}) async {
      if (approve) {
        await runAndSay(context, ref, 'admin_review_teacher_link', {
          'p_link_id': link['id'],
          'p_approve': true,
          'p_note': null,
        }, 'Link approved.');
        return;
      }
      await askAndRun(
        context,
        ref,
        title: 'Hide this link?',
        message: 'Students no longer see it. The teacher sees your note.',
        confirmLabel: 'Hide',
        function: 'admin_review_teacher_link',
        params: (reason) => {
          'p_link_id': link['id'],
          'p_approve': false,
          'p_note': reason,
        },
        done: 'Link hidden.',
      );
    }

    return ListRow(
      title:
          '${teacherLinkKind(link['kind']! as String)}'
          '${link['label'] == null ? '' : ' · ${link['label']}'}'
          '${link['platform'] == null ? '' : ' (${learningPlatforms[link['platform']] ?? link['platform']})'}',
      pills: [
        StatusPill(
          switch (status) {
            'approved' => 'Public',
            'hidden' => 'Hidden',
            _ => 'Waiting for review',
          },
          tone: switch (status) {
            'approved' => PillTone.info,
            'hidden' => PillTone.neutral,
            _ => PillTone.warn,
          },
        ),
      ],
      // Shown as text: an administrator never loads it inside the dashboard.
      subtitle: link['url']! as String,
      trailing: Wrap(
        children: [
          if (status != 'approved')
            TextButton(
              onPressed: () => unawaited(review(approve: true)),
              child: const Text('Approve'),
            ),
          if (status != 'hidden')
            TextButton(
              onPressed: () => unawaited(review(approve: false)),
              child: const Text('Hide'),
            ),
        ],
      ),
    );
  }

  Future<void> _addLink(BuildContext context, WidgetRef ref) async {
    final values = await askForm(
      context,
      title: 'Add or change a link',
      message:
          'Saved links are public at once. Leave the address empty to remove '
          'the link of that type.',
      fields: [
        const FormFieldSpec(
          'kind',
          'Type',
          initial: 'website',
          choices: {
            'lms': 'Learning platform',
            'website': 'Website',
            'facebook': 'Facebook',
            'instagram': 'Instagram',
            'youtube': 'YouTube',
            'tiktok': 'TikTok',
            'whatsapp': 'Professional WhatsApp',
            'telegram': 'Telegram',
            'other': 'Other link',
          },
        ),
        const FormFieldSpec(
          'platform',
          'Platform (learning platform only)',
          initial: '',
          choices: learningPlatforms,
        ),
        const FormFieldSpec(
          'label',
          'Name (needed for a platform or other link)',
        ),
        const FormFieldSpec('url', 'Address or WhatsApp number'),
      ],
    );
    if (values == null || !context.mounted) return;
    await runAndSay(context, ref, 'admin_save_teacher_link', {
      'p_teacher_id': teacherId,
      'p_kind': values['kind'],
      'p_label': values['label'],
      'p_url': values['url'],
      // A choice made here replaces whatever was stored.
      ...platformParam(
        kind: values['kind']!,
        chosen: values['platform'],
        stored: null,
      ),
    }, 'Link saved.');
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Map<String, Object?> extras,
  ) async {
    final current = {
      ...?(extras['delivery_modes'] as List<Object?>?)?.cast<String>(),
    };
    final values = await askForm(
      context,
      title: 'Experience and qualifications',
      message: 'Enter only what the teacher confirmed. Both are optional.',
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
        for (final mode in const ['in_person', 'online', 'hybrid'])
          FormFieldSpec(
            mode,
            deliveryModeLabel(mode),
            initial: current.contains(mode) ? 'yes' : 'no',
            choices: const {'yes': 'Offered', 'no': 'Not stated'},
          ),
      ],
    );
    if (values == null || !context.mounted) return;
    await runAndSay(context, ref, 'admin_save_teacher_profile', {
      'p_teacher_id': teacherId,
      'p_experience': values['experience'],
      'p_qualifications': values['qualifications'],
      'p_modes': [
        for (final mode in const ['in_person', 'online', 'hybrid'])
          if (values[mode] == 'yes') mode,
      ],
    }, 'Profile saved.');
  }
}

/// The written agreement an independent teacher needs before a real class can
/// take bookings. Recorded and revoked by a platform owner only.
class TeacherAgreementSection extends ConsumerWidget {
  const TeacherAgreementSection({required this.teacherId, super.key});

  final String teacherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(identityProvider).isOwner;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Independent teaching agreement'),
        ServerPanel(
          query: ServerQuery('admin_teacher_agreements', {
            'p_teacher_id': teacherId,
          }),
          message: independenceMessage,
          builder: (context, data) {
            final rows = rowsOf(data['agreements']);
            final active = rows.where((r) => r['status'] == 'active');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (rows.isEmpty)
                  Text(
                    'None recorded. Record one only after it is signed.',
                    style: context.appText.bodyMedium,
                  ),
                for (final a in rows)
                  ListRow(
                    title: a['reference']! as String,
                    pills: [
                      StatusPill(
                        a['status'] == 'active' ? 'Active' : 'Revoked',
                        tone: a['status'] == 'active'
                            ? PillTone.info
                            : PillTone.neutral,
                      ),
                    ],
                    subtitle:
                        'Signed ${a['signed_on']} · from ${a['effective_from']}'
                        '${a['effective_until'] == null ? '' : ' until ${a['effective_until']}'}',
                    trailing: isOwner && a['status'] == 'active'
                        ? TextButton(
                            onPressed: () => unawaited(
                              askAndRun(
                                context,
                                ref,
                                title: 'Revoke the agreement?',
                                message:
                                    'Booking requests stop for this teacher\'s '
                                    'independent classes. Confirmed bookings '
                                    'stay.',
                                confirmLabel: 'Revoke',
                                minLength: 10,
                                function: 'admin_revoke_teacher_agreement',
                                params: (reason) => {
                                  'p_agreement_id': a['id'],
                                  'p_reason': reason,
                                },
                                done: 'Agreement revoked.',
                              ),
                            ),
                            child: const Text('Revoke'),
                          )
                        : null,
                  ),
                if (isOwner && active.isEmpty)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.description_outlined),
                    label: const Text('Record a signed agreement'),
                    onPressed: () => unawaited(_record(context, ref)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _record(BuildContext context, WidgetRef ref) async {
    final values = await askForm(
      context,
      title: 'Record a signed agreement',
      message: 'Dates as YYYY-MM-DD.',
      fields: const [
        FormFieldSpec('reference', 'Agreement reference'),
        FormFieldSpec('signed', 'Signed on'),
        FormFieldSpec('from', 'In effect from'),
        FormFieldSpec('until', 'Until (optional)'),
        FormFieldSpec('reason', 'Reason (at least 10 characters)', lines: 2),
      ],
    );
    if (values == null || !context.mounted) return;
    String? date(String key) {
      final text = values[key]!.trim();
      return text.isEmpty || DateTime.tryParse(text) == null ? null : text;
    }

    await runAndSay(context, ref, 'admin_record_teacher_agreement', {
      'p_teacher_id': teacherId,
      'p_reference': values['reference'],
      'p_signed_on': date('signed'),
      'p_effective_from': date('from'),
      'p_effective_until': date('until'),
      'p_reason': values['reason'],
    }, 'Agreement recorded.');
  }
}
