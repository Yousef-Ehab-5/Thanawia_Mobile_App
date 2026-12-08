import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';

/// A labelled text field (design system §7.2, G0-1).
///
/// - The label is always visible **above** the field (`labelLarge` navy).
/// - White fill, 1-dp `borderStrong`, radius 12 (standard fields keep 12-dp
///   corners); 2-dp `primary` border when focused.
/// - **Error:** 2-dp `error` border plus an error icon and message below.
/// - **Disabled:** `surfaceMuted` fill.
/// - **Password:** set [obscurable]; a show/hide button with the given labels
///   appears at the end.
///
/// Screen readers read the label, the value, the hint and the error together.
class AppTextField extends StatefulWidget {
  const AppTextField({
    required this.label,
    this.controller,
    this.hintText,
    this.icon,
    this.errorText,
    this.enabled = true,
    this.obscurable = false,
    this.showPasswordLabel,
    this.hidePasswordLabel,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    super.key,
  }) : assert(
         !obscurable ||
             (showPasswordLabel != null && hidePasswordLabel != null),
         'Password fields need labels for the show/hide button.',
       );

  final String label;
  final TextEditingController? controller;
  final String? hintText;

  /// Leading icon, 20 dp `textSecondary` (e.g. `Icons.mail_outline`).
  final IconData? icon;

  /// Shown below the field with an error icon; `null` when valid.
  final String? errorText;
  final bool enabled;

  /// Hides the text and adds a show/hide button (password fields).
  final bool obscurable;
  final String? showPasswordLabel;
  final String? hidePasswordLabel;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The visible label is read as part of the field (below), once.
        ExcludeSemantics(
          child: Text(widget.label, style: context.appText.labelLarge),
        ),
        const SizedBox(height: AppSpacing.s8),
        Semantics(
          label: widget.label,
          child: _field(context, widget.errorText),
        ),
      ],
    );
  }

  Widget _field(BuildContext context, String? errorText) {
    final colors = context.appColors;
    final text = context.appText;
    final errorColor = Theme.of(context).colorScheme.error;
    return TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      obscureText: widget.obscurable && _obscured,
      enableSuggestions: !widget.obscurable,
      autocorrect: !widget.obscurable,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      style: text.bodyLarge.copyWith(
        color: widget.enabled ? colors.textPrimary : colors.textDisabled,
      ),
      decoration: InputDecoration(
        hintText: widget.hintText,
        // At large text sizes the hint wraps instead of being cut off.
        hintMaxLines: 3,
        prefixIcon: widget.icon == null ? null : Icon(widget.icon, size: 20),
        suffixIcon: widget.obscurable
            ? AppIconButton(
                icon: _obscured
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                semanticLabel: _obscured
                    ? widget.showPasswordLabel!
                    : widget.hidePasswordLabel!,
                color: colors.textSecondary,
                onPressed: widget.enabled
                    ? () => setState(() => _obscured = !_obscured)
                    : null,
              )
            : null,
        error: errorText == null
            ? null
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline, size: 16, color: errorColor),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(
                    child: Text(
                      errorText,
                      style: text.bodyMedium.copyWith(color: errorColor),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
