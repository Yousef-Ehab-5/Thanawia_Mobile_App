import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

/// Whether a state is informational (empty, offline, prompt) or an error.
enum AppStateTone { neutral, error }

/// How the state's action is shown.
enum AppStateActionStyle { text, tonal, primary }

/// Empty, error and offline states (design system §7.18).
///
/// - **Full** (default): an icon in a 96-dp circle, title, explanation and an
///   optional action, centered with 24-dp margins. Used when a whole screen is
///   empty, failed or offline.
/// - **Compact** ([compact] = true): the inline state card (H-7): a white card
///   with a 64-dp circle, for one section of a screen.
///
/// The [tone] colors the circle: `neutral` for empty and offline, `errorSoft`
/// with an `error` icon for errors. Text is always navy / secondary, never red,
/// so it stays readable (§1.3).
class AppStateView extends StatelessWidget {
  const AppStateView({
    required this.icon,
    required this.title,
    this.message,
    this.tone = AppStateTone.neutral,
    this.actionLabel,
    this.onAction,
    this.actionStyle = AppStateActionStyle.tonal,
    this.compact = false,
    super.key,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'An action needs both a label and a callback.',
       );

  final IconData icon;
  final String title;

  /// The explanation under the title; `null` for title-only cards (the Home
  /// section error card).
  final String? message;
  final AppStateTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final AppStateActionStyle actionStyle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isError = tone == AppStateTone.error;
    final circle = compact ? 64.0 : 96.0;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Container(
            width: circle,
            height: circle,
            decoration: BoxDecoration(
              color: isError ? colors.errorSoft : colors.neutral,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: circle / 2,
              color: isError
                  ? Theme.of(context).colorScheme.error
                  : colors.textSecondary,
            ),
          ),
        ),
        SizedBox(height: compact ? AppSpacing.s12 : AppSpacing.s16),
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: context.appText.titleMedium,
          ),
        ),
        if (message != null) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: context.appText.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
        if (actionLabel != null) ...[
          const SizedBox(height: AppSpacing.s16),
          _action(),
        ],
      ],
    );

    if (compact) {
      return AppCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: 20,
        ),
        child: SizedBox(width: double.infinity, child: content),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s24),
      child: Center(child: content),
    );
  }

  Widget _action() {
    final label = actionLabel!;
    return switch (actionStyle) {
      AppStateActionStyle.text => AppTextLink(
        label: label,
        onPressed: onAction,
      ),
      AppStateActionStyle.tonal => AppTonalButton(
        label: label,
        onPressed: onAction,
      ),
      AppStateActionStyle.primary => AppPrimaryButton(
        label: label,
        onPressed: onAction,
      ),
    };
  }
}

/// The tone of a [AppMessageBanner].
enum AppBannerTone { info, success, warning, error }

/// An inline message (design system §7.18), e.g. "You're offline. Showing
/// results saved on this device."
///
/// - **info:** `neutral` fill, `textSecondary` icon (as the offline banner in
///   S04/S05).
/// - **success / warning / error:** the soft fill of that color, a 4-dp left
///   accent and an icon in the color.
///
/// Text is always navy (never red on pink, §1.3). Announced politely when it
/// appears.
class AppMessageBanner extends StatelessWidget {
  const AppMessageBanner({
    required this.message,
    this.tone = AppBannerTone.info,
    this.icon,
    super.key,
  });

  final String message;
  final AppBannerTone tone;

  /// Defaults to an icon that matches the tone.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final scheme = Theme.of(context).colorScheme;
    final (
      Color fill,
      Color? accent,
      Color iconColor,
      IconData defaultIcon,
    ) = switch (tone) {
      AppBannerTone.info => (
        colors.neutral,
        null,
        colors.textSecondary,
        Icons.info_outline,
      ),
      AppBannerTone.success => (
        colors.successSoft,
        colors.success,
        colors.success,
        Icons.check_circle_outline,
      ),
      AppBannerTone.warning => (
        colors.warningSoft,
        colors.warning,
        colors.warning,
        Icons.warning_amber_outlined,
      ),
      AppBannerTone.error => (
        colors.errorSoft,
        scheme.error,
        scheme.error,
        Icons.error_outline,
      ),
    };

    return Semantics(
      liveRegion: true,
      container: true,
      child: ClipRRect(
        borderRadius: AppRadii.mediumAll,
        child: ColoredBox(
          color: fill,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (accent != null)
                  SizedBox(width: 4, child: ColoredBox(color: accent)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.s12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ExcludeSemantics(
                          child: Icon(
                            icon ?? defaultIcon,
                            size: 20,
                            color: iconColor,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Expanded(
                          child: Text(
                            message,
                            style: context.appText.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
