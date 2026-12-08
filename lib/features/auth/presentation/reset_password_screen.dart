import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_bar_symbol.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_page.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';
import 'package:thanawia/features/auth/presentation/auth_notifiers.dart';

/// Choose a new password after opening the reset link in the email. The router
/// keeps the student here until a new password is set (or they cancel, which
/// signs them out): the link proves only that they can read the mailbox.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() {
    unawaited(
      ref
          .read(resetPasswordProvider.notifier)
          .submit(password: _password.text, confirmation: _confirmation.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(resetPasswordProvider);
    final colors = context.appColors;
    return AppPage(
      trailing: const AppBarSymbol(),
      title: 'New password',
      backLabel: 'Cancel',
      onBack: () =>
          unawaited(ref.read(resetPasswordProvider.notifier).cancel()),
      children: [
        const SizedBox(height: AppSpacing.s16),
        Semantics(
          header: true,
          child: Text('Choose a new password', style: context.appText.display),
        ),
        const SizedBox(height: AppSpacing.s4),
        Text(
          'Use at least 8 characters with a letter and a number. You will be '
          'signed in once it is saved.',
          style: context.appText.bodyMedium.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s24),
        AppTextField(
          label: 'New password',
          controller: _password,
          icon: Icons.lock_outline,
          obscurable: true,
          showPasswordLabel: 'Show password',
          hidePasswordLabel: 'Hide password',
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: AppSpacing.s12),
        AppTextField(
          label: 'Repeat the new password',
          controller: _confirmation,
          icon: Icons.lock_outline,
          obscurable: true,
          showPasswordLabel: 'Show password',
          hidePasswordLabel: 'Hide password',
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        if (state.message != null) ...[
          const SizedBox(height: AppSpacing.s12),
          AppMessageBanner(message: state.message!, tone: AppBannerTone.error),
        ],
        const SizedBox(height: AppSpacing.s16),
        AppPrimaryButton(
          label: 'Save new password',
          expand: true,
          loading: state.submitting,
          onPressed: _submit,
        ),
      ],
    );
  }
}
