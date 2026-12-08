import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

import 'package:thanawia_admin_dashboard/data/admin_models.dart';
import 'package:thanawia_admin_dashboard/data/onboarding_repository.dart';
import 'package:thanawia_admin_dashboard/features/sync/admin_state.dart';
import 'package:thanawia_admin_dashboard/ui/admin_format.dart';
import 'package:thanawia_admin_dashboard/ui/admin_widgets.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';

// Real catalog onboarding and center agreements in the Admin Dashboard
// (pre-launch refinement, Parts 8 and 9), and the review of old student
// profiles (Part 2).

T _value<T>(Result<T> r) => switch (r) {
  Ok(:final value) => value,
  Err(:final failure) => throw LoadFailure(failure),
};

OnboardingRepository _repo(Ref ref) {
  ref.watch(refreshTickProvider.select((s) => s.tick));
  return ref.watch(onboardingRepositoryProvider);
}

final centerOnboardingProvider = FutureProvider.autoDispose
    .family<CenterOnboarding, String>(
      (ref, id) async => _value(await _repo(ref).center(id)),
    );

final teacherOnboardingProvider = FutureProvider.autoDispose
    .family<TeacherOnboarding, String>(
      (ref, id) async => _value(await _repo(ref).teacher(id)),
    );

final profileReviewsProvider = FutureProvider.autoDispose<List<ProfileReview>>(
  (ref) async => _value(await _repo(ref).profileReviews()),
);

/// Runs a change, shows its result and, when it worked, reads every page again.
Future<ActionResult> runOnboarding(
  BuildContext context,
  WidgetRef ref,
  Future<ActionResult> change,
) async {
  final r = await change;
  if (r.ok) ref.read(refreshTickProvider.notifier).refresh();
  if (context.mounted) showResult(context, r);
  return r;
}

/// "2026-11-30" → a date; null when it is not one.
CalendarDate? parseDay(String text) {
  final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(text.trim());
  if (m == null) return null;
  final y = int.parse(m[1]!);
  final mo = int.parse(m[2]!);
  final d = int.parse(m[3]!);
  final date = DateTime(y, mo, d);
  if (date.year != y || date.month != mo || date.day != d) return null;
  return CalendarDate(y, mo, d);
}

// ---------------------------------------------------------------------------
// Centers
// ---------------------------------------------------------------------------

/// Business details, real-booking conditions, the written agreement and the
/// branch address checks of one center.
class CenterOnboardingSection extends ConsumerWidget {
  const CenterOnboardingSection({
    required this.centerId,
    required this.centerName,
    super.key,
  });

