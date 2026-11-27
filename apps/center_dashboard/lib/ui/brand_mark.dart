import 'package:flutter/material.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';

/// The Thanawia mark and name, as in the student app's brand bar.
class BrandMark extends StatelessWidget {
  const BrandMark({this.subtitle, super.key});

  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          Icons.menu_book_rounded,
          color: Theme.of(context).colorScheme.primary,
          size: 32,
        ),
        const SizedBox(width: AppSpacing.s8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Thanawia', style: context.appText.titleLarge),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: context.appText.caption.copyWith(
                    color: context.appColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
