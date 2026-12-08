import 'package:flutter/material.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia_brand/thanawia_brand.dart';

/// The Thanawia symbol at the end of an account page's top bar.
class AppBarSymbol extends StatelessWidget {
  const AppBarSymbol({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: AppSpacing.s12),
    child: ThanawiaLogo.symbol(width: 40),
  );
}
