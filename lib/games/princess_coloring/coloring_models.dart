import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A single closed vector region in normalized `[0..1, 0..1]` canvas space.
///
/// Regions are painted in list order (back-to-front) and hit-tested in reverse
/// order (front-to-back) so tapping a small detail like a crown gem or dress
/// sash always selects the topmost region.
class ColoringRegion {
  const ColoringRegion({
    required this.id,
    required this.pathBuilder,
    this.defaultColor = Colors.white,
    this.strokeWidth = 2.6,
    this.drawOutline = true,
  });

  final String id;
  final Path Function(Size size) pathBuilder;
  final Color defaultColor;
  final double strokeWidth;
  final bool drawOutline;
}

/// Decorative non-filled line art drawn cleanly on top of regions (eyes,
/// smiles, eyelashes, dress pleats, brick lines, sparkles).
class ColoringDetailLine {
  const ColoringDetailLine({
    required this.pathBuilder,
    this.strokeWidth = 2.2,
    this.filled = false,
  });

  final Path Function(Size size) pathBuilder;
  final double strokeWidth;
  final bool filled;
}

class ColoringPageTemplate {
  const ColoringPageTemplate({
    required this.id,
    required this.title,
    required this.emoji,
    required this.category,
    required this.regions,
    this.details = const [],
  });

  final String id;
  final String title;
  final String emoji;
  final String category;
  final List<ColoringRegion> regions;
  final List<ColoringDetailLine> details;
}

class RegionFill {
  const RegionFill({
    required this.color,
    this.glitter = false,
  });

  final Color color;
  final bool glitter;
}

class ColoringStroke {
  ColoringStroke({
    required this.points,
    required this.color,
    required this.widthFactor,
    this.regionId,
    this.glitter = false,
  });

  /// Normalized `[0..1, 0..1]` points so strokes scale across screen sizes.
  final List<Offset> points;
  final Color color;
  final double widthFactor;
  final String? regionId;
  final bool glitter;
}

class ColoringSticker {
  const ColoringSticker({
    required this.normalizedPos,
    required this.emoji,
    required this.sizeFactor,
  });

  final Offset normalizedPos;
  final String emoji;
  final double sizeFactor;
}

/// Pure normalized geometry helpers for crafting crisp fairy-tale illustrations.
class ShapeBuilders {
  ShapeBuilders._();

  static Path rect(double l, double t, double w, double h, {double r = 0}) {
    return _scaledRect(l, t, w, h, r: r)(const Size(1, 1));
  }

  static Path Function(Size) rrect(
    double l,
    double t,
    double w,
    double h, {
    double radius = 0.0,
  }) =>
      _scaledRect(l, t, w, h, r: radius);

