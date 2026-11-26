import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';
import 'package:thanawia/features/account/presentation/delete_account_notifier.dart';

/// Delete account: says exactly what is removed, asks for the password again,
/// and deletes the account and the student's profile for good.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.homePath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(deleteAccountProvider);
    final colors = context.appColors;
    return AppPage(
      title: 'Delete account',
      onBack: _back,
      children: [
        const SizedBox(height: AppSpacing.s16),
        Semantics(
          header: true,
          child: Text('Delete your account?', style: context.appText.display),
        ),
        const SizedBox(height: AppSpacing.s12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What will be deleted', style: context.appText.titleMedium),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Your sign-in account and your profile: your names, date of '
                'birth, email, area, education system, grade and branch, and '
                'your center registrations and class bookings. You will be '
                'signed out on every device.',
                style: context.appText.bodyMedium.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'This cannot be undone. You can create a new account later, '
                'but nothing from this one comes back.',
                style: context.appText.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        AppTextField(
          label: 'Your password',
          controller: _password,
          icon: Icons.lock_outline,
          obscurable: true,
          showPasswordLabel: 'Show password',
          hidePasswordLabel: 'Hide password',
          autofillHints: const [AutofillHints.password],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => unawaited(
            ref.read(deleteAccountProvider.notifier).delete(_password.text),
          ),
        ),
        if (state.message != null) ...[
          const SizedBox(height: AppSpacing.s12),
          AppMessageBanner(message: state.message!, tone: AppBannerTone.error),
        ],
        const SizedBox(height: AppSpacing.s16),
        AppPrimaryButton(
          label: 'Delete my account',
          destructive: true,
          expand: true,
          loading: state.submitting,
          onPressed: () => unawaited(
            ref.read(deleteAccountProvider.notifier).delete(_password.text),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Align(
          child: AppTextLink(label: 'Keep my account', onPressed: _back),
        ),
      ],
    );
  }
}
