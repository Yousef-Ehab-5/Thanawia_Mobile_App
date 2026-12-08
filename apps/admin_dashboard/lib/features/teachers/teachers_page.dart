import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/onboarding/onboarding_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/features/teachers/teacher_independence_sections.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/record_actions.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Teachers: records made by Thanawia (name, subject, biography and photo
/// only: no experience, rating or qualification claims), verification,
/// listing, suspension, and the link to the teacher's own account by
/// invitation (replacing the development SQL of Phase 5).
class TeachersPage extends ConsumerWidget {
  const TeachersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(teachersProvider);
    return PageBody(
      children: [
        ListToolbar(
          list: AdminList.teachers,
          searchHint: 'Teacher name',
          filters: const [
            ('all', 'All'),
            ('active', 'Active'),
            ('unpublished', 'Unpublished'),
            ('to_verify', 'To verify'),
            ('verified', 'Verified'),
            ('published', 'Listed'),
            ('draft', 'Draft'),
            ('unlinked', 'No account'),
            ('suspended', 'Suspended'),
            ('archived', 'Archived'),
            if (BuildEnvironment.fictionalToolsAvailable) ('demo', 'Demo'),
          ],
          extra: FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('New teacher'),
            onPressed: () => unawaited(_teacherForm(context, ref, null)),
          ),
        ),
        ...inlineAsync(
          value: page,
          what: 'the teachers',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(
                icon: Icons.person_outline,
                title: 'No teacher matches',
              ),
            for (final t in p.rows)
              ListRow(
                title: t.name,
                pills: [
                  StatusPill(
                    listingLabel(t.status),
                    tone: listingTone(t.status),
                  ),
                  StatusPill(
                    verificationLabel(t.verification),
                    tone: verificationTone(t.verification),
                  ),
                  if (t.suspended)
                    const StatusPill('Suspended', tone: PillTone.bad),
                  if (t.archived)
                    const StatusPill('Archived', tone: PillTone.warn),
                  StatusPill(
                    t.linked ? 'Account linked' : 'No account',
                    tone: t.linked ? PillTone.info : PillTone.neutral,
                  ),
                  if (t.isDemo) const StatusPill('Demo'),
                ],
                subtitle:
                    '${t.subject} · ${countLine(t.centers, 'center', 'centers')} · '
                    '${countLine(t.classesListed, 'class listed', 'classes listed')} · '
                    '${countLine(t.enrollments, 'enrollment', 'enrollments')} now',
                onTap: () => openAdminRecord(ref, t.id),
              ),
            Pager(list: AdminList.teachers, total: p.total),
          ],
        ),
      ],
    );
  }
}

Future<void> _teacherForm(
  BuildContext context,
  WidgetRef ref,
  TeacherDetail? t,
) async {
  final answer = await showDialog<(ActionResult, String)>(
    context: context,
    builder: (_) => _TeacherForm(teacher: t),
  );
  if (answer == null || !context.mounted) return;
  final (result, _) = answer;
  showResult(context, result);
  if (t == null && result.ok && result.id != null) {
    openAdminRecord(ref, result.id);
  }
}

class _TeacherForm extends ConsumerStatefulWidget {
  const _TeacherForm({required this.teacher});

  final TeacherDetail? teacher;

  @override
  ConsumerState<_TeacherForm> createState() => _TeacherFormState();
}