  static Path Function(Size) _scaledRect(
    double l,
    double t,
    double w,
    double h, {
    double r = 0,
  }) {
    return (Size s) {
      final rect = Rect.fromLTWH(l * s.width, t * s.height, w * s.width, h * s.height);
      if (r <= 0) return Path()..addRect(rect);
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(r * s.shortestSide)),
        );
    };
  }

  static Path Function(Size) oval(
    double cx,
    double cy,
    double rx,
    double ry,
  ) {
    return (Size s) {
      return Path()
        ..addOval(
          Rect.fromCenter(
            center: Offset(cx * s.width, cy * s.height),
            width: rx * 2 * s.width,
            height: ry * 2 * s.height,
          ),
        );
    };
  }

  static Path Function(Size) circle(double cx, double cy, double r) {
    return (Size s) {
      final rad = r * s.shortestSide;
      return Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset(cx * s.width, cy * s.height),
            radius: rad,
          ),
        );
    };
  }

  static Path Function(Size) polygon(List<(double, double)> pts) {
    return (Size s) {
      final path = Path();
      if (pts.isEmpty) return path;
      path.moveTo(pts.first.$1 * s.width, pts.first.$2 * s.height);
      for (var i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].$1 * s.width, pts[i].$2 * s.height);
      }
      path.close();
      return path;
    };
  }

  static Path Function(Size) star(
    double cx,
    double cy,
    double outerR, {
    double innerRatio = 0.44,
    int points = 5,
  }) {
    return (Size s) {
      final path = Path();
      final rOut = outerR * s.shortestSide;
      final rIn = rOut * innerRatio;
      final ox = cx * s.width;
      final oy = cy * s.height;
      for (var i = 0; i < points * 2; i++) {
        final rad = i.isEven ? rOut : rIn;
        final a = -math.pi / 2 + i * math.pi / points;
        final x = ox + math.cos(a) * rad;
        final y = oy + math.sin(a) * rad;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      return path;
    };
  }

  static Path Function(Size) heart(double cx, double cy, double scale) {
    return (Size s) {
      final x = cx * s.width;
      final y = cy * s.height;
      final r = scale * s.shortestSide;
      final path = Path()
        ..moveTo(x, y + r * 0.85)
        ..cubicTo(
          x - r * 1.15,
          y + r * 0.2,
          x - r * 1.1,
          y - r * 0.75,
          x,
          y - r * 0.25,
        )
        ..cubicTo(
          x + r * 1.1,
          y - r * 0.75,
          x + r * 1.15,
          y + r * 0.2,
          x,
          y + r * 0.85,
        )
        ..close();
      return path;
    };
  }

  static Path Function(Size) cloud(double cx, double cy, double scale) {
    return (Size s) {
      final x = cx * s.width;
      final y = cy * s.height;
      final r = scale * s.shortestSide;
      final p = Path()
        ..addOval(Rect.fromCircle(center: Offset(x, y), radius: r * 0.55));
      final left = Path()
        ..addOval(
          Rect.fromCircle(center: Offset(x - r * 0.52, y + r * 0.14), radius: r * 0.40),
        );
      final right = Path()
        ..addOval(
          Rect.fromCircle(center: Offset(x + r * 0.52, y + r * 0.14), radius: r * 0.40),
        );
      final base = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              x - r * 0.62,
              y + r * 0.08,
              x + r * 0.62,
              y + r * 0.54,
            ),
            Radius.circular(r * 0.22),
          ),
        );
      return Path.combine(
        PathOperation.union,
        Path.combine(PathOperation.union, p, left),
        Path.combine(PathOperation.union, right, base),
      );
    };
  }

  static Path Function(Size) crown(double cx, double cy, double w, double h) {
    return (Size s) {
      final x = cx * s.width;
      final y = cy * s.height;
      final hw = w * 0.5 * s.width;
      final hh = h * 0.5 * s.height;
      return Path()
        ..moveTo(x - hw, y + hh)
        ..lineTo(x - hw * 1.08, y - hh * 0.55)
        ..lineTo(x - hw * 0.45, y + hh * 0.05)
        ..lineTo(x, y - hh)
        ..lineTo(x + hw * 0.45, y + hh * 0.05)
        ..lineTo(x + hw * 1.08, y - hh * 0.55)
        ..lineTo(x + hw, y + hh)
        ..close();
    };
  }

  static Path Function(Size) arch(double l, double t, double w, double h) {
    return (Size s) {
      final left = l * s.width;
      final top = t * s.height;
      final width = w * s.width;
      final height = h * s.height;
      final r = width * 0.5;
      return Path()
        ..moveTo(left, top + height)
        ..lineTo(left, top + r)
        ..arcToPoint(
          Offset(left + width, top + r),
          radius: Radius.circular(r),
        )
        ..lineTo(left + width, top + height)
        ..close();
    };
  }

  static Path Function(Size) petal(
    double cx,
    double cy,
    double rx,
    double ry,
    double angleRad,
  ) {
    return (Size s) {
      final p = Path()
        ..addOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: rx * 2 * s.width,
            height: ry * 2 * s.height,
          ),
        );
      final m = Matrix4.identity()
        ..translateByDouble(cx * s.width, cy * s.height, 0, 1)
        ..rotateZ(angleRad);
      return p.transform(m.storage);
    };
  }

  static Path Function(Size) linePath(List<(double, double)> pts) {
    return (Size s) {
      final p = Path();
      if (pts.isEmpty) return p;
      p.moveTo(pts.first.$1 * s.width, pts.first.$2 * s.height);
      for (var i = 1; i < pts.length; i++) {
        p.lineTo(pts[i].$1 * s.width, pts[i].$2 * s.height);
      }
      return p;
    };
  }

  static Path Function(Size) smile(double cx, double cy, double w, double dip) {
    return (Size s) {
      final x = cx * s.width;
      final y = cy * s.height;
      final hw = w * 0.5 * s.width;
      return Path()
        ..moveTo(x - hw, y)
        ..quadraticBezierTo(x, y + dip * s.height, x + hw, y);
    };
  }

  static Path Function(Size) rainbowBand(
    double cx,
    double cy,
    double outerR,
    double innerR,
  ) {
    return (Size s) {
      final ox = cx * s.width;
      final oy = cy * s.height;
      final ro = outerR * s.shortestSide;
      final ri = innerR * s.shortestSide;
      return Path()
        ..moveTo(ox - ro, oy)
        ..arcTo(
          Rect.fromCircle(center: Offset(ox, oy), radius: ro),
          math.pi,
          math.pi,
          false,
        )
        ..lineTo(ox + ri, oy)
        ..arcTo(
          Rect.fromCircle(center: Offset(ox, oy), radius: ri),
          0,
          -math.pi,
          false,
        )
        ..close();
    };
  }
}
