import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/storage.dart';
import 'coloring_models.dart';

enum PrincessTheme {
  princess('Prinsesse', '👑'),
  fairy('Fe', '🧚'),
  unicorn('Enhjørning', '🦄'),
  clean('Ren tegning', '✏️');

  const PrincessTheme(this.label, this.emoji);
  final String label;
  final String emoji;
}

enum PrincessPropKind {
  crown('Krone', '👑'),
  tiara('Diadem', '💎'),
  fairyWings('Vinger', '🦋'),
  unicornHorn('Horn', '🦄'),
  magicWand('Tryllestav', '🪄'),
  heartRibbon('Sløjfe', '🎀');

  const PrincessPropKind(this.label, this.emoji);
  final String label;
  final String emoji;

  static PrincessPropKind fromName(String? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return PrincessPropKind.crown;
  }
}

enum PrincessFrameStyle {
  none('Ingen'),
  royalMirror('Eventyr'),
  castleArch('Slot'),
  flowerWreath('Blomster');

  const PrincessFrameStyle(this.label);
  final String label;

  static PrincessFrameStyle fromName(String? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return PrincessFrameStyle.none;
  }
}

/// A draggable, resizable, rotatable colorable vector prop placed on top of a
/// photo coloring page (crown, tiara, fairy wings, unicorn horn, wand, bow).
class PrincessProp {
  const PrincessProp({
    required this.id,
    required this.kind,
    required this.cx,
    required this.cy,
    this.scale = 1.0,
    this.rotation = 0.0,
  });

  final String id;
  final PrincessPropKind kind;
  final double cx;
  final double cy;
  final double scale;
  final double rotation;

  PrincessProp copyWith({
    double? cx,
    double? cy,
    double? scale,
    double? rotation,
  }) {
    return PrincessProp(
      id: id,
      kind: kind,
      cx: (cx ?? this.cx).clamp(0.05, 0.95),
      cy: (cy ?? this.cy).clamp(0.05, 0.95),
      scale: (scale ?? this.scale).clamp(0.45, 2.2),
      rotation: rotation ?? this.rotation,
    );
  }

  Map<String, Object> toJson() => {
        'id': id,
        'k': kind.name,
        'x': _r4(cx),
        'y': _r4(cy),
        's': _r4(scale),
        'r': _r4(rotation),
      };

