import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_radii.dart';

/// Where a teacher portrait or center cover goes (design system §6, decision
/// D6). With a [seed] (the teacher's or center's name) it shows a flat,
/// **clearly illustrated** portrait or building, always the same for the same
/// seed: these are drawings, not photographs of real people or places, so
/// nothing can be mistaken for a real teacher. Without a seed it is the neutral
/// placeholder: a `neutral` fill with a centered icon.
///
/// It fills the space its parent gives it and is hidden from screen readers
/// (the card's label names the person or center).
class AppPhotoPlaceholder extends StatelessWidget {
  const AppPhotoPlaceholder({
    required this.icon,
    this.iconSize = 32,
    this.radius = AppRadii.medium,
    this.seed,
    super.key,
  });

  /// `Icons.person_outline` for people, `Icons.apartment_outlined` for centers.
  /// It also decides what is drawn when a [seed] is given.
  final IconData icon;
  final double iconSize;

  /// Corner radius; 0 when the card clips the photo itself.
  final double radius;

  /// A name to draw an illustration for. `null` shows the neutral placeholder.
  final String? seed;

  @override
  Widget build(BuildContext context) {
    final seed = this.seed;
    if (seed != null) {
      final person = icon == Icons.person_outline;
      return ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: SizedBox.expand(
            child: CustomPaint(
              painter: person ? _PortraitPainter(seed) : _CoverPainter(seed),
            ),
          ),
        ),
      );
    }
    final colors = context.appColors;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          color: colors.neutral,
          child: SizedBox.expand(
            child: Icon(icon, size: iconSize, color: colors.textSecondary),
          ),
        ),
      ),
    );
  }
}

/// A stable number from a string (FNV-1a), so a name always draws the same.
/// A photograph from a public web address (a teacher's portrait or a center's
/// cover in Supabase Storage), drawn over the illustrated [placeholder].
///
/// The placeholder is what the student sees when there is no photograph, while
/// the photograph loads, and if it cannot be loaded (offline, deleted, blocked),
/// so a missing image never leaves a hole or an error in the layout. Only
/// `https` addresses are loaded.
class AppPhoto extends StatelessWidget {
  const AppPhoto({
    required this.placeholder,
    this.url,
    this.radius = AppRadii.medium,
    this.alignment = Alignment.center,
    this.whole = false,
    super.key,
  });

  /// Shows the whole picture on white instead of cropping it to fill: for a
  /// logo.
  final bool whole;

  /// Photographs are decoded no wider than this (pixels): enough for a full
  /// width picture on a phone, and far less memory than a camera original.
  static const int maxDecodedWidth = 1280;

  /// The crop for a person's photograph: higher than the middle, so the face
  /// stays in the upper-middle third when the shape cuts the picture (S07 §4.2).
  static const Alignment portraitAlignment = Alignment(0, -0.6);

  /// Which part of the photograph survives when it is cropped to fill.
  final Alignment alignment;

  /// The photograph's address, or `null` for none.
  final String? url;

  /// Shown when there is no photograph, while it loads, and on any error.
  final Widget placeholder;

  /// The corner radius of the photograph (match the placeholder's).
  final double radius;

  @override
  Widget build(BuildContext context) {
    final address = url;
    if (address == null || !address.startsWith('https://')) return placeholder;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.expand(
          child: Image.network(
            address,
            fit: whole ? BoxFit.contain : BoxFit.cover,
            alignment: alignment,
            cacheWidth: maxDecodedWidth,
            // A logo is often transparent and narrower than its space.
            frameBuilder: whole
                ? (context, child, frame, loadedSync) => ColoredBox(
                    color: Theme.of(context).colorScheme.surface,
                    child: child,
                  )
                : null,
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : placeholder,
            errorBuilder: (context, error, stackTrace) => placeholder,
          ),
        ),
      ),
    );
  }
}

int _hash(String seed) {
  var h = 0x811c9dc5;
  for (final unit in seed.codeUnits) {
    h = ((h ^ unit) * 0x01000193) & 0x7fffffff;
  }
  return h;
}

const List<(Color, Color)> _backgrounds = [
  (Color(0xFFDCEBFF), Color(0xFFB9D4FF)),
  (Color(0xFFE3F4EA), Color(0xFFBFE4CD)),
  (Color(0xFFFFEFD9), Color(0xFFFFD9A8)),
  (Color(0xFFEDE4FA), Color(0xFFD4C3F2)),
  (Color(0xFFFCE4EA), Color(0xFFF6C3D0)),
  (Color(0xFFDDF3F6), Color(0xFFB5E2EA)),
];

const List<Color> _skins = [
  Color(0xFFF1C9A5),
  Color(0xFFE0AC84),
  Color(0xFFC68B63),
  Color(0xFFA06A45),
  Color(0xFF7B4E32),
];