  final String centerId;
  final String centerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(centerOnboardingProvider(centerId));
    final isOwner = ref.watch(identityProvider).isOwner;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: inlineAsync(
        value: value,
        what: 'the onboarding details',
        builder: (o) => [
          SectionTitle(
            'Business details',
            trailing: OutlinedButton.icon(
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
              onPressed: () => unawaited(_editDetails(context, ref, o)),
            ),
          ),
          FactWrap([
            ('Name in Arabic', o.nameAr ?? '—'),
            ('Business email', o.businessEmail ?? '—'),
            ('Website', o.website ?? '—'),
            ('Logo', o.hasLogo ? 'Set by the center' : 'None'),
          ]),
          const SectionTitle('Real bookings'),
          if (o.demo)
            Text(
              'Demo center: its bookings are a labelled simulation. It never '
              'has a real agreement.',
              style: context.appText.bodyMedium,
            )
          else ...[
            Text(
              o.reasons.isEmpty
                  ? 'All conditions are met: the center\'s real classes can '
                        'take bookings.'
                  : 'Real classes of this center cannot take bookings yet:',
              style: context.appText.bodyMedium,
            ),
            for (final r in o.reasons)
              Text(
                '•  ${bookingBlockText(r)}',
                style: context.appText.bodyMedium,
              ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              'Platform switch for real bookings: '
              '${o.realBookingsOpen ? 'open' : 'closed'}. It is not changed '
              'from this dashboard.',
              style: context.appText.caption.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
          ],
          if (!o.demo)
            SectionTitle(
              'Written agreement',
              trailing: isOwner && o.activeAgreement == null
                  ? FilledButton.icon(
                      icon: const Icon(Icons.assignment_turned_in_outlined),
                      label: const Text('Record a signed agreement'),
                      onPressed: () =>
                          unawaited(_recordAgreement(context, ref)),
                    )
                  : null,
            ),
          if (!o.demo && !isOwner)
            const OwnerOnlyNote(
              'Only a platform owner records or revokes agreements.',
            ),
          if (!o.demo && o.agreements.isEmpty)
            Text(
              'No agreement recorded. Record one only when you hold the '
              'written agreement signed by the center and Thanawia.',
              style: context.appText.bodyMedium,
            ),
          for (final a in o.agreements)
            ListRow(
              title: a.reference,
              pills: [
                StatusPill(
                  switch (a.status) {
                    'active' => 'In effect',
                    // Recorded, but its effective date has not come: not
                    // revoked and not yet counting (booking stays closed).
                    'scheduled' => 'Starts ${day(a.effectiveFrom)}',
                    'expired' => 'Ended',
                    _ => 'Revoked',
                  },
                  tone: switch (a.status) {
                    'active' => PillTone.good,
                    'scheduled' => PillTone.info,
                    _ => PillTone.bad,
                  },
                ),
              ],
              subtitle:
                  'Signed ${day(a.signedOn)} · effective ${day(a.effectiveFrom)}'
                  '${a.effectiveUntil == null ? '' : ' to ${day(a.effectiveUntil)}'}'
                  ' · recorded by ${a.recordedBy ?? '—'} ${when(a.recordedAt)}'
                  '${a.revokedAt == null ? '' : ' · revoked ${when(a.revokedAt)} by ${a.revokedBy ?? '—'}: ${a.revokeReason ?? ''}'}',
              trailing:
                  isOwner && (a.status == 'active' || a.status == 'scheduled')
                  ? TextButton(
                      onPressed: () =>
                          unawaited(_revokeAgreement(context, ref, a)),
                      child: const Text('Revoke'),
                    )
                  : null,
            ),
          const SectionTitle('Branch addresses'),
          if (o.branches.isEmpty)
            Text('No branch yet.', style: context.appText.bodyMedium)
          else
            for (final b in o.branches)
              ListRow(
                title: b.name,
                pills: [
                  StatusPill(
                    b.verifiedOn == null
                        ? 'Not checked'
                        : 'Checked ${day(b.verifiedOn)}',
                    tone: b.verifiedOn == null ? PillTone.warn : PillTone.good,
                  ),
                ],
                subtitle:
                    '${b.address ?? 'No address'} · '
                    '${b.latitude == null ? 'no map position' : '${b.latitude}, ${b.longitude}'}',
                trailing: b.address == null
                    ? null
                    : TextButton(
                        onPressed: () => unawaited(_verify(context, ref, b)),
                        child: const Text('Mark address checked'),
                      ),
              ),
        ],
      ),
    );
  }

  Future<void> _editDetails(
    BuildContext context,
    WidgetRef ref,
    CenterOnboarding o,
  ) async {
    final values = await askFields(
      context,
      title: 'Business details of $centerName',
      message:
          'Only details the center gave or Thanawia checked. Leave a field '
          'empty when it is not known. The email and website are public: use '
          'business ones, never personal ones.',
      fields: [
        FieldSpec(
          'Name in Arabic',
          initial: o.nameAr ?? '',
          maxLength: 120,
          required: false,
        ),
        FieldSpec(
          'Business email',
          initial: o.businessEmail ?? '',
          required: false,
        ),
        FieldSpec(
          'Website (https://…)',
          initial: o.website ?? '',
          required: false,
        ),
      ],
      confirmLabel: 'Save',
    );
    if (values == null || !context.mounted) return;
    await runOnboarding(
      context,
      ref,
      ref
          .read(onboardingRepositoryProvider)
          .saveCenterDetails(
            centerId: centerId,
            nameAr: values[0],
            businessEmail: values[1],
            website: values[2],
          ),
    );
  }

  Future<void> _recordAgreement(BuildContext context, WidgetRef ref) async {
    final values = await askFields(
      context,
      title: 'Record the signed agreement of $centerName',
      message:
          'Record an agreement only when you hold the written agreement signed '
          'by the center and Thanawia. Recording it does not open real '
          'bookings by itself: the center must also be verified, and real '
          'bookings must be open on the platform. Dates as YYYY-MM-DD.',
      fields: const [
        FieldSpec('Agreement reference', hint: 'For example TH-AGR-2027-001'),
        FieldSpec('Signed on', hint: 'YYYY-MM-DD'),
        FieldSpec('Effective from', hint: 'YYYY-MM-DD'),
        FieldSpec(
          'Effective until (empty: no end date)',
          hint: 'YYYY-MM-DD',
          required: false,
        ),
        FieldSpec(
          'Your statement for the audit log',
          hint: 'Where the signed copy is kept and who signed it',
          maxLines: 3,
          maxLength: 500,
        ),
      ],
      checkbox:
          'I hold this agreement, signed by both the center and Thanawia.',
      confirmLabel: 'Record agreement',
    );
    if (values == null || !context.mounted) return;
    final signed = parseDay(values[1]);
    final from = parseDay(values[2]);
    final until = values[3].isEmpty ? null : parseDay(values[3]);
    final problem = values[5] != 'yes'
        ? 'Nothing was recorded: confirm that you hold the signed agreement.'
        : signed == null ||
              from == null ||
              (values[3].isNotEmpty && until == null)
        ? 'Nothing was recorded: write the dates as YYYY-MM-DD.'
        : values[4].trim().length < 10
        ? 'Nothing was recorded: write a statement of at least 10 characters.'
        : null;
    if (problem != null) {
      showResult(context, ActionResult(false, problem));
      return;
    }
    await runOnboarding(
      context,
      ref,
      ref
          .read(onboardingRepositoryProvider)
          .recordAgreement(
            centerId: centerId,
            reference: values[0],
            signedOn: signed!,
            effectiveFrom: from!,
            effectiveUntil: until,
            statement: values[4],
          ),
    );
  }

  Future<void> _revokeAgreement(
    BuildContext context,
    WidgetRef ref,
    AgreementRow a,
  ) async {
    final reason = await askReason(
      context,
      title: 'Revoke agreement ${a.reference}',
      message:
          'Bookings of the center\'s real classes close at once; confirmed '
          'bookings stay. The reason goes into the audit log.',
      confirmLabel: 'Revoke agreement',
      minLength: 10,
      destructive: true,
    );
    if (reason == null || !context.mounted) return;
    await runOnboarding(
      context,
      ref,
      ref.read(onboardingRepositoryProvider).revokeAgreement(a.id, reason),
    );
  }

  Future<void> _verify(
    BuildContext context,
    WidgetRef ref,
    BranchPlace b,
  ) async {
    final reason = await askReason(
      context,
      title: 'Mark the address of ${b.name} as checked',
      message:
          'Only after the address was checked on site or with the center. '
          'Say how it was checked; it goes into the audit log. Any later '
          'change of the address or position clears the check.',
      confirmLabel: 'Mark checked',
    );
    if (reason == null || !context.mounted) return;
    await runOnboarding(
      context,
      ref,
      ref.read(onboardingRepositoryProvider).verifyBranchAddress(b.id, reason),
    );
  }
}