  static PrincessProp? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = raw['id'];
    final x = raw['x'];
    final y = raw['y'];
    if (id is! String || x is! num || y is! num) return null;
    return PrincessProp(
      id: id,
      kind: PrincessPropKind.fromName(raw['k'] as String?),
      cx: x.toDouble().clamp(0.05, 0.95),
      cy: y.toDouble().clamp(0.05, 0.95),
      scale: ((raw['s'] as num?)?.toDouble() ?? 1.0).clamp(0.45, 2.2),
      rotation: (raw['r'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// One closed polygon region (with optional inner holes) traced from a photo
/// in normalized `[0..1]` space. Rendered with `PathFillType.evenOdd` so an
/// enclosing region never paints over or hides regions inside it.
class PhotoPolygonRegion {
  const PhotoPolygonRegion({
    required this.id,
    this.points = const [],
    this.loops = const [],
    this.pixelArea = 0,
  });

  final String id;

  /// Legacy single-loop `[x0, y0, ...]` (kept for backward compatibility).
  final List<double> points;

  /// Multi-loop `[outerLoop, hole1, hole2, ...]`, each `[x0, y0, ...]`.
  final List<List<double>> loops;
  final int pixelArea;

  List<List<double>> get effectiveLoops =>
      loops.isNotEmpty ? loops : (points.length >= 6 ? [points] : const []);

  Map<String, Object> toJson() => {
        'id': id,
        'loops': effectiveLoops,
        'area': pixelArea,
      };

  static PhotoPolygonRegion? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = raw['id'];
    if (id is! String) return null;

    final rawLoops = raw['loops'];
    if (rawLoops is List && rawLoops.isNotEmpty) {
      final parsedLoops = <List<double>>[];
      for (final item in rawLoops) {
        if (item is List && item.length >= 6) {
          parsedLoops.add([for (final v in item) (v as num).toDouble()]);
        }
      }
      if (parsedLoops.isEmpty) return null;
      return PhotoPolygonRegion(
        id: id,
        loops: parsedLoops,
        pixelArea: (raw['area'] as num?)?.toInt() ?? 0,
      );
    }

    final pts = raw['pts'];
    if (pts is! List || pts.length < 6) return null;
    final parsed = [for (final v in pts) (v as num).toDouble()];
    return PhotoPolygonRegion(
      id: id,
      loops: [parsed],
      pixelArea: (raw['area'] as num?)?.toInt() ?? 0,
    );
  }
}

/// One open interior detail line extracted from a photo (eyes, smile, etc.).
class PhotoDetailStroke {
  const PhotoDetailStroke({
    required this.points,
    this.strokeWidth = 1.7,
  });

  final List<double> points;
  final double strokeWidth;

  Map<String, Object> toJson() => {
        'pts': points,
        'w': strokeWidth,
      };

  static PhotoDetailStroke? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final pts = raw['pts'];
    if (pts is! List || pts.length < 4) return null;
    return PhotoDetailStroke(
      points: [for (final v in pts) (v as num).toDouble()],
      strokeWidth: (raw['w'] as num?)?.toDouble() ?? 1.7,
    );
  }
}

/// Output returned by the `ndarray` Wasm worker (or fallback engine).
class PhotoTraceResult {
  const PhotoTraceResult({
    required this.regions,
    required this.details,
    required this.engine,
  });

  final List<PhotoPolygonRegion> regions;
  final List<PhotoDetailStroke> details;
  final String engine;

  static PhotoTraceResult fromJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawRegions = decoded['regions'] as List? ?? const [];
    final rawDetails = decoded['details'] as List? ?? const [];
    return PhotoTraceResult(
      regions: [
        for (final r in rawRegions) ?PhotoPolygonRegion.fromJson(r),
      ],
      details: [
        for (final d in rawDetails) ?PhotoDetailStroke.fromJson(d),
      ],
      engine: (decoded['engine'] as String?) ?? 'ndarray-wasm',
    );
  }
}

/// Serializable custom coloring page created from a photo + princessification.
class CustomPhotoTemplateSpec {
  const CustomPhotoTemplateSpec({
    required this.id,
    required this.title,
    required this.emoji,
    required this.regions,
    required this.details,
    required this.props,
    required this.frame,
    required this.createdAtMs,
    this.engine = 'ndarray-wasm',
  });

  final String id;
  final String title;
  final String emoji;
  final List<PhotoPolygonRegion> regions;
  final List<PhotoDetailStroke> details;
  final List<PrincessProp> props;
  final PrincessFrameStyle frame;
  final int createdAtMs;
  final String engine;

  Map<String, Object> toJson() => {
        'v': 1,
        'id': id,
        'title': title,
        'emoji': emoji,
        'regions': [for (final r in regions) r.toJson()],
        'details': [for (final d in details) d.toJson()],
        'props': [for (final p in props) p.toJson()],
        'frame': frame.name,
        'ts': createdAtMs,
        'engine': engine,
      };

  static CustomPhotoTemplateSpec? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = raw['id'];
    final title = raw['title'];
    if (id is! String || title is! String) return null;
    final rawRegions = raw['regions'] as List? ?? const [];
    final rawDetails = raw['details'] as List? ?? const [];
    final rawProps = raw['props'] as List? ?? const [];

    final parsedRegions = <PhotoPolygonRegion>[
      for (final r in rawRegions) ?PhotoPolygonRegion.fromJson(r),
    ];
    if (parsedRegions.isEmpty) return null;

