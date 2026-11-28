import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';
import 'package:thanawia/design_system/widgets/app_text_field.dart';

import 'package:thanawia_teacher_dashboard/data/teacher_account_repository.dart';

/// Choosing a new password for the signed-in account (Settings, and after a
/// reset link).
class PasswordForm extends ConsumerStatefulWidget {
  const PasswordForm({this.onDone, super.key});

  final VoidCallback? onDone;

  @override
  ConsumerState<PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends ConsumerState<PasswordForm> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _ok = false;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final a = _first.text;
    if (a.length < 8 ||
        !a.contains(RegExp('[A-Za-z]')) ||
        !a.contains(RegExp('[0-9]'))) {
      setState(() {
        _ok = false;
        _message = 'Use at least 8 characters with letters and numbers.';
      });
      return;
    }
    if (a != _second.text) {
      setState(() {
        _ok = false;
        _message = 'The two passwords are not the same.';
      });
      return;
    }
    setState(() => _busy = true);
    final r = await ref
        .read(teacherAccountRepositoryProvider)
        .updatePassword(a);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _ok = r.ok;
      _message = r.message;
      if (r.ok) {
        _first.clear();
        _second.clear();
      }
    });
    if (r.ok) widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'New password',
          controller: _first,
          icon: Icons.lock_outline,
          obscurable: true,
          showPasswordLabel: 'Show password',
          hidePasswordLabel: 'Hide password',
          autofillHints: const [AutofillHints.newPassword],
        ),
        const SizedBox(height: AppSpacing.s12),
        AppTextField(
          label: 'Repeat the new password',
          controller: _second,
          icon: Icons.lock_outline,
          obscurable: true,
          showPasswordLabel: 'Show password',
          hidePasswordLabel: 'Hide password',
          autofillHints: const [AutofillHints.newPassword],
          onSubmitted: (_) => unawaited(_save()),
        ),
        if (_message != null) ...[
          const SizedBox(height: AppSpacing.s12),
          AppMessageBanner(
            message: _message!,
            tone: _ok ? AppBannerTone.info : AppBannerTone.error,
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        AppPrimaryButton(
          label: 'Save the new password',
          loading: _busy,
          onPressed: () => unawaited(_save()),
        ),
      ],
    );
  }
}