const List<Color> _hairs = [
  Color(0xFF2B1D14),
  Color(0xFF4A3322),
  Color(0xFF1F1F24),
  Color(0xFF6B4B33),
];

const List<Color> _shirts = [
  Color(0xFF2563EB),
  Color(0xFF142B4A),
  Color(0xFF0F766E),
  Color(0xFF7C3AED),
  Color(0xFFB45309),
  Color(0xFFBE185D),
];

/// A flat illustrated portrait: head, hair, shoulders and a smile on a soft
/// gradient. Variations come from the seed.
class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.seed);

  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    final h = _hash(seed);
    final bg = _backgrounds[h % _backgrounds.length];
    final skin = _skins[(h >> 3) % _skins.length];
    final hair = _hairs[(h >> 6) % _hairs.length];
    final shirt = _shirts[(h >> 9) % _shirts.length];
    final style = (h >> 12) % 4;
    final glasses = ((h >> 15) % 3) == 0;

    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bg.$1, bg.$2],
        ).createShader(rect),
    );

    // The figure is sized from the shorter side so it fits any shape.
    final u = math.min(size.width, size.height);
    final cx = size.width / 2;
    final headR = u * 0.2;
    final headC = Offset(cx, size.height * 0.5 - u * 0.04);

    // Long hair sits behind the head and shoulders.
    if (style == 1) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, headC.dy + headR * 0.7),
            width: headR * 2.5,
            height: headR * 3.0,
          ),
          Radius.circular(headR * 1.1),
        ),
        Paint()..color = hair,
      );
    }

    // Shoulders.
    final bodyTop = headC.dy + headR * 1.15;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(
        cx - u * 0.36,
        bodyTop,
        u * 0.72,
        size.height - bodyTop + u * 0.2,
      ),
      topLeft: Radius.circular(u * 0.3),
      topRight: Radius.circular(u * 0.3),
    );
    canvas.drawRRect(body, Paint()..color = shirt);
    // Collar.
    canvas.drawPath(
      Path()
        ..moveTo(cx - u * 0.09, bodyTop)
        ..lineTo(cx, bodyTop + u * 0.11)
        ..lineTo(cx + u * 0.09, bodyTop)
        ..close(),
      Paint()..color = Color.alphaBlend(const Color(0x33FFFFFF), skin),
    );

    // Neck.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, headC.dy + headR * 1.05),
          width: headR * 0.8,
          height: headR * 0.7,
        ),
        Radius.circular(headR * 0.2),
      ),
      Paint()..color = Color.alphaBlend(const Color(0x22000000), skin),
    );

    // Bun behind the head.
    if (style == 2) {
      canvas.drawCircle(
        Offset(cx, headC.dy - headR * 1.05),
        headR * 0.42,
        Paint()..color = hair,
      );
    }

    // Head.
    canvas.drawCircle(headC, headR, Paint()..color = skin);

    // Hair on top.
    final hairPaint = Paint()..color = hair;
    if (style != 3) {
      final cap = Path()
        ..addArc(
          Rect.fromCircle(center: headC, radius: headR * 1.04),
          math.pi * 1.02,
          math.pi * 0.96,
        )
        ..quadraticBezierTo(
          headC.dx + headR * 0.2,
          headC.dy - headR * 0.35,
          headC.dx - headR * 1.0,
          headC.dy - headR * 0.12,
        )
        ..close();
      canvas.drawPath(cap, hairPaint);
    } else {
      // Short, neat hair with a side part.
      canvas.drawArc(
        Rect.fromCircle(center: headC, radius: headR * 1.05),
        math.pi * 1.05,
        math.pi * 0.9,
        true,
        hairPaint,
      );
    }

    // Face.
    final feature = Paint()..color = const Color(0xFF2B1D14);
    final eyeY = headC.dy + headR * 0.02;
    final eyeDx = headR * 0.38;
    canvas.drawCircle(Offset(cx - eyeDx, eyeY), headR * 0.075, feature);
    canvas.drawCircle(Offset(cx + eyeDx, eyeY), headR * 0.075, feature);
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, headC.dy + headR * 0.36),
        width: headR * 0.62,
        height: headR * 0.4,
      ),
      0.15,
      math.pi - 0.3,
      false,
      Paint()
        ..color = const Color(0xFF2B1D14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, headR * 0.07)
        ..strokeCap = StrokeCap.round,
    );
    if (glasses) {
      final frame = Paint()
        ..color = const Color(0xFF142B4A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, headR * 0.07);
      canvas.drawCircle(Offset(cx - eyeDx, eyeY), headR * 0.27, frame);
      canvas.drawCircle(Offset(cx + eyeDx, eyeY), headR * 0.27, frame);
      canvas.drawLine(
        Offset(cx - eyeDx + headR * 0.27, eyeY),
        Offset(cx + eyeDx - headR * 0.27, eyeY),
        frame,
      );
    }
  }

  @override
  bool shouldRepaint(_PortraitPainter old) => old.seed != seed;
}

