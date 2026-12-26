import 'dart:convert';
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
    this.strokeWidth = 2.4,
    this.drawOutline = true,
    this.isOverlay = false,
  });

  final String id;
  final Path Function(Size size) pathBuilder;
  final Color defaultColor;
  final double strokeWidth;
  final bool drawOutline;

  /// When true (e.g., royal frames & princess props placed on top of a photo),
  /// painted after [ColoringDetailLine]s that have `behindOverlay: true`.
  final bool isOverlay;
}

/// Decorative non-filled (or filled ink/highlight) line art drawn cleanly on
/// top of regions (expressive eyes, lashes, lace, pleats, gemstone facets,
/// hair strands, castle masonry, wing veins).
class ColoringDetailLine {
  const ColoringDetailLine({
    required this.pathBuilder,
    this.strokeWidth = 1.9,
    this.filled = false,
    this.color,
    this.behindOverlay = false,
  });

  final Path Function(Size size) pathBuilder;
  final double strokeWidth;
  final bool filled;
  final Color? color;
  final bool behindOverlay;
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

/// A selectable gradient swatch in the coloring palette.
/// Every flood fill uses a rich multi-stop gradient (either a silky 3-stop
/// tonal gradient or a magical multi-hue fantasy gradient).
class GradientSwatch {
  const GradientSwatch({
    required this.colors,
    this.begin = Alignment.topLeft,
    this.end = Alignment.bottomRight,
    this.isFantasy = false,
  });

  /// Creates a lush, dimensional 3-stop tonal satin gradient from a base hue.
  factory GradientSwatch.tonal(Color base) {
    final hsl = HSLColor.fromColor(base);
    final light = hsl
        .withLightness((hsl.lightness + 0.17).clamp(0.12, 0.97))
        .withHue((hsl.hue - 7 + 360) % 360)
        .toColor();
    final deep = hsl
        .withLightness((hsl.lightness - 0.14).clamp(0.06, 0.88))
        .withSaturation((hsl.saturation + 0.08).clamp(0.0, 1.0))
        .withHue((hsl.hue + 9) % 360)
        .toColor();
    return GradientSwatch(colors: [light, base, deep]);
  }

  final List<Color> colors;
  final Alignment begin;
  final Alignment end;
  final bool isFantasy;

  Color get primaryColor => colors[colors.length ~/ 2];
}

enum FillPattern {
  silk('Silke', Icons.water_drop_rounded),
  glitter('Glimmer', Icons.auto_awesome_rounded),
  hearts('Hjerter', Icons.favorite_rounded),
  polka('Prikker', Icons.blur_on_rounded),
  stripes('Striber', Icons.texture_rounded),
  stars('Stjerner', Icons.star_rounded),
  scales('Skæl', Icons.waves_rounded),
  diamonds('Ruder', Icons.diamond_rounded);

  const FillPattern(this.label, this.icon);
  final String label;
  final IconData icon;

  static FillPattern fromName(String? name) {
    for (final p in values) {
      if (p.name == name) return p;
    }
    return FillPattern.silk;
  }
}

class RegionFill {
  const RegionFill({
    required this.colors,
    this.begin = Alignment.topLeft,
    this.end = Alignment.bottomRight,
    this.pattern = FillPattern.silk,
  });

  final List<Color> colors;
  final Alignment begin;
  final Alignment end;
  final FillPattern pattern;

  Map<String, Object> toJson() => {
        'c': colors.map((c) => c.toARGB32()).toList(),
        'b': [begin.x, begin.y],
        'e': [end.x, end.y],
        'p': pattern.name,
      };

  static RegionFill? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final rawColors = raw['c'];
    if (rawColors is! List || rawColors.isEmpty) return null;
    final colors = rawColors.map((e) => Color((e as num).toInt())).toList();
    final b = raw['b'];
    final e = raw['e'];
    final begin = (b is List && b.length == 2)
        ? Alignment((b[0] as num).toDouble(), (b[1] as num).toDouble())
        : Alignment.topLeft;
    final end = (e is List && e.length == 2)
        ? Alignment((e[0] as num).toDouble(), (e[1] as num).toDouble())
        : Alignment.bottomRight;
    return RegionFill(
      colors: colors,
      begin: begin,
      end: end,
      pattern: FillPattern.fromName(raw['p'] as String?),
    );
  }
}