    return CustomPhotoTemplateSpec(
      id: id,
      title: title,
      emoji: (raw['emoji'] as String?) ?? '📸',
      regions: parsedRegions,
      details: [
        for (final d in rawDetails) ?PhotoDetailStroke.fromJson(d),
      ],
      props: [
        for (final p in rawProps) ?PrincessProp.fromJson(p),
      ],
      frame: PrincessFrameStyle.fromName(raw['frame'] as String?),
      createdAtMs: (raw['ts'] as num?)?.toInt() ?? 0,
      engine: (raw['engine'] as String?) ?? 'ndarray-wasm',
    );
  }

  /// Hydrates this custom photo spec into a genuine [ColoringPageTemplate]
  /// so gradients, all 8 fill patterns, brush clipping, zoom, stickers, undo,
  /// and PNG export work identically to the 12 built-in pages!
  ColoringPageTemplate toColoringPageTemplate() {
    final outRegions = <ColoringRegion>[
      // Solid white backing so every single pixel is cleanly tappable.
      ColoringRegion(
        id: 'photo_canvas_bg',
        pathBuilder: ShapeBuilders.rrect(0, 0, 1, 1),
        drawOutline: false,
      ),
    ];
    final outDetails = <ColoringDetailLine>[];

    // 1. Traced simplified photo regions (sorted largest-to-smallest, with
    //    evenOdd holes preserved so enclosing regions never erase inner ones!).
    for (final poly in regions) {
      final loops = poly.effectiveLoops;
      if (loops.isEmpty) continue;
      outRegions.add(
        ColoringRegion(
          id: poly.id,
          pathBuilder: _smoothMultiLoopPolygonBuilder(loops),
          strokeWidth: 1.95,
        ),
      );
    }

    // 2. Crisp interior Sobel/XDoG detail lines (eyes, smile, whiskers) drawn
    //    above the photo regions and BEHIND any royal frame / princess props!
    for (final line in details) {
      final pts = line.points;
      if (pts.length < 4) continue;
      outDetails.add(
        ColoringDetailLine(
          pathBuilder: _smoothOpenLineBuilder(pts),
          strokeWidth: line.strokeWidth,
          behindOverlay: true,
        ),
      );
    }

    // 3. Optional colorable royal frame border (overlay layer).
    final overlayRegions = <ColoringRegion>[];
    _appendFrame(frame, overlayRegions, outDetails);

    // 4. Colorable princessification vector props layered cleanly on top!
    for (final prop in props) {
      _appendProp(prop, overlayRegions, outDetails);
    }

    for (final r in overlayRegions) {
      outRegions.add(
        ColoringRegion(
          id: r.id,
          pathBuilder: r.pathBuilder,
          defaultColor: r.defaultColor,
          strokeWidth: r.strokeWidth,
          drawOutline: r.drawOutline,
          isOverlay: true,
        ),
      );
    }

    return ColoringPageTemplate(
      id: id,
      title: title,
      emoji: emoji,
      category: CustomPhotoStore.categoryName,
      regions: outRegions,
      details: outDetails,
    );
  }

  static List<PrincessProp> defaultPropsForTheme(PrincessTheme theme) {
    switch (theme) {
      case PrincessTheme.princess:
        return const [
          PrincessProp(
            id: 'prop_crown_1',
            kind: PrincessPropKind.crown,
            cx: 0.50,
            cy: 0.16,
            scale: 1.0,
          ),
        ];
      case PrincessTheme.fairy:
        return const [
          PrincessProp(
            id: 'prop_wings_1',
            kind: PrincessPropKind.fairyWings,
            cx: 0.50,
            cy: 0.52,
            scale: 1.05,
          ),
          PrincessProp(
            id: 'prop_tiara_1',
            kind: PrincessPropKind.tiara,
            cx: 0.50,
            cy: 0.17,
            scale: 0.92,
          ),
        ];
      case PrincessTheme.unicorn:
        return const [
          PrincessProp(
            id: 'prop_horn_1',
            kind: PrincessPropKind.unicornHorn,
            cx: 0.50,
            cy: 0.16,
            scale: 1.0,
          ),
          PrincessProp(
            id: 'prop_wand_1',
            kind: PrincessPropKind.magicWand,
            cx: 0.80,
            cy: 0.72,
            scale: 0.90,
            rotation: -0.35,
          ),
        ];
      case PrincessTheme.clean:
        return const [];
    }
  }

