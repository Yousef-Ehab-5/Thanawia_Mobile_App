import 'package:flutter/material.dart';
import 'package:simple_icons/simple_icons.dart';
import 'package:thanawia/data/models/teacher_link.dart';

/// The logo of a teacher's link, in one fixed box so every row lines up. It is
/// decoration: the link's name is always written beside it.
///
/// Logos come from Simple Icons, in the theme's icon colour (Brand Identity
/// V1.0). The library has no Microsoft Teams logo, so Teams has a plain meeting
/// icon.
class LinkBrandIcon extends StatelessWidget {
  const LinkBrandIcon(this.brand, {super.key});

  final LinkBrand brand;

  static const double _box = 24;

  /// A brand glyph fills its square; a Material icon has air around it.
  static const double _logo = 20;

  static (IconData, double) glyph(LinkBrand brand) => switch (brand) {
    LinkBrand.facebook => (SimpleIcons.facebook, _logo),
    LinkBrand.whatsapp => (SimpleIcons.whatsapp, _logo),
    LinkBrand.instagram => (SimpleIcons.instagram, _logo),
    LinkBrand.youtube => (SimpleIcons.youtube, _logo),
    LinkBrand.tiktok => (SimpleIcons.tiktok, _logo),
    LinkBrand.telegram => (SimpleIcons.telegram, _logo),
    LinkBrand.googleClassroom => (SimpleIcons.googleclassroom, _logo),
    LinkBrand.moodle => (SimpleIcons.moodle, _logo),
    LinkBrand.zoom => (SimpleIcons.zoom, _logo),
    LinkBrand.microsoftTeams => (Icons.groups_outlined, _box),
    LinkBrand.website => (Icons.language, _box),
    LinkBrand.learningPlatform => (Icons.school_outlined, _box),
    LinkBrand.other => (Icons.link, _box),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, size) = glyph(brand);
    return SizedBox.square(
      dimension: _box,
      child: Center(child: Icon(icon, size: size)),
    );
  }
}