class _TeacherFormState extends ConsumerState<_TeacherForm> {
  late final _name = TextEditingController(text: widget.teacher?.name);
  late final _about = TextEditingController(text: widget.teacher?.about);
  late String? _subject = widget.teacher?.subjectId;
  bool _demo = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      setState(() => _error = 'Enter the teacher\'s name.');
      return;
    }
    if (_subject == null) {
      setState(() => _error = 'Choose the main subject.');
      return;
    }
    // A new teacher: first make sure the person is not already listed.
    if (widget.teacher == null &&
        !await confirmNotDuplicate(context, ref, _name.text.trim())) {
      return;
    }
    if (!mounted) return;
    final r = await ref
        .read(adminActionsProvider.notifier)
        .saveTeacher(
          teacherId: widget.teacher?.id,
          name: _name.text,
          subjectId: _subject!,
          about: _about.text,
          isDemo: widget.teacher?.isDemo ?? _demo,
        );
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop((r, _name.text.trim()));
    } else {
      setState(() => _error = r.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(adminActionsProvider);
    final subjects =
        ref.watch(catalogProvider).value?.choices(CatalogKind.subject) ??
        const <CatalogEntry>[];
    final editing = widget.teacher != null;
    return AlertDialog(
      title: Text(editing ? 'Edit ${widget.teacher!.name}' : 'New teacher'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!editing)
                Text(
                  'The teacher starts as a draft, unverified and unlisted. '
                  'Add only what you can confirm: no experience, rating or '
                  'qualification claims.',
                  style: context.appText.bodyMedium,
                ),
              const SizedBox(height: AppSpacing.s12),
              TextField(
                controller: _name,
                autofocus: true,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              DropdownButtonFormField<String>(
                initialValue: _subject,
                decoration: const InputDecoration(labelText: 'Main subject'),
                items: [
                  for (final s in subjects)
                    DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) => setState(() => _subject = v),
              ),
              const SizedBox(height: AppSpacing.s12),
              TextField(
                controller: _about,
                maxLines: 4,
                maxLength: 1200,
                decoration: const InputDecoration(
                  labelText: 'Biography (optional)',
                ),
              ),
              if (!editing && BuildEnvironment.fictionalToolsAvailable)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _demo,
                  onChanged: (v) => setState(() => _demo = v ?? false),
                  title: const Text(
                    'Fictional demo teacher (for development only)',
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              if (_error != null)
                Text(
                  _error!,
                  style: context.appText.bodyMedium.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : () => unawaited(_save()),
          child: Text(editing ? 'Save' : 'Create the draft'),
        ),
      ],
    );
  }
}

class TeacherDetailView extends ConsumerWidget {
  const TeacherDetailView({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(teacherDetailProvider(id));
    final actions = ref.read(adminActionsProvider.notifier);
    final busy = ref.watch(adminActionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: inlineAsync(
        value: detail,
        record: true,
        what: 'this teacher',
        builder: (t) => [
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            children: [
              StatusPill(listingLabel(t.status), tone: listingTone(t.status)),
              StatusPill(
                verificationLabel(t.verification),
                tone: verificationTone(t.verification),
              ),
              if (t.suspended)
                const StatusPill('Suspended', tone: PillTone.bad),
              if (t.isDemo) const StatusPill('Demo'),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          FactWrap([
            ('Name', t.name),
            ('Main subject', t.subject),
            ('Created', when(t.createdAt)),
            ('Verified', t.verifiedAt == null ? '—' : when(t.verifiedAt)),
            ('Verification note', t.verificationNote ?? '—'),
            ('Photo', t.photoPath == null ? 'None' : 'Set'),
          ]),
          if (t.about != null) ...[
            const SizedBox(height: AppSpacing.s12),
            Text(t.about!, style: context.appText.bodyMedium),
          ],
          if (t.suspended) ...[
            const SizedBox(height: AppSpacing.s12),
            AppMessageBanner(
              message:
                  'Suspended ${when(t.suspendedAt)}: ${t.suspensionReason ?? ''}',
              tone: AppBannerTone.warning,
            ),
          ],
          const SectionTitle('Status'),
          RecordStateActions(
            kind: 'teacher',
            name: t.name,
            status: t.status,
            verification: t.verification,
            suspended: t.suspended,
            isDemo: t.isDemo,
            impact:
                '${countLine(t.classes.where((c) => c.status == 'published').length, 'listed class', 'listed classes')}, '
                '${countLine(t.centers.where((c) => c.status == 'active').length, 'center', 'centers')}.',
            onAction: (action, reason) =>
                actions.setTeacherState(t.id, action, reason: reason),
          ),
          const SectionTitle('Profile'),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit name, subject and biography'),
                onPressed: busy
                    ? null
                    : () => unawaited(_teacherForm(context, ref, t)),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.image_outlined),
                label: const Text('Upload an approved photo'),
                onPressed: busy
                    ? null
                    : () => unawaited(
                        runAndShow(context, actions.uploadTeacherPhoto(t.id)),
                      ),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.phone_outlined),
                label: const Text('Add a verified phone'),
                onPressed: busy || t.isDemo
                    ? null
                    : () => unawaited(
                        addPhoneFlow(
                          context,
                          ref,
                          ownerKind: 'teacher',
                          ownerId: t.id,
                        ),
                      ),
              ),
            ],
          ),
          if (t.contacts.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            for (final ct in t.contacts)
              Text(
                '${ct.kind == 'whatsapp' ? 'WhatsApp' : 'Call'}: ${ct.phone}'
                ' · verified ${day(ct.verifiedOn)}',
                style: context.appText.bodyMedium,
              ),
          ],
          TeacherOnboardingSection(teacherId: t.id, teacherName: t.name),
          const SectionTitle('Teacher account'),
          if (t.account != null) ...[
            ListRow(
              title: t.account!.email,
              pills: const [StatusPill('Linked', tone: PillTone.info)],
              subtitle: 'Since ${when(t.account!.since)}',
              trailing: TextButton(
                onPressed: busy
                    ? null
                    : () => unawaited(_revokeAccount(context, ref, t)),
                child: const Text('Revoke access'),
              ),
            ),
          ] else ...[
            Text(
              'No account is linked. Invite the teacher: they sign up (or '
              'sign in) with that email and enter the code in the Teacher '
              'Dashboard. One teacher, one account.',
              style: context.appText.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.s8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Invite the teacher\'s account'),
                onPressed: busy || t.suspended
                    ? null
                    : () => unawaited(
                        inviteFlow(
                          context,
                          ref,
                          role: 'teacher',
                          targetId: t.id,
                          title: 'Link ${t.name} to an account',
                          message:
                              'Use the email the teacher confirmed with you. '
                              'The account gets Teacher Dashboard access for '
                              'this teacher only.',
                        ),
                      ),
              ),
            ),
          ],
          if (t.invitations.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            for (final inv in t.invitations)
              ListRow(
                title: inv.email,
                pills: [
                  StatusPill(
                    invitationLabel(inv.status),
                    tone: outcomeTone(inv.status),
                  ),
                ],
                subtitle: 'Ends ${when(inv.expiresAt)}',
                trailing: inv.status == 'pending'
                    ? TextButton(
                        onPressed: busy
                            ? null
                            : () => unawaited(
                                runAndShow(
                                  context,
                                  actions.revokeInvitation(inv.id),
                                ),
                              ),
                        child: const Text('Revoke'),
                      )
                    : null,
              ),
          ],
          TeacherLifecycleSection(teacherId: t.id, teacherName: t.name),
          TeacherLinksSection(teacherId: t.id),
          TeacherAgreementSection(teacherId: t.id),
          const SectionTitle('Centers'),
          if (t.centers.isEmpty)
            Text(
              'None. A center asks in its dashboard; the teacher accepts.',
              style: context.appText.bodyMedium,
            )
          else
            for (final c in t.centers)
              ListRow(
                title: c.name,
                pills: [
                  StatusPill(
                    affiliationLabel(c.status),
                    tone: outcomeTone(c.status),
                  ),
                ],
                subtitle:
                    'Asked ${when(c.since)}'
                    '${c.decidedAt == null ? '' : ' · answered ${when(c.decidedAt)}'}',
              ),
          const SectionTitle('Classes'),
          if (t.classes.isEmpty)
            Text('None yet.', style: context.appText.bodyMedium)
          else
            for (final c in t.classes)
              ListRow(
                title: c.title,
                pills: [
                  StatusPill(
                    listingLabel(c.status),
                    tone: listingTone(c.status),
                  ),
                ],
                subtitle:
                    '${c.place ?? 'Independent class'} · ${c.confirmed} confirmed now',
              ),
        ],
      ),
    );
  }

  Future<void> _revokeAccount(
    BuildContext context,
    WidgetRef ref,
    TeacherDetail t,
  ) async {
    final reason = await askReason(
      context,
      title: 'Revoke the teacher account\'s access?',
      message:
          '${t.account!.email} loses Teacher Dashboard access for ${t.name} '
          'at its next request. The teacher record, classes and bookings '
          'stay.',
      confirmLabel: 'Revoke',
      destructive: true,
    );
    if (reason == null || !context.mounted) return;
    await runAndShow(
      context,
      ref
          .read(adminActionsProvider.notifier)
          .revokeGrant(t.account!.grantId, reason),
    );
  }
}
