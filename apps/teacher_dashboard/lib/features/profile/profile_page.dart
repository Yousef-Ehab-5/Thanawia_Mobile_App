import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

import 'package:thanawia_dashboard_kit/image_picking.dart';
import 'package:thanawia_dashboard_kit/page_body.dart';
import 'package:thanawia_teacher_dashboard/data/teacher_models.dart';
import 'package:thanawia_teacher_dashboard/features/profile/profile_extras_panel.dart';
import 'package:thanawia_teacher_dashboard/features/sync/teacher_state.dart';
import 'package:thanawia_teacher_dashboard/ui/teacher_widgets.dart';

/// The teacher's public profile in the student app: the biography and the
/// photo. The name, the subject and verification are kept by Thanawia.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return AsyncBody(
      value: profile,
      what: 'your profile',
      onRetry: () => ref.invalidate(profileProvider),
      builder: (p) => _ProfileForm(key: ValueKey(p), profile: p),
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.profile, super.key});

  final TeacherProfile profile;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _about = TextEditingController(text: widget.profile.about ?? '');
  late String? _photoPath = widget.profile.photoPath;
  PickedImage? _newPhoto;
  String? _error;

  static const _accepted = {'image/jpeg', 'image/png', 'image/webp'};

  @override
  void dispose() {
    _about.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final image = await ref.read(imageFilePickerProvider).pick();
    if (image == null || !mounted) return;
    setState(() {
      if (!_accepted.contains(image.contentType)) {
        _error = 'Choose a JPEG, PNG or WebP image.';
      } else if (image.bytes.length > 2 * 1024 * 1024) {
        _error = 'Choose an image under 2 MB.';
      } else {
        _error = null;
        _newPhoto = image;
      }
    });
  }

  Future<void> _save() async {
    if (_about.text.trim().length > 1200) {
      setState(() => _error = 'The biography is too long (1200 characters).');
      return;
    }
    final r = await ref
        .read(teacherActionsProvider.notifier)
        .saveProfile(
          about: _about.text,
          photoPath: _photoPath,
          newPhoto: _newPhoto,
        );
    if (!mounted) return;
    showDecisionMessage(
      context,
      ok: r.ok,
      message: r.ok ? 'Saved. Students see it on your profile.' : r.message,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final busy = ref.watch(teacherActionsProvider).contains('profile');
    final muted = context.appColors.textSecondary;
    final Widget photo = _newPhoto != null
        ? Image.memory(_newPhoto!.bytes, fit: BoxFit.cover)
        : _photoPath != null && p.photoUrl != null && _photoPath == p.photoPath
        ? Image.network(p.photoUrl!, fit: BoxFit.cover)
        : ColoredBox(
            color: context.appColors.surfaceMuted,
            child: Icon(Icons.person_outline, size: 64, color: muted),
          );
    return PageBody(
      children: [
        AppCard(
          child: Wrap(
            spacing: AppSpacing.s24,
            runSpacing: AppSpacing.s16,
            children: [
              Semantics(
                image: true,
                label: _newPhoto != null || _photoPath != null
                    ? 'Your profile photo'
                    : 'No profile photo',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(width: 160, height: 200, child: photo),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.s8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(p.name, style: context.appText.titleLarge),
                        AppStatusBadge(
                          label: p.listed ? 'Listed on Thanawia' : 'Not listed',
                          tone: p.listed
                              ? AppBadgeTone.success
                              : AppBadgeTone.neutral,
                        ),
                        if (p.isDemo) const AppDemoBadge(label: 'Demo'),
                      ],
                    ),
                    if (p.subject != null)
                      Text(p.subject!, style: context.appText.bodyLarge),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      'Your name, subject and verification are kept by '
                      'Thanawia. Contact Thanawia to change them.',
                      style: context.appText.caption.copyWith(color: muted),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Wrap(
                      spacing: AppSpacing.s8,
                      children: [
                        AppSecondaryButton(
                          label: 'Choose a photo',
                          icon: Icons.photo_outlined,
                          onPressed: busy ? null : () => unawaited(_choose()),
                        ),
                        if (_newPhoto != null || _photoPath != null)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    _newPhoto = null;
                                    _photoPath = null;
                                  }),
                            child: const Text('Remove photo'),
                          ),
                      ],
                    ),
                    Text(
                      'JPEG, PNG or WebP, under 2 MB. A clear photo of you.',
                      style: context.appText.caption.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _about,
                maxLength: 1200,
                minLines: 5,
                maxLines: 12,
                decoration: const InputDecoration(
                  labelText: 'About you (biography)',
                  hintText:
                      'How you teach, which grades you prepare, what students '
                      'can expect in your groups.',
                  alignLabelWithHint: true,
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  child: Text(
                    _error!,
                    style: context.appText.bodyMedium.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: AppPrimaryButton(
                  label: 'Save profile',
                  loading: busy,
                  onPressed: () => unawaited(_save()),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        const ProfileExtrasPanel(),
      ],
    );
  }
}
