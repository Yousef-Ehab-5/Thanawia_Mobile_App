import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';
import 'package:thanawia/design_system/widgets/app_detail_bar.dart';

/// A page above the tabs: the detail bar (back + title), a centered scrolling
/// body at the readable width, and an optional bar fixed at the bottom.
class AppPage extends StatelessWidget {
  const AppPage({
    required this.title,
    required this.onBack,
    required this.children,
    this.backLabel = 'Back',
    this.bottom,
    this.trailing,
    this.onRefresh,
    super.key,
  });

  final String title;
  final String backLabel;
  final VoidCallback onBack;
  final List<Widget> children;
  final Widget? bottom;
  final Widget? trailing;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.s8,
        AppSpacing.pageMargin,
        AppSpacing.sectionGap,
      ),
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppDetailBar(
              backLabel: backLabel,
              onBack: onBack,
              title: title,
              trailing: trailing,
            ),
            Expanded(
              child: onRefresh == null
                  ? list
                  : RefreshIndicator(onRefresh: onRefresh!, child: list),
            ),
            ?bottom,
          ],
        ),
      ),
    );
  }
}

/// A big page heading used inside [AppPage] and tab pages.
class AppHeading extends StatelessWidget {
  const AppHeading(this.text, {this.subtitle, super.key});

  final String text;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(text, style: context.appText.display),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.s4),
          Text(
            subtitle!,
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// A selectable card (radio behavior): a primary border and a check when
/// [selected]; dimmed when not [enabled]. One tap target with one label.
class AppSelectCard extends StatelessWidget {
  const AppSelectCard({
    required this.child,
    required this.selected,
    required this.onTap,
    this.enabled = true,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: enabled,
      label: semanticLabel,
      onTap: enabled ? onTap : null,
      child: Material(
        color: selected ? colors.primarySoft : Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.mediumAll,
          side: BorderSide(
            color: selected ? primary : colors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: AppRadii.mediumAll,
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: AppSpacing.s12),
                  child: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 22,
                    color: !enabled
                        ? colors.textDisabled
                        : (selected ? primary : colors.textSecondary),
                  ),
                ),
                Expanded(
                  child: Opacity(opacity: enabled ? 1 : 0.7, child: child),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A label on the left and its value on the right; both wrap at large text.
class AppKeyValue extends StatelessWidget {
  const AppKeyValue(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final labelText = Text(
      label,
      style: context.appText.bodyMedium.copyWith(
        color: context.appColors.textSecondary,
      ),
    );
    // Values start-aligned: a long value wraps like a table cell instead of a
    // ragged right edge (seen on the booking review). Large text stacks the
    // label above the value so neither column is squeezed.
    final valueText = Text(value, style: context.appText.labelLarge);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: AppTextScale.isLarge(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [labelText, const SizedBox(height: 2), valueText],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: labelText),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(flex: 3, child: valueText),
                ],
              ),
      ),
    );
  }
}
