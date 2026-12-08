import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/app_environment.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/features/centers/center_registration_section.dart';
import 'package:thanawia_admin_dashboard/features/onboarding/onboarding_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_sections.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_admin_dashboard/ui/record_actions.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Centers: onboarding (draft, verification, listing), the owner invitation,
/// suspension with its impact shown first, memberships and classes.
class CentersPage extends ConsumerWidget {
  const CentersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(centersProvider);
    return PageBody(
      children: [
        ListToolbar(
          list: AdminList.centers,
          searchHint: 'Center name',
          filters: const [
            ('all', 'All'),
            ('to_verify', 'To verify'),
            ('verified', 'Verified'),
            ('published', 'Listed'),
            ('draft', 'Draft'),
            ('unlisted', 'Unlisted'),
            ('suspended', 'Suspended'),
            if (BuildEnvironment.fictionalToolsAvailable) ('demo', 'Demo'),
          ],
          extra: FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('New center'),
            onPressed: () => unawaited(_newCenter(context, ref)),
          ),
        ),
        ...inlineAsync(
          value: page,
          what: 'the centers',
          builder: (p) => [
            if (p.rows.isEmpty)
              const EmptyNote(
                icon: Icons.apartment_outlined,
                title: 'No center matches',
              ),
            for (final c in p.rows)
              ListRow(
                title: c.name,
                pills: [
                  StatusPill(
                    listingLabel(c.status),
                    tone: listingTone(c.status),
                  ),
                  StatusPill(
                    verificationLabel(c.verification),
                    tone: verificationTone(c.verification),
                  ),
                  if (c.suspended)
                    const StatusPill('Suspended', tone: PillTone.bad),
                  if (c.isDemo) const StatusPill('Demo'),
                ],
                subtitle:
                    '${countLine(c.branches, 'branch', 'branches')} · '
                    '${countLine(c.classesListed, 'class listed', 'classes listed')} · '
                    '${countLine(c.owners, 'owner', 'owners')}, '
                    '${countLine(c.staff, 'staff member', 'staff')} · '
                    '${countLine(c.enrollments, 'enrollment', 'enrollments')} now',
                onTap: () => openAdminRecord(ref, c.id),
              ),
            Pager(list: AdminList.centers, total: p.total),
          ],
        ),
      ],
    );
  }
}

Future<void> _newCenter(BuildContext context, WidgetRef ref) async {
  final values = await askFields(
    context,
    title: 'New center',
    message:
        'The center starts as a draft, unverified and unlisted. Its owner is '
        'invited afterwards and adds branches and classes in the Center '
        'Dashboard.',
    fields: const [
      FieldSpec('Center name', maxLength: 120),
      FieldSpec('Description', maxLines: 3, maxLength: 1000, required: false),
    ],
    checkbox: BuildEnvironment.fictionalToolsAvailable
        ? 'Fictional demo center (for development only)'
        : null,
    confirmLabel: 'Create the draft',
  );
  if (values == null || !context.mounted) return;
  final r = await ref
      .read(adminActionsProvider.notifier)
      .saveCenter(
        centerId: null,
        name: values[0],
        description: values[1],
        isDemo: values.length > 2 && values[2] == 'yes',
      );
  if (!context.mounted) return;
  showResult(context, r);
  if (r.ok && r.id != null) openAdminRecord(ref, r.id);
}