  static PrincessFrameStyle defaultFrameForTheme(PrincessTheme theme) {
    switch (theme) {
      case PrincessTheme.princess:
        return PrincessFrameStyle.royalMirror;
      case PrincessTheme.fairy:
        return PrincessFrameStyle.flowerWreath;
      case PrincessTheme.unicorn:
        return PrincessFrameStyle.castleArch;
      case PrincessTheme.clean:
        return PrincessFrameStyle.none;
    }
  }
}

/// Manages persistence of custom photo templates in [PlayBoxStorage].
class CustomPhotoStore {
  CustomPhotoStore._();

  static const categoryName = 'Mine fotos';
  static const _storageKey = 'prinsesse_custom_templates_v1';
  static const maxTemplates = 8;

  static List<CustomPhotoTemplateSpec> loadAll() {
    final raw = PlayBoxStorage.instance.getString(_storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final item in decoded) ?CustomPhotoTemplateSpec.fromJson(item),
      ];
    } catch (_) {
      return [];
    }
  }

  static void saveAll(List<CustomPhotoTemplateSpec> items) {
    final trimmed = items.length > maxTemplates
        ? items.sublist(0, maxTemplates)
        : items;
    PlayBoxStorage.instance.setString(
      _storageKey,
      jsonEncode([for (final item in trimmed) item.toJson()]),
    );
  }

  static List<CustomPhotoTemplateSpec> addAndPersist(
    CustomPhotoTemplateSpec spec,
  ) {
    final current = loadAll();
    current.removeWhere((e) => e.id == spec.id);
    current.insert(0, spec);
    if (current.length > maxTemplates) {
      final removed = current.sublist(maxTemplates);
      for (final old in removed) {
        PlayBoxStorage.instance.setString('prinsesse_page_${old.id}', '');
      }
      current.removeRange(maxTemplates, current.length);
    }
    saveAll(current);
    return current;
  }

  static List<CustomPhotoTemplateSpec> deleteAndPersist(String id) {
    final current = loadAll()..removeWhere((e) => e.id == id);
    PlayBoxStorage.instance.setString('prinsesse_page_$id', '');
    saveAll(current);
    return current;
  }
}

double _r4(double v) => (v * 10000).round() / 10000.0;

Path Function(Size) _smoothMultiLoopPolygonBuilder(List<List<double>> loops) {
  return (Size s) {
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final flat in loops) {
      final count = flat.length ~/ 2;
      if (count < 3) continue;

      double x(int i) => flat[(i % count) * 2] * s.width;
      double y(int i) => flat[(i % count) * 2 + 1] * s.height;

      final startMidX = (x(count - 1) + x(0)) * 0.5;
      final startMidY = (y(count - 1) + y(0)) * 0.5;
      path.moveTo(startMidX, startMidY);
      for (var i = 0; i < count; i++) {
        final cx = x(i);
        final cy = y(i);
        final nx = x(i + 1);
        final ny = y(i + 1);
        path.quadraticBezierTo(cx, cy, (cx + nx) * 0.5, (cy + ny) * 0.5);
      }
      path.close();
    }
    return path;
  };
}

Path Function(Size) _smoothOpenLineBuilder(List<double> flat) {
  return (Size s) {
    final path = Path();
    final count = flat.length ~/ 2;
    if (count < 2) return path;

    double x(int i) => flat[i * 2] * s.width;
    double y(int i) => flat[i * 2 + 1] * s.height;

    path.moveTo(x(0), y(0));
    if (count == 2) {
      path.lineTo(x(1), y(1));
      return path;
    }
    for (var i = 1; i < count - 1; i++) {
      final mx = (x(i) + x(i + 1)) * 0.5;
      final my = (y(i) + y(i + 1)) * 0.5;
      path.quadraticBezierTo(x(i), y(i), mx, my);
    }
    path.lineTo(x(count - 1), y(count - 1));
    return path;
  };
}

