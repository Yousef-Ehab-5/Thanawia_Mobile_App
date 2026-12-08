import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/tokens/app_text_scale.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/design_system/widgets/app_loading.dart';
import 'package:thanawia/design_system/widgets/app_photo.dart';
import 'package:thanawia/design_system/widgets/app_price.dart';
import 'package:thanawia/design_system/widgets/app_rows.dart';
import 'package:thanawia/design_system/widgets/app_surfaces.dart';

// Teacher and center cards (design system §7.8, §7.9). They take display-ready
// values and callbacks: never a model or a repository (ADR-001). The whole
// card is one tap target with one combined screen-reader label, and demo
// listings show the "Demo" badge (D5).

/// The narrow-content rule (§7.8): a list or row card moves its photo above the
/// text when the text column would be narrower than this many dp × text scale.
const double _minTextColumn = 160;

/// Text size from which list photos shrink to 88 × 88.

double _textScale(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1);

/// The name, with the "Demo" badge inline after it when [demoLabel] is given.
class _NameLine extends StatelessWidget {
  const _NameLine({required this.name, this.demoLabel});

  final String name;
  final String? demoLabel;

  @override
  Widget build(BuildContext context) {
    final label = demoLabel;
    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(name, style: context.appText.titleMedium),
        if (label != null) AppDemoBadge(label: label),
      ],
    );
  }
}

/// A photo beside the text, or above it when the text column gets too narrow.
class _PhotoBesideText extends StatelessWidget {
  const _PhotoBesideText({
    required this.photo,
    required this.photoWidth,
    required this.photoHeight,
    required this.body,
    this.trailing,
  });

  final Widget photo;
  final double photoWidth;
  final double photoHeight;
  final Widget body;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scale = _textScale(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final trailingWidth = trailing == null ? 0 : 24 + AppSpacing.s8;
        final textWidth =
            constraints.maxWidth - photoWidth - AppSpacing.s12 - trailingWidth;
        final stacked =
            constraints.maxWidth.isFinite && textWidth < _minTextColumn * scale;
        if (stacked) {
          // The trailing chevron is dropped here: the whole card is the tap
          // target, and its width would force prices to break mid-number.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: photoHeight, child: photo),
              const SizedBox(height: AppSpacing.s12),
              body,
            ],
          );
        }
        final bodyRow = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: body),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.s8),
              trailing!,
            ],
          ],
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: photoWidth, height: photoHeight, child: photo),
            const SizedBox(width: AppSpacing.s12),
            Expanded(child: bodyRow),
          ],
        );
      },
    );
  }
}

/// A teacher card for Home: photo on top (4:3), then name, subject, area and
/// the price, which can be **anchored to the bottom** so cards in a row have
/// equal heights and their prices line up (design system §7.8).
///
/// For that, put two cards in `IntrinsicHeight` + `Row(crossAxisAlignment:
/// stretch)` and set [fillHeight]. On its own (one column), leave it `false`:
/// the card is only as tall as its content.
class AppTeacherGridCard extends StatelessWidget {
  const AppTeacherGridCard({
    this.imageUrl,
    required this.name,
    required this.subject,
    required this.semanticLabel,
    required this.onTap,
    this.areaLabel,
    this.price,
    this.demoLabel,
    this.fillHeight = false,
    super.key,
  });

  /// The photograph's web address (shown over the illustration), or null.
  final String? imageUrl;

  final String name;
  final String subject;
  final String? areaLabel;
  final AppPriceValue? price;

  /// "Demo" for demo listings; `null` otherwise.
  final String? demoLabel;
  final String semanticLabel;
  final VoidCallback? onTap;

  /// Stretch to the height the parent gives and anchor the price to the
  /// bottom edge (at least 8 dp below the text above it).
  final bool fillHeight;