const List<Color> _walls = [
  Color(0xFF2563EB),
  Color(0xFF0F766E),
  Color(0xFF7C3AED),
  Color(0xFFB45309),
  Color(0xFF142B4A),
];

/// A flat illustrated center: a building with windows and a door, a few trees
/// and a path, under a soft sky. Variations come from the seed.
class _CoverPainter extends CustomPainter {
  _CoverPainter(this.seed);

  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    final h = _hash(seed);
    final sky = _backgrounds[h % _backgrounds.length];
    final wall = _walls[(h >> 4) % _walls.length];
    final floors = 2 + (h >> 8) % 2;
    final cols = 3 + (h >> 10) % 2;

    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sky.$1, sky.$2],
        ).createShader(rect),
    );

    final w = size.width;
    final ground = size.height * 0.82;

    // Soft clouds.
    final cloud = Paint()..color = const Color(0x66FFFFFF);
    canvas.drawOval(
      Rect.fromLTWH(w * 0.08, size.height * 0.14, w * 0.18, size.height * 0.1),
      cloud,
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.7, size.height * 0.22, w * 0.2, size.height * 0.09),
      cloud,
    );

    // A smaller building behind.
    final back = Color.alphaBlend(const Color(0x55FFFFFF), wall);
    canvas.drawRect(
      Rect.fromLTWH(
        w * 0.12,
        ground - size.height * 0.4,
        w * 0.2,
        size.height * 0.4,
      ),
      Paint()..color = back,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        w * 0.7,
        ground - size.height * 0.34,
        w * 0.18,
        size.height * 0.34,
      ),
      Paint()..color = back,
    );

    // The main building.
    final bw = w * 0.4;
    final bh = size.height * (0.5 + floors * 0.04);
    final left = w * 0.3;
    final top = ground - bh;
    final main = Rect.fromLTWH(left, top, bw, bh);
    canvas.drawRect(main, Paint()..color = wall);
    // Roof band and a sign.
    canvas.drawRect(
      Rect.fromLTWH(
        left - w * 0.01,
        top - size.height * 0.04,
        bw + w * 0.02,
        size.height * 0.05,
      ),
      Paint()..color = Color.alphaBlend(const Color(0x33000000), wall),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          left + bw * 0.25,
          top + size.height * 0.035,
          bw * 0.5,
          size.height * 0.05,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xE6FFFFFF),
    );
    // Windows.
    final window = Paint()..color = const Color(0xFFEAF3FF);
    final glow = Paint()..color = const Color(0xFFFFE9A8);
    final gapX = bw / (cols + 1);
    final rows = floors;
    final areaTop = top + size.height * 0.13;
    final areaH = bh - size.height * 0.13 - size.height * 0.16;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final ww = gapX * 0.55;
        final wh = areaH / rows * 0.6;
        final x = left + gapX * (c + 1) - ww / 2;
        final y = areaTop + areaH / rows * r + (areaH / rows - wh) / 2;
        final lit = (h >> (c + r * 4)) % 3 == 0;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, ww, wh),
            const Radius.circular(2),
          ),
          lit ? glow : window,
        );
      }
    }
    // Door.
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(
          left + bw / 2 - bw * 0.07,
          ground - size.height * 0.15,
          bw * 0.14,
          size.height * 0.15,
        ),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFFEAF3FF),
    );

    // Ground and path.
    canvas.drawRect(
      Rect.fromLTWH(0, ground, w, size.height - ground),
      Paint()..color = const Color(0xFF9AD2A7),
    );
    canvas.drawPath(
      Path()
        ..moveTo(left + bw / 2 - bw * 0.06, ground)
        ..lineTo(left + bw / 2 + bw * 0.06, ground)
        ..lineTo(left + bw / 2 + bw * 0.2, size.height)
        ..lineTo(left + bw / 2 - bw * 0.2, size.height)
        ..close(),
      Paint()..color = const Color(0xFFF3E6C9),
    );

    // Trees.
    void tree(double x, double scale) {
      final trunk = Paint()..color = const Color(0xFF7B5A3C);
      final crown = Paint()..color = const Color(0xFF3F9B63);
      final t = size.height * 0.16 * scale;
      canvas.drawRect(
        Rect.fromLTWH(x - t * 0.07, ground - t * 0.5, t * 0.14, t * 0.55),
        trunk,
      );
      canvas.drawCircle(Offset(x, ground - t * 0.8), t * 0.42, crown);
    }

    tree(w * 0.2, 1.1);
    tree(w * 0.82, 1.0);
    tree(w * 0.1, 0.8);
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.seed != seed;
}
