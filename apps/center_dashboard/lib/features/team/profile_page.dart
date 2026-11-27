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
import 'package:thanawia_center_dashboard/ui/centered_panel.dart';
import 'package:thanawia_center_dashboard/ui/page_body.dart';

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
              const SizedBox(height: AppSpacing.s8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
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
      ],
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