  @override
  Widget build(BuildContext context) {
    final label = demoLabel;
    final price = this.price;
    final priceWidget = price == null
        ? null
        : AppPriceTag(
            amount: price.amount,
            unit: price.unit,
            semanticLabel: price.semanticLabel,
            showIcon: false,
          );
    final body = Padding(
      padding: const EdgeInsets.all(AppSpacing.s12),
      child: Column(
        mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: context.appText.titleMedium),
          const SizedBox(height: AppSpacing.s4),
          Text(
            subject,
            style: context.appText.bodyLarge.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          if (areaLabel != null) ...[
            const SizedBox(height: AppSpacing.s4),
            AppInfoRow(icon: Icons.location_on_outlined, text: areaLabel!),
          ],
          if (priceWidget != null) ...[
            const SizedBox(height: AppSpacing.s8),
            if (fillHeight)
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: priceWidget,
                ),
              )
            else
              priceWidget,
          ],
        ],
      ),
    );
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Column(
        mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppPhoto(
                  alignment: AppPhoto.portraitAlignment,
                  url: imageUrl,
                  radius: 0,
                  placeholder: AppPhotoPlaceholder(
                    icon: Icons.person_outline,
                    radius: 0,
                    seed: name,
                  ),
                ),
                if (label != null)
                  PositionedDirectional(
                    top: AppSpacing.s8,
                    start: AppSpacing.s8,
                    child: AppDemoBadge(label: label),
                  ),
              ],
            ),
          ),
          if (fillHeight) Expanded(child: body) else body,
        ],
      ),
    );
  }
}

/// A teacher card for Explore results: a square photo (112 dp; 88 dp at text
/// ≥ 130%) beside the name with an inline "Demo" badge, the subject, area and
/// mode rows, and the price. When only online classes match, give
/// [onlineLabel] and no area or mode: one "Online" row replaces both (S05
/// R-4).
class AppTeacherListCard extends StatelessWidget {
  const AppTeacherListCard({
    this.imageUrl,
    required this.name,
    required this.subject,
    required this.semanticLabel,
    required this.onTap,
    this.areaLabel,
    this.modeLabel,
    this.onlineLabel,
    this.price,
    this.demoLabel,
    super.key,
  });

  /// The photograph's web address (shown over the illustration), or null.
  final String? imageUrl;

  final String name;
  final String subject;
  final String? areaLabel;
  final String? modeLabel;