class CenterDetailView extends ConsumerWidget {
  const CenterDetailView({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(centerDetailProvider(id));
    final actions = ref.read(adminActionsProvider.notifier);
    final busy = ref.watch(adminActionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: inlineAsync(
        value: detail,
        record: true,
        what: 'this center',
        builder: (c) {
          final i = c.impact;
          final impact =
              '${countLine(i.classesListed, 'listed class', 'listed classes')}, '
              '${countLine(i.requestsWaiting, 'request waiting', 'requests waiting')}, '
              '${countLine(i.bookingsConfirmed, 'confirmed booking', 'confirmed bookings')}, '
              '${countLine(i.registrationsActive, 'active registration', 'active registrations')}, '
              '${countLine(i.lecturesNext30Days, 'lecture', 'lectures')} in the next 30 days, '
              '${countLine(i.members, 'member', 'members')}.';
          return [
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s4,
              children: [
                StatusPill(listingLabel(c.status), tone: listingTone(c.status)),
                StatusPill(
                  verificationLabel(c.verification),
                  tone: verificationTone(c.verification),
                ),
                if (c.suspended)
                  const StatusPill('Suspended', tone: PillTone.bad),
                if (c.isDemo) const StatusPill('Demo'),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            FactWrap([
              ('Created', when(c.createdAt)),
              ('Verified', c.verifiedAt == null ? '—' : when(c.verifiedAt)),
              ('Verification note', c.verificationNote ?? '—'),
              ('Cover photo', c.coverPath == null ? 'None' : 'Set'),
            ]),
            if (c.description != null) ...[
              const SizedBox(height: AppSpacing.s12),
              Text(c.description!, style: context.appText.bodyMedium),
            ],
            if (c.suspended) ...[
              const SizedBox(height: AppSpacing.s12),
              AppMessageBanner(
                message:
                    'Suspended ${when(c.suspendedAt)}: ${c.suspensionReason ?? ''}',
                tone: AppBannerTone.warning,
              ),
            ],
            const SectionTitle('Status'),
            RecordStateActions(
              kind: 'center',
              name: c.name,
              status: c.status,
              verification: c.verification,
              suspended: c.suspended,
              isDemo: c.isDemo,
              impact: impact,
              onAction: (action, reason) =>
                  actions.setCenterState(c.id, action, reason: reason),
            ),
            if (!c.isDemo) CenterRegistrationSection(centerId: c.id),
            const SectionTitle('What depends on it now'),
            Text(impact, style: context.appText.bodyMedium),
            const SectionTitle('Profile'),
            Text(
              'The cover is a wide photo of the center, about three times as '
              'wide as it is tall (not the logo): students see it cut to that '
              'shape.',
              style: context.appText.caption.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit name and description'),
                  onPressed: busy
                      ? null
                      : () => unawaited(_edit(context, ref, c)),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Upload an approved cover photo'),
                  onPressed: busy
                      ? null
                      : () => unawaited(
                          runAndShow(context, actions.uploadCenterCover(c.id)),
                        ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.phone_outlined),
                  label: const Text('Add a verified phone'),
                  onPressed: busy || c.isDemo
                      ? null
                      : () => unawaited(
                          addPhoneFlow(
                            context,
                            ref,
                            ownerKind: 'center',
                            ownerId: c.id,
                          ),
                        ),
                ),
              ],
            ),
            if (c.contacts.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s8),
              for (final ct in c.contacts)
                Text(
                  '${ct.kind == 'whatsapp' ? 'WhatsApp' : 'Call'}: ${ct.phone}'
                  ' · verified ${day(ct.verifiedOn)}',
                  style: context.appText.bodyMedium,
                ),
            ],
            CenterOnboardingSection(centerId: c.id, centerName: c.name),
            SectionTitle(
              'Owners and staff',
              trailing: FilledButton.icon(
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Invite an owner'),
                onPressed: busy || c.suspended
                    ? null
                    : () => unawaited(
                        inviteFlow(
                          context,
                          ref,
                          role: 'center_owner',
                          targetId: c.id,
                          title: 'Invite an owner of ${c.name}',
                          message:
                              'The person signs up (or signs in) with this '
                              'email, then enters the code in the Center '
                              'Dashboard. They become an owner of this '
                              'center only, never an administrator.',
                        ),
                      ),
              ),
            ),
            if (c.members.isEmpty)
              Text(
                'No member yet. Invite the owner.',
                style: context.appText.bodyMedium,
              )
            else
              for (final m in c.members)
                ListRow(
                  title: m.email,
                  pills: [StatusPill(roleLabel(m.role), tone: PillTone.info)],
                  subtitle: 'Since ${when(m.since)}',
                ),
            if (c.invitations.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s8),
              Text('Owner invitations', style: context.appText.labelLarge),
              for (final inv in c.invitations)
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
            const SectionTitle('Teachers'),
            if (c.teachers.isEmpty)
              Text(
                'None. The center asks teachers in its dashboard; the '
                'teacher accepts.',
                style: context.appText.bodyMedium,
              )
            else
              for (final t in c.teachers)
                ListRow(
                  title: t.name,
                  pills: [
                    StatusPill(
                      affiliationLabel(t.status),
                      tone: outcomeTone(t.status),
                    ),
                  ],
                  subtitle:
                      'Asked ${when(t.since)}'
                      '${t.decidedAt == null ? '' : ' · answered ${when(t.decidedAt)}'}',
                ),
            const SectionTitle('Branches'),
            if (c.branches.isEmpty)
              Text('None yet.', style: context.appText.bodyMedium)
            else
              for (final b in c.branches)
                ListRow(
                  title: b.name,
                  pills: [
                    StatusPill(
                      listingLabel(b.status),
                      tone: listingTone(b.status),
                    ),
                  ],
                  subtitle: [b.area, ?b.address].join(' · '),
                ),
            const SectionTitle('Classes and enrollment'),
            if (c.classes.isEmpty)
              Text('None yet.', style: context.appText.bodyMedium)
            else
              for (final cl in c.classes)
                ListRow(
                  title: cl.title,
                  pills: [
                    StatusPill(
                      listingLabel(cl.status),
                      tone: listingTone(cl.status),
                    ),
                  ],
                  subtitle:
                      '${cl.place ?? 'Independent class'} · ${cl.confirmed} confirmed · '
                      '${cl.waiting} waiting',
                ),
          ];
        },
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    CenterDetail c,
  ) async {
    final values = await askFields(
      context,
      title: 'Edit ${c.name}',
      fields: [
        FieldSpec('Center name', initial: c.name, maxLength: 120),
        FieldSpec(
          'Description',
          initial: c.description ?? '',
          maxLines: 4,
          maxLength: 1000,
          required: false,
        ),
      ],
      confirmLabel: 'Save',
    );
    if (values == null || !context.mounted) return;
    await runAndShow(
      context,
      ref
          .read(adminActionsProvider.notifier)
          .saveCenter(
            centerId: c.id,
            name: values[0],
            description: values[1],
            isDemo: c.isDemo,
          ),
    );
  }
}
