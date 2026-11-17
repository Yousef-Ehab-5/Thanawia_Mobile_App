import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';

/// The Home and Explore search bar (design system §7.3, amendment G0-10):
/// **pill-shaped**, white, 1-dp `borderStrong`, 2-dp `primary` border when
/// focused, leading search icon, and a clear (×) button when text is present.
///
/// Two uses:
/// - **Entry point** (Home, H-4): give [onTap] and no [controller]; the bar is
///   a button that opens Explore.
/// - **Live search** (Explore): give a [controller]; the bar is a text field.
///
/// When [hintText] does not fit at the current text size, [shortHintText] is
/// shown instead (S05, E-5); the full meaning stays in [semanticLabel].
class AppSearchField extends StatefulWidget {
  const AppSearchField({
    required this.hintText,
    required this.semanticLabel,
    this.shortHintText,
    this.controller,
    this.clearLabel,
    this.onTap,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.autofocus = false,
    super.key,
  }) : assert(
         (controller == null) != (onTap == null),
         'Give a controller (live search) or onTap (entry point), not both.',
       ),
       assert(
         controller == null || clearLabel != null,
         'Live search needs a label for the clear button.',
       );

  final String hintText;
  final String? shortHintText;

  /// e.g. "Search teachers, subjects, or centers".
  final String semanticLabel;

  final TextEditingController? controller;

  /// e.g. "Clear search".
  final String? clearLabel;

  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final bool autofocus;

  /// Visible height; equal to the minimum tap target.
  static const double height = AppSpacing.minTouchTarget;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(AppSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onTextChanged);
      widget.controller?.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hint = _fittingHint(context, constraints.maxWidth);
        final controller = widget.controller;
        return controller == null
            ? _entryPoint(context, hint)
            : _liveField(context, controller, hint);
      },
    );
  }

  /// The full hint if it fits on one line beside the icons, else the short one.
  String _fittingHint(BuildContext context, double maxWidth) {
    final short = widget.shortHintText;
    if (short == null || !maxWidth.isFinite) return widget.hintText;
    // Leading icon area + trailing clear button area + inner padding.
    final available = maxWidth - 48 - 48 - AppSpacing.s8;
    final painter = TextPainter(
      text: TextSpan(text: widget.hintText, style: context.appText.bodyLarge),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width <= available;
    painter.dispose();
    return fits ? widget.hintText : short;
  }

  Widget _entryPoint(BuildContext context, String hint) {
    final colors = context.appColors;
    return AppPressable(
      onTap: widget.onTap,
      semanticLabel: widget.semanticLabel,
      radius: AppRadii.full,
      expand: true,
      child: Ink(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: AppRadii.fullAll,
          border: Border.all(color: colors.borderStrong),
        ),
        // `Ink` adds the 1-dp border on each side, so the bar is exactly
        // [AppSearchField.height] tall at normal text sizes.
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSearchField.height - 2,
          ),
          child: Row(
            children: [
              const SizedBox(width: AppSpacing.s16),
              Icon(Icons.search, size: 22, color: colors.textSecondary),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Text(
                    hint,
                    style: context.appText.bodyLarge.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _liveField(
    BuildContext context,
    TextEditingController controller,
    String hint,
  ) {
    final colors = context.appColors;
    final primary = Theme.of(context).colorScheme.primary;
    OutlineInputBorder pill(Color color, double width) => OutlineInputBorder(
      borderRadius: AppRadii.fullAll,
      borderSide: BorderSide(color: color, width: width),
    );
    return Semantics(
      label: widget.semanticLabel,
      child: TextField(
        controller: controller,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        textInputAction: TextInputAction.search,
        style: context.appText.bodyLarge,
        decoration: InputDecoration(
          hintText: hint,
          constraints: const BoxConstraints(minHeight: AppSearchField.height),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s12,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.s4),
            child: Icon(Icons.search, size: 22, color: colors.textSecondary),
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : AppIconButton(
                  icon: Icons.close,
                  semanticLabel: widget.clearLabel!,
                  color: colors.textSecondary,
                  onPressed: () {
                    controller.clear();
                    widget.onChanged?.call('');
                  },
                ),
          border: pill(colors.borderStrong, AppBorders.hairline),
          enabledBorder: pill(colors.borderStrong, AppBorders.hairline),
          focusedBorder: pill(primary, AppBorders.emphasis),
        ),
      ),
    );
  }
}