// ---------------------------------------------------------------------------
// Teachers
// ---------------------------------------------------------------------------

/// A teacher's Arabic name and the subjects Thanawia approved (the teacher's
/// profile; their classes, grades and systems are set per class).
class TeacherOnboardingSection extends ConsumerWidget {
  const TeacherOnboardingSection({
    required this.teacherId,
    required this.teacherName,
    super.key,
  });

  final String teacherId;
  final String teacherName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(teacherOnboardingProvider(teacherId));
    final subjects =
        ref.watch(catalogProvider).value?.choices(CatalogKind.subject) ??
        const <CatalogEntry>[];
    // Every subject, so one approved before it was turned off is still named.
    final allSubjects =
        ref.watch(catalogProvider).value?.of(CatalogKind.subject) ??
        const <CatalogEntry>[];
    String nameOf(String id) =>
        [
          for (final s in allSubjects)
            if (s.id == id) s.name,
        ].firstOrNull ??
        id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: inlineAsync(
        value: value,
        what: 'the approved subjects',
        builder: (t) => [
          SectionTitle(
            'Arabic name and approved subjects',
            trailing: OutlinedButton.icon(
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
              onPressed: () => unawaited(
                showDialog<void>(
                  context: context,
                  builder: (_) => _TeacherDetailsDialog(
                    teacherId: teacherId,
                    teacherName: teacherName,
                    current: t,
                    subjects: subjects,
                  ),
                ),
              ),
            ),
          ),
          FactWrap([
            ('Name in Arabic', t.nameAr ?? '—'),
            (
              'Approved subjects',
              t.subjectIds.isEmpty
                  ? '—'
                  : [for (final s in t.subjectIds) nameOf(s)].join(', '),
            ),
          ]),
          const SizedBox(height: AppSpacing.s4),
          Text(
            'Grades and education systems come from each class\'s '
            'classification, not from the teacher profile.',
            style: context.appText.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TeacherDetailsDialog extends ConsumerStatefulWidget {
  const _TeacherDetailsDialog({
    required this.teacherId,
    required this.teacherName,
    required this.current,
    required this.subjects,
  });

  final String teacherId;
  final String teacherName;
  final TeacherOnboarding current;
  final List<CatalogEntry> subjects;

  @override
  ConsumerState<_TeacherDetailsDialog> createState() =>
      _TeacherDetailsDialogState();
}

class _TeacherDetailsDialogState extends ConsumerState<_TeacherDetailsDialog> {
  late final _nameAr = TextEditingController(text: widget.current.nameAr);
  late final Set<String> _chosen = {...widget.current.subjectIds};
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameAr.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final r = await ref
        .read(onboardingRepositoryProvider)
        .saveTeacherDetails(
          teacherId: widget.teacherId,
          nameAr: _nameAr.text,
          subjectIds: _chosen.toList()..sort(),
        );
    if (!mounted) return;
    if (r.ok) {
      ref.read(refreshTickProvider.notifier).refresh();
      Navigator.of(context).pop();
      showResult(context, r);
    } else {
      setState(() {
        _busy = false;
        _error = r.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Arabic name and subjects of ${widget.teacherName}'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameAr,
              textDirection: TextDirection.rtl,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Name in Arabic'),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              'Subjects Thanawia approved for this teacher (the main subject '
              'is always kept):',
              style: context.appText.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (final s in widget.subjects)
                  FilterChip(
                    label: Text(s.name),
                    selected: _chosen.contains(s.id),
                    onSelected: (on) => setState(
                      () => on ? _chosen.add(s.id) : _chosen.remove(s.id),
                    ),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.s8),
              AppMessageBanner(message: _error!, tone: AppBannerTone.error),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : () => unawaited(_save()),
        child: const Text('Save'),
      ),
    ],
  );
}

/// Before a new teacher is created: when a teacher with the same name (in
/// English or Arabic, ignoring titles and spelling variants) exists, the
/// administrator sees them and confirms it is a different person. True to go
/// on.
Future<bool> confirmNotDuplicate(
  BuildContext context,
  WidgetRef ref,
  String name,
) async {
  final result = await ref
      .read(onboardingRepositoryProvider)
      .similarTeachers(name, '');
  if (!context.mounted) return false;
  final similar = switch (result) {
    Ok(:final value) => value,
    // The check could not run: the server still refuses nothing here, so
    // say so and let the administrator decide.
    Err() => null,
  };
  if (similar != null && similar.isEmpty) return true;
  return confirm(
    context,
    title: similar == null
        ? 'Could not check for an existing teacher'
        : 'This teacher may already exist',
    message: similar == null
        ? 'Search the Teachers list for "$name" first. Create a new teacher '
              'only for a different person.'
        : 'Teachers with a similar name: '
              '${[for (final t in similar) '${t.name}${t.nameAr == null ? '' : ' (${t.nameAr})'}${t.isDemo ? ', demo' : ''}'].join('; ')}. '
              'Create a new teacher only if this is a different person; '
              'otherwise open the existing one.',
    confirmLabel: 'It is a different person',
  );
}

// ---------------------------------------------------------------------------
// Old student profiles
// ---------------------------------------------------------------------------

/// Student profiles the old sign-up made for accounts that hold a role and
/// never registered or booked. Kept, never deleted: an administrator decides
/// whether each is a student; the person can also complete it in the app.
class ProfileReviewsSection extends ConsumerWidget {
  const ProfileReviewsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(profileReviewsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Student profiles to review'),
        Text(
          'Made by the earlier sign-up for accounts that hold a dashboard role '
          'and never registered or booked. They are kept and not counted as '
          'students until decided. Nothing here deletes an account or a '
          'profile.',
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        ...inlineAsync(
          value: value,
          what: 'the profiles to review',
          builder: (rows) => [
            if (rows.isEmpty)
              const EmptyNote(
                icon: Icons.fact_check_outlined,
                title: 'No profile waits for a decision.',
              )
            else
              for (final p in rows)
                ListRow(
                  title: p.email,
                  pills: [
                    StatusPill(
                      p.status == 'review' ? 'To review' : 'Not a student',
                      tone: p.status == 'review'
                          ? PillTone.warn
                          : PillTone.neutral,
                    ),
                    for (final r in p.roles)
                      StatusPill(roleLabel(r), tone: PillTone.info),
                  ],
                  subtitle:
                      '${p.name} · ${countLine(p.registrations, 'registration', 'registrations')}'
                      ' · ${countLine(p.bookings, 'booking', 'bookings')}'
                      ' · made ${when(p.createdAt)}',
                  trailing: Wrap(
                    spacing: AppSpacing.s4,
                    children: [
                      TextButton(
                        onPressed: () =>
                            unawaited(_decide(context, ref, p, student: true)),
                        child: const Text('Is a student'),
                      ),
                      if (p.status == 'review')
                        TextButton(
                          onPressed: () => unawaited(
                            _decide(context, ref, p, student: false),
                          ),
                          child: const Text('Not a student'),
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ],
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    ProfileReview p, {
    required bool student,
  }) async {
    final reason = await askReason(
      context,
      title: student
          ? '${p.email} is a student'
          : '${p.email} is not a student',
      message: student
          ? 'The profile becomes an active student profile: the person can '
                'register and book as a student. Say how you know.'
          : 'The profile is kept but not used: the person cannot register or '
                'book until they complete a student profile themselves. '
                'Their dashboard roles do not change.',
      confirmLabel: student ? 'Make it active' : 'Keep as not a student',
    );
    if (reason == null || !context.mounted) return;
    await runOnboarding(
      context,
      ref,
      ref
          .read(onboardingRepositoryProvider)
          .resolveProfileReview(p.accountId, student: student, reason: reason),
    );
  }
}
