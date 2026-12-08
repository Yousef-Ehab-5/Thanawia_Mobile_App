import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/data/infrastructure_providers.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_center_dashboard/data/account_repository.dart';
import 'package:thanawia_center_dashboard/data/center_team_repository.dart';
import 'package:thanawia_center_dashboard/features/team/team_notifier.dart';
import 'package:thanawia_dashboard_kit/centered_panel.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';

/// Center profile (Phase 4D, owners only): the description and cover photo
/// students see on the center's page. The name is changed only by Thanawia.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({required this.center, super.key});

  final CenterAccess center;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(centerTeamProvider(center.centerId));
    return switch (team) {
      AsyncData(:final value) => _ProfileForm(
        key: ValueKey(value.profile),
        center: center,
        profile: value.profile,
      ),
      AsyncError(:final error) => CenteredPanel(
        child: AppStateView(
          icon: Icons.cloud_off_outlined,
          title: error is LoadFailure && error.offline
              ? 'You\'re offline'
              : 'We couldn\'t load your profile',
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(centerTeamProvider(center.centerId)),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.center, required this.profile, super.key});

  final CenterAccess center;
  final CenterProfile profile;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  static const maxBytes = 2 * 1024 * 1024;

  late final description = TextEditingController(
    text: widget.profile.description ?? '',
  );
  PickedImage? newCover;
  late bool removeCover = false;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    description.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final image = await ref.read(imageFilePickerProvider).pick();
    if (image == null || !mounted) return;
    setState(() {
      if (image.bytes.length > maxBytes ||
          !const [
            'image/jpeg',
            'image/png',
            'image/webp',
          ].contains(image.contentType)) {
        error = 'Use a JPEG, PNG or WebP image under 2 MB.';
      } else {
        newCover = image;
        removeCover = false;
        error = null;
      }
    });
  }

  Future<void> _save() async {
    setState(() => saving = true);
    final text = description.text.trim();
    final r = await ref
        .read(centerTeamProvider(widget.center.centerId).notifier)
        .saveProfile(
          description: text.isEmpty ? null : text,
          coverPath: removeCover ? null : widget.profile.coverPath,
          newCover: newCover,
          fileStem:
              'cover-${ref.read(clockProvider).now().millisecondsSinceEpoch}',
        );
    if (!mounted) return;
    setState(() => saving = false);
    showDecisionMessage(
      context,
      ok: r.ok,
      message: r.ok ? 'Profile saved. Students see it now.' : r.message,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final showUrl = removeCover ? null : p.coverUrl;
    return PageBody(
      children: [
        Text(p.name, style: context.appText.titleLarge),
        Text(
          'The center name is changed only by Thanawia.',
          style: context.appText.caption.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Cover photo', style: context.appText.labelLarge),
              const SizedBox(height: AppSpacing.s4),
              Text(
                'A wide photo of the center, about three times as wide as it '
                'is tall; students see it cut to this shape. Put the logo '
                'under Business details, where it is shown whole.',
                style: context.appText.caption.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  // The shape students see.
                  aspectRatio: 3,
                  child: newCover != null
                      ? Image.memory(newCover!.bytes, fit: BoxFit.cover)
                      : showUrl != null
                      ? Image.network(
                          showUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const _NoPhoto(),
                        )
                      : const _NoPhoto(),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Wrap(
                spacing: AppSpacing.s8,
                children: [
                  AppSecondaryButton(
                    label: 'Choose a photo',
                    onPressed: saving ? null : () => unawaited(_pick()),
                  ),
                  if (newCover != null || (p.coverPath != null && !removeCover))
                    TextButton(
                      onPressed: saving
                          ? null
                          : () => setState(() {
                              newCover = null;
                              removeCover = true;
                            }),
                      child: const Text('Remove photo'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
              TextField(
                controller: description,
                minLines: 3,
                maxLines: 8,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'About the center',
                  alignLabelWithHint: true,
                ),
              ),
              if (error != null)
                Text(
                  error!,
                  style: context.appText.bodyMedium.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              const SizedBox(height: AppSpacing.s8),
              AppPrimaryButton(
                label: 'Save profile',
                loading: saving,
                onPressed: saving ? null : () => unawaited(_save()),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        _DetailsCard(center: widget.center, profile: p),
      ],
    );
  }
}

/// Business details (pre-launch refinement, Part 8): the Arabic name, the
/// center's business email and website, and its logo. Students' search finds
/// the center by its Arabic name too.
class _DetailsCard extends ConsumerStatefulWidget {
  const _DetailsCard({required this.center, required this.profile});

  final CenterAccess center;
  final CenterProfile profile;

  @override
  ConsumerState<_DetailsCard> createState() => _DetailsCardState();
}

class _DetailsCardState extends ConsumerState<_DetailsCard> {
  late final nameAr = TextEditingController(text: widget.profile.nameAr ?? '');
  late final email = TextEditingController(
    text: widget.profile.businessEmail ?? '',
  );
  late final website = TextEditingController(
    text: widget.profile.website ?? '',
  );
  PickedImage? newLogo;
  bool removeLogo = false;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    nameAr.dispose();
    email.dispose();
    website.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final image = await ref.read(imageFilePickerProvider).pick();
    if (image == null || !mounted) return;
    setState(() {
      if (image.bytes.length > _ProfileFormState.maxBytes ||
          !const [
            'image/jpeg',
            'image/png',
            'image/webp',
          ].contains(image.contentType)) {
        error = 'Use a JPEG, PNG or WebP image under 2 MB.';
      } else {
        newLogo = image;
        removeLogo = false;
        error = null;
      }
    });
  }

  String? _text(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : t;
  }

  Future<void> _save() async {
    final site = _text(website);
    final mail = _text(email);
    if (site != null && !site.startsWith('https://')) {
      setState(() => error = 'The website must start with https://.');
      return;
    }
    if (mail != null && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) {
      setState(() => error = 'Enter a valid business email.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final r = await ref
        .read(centerTeamProvider(widget.center.centerId).notifier)
        .saveDetails(
          nameAr: _text(nameAr),
          businessEmail: mail,
          website: site,
          logoPath: removeLogo ? null : widget.profile.logoPath,
          newLogo: newLogo,
          fileStem:
              'logo-${ref.read(clockProvider).now().millisecondsSinceEpoch}',
        );
    if (!mounted) return;
    setState(() => saving = false);
    showDecisionMessage(
      context,
      ok: r.ok,
      message: r.ok ? 'Business details saved.' : r.message,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final logoUrl = removeLogo ? null : p.logoUrl;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Business details', style: context.appText.labelLarge),
          const SizedBox(height: AppSpacing.s4),
          Text(
            'Only your center\'s own business contacts. Thanawia checks them '
            'before your center is verified.',
            style: context.appText.caption.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(
                  dimension: 72,
                  child: newLogo != null
                      ? Image.memory(newLogo!.bytes, fit: BoxFit.contain)
                      : logoUrl != null
                      ? Image.network(
                          logoUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const _NoPhoto(),
                        )
                      : const _NoPhoto(),
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.s8,
                  children: [
                    AppSecondaryButton(
                      label: 'Choose a logo',
                      onPressed: saving ? null : () => unawaited(_pick()),
                    ),
                    if (newLogo != null || (p.logoPath != null && !removeLogo))
                      TextButton(
                        onPressed: saving
                            ? null
                            : () => setState(() {
                                newLogo = null;
                                removeLogo = true;
                              }),
                        child: const Text('Remove logo'),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          TextField(
            controller: nameAr,
            textDirection: TextDirection.rtl,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Center name in Arabic',
            ),
          ),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Business email',
              helperText:
                  "Public. Use the center's business address, never a "
                  'personal one.',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          TextField(
            controller: website,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Website (optional, starts with https://)',
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              error!,
              style: context.appText.bodyMedium.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s12),
          AppPrimaryButton(
            label: 'Save business details',
            loading: saving,
            onPressed: saving ? null : () => unawaited(_save()),
          ),
        ],
      ),
    );
  }
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.appColors.surfaceMuted,
    child: const Center(child: Icon(Icons.image_outlined, size: 48)),
  );
}