class ColoringStroke {
  ColoringStroke({
    required this.points,
    required this.colors,
    required this.widthFactor,
    this.regionId,
  });

  /// Normalized `[0..1, 0..1]` points so strokes scale across screen sizes.
  final List<Offset> points;
  final List<Color> colors;
  final double widthFactor;
  final String? regionId;

  Map<String, Object?> toJson() => {
        'pts': points
            .map((p) => [
                  double.parse(p.dx.toStringAsFixed(4)),
                  double.parse(p.dy.toStringAsFixed(4)),
                ])
            .toList(),
        'c': colors.map((c) => c.toARGB32()).toList(),
        'w': widthFactor,
        if (regionId != null) 'r': regionId,
      };

  static ColoringStroke? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final rawPts = raw['pts'];
    final rawColors = raw['c'];
    if (rawPts is! List || rawPts.isEmpty || rawColors is! List || rawColors.isEmpty) {
      return null;
    }
    final pts = <Offset>[];
    for (final p in rawPts) {
      if (p is List && p.length == 2) {
        pts.add(Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()));
      }
    }
    if (pts.isEmpty) return null;
    final colors = rawColors.map((e) => Color((e as num).toInt())).toList();
    return ColoringStroke(
      points: pts,
      colors: colors,
      widthFactor: (raw['w'] as num?)?.toDouble() ?? 0.022,
      regionId: raw['r'] as String?,
    );
  }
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

  Map<String, Object> toJson() => {
        'x': double.parse(normalizedPos.dx.toStringAsFixed(4)),
        'y': double.parse(normalizedPos.dy.toStringAsFixed(4)),
        'e': emoji,
        's': sizeFactor,
      };

  static ColoringSticker? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final x = raw['x'];
    final y = raw['y'];
    final emoji = raw['e'];
    if (x is! num || y is! num || emoji is! String) return null;
    return ColoringSticker(
      normalizedPos: Offset(x.toDouble(), y.toDouble()),
      emoji: emoji,
      sizeFactor: (raw['s'] as num?)?.toDouble() ?? 0.085,
    );
  }
}

class ColoringPageArtwork {
  final Map<String, RegionFill> fills = {};
  final List<ColoringStroke> strokes = [];
  final List<ColoringSticker> stickers = [];
  final List<VoidCallback> undoStack = [];

  bool get isEmpty => fills.isEmpty && strokes.isEmpty && stickers.isEmpty;

  String serialize() {
    return jsonEncode({
      'v': 1,
      'fills': {
        for (final entry in fills.entries) entry.key: entry.value.toJson(),
      },
      'strokes': strokes.map((s) => s.toJson()).toList(),
      'stickers': stickers.map((s) => s.toJson()).toList(),
    });
  }

  static ColoringPageArtwork? tryRestore(String raw) {
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      final art = ColoringPageArtwork();

      final rawFills = map['fills'];
      if (rawFills is Map<String, dynamic>) {
        for (final entry in rawFills.entries) {
          final f = RegionFill.fromJson(entry.value);
          if (f != null) art.fills[entry.key] = f;
        }
      }

      final rawStrokes = map['strokes'];
      if (rawStrokes is List) {
        for (final item in rawStrokes) {
          final s = ColoringStroke.fromJson(item);
          if (s != null) art.strokes.add(s);
        }
      }

      final rawStickers = map['stickers'];
      if (rawStickers is List) {
        for (final item in rawStickers) {
          final st = ColoringSticker.fromJson(item);
          if (st != null) art.stickers.add(st);
        }
      }
      return art;
    } catch (_) {
      return null;
    }
  }
}

/// Pure normalized geometry helpers for crafting intricate fairy-tale artwork.
class ShapeBuilders {
  ShapeBuilders._();

