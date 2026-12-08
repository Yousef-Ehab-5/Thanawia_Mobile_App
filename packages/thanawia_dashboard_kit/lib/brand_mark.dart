import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

/// The horizontal Thanawia logo, with the dashboard's role named in text
/// beneath it. The logo follows the surface: light, or dark on Deep.
class BrandMark extends StatelessWidget {
  const BrandMark({this.subtitle, this.width = 140, super.key});

  final String? subtitle;

  /// Width of the logo (at least 96, the manual's minimum).
  final double width;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ThanawiaLogo(width: width),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            subtitle!,
            style: context.appText.label.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