Path Function(Size) _transformed(
  Path Function(Size) base,
  PrincessProp prop,
) {
  return (Size s) {
    final raw = base(s);
    final m = Matrix4.identity()
      ..translateByDouble(prop.cx * s.width, prop.cy * s.height, 0, 1)
      ..rotateZ(prop.rotation)
      ..scaleByDouble(prop.scale, prop.scale, 1, 1);
    return raw.transform(m.storage);
  };
}

void _appendProp(
  PrincessProp prop,
  List<ColoringRegion> regions,
  List<ColoringDetailLine> details,
) {
  final p = prop.id;
  switch (prop.kind) {
    case PrincessPropKind.crown:
      regions.addAll([
        ColoringRegion(
          id: '${p}_body',
          pathBuilder: _transformed(
            ShapeBuilders.ornateCrown(0, 0, 0.30, 0.16),
            prop,
          ),
          strokeWidth: 2.6,
        ),
        ColoringRegion(
          id: '${p}_band',
          pathBuilder: _transformed(
            ShapeBuilders.rrect(-0.138, 0.048, 0.276, 0.036, radius: 0.015),
            prop,
          ),
          strokeWidth: 2.2,
        ),
        ColoringRegion(
          id: '${p}_gem_c',
          pathBuilder: _transformed(
            ShapeBuilders.diamond(0, 0.012, 0.022, 0.028),
            prop,
          ),
          strokeWidth: 1.9,
        ),
        ColoringRegion(
          id: '${p}_gem_l',
          pathBuilder: _transformed(
            ShapeBuilders.circle(-0.075, 0.028, 0.016),
            prop,
          ),
          strokeWidth: 1.8,
        ),
        ColoringRegion(
          id: '${p}_gem_r',
          pathBuilder: _transformed(
            ShapeBuilders.circle(0.075, 0.028, 0.016),
            prop,
          ),
          strokeWidth: 1.8,
        ),
        ColoringRegion(
          id: '${p}_tip_c',
          pathBuilder: _transformed(
            ShapeBuilders.circle(0, -0.088, 0.015),
            prop,
          ),
          strokeWidth: 1.8,
        ),
        ColoringRegion(
          id: '${p}_tip_l',
          pathBuilder: _transformed(
            ShapeBuilders.circle(-0.078, -0.060, 0.012),
            prop,
          ),
          strokeWidth: 1.7,
        ),
        ColoringRegion(
          id: '${p}_tip_r',
          pathBuilder: _transformed(
            ShapeBuilders.circle(0.078, -0.060, 0.012),
            prop,
          ),
          strokeWidth: 1.7,
        ),
      ]);
      details.addAll([
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.star(-0.18, -0.05, 0.020, points: 4, innerRatio: 0.26),
            prop,
          ),
          strokeWidth: 1.5,
        ),
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.star(0.18, -0.05, 0.020, points: 4, innerRatio: 0.26),
            prop,
          ),
          strokeWidth: 1.5,
        ),
      ]);

    case PrincessPropKind.tiara:
      regions.addAll([
        ColoringRegion(
          id: '${p}_arch',
          pathBuilder: _transformed(
            (Size s) {
              final w = s.width;
              final h = s.height;
              return Path()
                ..moveTo(-0.16 * w, 0.045 * h)
                ..quadraticBezierTo(-0.09 * w, -0.065 * h, 0, -0.085 * h)
                ..quadraticBezierTo(0.09 * w, -0.065 * h, 0.16 * w, 0.045 * h)
                ..quadraticBezierTo(0, 0.018 * h, -0.16 * w, 0.045 * h)
                ..close();
            },
            prop,
          ),
          strokeWidth: 2.5,
        ),
        ColoringRegion(
          id: '${p}_heart',
          pathBuilder: _transformed(ShapeBuilders.heart(0, -0.032, 0.032), prop),
          strokeWidth: 2.0,
        ),
        ColoringRegion(
          id: '${p}_drop_l',
          pathBuilder: _transformed(
            ShapeBuilders.teardrop(-0.075, -0.008, 0.015, 0.024, angleRad: -0.35),
            prop,
          ),
          strokeWidth: 1.8,
        ),
        ColoringRegion(
          id: '${p}_drop_r',
          pathBuilder: _transformed(
            ShapeBuilders.teardrop(0.075, -0.008, 0.015, 0.024, angleRad: 0.35),
            prop,
          ),
          strokeWidth: 1.8,
        ),
      ]);

    case PrincessPropKind.fairyWings:
      regions.addAll([
        ColoringRegion(
          id: '${p}_ul',
          pathBuilder: _transformed(
            ShapeBuilders.fairyWing(
              attachX: -0.08,
              attachY: -0.02,
              spanX: 0.34,
              spanY: 0.22,
              isUpper: true,
              isRight: false,
            ),
            prop,
          ),
          strokeWidth: 2.5,
        ),
        ColoringRegion(
          id: '${p}_ur',
          pathBuilder: _transformed(
            ShapeBuilders.fairyWing(
              attachX: 0.08,
              attachY: -0.02,
              spanX: 0.34,
              spanY: 0.22,
              isUpper: true,
              isRight: true,
            ),
            prop,
          ),
          strokeWidth: 2.5,
        ),
        ColoringRegion(
          id: '${p}_ll',
          pathBuilder: _transformed(
            ShapeBuilders.fairyWing(
              attachX: -0.08,
              attachY: 0.02,
              spanX: 0.26,
              spanY: 0.20,
              isUpper: false,
              isRight: false,
            ),
            prop,
          ),
          strokeWidth: 2.4,
        ),
        ColoringRegion(
          id: '${p}_lr',
          pathBuilder: _transformed(
            ShapeBuilders.fairyWing(
              attachX: 0.08,
              attachY: 0.02,
              spanX: 0.26,
              spanY: 0.20,
              isUpper: false,
              isRight: true,
            ),
            prop,
          ),
          strokeWidth: 2.4,
        ),
        ColoringRegion(
          id: '${p}_spot_l',
          pathBuilder: _transformed(
            ShapeBuilders.circle(-0.28, -0.08, 0.036),
            prop,
          ),
          strokeWidth: 1.9,
        ),
        ColoringRegion(
          id: '${p}_spot_r',
          pathBuilder: _transformed(
            ShapeBuilders.circle(0.28, -0.08, 0.036),
            prop,
          ),
          strokeWidth: 1.9,
        ),
      ]);

    case PrincessPropKind.unicornHorn:
      regions.addAll([
        // Left & right cute unicorn ears
        ColoringRegion(
          id: '${p}_ear_l',
          pathBuilder: _transformed(
            ShapeBuilders.teardrop(-0.105, 0.015, 0.038, 0.068, angleRad: -0.45),
            prop,
          ),
          strokeWidth: 2.4,
        ),
        ColoringRegion(
          id: '${p}_ear_r',
          pathBuilder: _transformed(
            ShapeBuilders.teardrop(0.105, 0.015, 0.038, 0.068, angleRad: 0.45),
            prop,
          ),
          strokeWidth: 2.4,
        ),
        // Spiraled unicorn horn (3 colorable bands)
        ColoringRegion(
          id: '${p}_horn',
          pathBuilder: _transformed(
            ShapeBuilders.polygon(const [
              (0.0, -0.145),
              (0.042, 0.040),
              (-0.042, 0.040),
            ]),
            prop,
          ),
          strokeWidth: 2.5,
        ),
        // Flower headband
        ColoringRegion(
          id: '${p}_fl_l',
          pathBuilder: _transformed(ShapeBuilders.flower(-0.065, 0.045, 0.034), prop),
          strokeWidth: 2.0,
        ),
        ColoringRegion(
          id: '${p}_fl_c',
          pathBuilder: _transformed(ShapeBuilders.flower(0.0, 0.048, 0.038), prop),
          strokeWidth: 2.0,
        ),
        ColoringRegion(
          id: '${p}_fl_r',
          pathBuilder: _transformed(ShapeBuilders.flower(0.065, 0.045, 0.034), prop),
          strokeWidth: 2.0,
        ),
      ]);
      // Horn spiral stripes
      details.addAll([
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.linePath(const [(-0.029, -0.005), (0.025, -0.025)]),
            prop,
          ),
          strokeWidth: 1.9,
        ),
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.linePath(const [(-0.020, -0.052), (0.016, -0.070)]),
            prop,
          ),
          strokeWidth: 1.9,
        ),
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.linePath(const [(-0.011, -0.095), (0.009, -0.108)]),
            prop,
          ),
          strokeWidth: 1.8,
        ),
      ]);

    case PrincessPropKind.magicWand:
      regions.addAll([
        ColoringRegion(
          id: '${p}_stick',
          pathBuilder: _transformed(
            ShapeBuilders.rrect(-0.013, -0.01, 0.026, 0.21, radius: 0.012),
            prop,
          ),
          strokeWidth: 2.3,
        ),
        ColoringRegion(
          id: '${p}_star',
          pathBuilder: _transformed(
            ShapeBuilders.star(0, -0.055, 0.088, innerRatio: 0.44),
            prop,
          ),
          strokeWidth: 2.5,
        ),
        ColoringRegion(
          id: '${p}_gem',
          pathBuilder: _transformed(
            ShapeBuilders.heart(0, -0.052, 0.028),
            prop,
          ),
          strokeWidth: 1.8,
        ),
      ]);
      details.addAll([
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.star(-0.10, -0.11, 0.020, points: 4, innerRatio: 0.25),
            prop,
          ),
          strokeWidth: 1.5,
        ),
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.star(0.10, -0.10, 0.018, points: 4, innerRatio: 0.25),
            prop,
          ),
          strokeWidth: 1.5,
        ),
      ]);

    case PrincessPropKind.heartRibbon:
      regions.addAll([
        ColoringRegion(
          id: '${p}_loop_l',
          pathBuilder: _transformed(
            ShapeBuilders.teardrop(-0.072, -0.004, 0.042, 0.068, angleRad: -math.pi / 2),
            prop,
          ),
          strokeWidth: 2.4,
        ),
        ColoringRegion(
          id: '${p}_loop_r',
          pathBuilder: _transformed(
            ShapeBuilders.teardrop(0.072, -0.004, 0.042, 0.068, angleRad: math.pi / 2),
            prop,
          ),
          strokeWidth: 2.4,
        ),
        ColoringRegion(
          id: '${p}_tail_l',
          pathBuilder: _transformed(
            ShapeBuilders.polygon(const [
              (-0.018, 0.015),
              (-0.075, 0.115),
              (-0.032, 0.098),
              (-0.012, 0.120),
            ]),
            prop,
          ),
          strokeWidth: 2.1,
        ),
        ColoringRegion(
          id: '${p}_tail_r',
          pathBuilder: _transformed(
            ShapeBuilders.polygon(const [
              (0.018, 0.015),
              (0.075, 0.115),
              (0.032, 0.098),
              (0.012, 0.120),
            ]),
            prop,
          ),
          strokeWidth: 2.1,
        ),
        ColoringRegion(
          id: '${p}_knot',
          pathBuilder: _transformed(
            ShapeBuilders.heart(0, 0.002, 0.034),
            prop,
          ),
          strokeWidth: 2.2,
        ),
      ]);
  }
}