  static Path Function(Size) rrect(
    double l,
    double t,
    double w,
    double h, {
    double radius = 0.0,
  }) {
    return (Size s) {
      final rect =
          Rect.fromLTWH(l * s.width, t * s.height, w * s.width, h * s.height);
      if (radius <= 0) return Path()..addRect(rect);
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            rect,
            Radius.circular(radius * s.shortestSide),
          ),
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

  static Path Function(Size) diamond(
    double cx,
    double cy,
    double rx,
    double ry,
  ) {
    return polygon([
      (cx, cy - ry),
      (cx + rx, cy),
      (cx, cy + ry),
      (cx - rx, cy),
    ]);
  }

  static Path Function(Size) teardrop(
    double cx,
    double cy,
    double rx,
    double ry, {
    double angleRad = 0,
  }) {
    return (Size s) {
      final w = rx * s.width;
      final h = ry * s.height;
      final p = Path()
        ..moveTo(0, -h)
        ..cubicTo(w * 1.15, -h * 0.2, w * 1.05, h * 0.85, 0, h)
        ..cubicTo(-w * 1.05, h * 0.85, -w * 1.15, -h * 0.2, 0, -h)
        ..close();
      final m = Matrix4.identity()
        ..translateByDouble(cx * s.width, cy * s.height, 0, 1)
        ..rotateZ(angleRad);
      return p.transform(m.storage);
    };
  }

  static Path Function(Size) star(
    double cx,
    double cy,
    double outerR, {
    double innerRatio = 0.42,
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
      return Path()
        ..moveTo(x, y + r * 0.88)
        ..cubicTo(
          x - r * 1.18,
          y + r * 0.22,
          x - r * 1.12,
          y - r * 0.78,
          x,
          y - r * 0.24,
        )
        ..cubicTo(
          x + r * 1.12,
          y - r * 0.78,
          x + r * 1.18,
          y + r * 0.22,
          x,
          y + r * 0.88,
        )
        ..close();
    };
  }

  static Path Function(Size) cloud(double cx, double cy, double scale) {
    return (Size s) {
      final x = cx * s.width;
      final y = cy * s.height;
      final r = scale * s.shortestSide;
      final p = Path()
        ..addOval(Rect.fromCircle(center: Offset(x, y - r * 0.04), radius: r * 0.54));
      final left = Path()
        ..addOval(
          Rect.fromCircle(center: Offset(x - r * 0.54, y + r * 0.14), radius: r * 0.40),
        );
      final right = Path()
        ..addOval(
          Rect.fromCircle(center: Offset(x + r * 0.54, y + r * 0.14), radius: r * 0.40),
        );
      final topR = Path()
        ..addOval(
          Rect.fromCircle(center: Offset(x + r * 0.26, y - r * 0.18), radius: r * 0.34),
        );
      final base = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              x - r * 0.68,
              y + r * 0.08,
              x + r * 0.68,
              y + r * 0.54,
            ),
            Radius.circular(r * 0.24),
          ),
        );
      return Path.combine(
        PathOperation.union,
        Path.combine(
          PathOperation.union,
          Path.combine(PathOperation.union, p, left),
          right,
        ),
        Path.combine(PathOperation.union, topR, base),
      );
    };
  }

  /// Ornate 5-peak royal tiara/crown with graceful curved arches between peaks.
  static Path Function(Size) ornateCrown(
    double cx,
    double cy,
    double w,
    double h,
  ) {
    return (Size s) {
      final x = cx * s.width;
      final y = cy * s.height;
      final hw = w * 0.5 * s.width;
      final hh = h * 0.5 * s.height;
      return Path()
        ..moveTo(x - hw * 0.92, y + hh)
        ..quadraticBezierTo(x - hw * 1.10, y + hh * 0.10, x - hw * 1.05, y - hh * 0.35)
        ..quadraticBezierTo(x - hw * 0.72, y + hh * 0.25, x - hw * 0.52, y - hh * 0.68)
        ..quadraticBezierTo(x - hw * 0.25, y + hh * 0.15, x, y - hh)
        ..quadraticBezierTo(x + hw * 0.25, y + hh * 0.15, x + hw * 0.52, y - hh * 0.68)
        ..quadraticBezierTo(x + hw * 0.72, y + hh * 0.25, x + hw * 1.05, y - hh * 0.35)
        ..quadraticBezierTo(x + hw * 1.10, y + hh * 0.10, x + hw * 0.92, y + hh)
        ..quadraticBezierTo(x, y + hh * 1.14, x - hw * 0.92, y + hh)
        ..close();
    };
  }

  /// Classic 3-point crown.
  static Path Function(Size) crown(double cx, double cy, double w, double h) =>
      ornateCrown(cx, cy, w, h);

  /// Graceful gothic pointed or rounded castle arch.
  static Path Function(Size) arch(
    double l,
    double t,
    double w,
    double h, {
    bool pointed = false,
  }) {
    return (Size s) {
      final left = l * s.width;
      final top = t * s.height;
      final width = w * s.width;
      final height = h * s.height;
      if (pointed) {
        return Path()
          ..moveTo(left, top + height)
          ..lineTo(left, top + height * 0.42)
          ..quadraticBezierTo(left, top + height * 0.12, left + width * 0.5, top)
          ..quadraticBezierTo(
            left + width,
            top + height * 0.12,
            left + width,
            top + height * 0.42,
          )
          ..lineTo(left + width, top + height)
          ..close();
      }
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

  /// Scalloped royal ballgown skirt with sweeping ruffled hem!
  static Path Function(Size) scallopedGown({
    required double waistY,
    required double hemY,
    required double waistHalfW,
    required double hemHalfW,
    int scallops = 5,
    double scallopDepth = 0.028,
  }) {
    return (Size s) {
      final cx = 0.5 * s.width;
      final wy = waistY * s.height;
      final hy = hemY * s.height;
      final whw = waistHalfW * s.width;
      final hhw = hemHalfW * s.width;
      final depth = scallopDepth * s.height;

      final p = Path()
        ..moveTo(cx - whw, wy)
        ..lineTo(cx + whw, wy)
        ..cubicTo(
          cx + whw + (hhw - whw) * 0.55,
          wy + (hy - wy) * 0.35,
          cx + hhw * 0.98,
          wy + (hy - wy) * 0.72,
          cx + hhw,
          hy,
        );

      // Scalloped ruffled hem right-to-left
      final stepW = (hhw * 2) / scallops;
      for (var i = 0; i < scallops; i++) {
        final sx = cx + hhw - i * stepW;
        final ex = sx - stepW;
        final mx = (sx + ex) * 0.5;
        p.quadraticBezierTo(mx, hy + depth, ex, hy);
      }

      p.cubicTo(
        cx - hhw * 0.98,
        wy + (hy - wy) * 0.72,
        cx - whw - (hhw - whw) * 0.55,
        wy + (hy - wy) * 0.35,
        cx - whw,
        wy,
      );
      p.close();
      return p;
    };
  }

  /// Sweetheart corset bodice shape.
  static Path Function(Size) sweetheartBodice({
    required double topY,
    required double waistY,
    required double topHalfW,
    required double waistHalfW,
  }) {
    return (Size s) {
      final cx = 0.5 * s.width;
      final ty = topY * s.height;
      final wy = waistY * s.height;
      final thw = topHalfW * s.width;
      final whw = waistHalfW * s.width;
      return Path()
        ..moveTo(cx, ty + 0.018 * s.height)
        ..quadraticBezierTo(cx + thw * 0.52, ty - 0.015 * s.height, cx + thw, ty + 0.012 * s.height)
        ..quadraticBezierTo(cx + thw * 0.94, (ty + wy) * 0.55, cx + whw, wy)
        ..quadraticBezierTo(cx, wy + 0.022 * s.height, cx - whw, wy)
        ..quadraticBezierTo(cx - thw * 0.94, (ty + wy) * 0.55, cx - thw, ty + 0.012 * s.height)
        ..quadraticBezierTo(cx - thw * 0.52, ty - 0.015 * s.height, cx, ty + 0.018 * s.height)
        ..close();
    };
  }

  /// Ornate symmetrical butterfly / fairy wing (flipX: false = left, true = right).
  static Path Function(Size) fairyWing({
    required double attachX,
    required double attachY,
    required double spanX,
    required double spanY,
    required bool isUpper,
    required bool isRight,
  }) {
    return (Size s) {
      final dir = isRight ? 1.0 : -1.0;
      final ax = attachX * s.width;
      final ay = attachY * s.height;
      final sx = spanX * s.width * dir;
      final sy = spanY * s.height;

      if (isUpper) {
        return Path()
          ..moveTo(ax, ay)
          ..cubicTo(
            ax + sx * 0.35,
            ay - sy * 1.15,
            ax + sx * 1.15,
            ay - sy * 1.05,
            ax + sx,
            ay - sy * 0.15,
          )
          ..cubicTo(
            ax + sx * 0.96,
            ay + sy * 0.38,
            ax + sx * 0.42,
            ay + sy * 0.45,
            ax,
            ay + sy * 0.22,
          )
          ..close();
      } else {
        return Path()
          ..moveTo(ax, ay)
          ..cubicTo(
            ax + sx * 0.72,
            ay - sy * 0.08,
            ax + sx * 1.05,
            ay + sy * 0.42,
            ax + sx * 0.68,
            ay + sy * 0.92,
          )
          ..cubicTo(
            ax + sx * 0.35,
            ay + sy * 1.18,
            ax + sx * 0.08,
            ay + sy * 0.72,
            ax,
            ay + sy * 0.25,
          )
          ..close();
      }
    };
  }

  /// Castle battlements wall top (crenellated silhouette).
  static Path Function(Size) battlementWall(
    double l,
    double t,
    double w,
    double h, {
    int merlons = 5,
    double merlonH = 0.025,
  }) {
    return (Size s) {
      final left = l * s.width;
      final top = t * s.height;
      final width = w * s.width;
      final height = h * s.height;
      final mh = merlonH * s.height;
      final segs = merlons * 2 - 1;
      final segW = width / segs;

      final p = Path()..moveTo(left, top + height);
      p.lineTo(left, top);
      for (var i = 0; i < segs; i++) {
        final x1 = left + i * segW;
        final x2 = x1 + segW;
        final y = i.isEven ? top : top + mh;
        p.lineTo(x1, y);
        p.lineTo(x2, y);
      }
      p.lineTo(left + width, top + height);
      p.close();
      return p;
    };
  }

  /// Rosette flower with scalloped petals.
  static Path Function(Size) flower(
    double cx,
    double cy,
    double r, {
    int petals = 6,
  }) {
    return (Size s) {
      final ox = cx * s.width;
      final oy = cy * s.height;
      final rad = r * s.shortestSide;
      final p = Path();
      for (var i = 0; i < petals; i++) {
        final a1 = (i * 2 * math.pi) / petals;
        final aMid = ((i + 0.5) * 2 * math.pi) / petals;
        final a2 = ((i + 1) * 2 * math.pi) / petals;
        final p1 = Offset(ox + math.cos(a1) * rad * 0.45, oy + math.sin(a1) * rad * 0.45);
        final ctrl = Offset(ox + math.cos(aMid) * rad * 1.35, oy + math.sin(aMid) * rad * 1.35);
        final p2 = Offset(ox + math.cos(a2) * rad * 0.45, oy + math.sin(a2) * rad * 0.45);
        if (i == 0) p.moveTo(p1.dx, p1.dy);
        p.quadraticBezierTo(ctrl.dx, ctrl.dy, p2.dx, p2.dy);
      }
      p.close();
      return p;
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

  static Path Function(Size) curvePath(
    double x0,
    double y0,
    double cx,
    double cy,
    double x1,
    double y1,
  ) {
    return (Size s) => Path()
      ..moveTo(x0 * s.width, y0 * s.height)
      ..quadraticBezierTo(cx * s.width, cy * s.height, x1 * s.width, y1 * s.height);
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