  /// "Online": shown as the only meta row when just online classes match.
  final String? onlineLabel;
  final AppPriceValue? price;
  final String? demoLabel;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final size = AppTextScale.isLarge(context) ? 88.0 : 112.0;
    final price = this.price;
    return AppCard(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: _PhotoBesideText(
        photo: AppPhoto(
          alignment: AppPhoto.portraitAlignment,
          url: imageUrl,
          placeholder: AppPhotoPlaceholder(
            icon: Icons.person_outline,
            seed: name,
          ),
        ),
        photoWidth: size,
        photoHeight: size,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _NameLine(name: name, demoLabel: demoLabel),
            const SizedBox(height: AppSpacing.s4),
            Text(
              subject,
              style: context.appText.bodyLarge.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            if (onlineLabel != null)
              AppInfoRow(icon: Icons.laptop_outlined, text: onlineLabel!)
            else ...[
              if (areaLabel != null)
                AppInfoRow(icon: Icons.location_on_outlined, text: areaLabel!),
              if (modeLabel != null)
                AppInfoRow(icon: Icons.laptop_outlined, text: modeLabel!),
            ],
            if (price != null) ...[
              const SizedBox(height: AppSpacing.s4),
              AppPriceTag(
                amount: price.amount,
                unit: price.unit,
                semanticLabel: price.semanticLabel,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A teacher row on the center profile: a small photo (88 × 64), the name with
/// "Demo", the subject, the price at this branch, and a chevron (design system
/// §7.8). `price` is `null` when no price is verified: the line is omitted
/// (T-4).
class AppTeacherRowCard extends StatelessWidget {
  const AppTeacherRowCard({
    this.imageUrl,
    required this.name,
    required this.subject,
    required this.semanticLabel,
    required this.onTap,
    this.price,
    this.demoLabel,
    super.key,
  });

  /// The photograph's web address (shown over the illustration), or null.
  final String? imageUrl;

  final String name;
  final String subject;
  final AppPriceValue? price;
  final String? demoLabel;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final price = this.price;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.s8),
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: _PhotoBesideText(
        photo: AppPhoto(
          alignment: AppPhoto.portraitAlignment,
          url: imageUrl,
          radius: AppRadii.small,
          placeholder: AppPhotoPlaceholder(
            icon: Icons.person_outline,
            iconSize: 24,
            radius: AppRadii.small,
            seed: name,
          ),
        ),
        photoWidth: 88,
        photoHeight: 64,
        trailing: ExcludeSemantics(
          child: Icon(
            Icons.chevron_right,
            color: context.appColors.textPrimary,
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _NameLine(name: name, demoLabel: demoLabel),
            Text(
              subject,
              style: context.appText.bodyLarge.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            if (price != null)
              AppPriceTag(
                amount: price.amount,
                unit: price.unit,
                semanticLabel: price.semanticLabel,
              ),
          ],
        ),
      ),
    );
  }
}

/// A center card for Home: a wide cover (3:1), the name, and the branch line
/// ("Shoubra branch · 2 branches") with a pin (design system §7.9).
class AppCenterCoverCard extends StatelessWidget {
  const AppCenterCoverCard({
    this.imageUrl,
    this.logoUrl,
    required this.name,
    required this.branchLine,
    required this.semanticLabel,
    required this.onTap,
    this.demoLabel,
    super.key,
  });

  /// The photograph's web address (shown over the illustration), or null.
  final String? imageUrl;

  /// The logo, shown whole when there is no photograph.
  final String? logoUrl;

  final String name;
  final String branchLine;
  final String? demoLabel;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = demoLabel;
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppPhoto(
                  url: imageUrl ?? logoUrl,
                  whole: imageUrl == null && logoUrl != null,
                  radius: 0,
                  placeholder: AppPhotoPlaceholder(
                    icon: Icons.apartment_outlined,
                    radius: 0,
                    seed: name,
                  ),
                ),
                if (label != null)
                  PositionedDirectional(
                    top: AppSpacing.s8,
                    start: AppSpacing.s8,
                    child: AppDemoBadge(label: label),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: context.appText.titleMedium),
                const SizedBox(height: AppSpacing.s4),
                AppInfoRow(icon: Icons.location_on_outlined, text: branchLine),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A center card for Explore results: a square cover beside the name with
/// "Demo", the area, the branch count and a short subjects line (design system
/// §7.9, S05 §4.6).
class AppCenterListCard extends StatelessWidget {
  const AppCenterListCard({
    this.imageUrl,
    this.logoUrl,
    required this.name,
    required this.areaLabel,
    required this.branchCountLabel,
    required this.semanticLabel,
    required this.onTap,
    this.subjectsLine,
    this.demoLabel,
    super.key,
  });

  /// The photograph's web address (shown over the illustration), or null.
  final String? imageUrl;

  /// The logo, shown whole when there is no photograph.
  final String? logoUrl;

  final String name;
  final String areaLabel;
  final String branchCountLabel;
  final String? subjectsLine;
  final String? demoLabel;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final size = AppTextScale.isLarge(context) ? 88.0 : 112.0;
    return AppCard(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: _PhotoBesideText(
        photo: AppPhoto(
          url: imageUrl ?? logoUrl,
          whole: imageUrl == null && logoUrl != null,
          placeholder: AppPhotoPlaceholder(
            icon: Icons.apartment_outlined,
            seed: name,
          ),
        ),
        photoWidth: size,
        photoHeight: size,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _NameLine(name: name, demoLabel: demoLabel),
            const SizedBox(height: AppSpacing.s4),
            AppInfoRow(icon: Icons.location_on_outlined, text: areaLabel),
            AppInfoRow(icon: Icons.apartment_outlined, text: branchCountLabel),
            if (subjectsLine != null) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(
                subjectsLine!,
                style: context.appText.bodyMedium.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Skeleton shaped like [AppTeacherGridCard], for loading (S04 §6.1).
class AppTeacherGridCardSkeleton extends StatelessWidget {
  const AppTeacherGridCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: 4 / 3, child: AppSkeleton(radius: 0)),
          Padding(
            padding: EdgeInsets.all(AppSpacing.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton(width: 96, height: 18),
                SizedBox(height: AppSpacing.s8),
                AppSkeleton(width: 64),
                SizedBox(height: AppSpacing.s8),
                AppSkeleton(width: 120),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Skeleton shaped like [AppTeacherListCard] and [AppCenterListCard].
class AppListCardSkeleton extends StatelessWidget {
  const AppListCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final size = AppTextScale.isLarge(context) ? 88.0 : 112.0;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: size,
            child: const AppSkeleton(height: double.infinity, radius: 12),
          ),
          const SizedBox(width: AppSpacing.s12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton(width: 120, height: 18),
                SizedBox(height: AppSpacing.s8),
                AppSkeleton(width: 80),
                SizedBox(height: AppSpacing.s8),
                AppSkeleton(width: 140),
                SizedBox(height: AppSpacing.s8),
                AppSkeleton(width: 100),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Skeleton shaped like [AppCenterCoverCard].
class AppCoverCardSkeleton extends StatelessWidget {
  const AppCoverCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: 3, child: AppSkeleton(radius: 0)),
          Padding(
            padding: EdgeInsets.all(AppSpacing.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton(width: 160, height: 18),
                SizedBox(height: AppSpacing.s8),
                AppSkeleton(width: 120),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