void _appendFrame(
  PrincessFrameStyle frame,
  List<ColoringRegion> regions,
  List<ColoringDetailLine> details,
) {
  switch (frame) {
    case PrincessFrameStyle.none:
      return;

    case PrincessFrameStyle.royalMirror:
      // Colorable outer royal mat with a rounded-rect window punched out via
      // evenOdd (avoids Skia PathOps differences across Skwasm / CanvasKit).
      regions.add(
        ColoringRegion(
          id: 'frame_royal_border',
          pathBuilder: (Size s) {
            return Path()
              ..fillType = PathFillType.evenOdd
              ..addRect(Offset.zero & s)
              ..addRRect(
                RRect.fromRectAndRadius(
                  Rect.fromLTRB(
                    0.065 * s.width,
                    0.065 * s.height,
                    0.935 * s.width,
                    0.935 * s.height,
                  ),
                  Radius.circular(0.12 * s.shortestSide),
                ),
              );
          },
          strokeWidth: 2.6,
        ),
      );
      // Four corner hearts + side stars to color!
      for (final (id, cx, cy) in const [
        ('frame_heart_tl', 0.085, 0.085),
        ('frame_heart_tr', 0.915, 0.085),
        ('frame_heart_bl', 0.085, 0.915),
        ('frame_heart_br', 0.915, 0.915),
      ]) {
        regions.add(
          ColoringRegion(
            id: id,
            pathBuilder: ShapeBuilders.heart(cx, cy, 0.042),
            strokeWidth: 2.1,
          ),
        );
      }
      for (final (id, cx, cy) in const [
        ('frame_star_l', 0.038, 0.50),
        ('frame_star_r', 0.962, 0.50),
        ('frame_star_b', 0.50, 0.962),
      ]) {
        regions.add(
          ColoringRegion(
            id: id,
            pathBuilder: ShapeBuilders.star(cx, cy, 0.028),
            strokeWidth: 1.9,
          ),
        );
      }

    case PrincessFrameStyle.castleArch:
      regions.add(
        ColoringRegion(
          id: 'frame_castle_arch',
          pathBuilder: (Size s) {
            final inner = ShapeBuilders.arch(
              0.075,
              0.055,
              0.85,
              0.885,
              pointed: true,
            )(s);
            return Path()
              ..fillType = PathFillType.evenOdd
              ..addRect(Offset.zero & s)
              ..addPath(inner, Offset.zero);
          },
          strokeWidth: 2.6,
        ),
      );
      regions.addAll([
        ColoringRegion(
          id: 'frame_cloud_tl',
          pathBuilder: ShapeBuilders.cloud(0.13, 0.11, 0.075),
          strokeWidth: 2.1,
        ),
        ColoringRegion(
          id: 'frame_cloud_tr',
          pathBuilder: ShapeBuilders.cloud(0.87, 0.11, 0.075),
          strokeWidth: 2.1,
        ),
        ColoringRegion(
          id: 'frame_star_bl',
          pathBuilder: ShapeBuilders.star(0.08, 0.91, 0.042),
          strokeWidth: 2.0,
        ),
        ColoringRegion(
          id: 'frame_star_br',
          pathBuilder: ShapeBuilders.star(0.92, 0.91, 0.042),
          strokeWidth: 2.0,
        ),
      ]);

    case PrincessFrameStyle.flowerWreath:
      // Corner floral garlands & floating butterflies — leaves the middle open.
      for (final (id, cx, cy, r) in const [
        ('frame_fl_tl', 0.095, 0.095, 0.056),
        ('frame_fl_tr', 0.905, 0.095, 0.056),
        ('frame_fl_bl', 0.095, 0.905, 0.056),
        ('frame_fl_br', 0.905, 0.905, 0.056),
        ('frame_fl_ml', 0.06, 0.22, 0.036),
        ('frame_fl_mr', 0.94, 0.22, 0.036),
        ('frame_fl_bl2', 0.22, 0.94, 0.036),
        ('frame_fl_br2', 0.78, 0.94, 0.036),
      ]) {
        regions.add(
          ColoringRegion(
            id: id,
            pathBuilder: ShapeBuilders.flower(cx, cy, r),
            strokeWidth: 2.1,
          ),
        );
        regions.add(
          ColoringRegion(
            id: '${id}_c',
            pathBuilder: ShapeBuilders.circle(cx, cy, r * 0.34),
            strokeWidth: 1.7,
          ),
        );
      }
      details.addAll([
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.star(0.22, 0.06, 0.022, points: 4, innerRatio: 0.28),
          strokeWidth: 1.5,
        ),
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.star(0.78, 0.06, 0.022, points: 4, innerRatio: 0.28),
          strokeWidth: 1.5,
        ),
      ]);
  }
}
