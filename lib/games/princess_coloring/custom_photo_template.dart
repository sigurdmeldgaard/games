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

enum PrincessBackgroundScene {
  castle('Eventyr-slot', '🏰'),
  meadow('Blomster-eng', '🌸'),
  rainbow('Regnbue-skyer', '🌈'),
  plain('Hvidt papir', '📄');

  const PrincessBackgroundScene(this.label, this.emoji);
  final String label;
  final String emoji;

  static PrincessBackgroundScene fromName(String? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return PrincessBackgroundScene.castle;
  }
}

/// Compact 478-landmark Face Mesh subset extracted on-device by MediaPipe
/// FaceLandmarker for clean storybook eyes, brows, rosy cheeks, dainty nose,
/// colorable lips, and tilted auto-crown placement.
class StorybookFaceData {
  const StorybookFaceData({
    this.lBrow = const [],
    this.rBrow = const [],
    this.lEye = const [],
    this.rEye = const [],
    this.lIris,
    this.rIris,
    this.noseTip,
    this.noseL,
    this.noseR,
    this.lCheek,
    this.rCheek,
    this.outerLips = const [],
    this.innerLips = const [],
    this.foreheadTop,
    this.templeL,
    this.templeR,
    this.eyeOuterL,
    this.eyeOuterR,
  });

  final List<double> lBrow;
  final List<double> rBrow;
  final List<double> lEye;
  final List<double> rEye;
  final (double, double)? lIris;
  final (double, double)? rIris;
  final (double, double)? noseTip;
  final (double, double)? noseL;
  final (double, double)? noseR;
  final (double, double)? lCheek;
  final (double, double)? rCheek;
  final List<double> outerLips;
  final List<double> innerLips;
  final (double, double)? foreheadTop;
  final (double, double)? templeL;
  final (double, double)? templeR;
  final (double, double)? eyeOuterL;
  final (double, double)? eyeOuterR;

  double get headAngle {
    if (eyeOuterL != null && eyeOuterR != null) {
      final dx = eyeOuterR!.$1 - eyeOuterL!.$1;
      final dy = eyeOuterR!.$2 - eyeOuterL!.$2;
      if (dx.abs() > 0.01) {
        return math.atan2(dy, dx).clamp(-0.45, 0.45);
      }
    }
    return 0.0;
  }

  double get faceWidth {
    if (templeL != null && templeR != null) {
      return (templeR!.$1 - templeL!.$1).abs().clamp(0.10, 0.55);
    }
    if (eyeOuterL != null && eyeOuterR != null) {
      return ((eyeOuterR!.$1 - eyeOuterL!.$1).abs() * 1.9).clamp(0.10, 0.55);
    }
    return 0.22;
  }

  /// Auto-placed crown/tiara/horn anchor sitting gently above the forehead
  /// and matching head tilt and face width.
  ({double cx, double cy, double scale, double rotation}) get crownPlacement {
    final top = foreheadTop;
    if (top == null) {
      return (cx: 0.50, cy: 0.16, scale: 1.0, rotation: 0.0);
    }
    final fw = faceWidth;
    final ang = headAngle;
    final offset = fw * 0.48;
    return (
      cx: (top.$1 + math.sin(ang) * offset).clamp(0.12, 0.88),
      cy: (top.$2 - math.cos(ang) * offset).clamp(0.08, 0.52),
      scale: (fw / 0.21).clamp(0.55, 1.35),
      rotation: ang,
    );
  }

  Map<String, Object?> toJson() => {
        if (lBrow.isNotEmpty) 'lBrow': lBrow,
        if (rBrow.isNotEmpty) 'rBrow': rBrow,
        if (lEye.isNotEmpty) 'lEye': lEye,
        if (rEye.isNotEmpty) 'rEye': rEye,
        if (lIris != null) 'lIris': [_r4(lIris!.$1), _r4(lIris!.$2)],
        if (rIris != null) 'rIris': [_r4(rIris!.$1), _r4(rIris!.$2)],
        if (noseTip != null) 'noseTip': [_r4(noseTip!.$1), _r4(noseTip!.$2)],
        if (noseL != null) 'noseL': [_r4(noseL!.$1), _r4(noseL!.$2)],
        if (noseR != null) 'noseR': [_r4(noseR!.$1), _r4(noseR!.$2)],
        if (lCheek != null) 'lCheek': [_r4(lCheek!.$1), _r4(lCheek!.$2)],
        if (rCheek != null) 'rCheek': [_r4(rCheek!.$1), _r4(rCheek!.$2)],
        if (outerLips.isNotEmpty) 'outerLips': outerLips,
        if (innerLips.isNotEmpty) 'innerLips': innerLips,
        if (foreheadTop != null)
          'foreheadTop': [_r4(foreheadTop!.$1), _r4(foreheadTop!.$2)],
        if (templeL != null) 'templeL': [_r4(templeL!.$1), _r4(templeL!.$2)],
        if (templeR != null) 'templeR': [_r4(templeR!.$1), _r4(templeR!.$2)],
        if (eyeOuterL != null)
          'eyeOuterL': [_r4(eyeOuterL!.$1), _r4(eyeOuterL!.$2)],
        if (eyeOuterR != null)
          'eyeOuterR': [_r4(eyeOuterR!.$1), _r4(eyeOuterR!.$2)],
      };

  static StorybookFaceData? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    List<double> flat(String key) {
      final v = raw[key];
      if (v is! List) return const [];
      return [for (final n in v) (n as num).toDouble()];
    }

    (double, double)? pt(String key) {
      final v = raw[key];
      if (v is! List || v.length < 2) return null;
      return ((v[0] as num).toDouble(), (v[1] as num).toDouble());
    }

    final data = StorybookFaceData(
      lBrow: flat('lBrow'),
      rBrow: flat('rBrow'),
      lEye: flat('lEye'),
      rEye: flat('rEye'),
      lIris: pt('lIris'),
      rIris: pt('rIris'),
      noseTip: pt('noseTip'),
      noseL: pt('noseL'),
      noseR: pt('noseR'),
      lCheek: pt('lCheek'),
      rCheek: pt('rCheek'),
      outerLips: flat('outerLips'),
      innerLips: flat('innerLips'),
      foreheadTop: pt('foreheadTop'),
      templeL: pt('templeL'),
      templeR: pt('templeR'),
      eyeOuterL: pt('eyeOuterL'),
      eyeOuterR: pt('eyeOuterR'),
    );
    if (data.lEye.isEmpty && data.rEye.isEmpty && data.foreheadTop == null) {
      return null;
    }
    return data;
  }
}

/// Compact body pose anchors extracted on-device by MediaPipe PoseLandmarker
/// for auto-placing fairy wings behind shoulders and wands near hands.
class PoseAnchors {
  const PoseAnchors({
    this.lShoulder,
    this.rShoulder,
    this.lElbow,
    this.rElbow,
    this.lWrist,
    this.rWrist,
    this.lHip,
    this.rHip,
  });

  /// `(x, y, visibility)` normalized to `[0..1]`.
  final (double, double, double)? lShoulder;
  final (double, double, double)? rShoulder;
  final (double, double, double)? lElbow;
  final (double, double, double)? rElbow;
  final (double, double, double)? lWrist;
  final (double, double, double)? rWrist;
  final (double, double, double)? lHip;
  final (double, double, double)? rHip;

  ({double cx, double cy, double scale, double rotation})? get wingsPlacement {
    final ls = lShoulder;
    final rs = rShoulder;
    if (ls == null || rs == null || ls.$3 < 0.25 || rs.$3 < 0.25) return null;
    final midX = (ls.$1 + rs.$1) * 0.5;
    final midY = (ls.$2 + rs.$2) * 0.5;
    final dx = ls.$1 - rs.$1;
    final dy = ls.$2 - rs.$2;
    final shW = math.sqrt(dx * dx + dy * dy);
    return (
      cx: midX.clamp(0.18, 0.82),
      cy: (midY + 0.04).clamp(0.24, 0.78),
      scale: ((shW * 1.18) / 0.34).clamp(0.68, 1.48),
      rotation: 0.0,
    );
  }

  ({double cx, double cy, double scale, double rotation})? get wandPlacement {
    bool valid((double, double, double)? p) =>
        p != null &&
        p.$3 >= 0.35 &&
        p.$1 >= 0.08 &&
        p.$1 <= 0.92 &&
        p.$2 >= 0.18 &&
        p.$2 <= 0.90;

    if (valid(rWrist)) {
      return (
        cx: (rWrist!.$1 - 0.05).clamp(0.10, 0.90),
        cy: (rWrist!.$2 - 0.06).clamp(0.14, 0.86),
        scale: 0.82,
        rotation: -0.35,
      );
    }
    if (valid(lWrist)) {
      return (
        cx: (lWrist!.$1 + 0.05).clamp(0.10, 0.90),
        cy: (lWrist!.$2 - 0.06).clamp(0.14, 0.86),
        scale: 0.82,
        rotation: 0.35,
      );
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        if (lShoulder != null)
          'lShoulder': [_r4(lShoulder!.$1), _r4(lShoulder!.$2), _r4(lShoulder!.$3)],
        if (rShoulder != null)
          'rShoulder': [_r4(rShoulder!.$1), _r4(rShoulder!.$2), _r4(rShoulder!.$3)],
        if (lElbow != null)
          'lElbow': [_r4(lElbow!.$1), _r4(lElbow!.$2), _r4(lElbow!.$3)],
        if (rElbow != null)
          'rElbow': [_r4(rElbow!.$1), _r4(rElbow!.$2), _r4(rElbow!.$3)],
        if (lWrist != null)
          'lWrist': [_r4(lWrist!.$1), _r4(lWrist!.$2), _r4(lWrist!.$3)],
        if (rWrist != null)
          'rWrist': [_r4(rWrist!.$1), _r4(rWrist!.$2), _r4(rWrist!.$3)],
        if (lHip != null) 'lHip': [_r4(lHip!.$1), _r4(lHip!.$2), _r4(lHip!.$3)],
        if (rHip != null) 'rHip': [_r4(rHip!.$1), _r4(rHip!.$2), _r4(rHip!.$3)],
      };

  static PoseAnchors? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    (double, double, double)? pt(String key) {
      final v = raw[key];
      if (v is! List || v.length < 2) return null;
      return (
        (v[0] as num).toDouble(),
        (v[1] as num).toDouble(),
        v.length >= 3 ? (v[2] as num).toDouble() : 1.0,
      );
    }

    final anchors = PoseAnchors(
      lShoulder: pt('lShoulder'),
      rShoulder: pt('rShoulder'),
      lElbow: pt('lElbow'),
      rElbow: pt('rElbow'),
      lWrist: pt('lWrist'),
      rWrist: pt('rWrist'),
      lHip: pt('lHip'),
      rHip: pt('rHip'),
    );
    if (anchors.lShoulder == null &&
        anchors.rShoulder == null &&
        anchors.lWrist == null &&
        anchors.rWrist == null) {
      return null;
    }
    return anchors;
  }
}

/// A draggable, resizable, rotatable colorable vector prop placed on top of
/// (or behind, e.g. fairy wings) a photo coloring page.
class PrincessProp {
  const PrincessProp({
    required this.id,
    required this.kind,
    required this.cx,
    required this.cy,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.behindPerson = false,
  });

  final String id;
  final PrincessPropKind kind;
  final double cx;
  final double cy;
  final double scale;
  final double rotation;

  /// When true in semantic person mode (e.g., fairy wings), drawn behind the
  /// segmented person and in front of the fairy-tale background!
  final bool behindPerson;

  PrincessProp copyWith({
    double? cx,
    double? cy,
    double? scale,
    double? rotation,
    bool? behindPerson,
  }) {
    return PrincessProp(
      id: id,
      kind: kind,
      cx: (cx ?? this.cx).clamp(0.05, 0.95),
      cy: (cy ?? this.cy).clamp(0.05, 0.95),
      scale: (scale ?? this.scale).clamp(0.45, 2.2),
      rotation: rotation ?? this.rotation,
      behindPerson: behindPerson ?? this.behindPerson,
    );
  }

  Map<String, Object> toJson() => {
        'id': id,
        'k': kind.name,
        'x': _r4(cx),
        'y': _r4(cy),
        's': _r4(scale),
        'r': _r4(rotation),
        if (behindPerson) 'bp': true,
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
      behindPerson: raw['bp'] == true,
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
    this.kind = 'photo',
  });

  final String id;

  /// Legacy single-loop `[x0, y0, ...]` (kept for backward compatibility).
  final List<double> points;

  /// Multi-loop `[outerLoop, hole1, hole2, ...]`, each `[x0, y0, ...]`.
  final List<List<double>> loops;
  final int pixelArea;

  /// Semantic role: `'photo'`, `'hair'`, `'face'`, or `'outfit'`.
  final String kind;

  List<List<double>> get effectiveLoops =>
      loops.isNotEmpty ? loops : (points.length >= 6 ? [points] : const []);

  Map<String, Object> toJson() => {
        'id': id,
        if (kind != 'photo') 'kind': kind,
        'loops': effectiveLoops,
        'area': pixelArea,
      };

  static PhotoPolygonRegion? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = raw['id'];
    if (id is! String) return null;
    final kind = (raw['kind'] as String?) ?? 'photo';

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
        kind: kind,
      );
    }

    final pts = raw['pts'];
    if (pts is! List || pts.length < 6) return null;
    final parsed = [for (final v in pts) (v as num).toDouble()];
    return PhotoPolygonRegion(
      id: id,
      loops: [parsed],
      pixelArea: (raw['area'] as num?)?.toInt() ?? 0,
      kind: kind,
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
    this.faceData,
    this.backgroundScene = PrincessBackgroundScene.plain,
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
  final StorybookFaceData? faceData;
  final PrincessBackgroundScene backgroundScene;

  bool get isSemanticPerson =>
      engine.contains('semantic') ||
      regions.any((r) => r.kind != 'photo') ||
      faceData != null;

  Map<String, Object?> toJson() => {
        'v': 2,
        'id': id,
        'title': title,
        'emoji': emoji,
        'regions': [for (final r in regions) r.toJson()],
        'details': [for (final d in details) d.toJson()],
        'props': [for (final p in props) p.toJson()],
        'frame': frame.name,
        'bg': backgroundScene.name,
        if (faceData != null) 'face': faceData!.toJson(),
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
      backgroundScene: raw['bg'] is String
          ? PrincessBackgroundScene.fromName(raw['bg'] as String?)
          : PrincessBackgroundScene.plain,
      faceData: StorybookFaceData.fromJson(raw['face']),
      createdAtMs: (raw['ts'] as num?)?.toInt() ?? 0,
      engine: (raw['engine'] as String?) ?? 'ndarray-wasm',
    );
  }

  /// Hydrates this custom photo spec into a genuine [ColoringPageTemplate]
  /// so gradients, all 8 fill patterns, brush clipping, zoom, stickers, undo,
  /// and PNG export work identically to the 12 built-in pages!
  ColoringPageTemplate toColoringPageTemplate() {
    final outRegions = <ColoringRegion>[];
    final outDetails = <ColoringDetailLine>[];

    if (isSemanticPerson) {
      // 1. Colorable fairy-tale background scene behind the segmented person!
      _appendBackgroundScene(backgroundScene, outRegions, outDetails);

      // 2. Behind-person props (e.g., fairy wings anchored behind shoulders!).
      for (final prop in props) {
        if (prop.behindPerson) {
          _appendProp(prop, outRegions, outDetails, behindOverlayDetails: true);
        }
      }

      // 3. Semantic person regions (outfit -> neck -> hair -> face) with clean
      //    evenOdd Bézier loops and crisp storybook outlines.
      for (final poly in regions) {
        final loops = poly.effectiveLoops;
        if (loops.isEmpty) continue;
        final strokeW = switch (poly.kind) {
          'hair' => 2.50,
          'face' => 2.35,
          'neck' => 2.25,
          _ => 2.20,
        };
        outRegions.add(
          ColoringRegion(
            id: poly.id,
            pathBuilder: _smoothMultiLoopPolygonBuilder(loops),
            strokeWidth: strokeW,
          ),
        );
      }

      // 4. Colorable storybook lips region + crisp face details from FaceMesh
      //    (drawn above face skin and BEHIND foreground crowns/props).
      if (faceData != null) {
        _appendStorybookFace(faceData!, outRegions, outDetails);
      }

      // 5. Crisp outfit detail lines strictly inside clothes (drawn behind
      //    foreground overlay crowns/props).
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
    } else {
      // General photo mode (pets, toys, landscapes): solid white backing +
      // traced photo polygons + crisp interior ink lines.
      outRegions.add(
        ColoringRegion(
          id: 'photo_canvas_bg',
          pathBuilder: ShapeBuilders.rrect(0, 0, 1, 1),
          drawOutline: false,
        ),
      );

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
    }

    // 6. Optional colorable royal frame border + foreground props (overlay).
    final overlayRegions = <ColoringRegion>[];
    _appendFrame(frame, overlayRegions, outDetails);

    for (final prop in props) {
      if (isSemanticPerson && prop.behindPerson) continue;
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

  static List<PrincessProp> defaultPropsForTheme(PrincessTheme theme) =>
      autoPropsForTheme(theme);

  /// Smart auto-placement using detected facial forehead/tilt and shoulder/wrist
  /// anchors when available, falling back cleanly to centered defaults.
  static List<PrincessProp> autoPropsForTheme(
    PrincessTheme theme, {
    StorybookFaceData? face,
    PoseAnchors? pose,
    bool hasSemanticPerson = false,
  }) {
    final head = face?.crownPlacement ??
        (cx: 0.50, cy: 0.16, scale: 1.0, rotation: 0.0);
    final wings = pose?.wingsPlacement ??
        (cx: 0.50, cy: 0.50, scale: 1.05, rotation: 0.0);
    final wand = pose?.wandPlacement;

    switch (theme) {
      case PrincessTheme.princess:
        return [
          PrincessProp(
            id: 'prop_crown_1',
            kind: PrincessPropKind.crown,
            cx: head.cx,
            cy: head.cy,
            scale: head.scale,
            rotation: head.rotation,
          ),
        ];
      case PrincessTheme.fairy:
        return [
          PrincessProp(
            id: 'prop_wings_1',
            kind: PrincessPropKind.fairyWings,
            cx: wings.cx,
            cy: wings.cy,
            scale: wings.scale,
            rotation: wings.rotation,
            behindPerson: hasSemanticPerson,
          ),
          PrincessProp(
            id: 'prop_tiara_1',
            kind: PrincessPropKind.tiara,
            cx: head.cx,
            cy: (head.cy + 0.01).clamp(0.07, 0.52),
            scale: (head.scale * 0.94).clamp(0.55, 1.35),
            rotation: head.rotation,
          ),
          if (wand != null)
            PrincessProp(
              id: 'prop_wand_1',
              kind: PrincessPropKind.magicWand,
              cx: wand.cx,
              cy: wand.cy,
              scale: wand.scale,
              rotation: wand.rotation,
            ),
        ];
      case PrincessTheme.unicorn:
        return [
          PrincessProp(
            id: 'prop_horn_1',
            kind: PrincessPropKind.unicornHorn,
            cx: head.cx,
            cy: head.cy,
            scale: head.scale,
            rotation: head.rotation,
          ),
          if (wand != null)
            PrincessProp(
              id: 'prop_wand_1',
              kind: PrincessPropKind.magicWand,
              cx: wand.cx,
              cy: wand.cy,
              scale: wand.scale,
              rotation: wand.rotation,
            )
          else if (!hasSemanticPerson)
            const PrincessProp(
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

  static PrincessBackgroundScene defaultBackgroundForTheme(
    PrincessTheme theme, {
    required bool hasSemanticPerson,
  }) {
    if (!hasSemanticPerson) return PrincessBackgroundScene.plain;
    switch (theme) {
      case PrincessTheme.princess:
        return PrincessBackgroundScene.castle;
      case PrincessTheme.fairy:
        return PrincessBackgroundScene.meadow;
      case PrincessTheme.unicorn:
        return PrincessBackgroundScene.rainbow;
      case PrincessTheme.clean:
        return PrincessBackgroundScene.plain;
    }
  }

  static PrincessFrameStyle defaultFrameForTheme(
    PrincessTheme theme, {
    bool hasSemanticPerson = false,
  }) {
    if (hasSemanticPerson) return PrincessFrameStyle.none;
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
  List<ColoringDetailLine> details, {
  bool behindOverlayDetails = false,
}) {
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
          behindOverlay: behindOverlayDetails,
        ),
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.star(0.18, -0.05, 0.020, points: 4, innerRatio: 0.26),
            prop,
          ),
          strokeWidth: 1.5,
          behindOverlay: behindOverlayDetails,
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
          behindOverlay: behindOverlayDetails,
        ),
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.linePath(const [(-0.020, -0.052), (0.016, -0.070)]),
            prop,
          ),
          strokeWidth: 1.9,
          behindOverlay: behindOverlayDetails,
        ),
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.linePath(const [(-0.011, -0.095), (0.009, -0.108)]),
            prop,
          ),
          strokeWidth: 1.8,
          behindOverlay: behindOverlayDetails,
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
          behindOverlay: behindOverlayDetails,
        ),
        ColoringDetailLine(
          pathBuilder: _transformed(
            ShapeBuilders.star(0.10, -0.10, 0.018, points: 4, innerRatio: 0.25),
            prop,
          ),
          strokeWidth: 1.5,
          behindOverlay: behindOverlayDetails,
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

void _appendBackgroundScene(
  PrincessBackgroundScene scene,
  List<ColoringRegion> regions,
  List<ColoringDetailLine> details,
) {
  // Every scene starts with a full tappable sky backdrop.
  regions.add(
    ColoringRegion(
      id: 'bg_sky',
      pathBuilder: ShapeBuilders.rrect(0, 0, 1, 1),
      drawOutline: false,
    ),
  );

  switch (scene) {
    case PrincessBackgroundScene.plain:
      return;

    case PrincessBackgroundScene.castle:
      // Fluffy clouds in upper sky
      regions.addAll([
        ColoringRegion(
          id: 'bg_cloud_l',
          pathBuilder: ShapeBuilders.cloud(0.16, 0.14, 0.095),
          strokeWidth: 2.1,
        ),
        ColoringRegion(
          id: 'bg_cloud_r',
          pathBuilder: ShapeBuilders.cloud(0.84, 0.15, 0.090),
          strokeWidth: 2.1,
        ),
        // Rolling meadow hill at the bottom
        ColoringRegion(
          id: 'bg_castle_hill',
          pathBuilder: (Size s) => Path()
            ..moveTo(0, 0.76 * s.height)
            ..quadraticBezierTo(
              0.25 * s.width,
              0.70 * s.height,
              0.50 * s.width,
              0.76 * s.height,
            )
            ..quadraticBezierTo(
              0.75 * s.width,
              0.82 * s.height,
              s.width,
              0.74 * s.height,
            )
            ..lineTo(s.width, s.height)
            ..lineTo(0, s.height)
            ..close(),
          strokeWidth: 2.2,
        ),
        // Connecting fairy-tale battlement wall behind the person
        ColoringRegion(
          id: 'bg_castle_wall',
          pathBuilder: ShapeBuilders.battlementWall(
            0.12,
            0.57,
            0.76,
            0.23,
            merlons: 9,
            merlonH: 0.024,
          ),
          strokeWidth: 2.1,
        ),
        // Left fairytale tower
        ColoringRegion(
          id: 'bg_tower_l_body',
          pathBuilder: ShapeBuilders.rrect(0.055, 0.43, 0.145, 0.36),
          strokeWidth: 2.2,
        ),
        ColoringRegion(
          id: 'bg_tower_l_roof',
          pathBuilder: ShapeBuilders.polygon(const [
            (0.035, 0.435),
            (0.128, 0.255),
            (0.220, 0.435),
          ]),
          strokeWidth: 2.2,
        ),
        ColoringRegion(
          id: 'bg_tower_l_flag',
          pathBuilder: ShapeBuilders.polygon(const [
            (0.128, 0.255),
            (0.128, 0.195),
            (0.200, 0.215),
            (0.128, 0.238),
          ]),
          strokeWidth: 1.9,
        ),
        ColoringRegion(
          id: 'bg_tower_l_win',
          pathBuilder: ShapeBuilders.arch(0.100, 0.50, 0.055, 0.095, pointed: true),
          strokeWidth: 2.0,
        ),
        // Right fairytale tower
        ColoringRegion(
          id: 'bg_tower_r_body',
          pathBuilder: ShapeBuilders.rrect(0.800, 0.45, 0.145, 0.34),
          strokeWidth: 2.2,
        ),
        ColoringRegion(
          id: 'bg_tower_r_roof',
          pathBuilder: ShapeBuilders.polygon(const [
            (0.780, 0.455),
            (0.872, 0.275),
            (0.965, 0.455),
          ]),
          strokeWidth: 2.2,
        ),
        ColoringRegion(
          id: 'bg_tower_r_flag',
          pathBuilder: ShapeBuilders.polygon(const [
            (0.872, 0.275),
            (0.872, 0.215),
            (0.944, 0.235),
            (0.872, 0.258),
          ]),
          strokeWidth: 1.9,
        ),
        ColoringRegion(
          id: 'bg_tower_r_win',
          pathBuilder: ShapeBuilders.arch(0.845, 0.52, 0.055, 0.095, pointed: true),
          strokeWidth: 2.0,
        ),
        // Twinkling sky stars & hearts framing the princess
        ColoringRegion(
          id: 'bg_star_tl',
          pathBuilder: ShapeBuilders.star(0.29, 0.24, 0.032),
          strokeWidth: 1.8,
        ),
        ColoringRegion(
          id: 'bg_star_tr',
          pathBuilder: ShapeBuilders.star(0.72, 0.23, 0.030),
          strokeWidth: 1.8,
        ),
        ColoringRegion(
          id: 'bg_heart_l',
          pathBuilder: ShapeBuilders.heart(0.11, 0.86, 0.034),
          strokeWidth: 1.8,
        ),
        ColoringRegion(
          id: 'bg_heart_r',
          pathBuilder: ShapeBuilders.heart(0.89, 0.86, 0.034),
          strokeWidth: 1.8,
        ),
      ]);

    case PrincessBackgroundScene.meadow:
      regions.addAll([
        ColoringRegion(
          id: 'bg_sun',
          pathBuilder: ShapeBuilders.circle(0.86, 0.13, 0.068),
          strokeWidth: 2.1,
        ),
        ColoringRegion(
          id: 'bg_cloud_l',
          pathBuilder: ShapeBuilders.cloud(0.18, 0.14, 0.092),
          strokeWidth: 2.1,
        ),
        ColoringRegion(
          id: 'bg_meadow_hill_back',
          pathBuilder: (Size s) => Path()
            ..moveTo(0, 0.67 * s.height)
            ..quadraticBezierTo(
              0.30 * s.width,
              0.59 * s.height,
              0.62 * s.width,
              0.68 * s.height,
            )
            ..quadraticBezierTo(
              0.84 * s.width,
              0.74 * s.height,
              s.width,
              0.66 * s.height,
            )
            ..lineTo(s.width, s.height)
            ..lineTo(0, s.height)
            ..close(),
          strokeWidth: 2.1,
        ),
        ColoringRegion(
          id: 'bg_meadow_hill_front',
          pathBuilder: (Size s) => Path()
            ..moveTo(0, 0.78 * s.height)
            ..quadraticBezierTo(
              0.24 * s.width,
              0.84 * s.height,
              0.52 * s.width,
              0.77 * s.height,
            )
            ..quadraticBezierTo(
              0.80 * s.width,
              0.71 * s.height,
              s.width,
              0.79 * s.height,
            )
            ..lineTo(s.width, s.height)
            ..lineTo(0, s.height)
            ..close(),
          strokeWidth: 2.1,
        ),
      ]);
      // Sunrays
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        details.add(
          ColoringDetailLine(
            pathBuilder: ShapeBuilders.linePath([
              (0.86 + math.cos(a) * 0.082, 0.13 + math.sin(a) * 0.082),
              (0.86 + math.cos(a) * 0.106, 0.13 + math.sin(a) * 0.106),
            ]),
            strokeWidth: 1.8,
            behindOverlay: true,
          ),
        );
      }
      // Meadow flowers along left & right sides
      for (final (id, cx, cy, r) in const [
        ('bg_fl_1', 0.10, 0.85, 0.048),
        ('bg_fl_2', 0.21, 0.91, 0.040),
        ('bg_fl_3', 0.14, 0.73, 0.036),
        ('bg_fl_4', 0.90, 0.84, 0.048),
        ('bg_fl_5', 0.79, 0.91, 0.040),
        ('bg_fl_6', 0.86, 0.72, 0.036),
      ]) {
        regions.add(
          ColoringRegion(
            id: id,
            pathBuilder: ShapeBuilders.flower(cx, cy, r),
            strokeWidth: 2.0,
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
      // Two cute meadow butterflies in the upper flanks
      for (final (id, bx, by) in const [
        ('bg_bf_l', 0.13, 0.36),
        ('bg_bf_r', 0.88, 0.34),
      ]) {
        regions.addAll([
          ColoringRegion(
            id: '${id}_wl',
            pathBuilder: ShapeBuilders.oval(bx - 0.028, by, 0.026, 0.020),
            strokeWidth: 1.8,
          ),
          ColoringRegion(
            id: '${id}_wr',
            pathBuilder: ShapeBuilders.oval(bx + 0.028, by, 0.026, 0.020),
            strokeWidth: 1.8,
          ),
          ColoringRegion(
            id: '${id}_body',
            pathBuilder: ShapeBuilders.oval(bx, by + 0.002, 0.009, 0.024),
            strokeWidth: 1.7,
          ),
        ]);
      }

    case PrincessBackgroundScene.rainbow:
      // 5 bold colorable rainbow arches spanning the sky behind the person!
      const bandWidths = 0.044;
      const outerR = 0.48;
      const centerX = 0.50;
      const centerY = 0.62;
      for (var b = 0; b < 5; b++) {
        final rOut = outerR - b * bandWidths;
        final rIn = rOut - bandWidths;
        regions.add(
          ColoringRegion(
            id: 'bg_rainbow_$b',
            pathBuilder: (Size s) {
              const steps = 28;
              final path = Path();
              for (var i = 0; i <= steps; i++) {
                final a = math.pi + (math.pi * i / steps);
                final x = (centerX + math.cos(a) * rOut) * s.width;
                final y = (centerY + math.sin(a) * rOut) * s.height;
                if (i == 0) {
                  path.moveTo(x, y);
                } else {
                  path.lineTo(x, y);
                }
              }
              for (var i = steps; i >= 0; i--) {
                final a = math.pi + (math.pi * i / steps);
                final x = (centerX + math.cos(a) * rIn) * s.width;
                final y = (centerY + math.sin(a) * rIn) * s.height;
                path.lineTo(x, y);
              }
              path.close();
              return path;
            },
            strokeWidth: 2.1,
          ),
        );
      }
      // Fluffy clouds anchoring the rainbow + magical stars & hearts
      regions.addAll([
        ColoringRegion(
          id: 'bg_cloud_bl',
          pathBuilder: ShapeBuilders.cloud(0.14, 0.66, 0.115),
          strokeWidth: 2.2,
        ),
        ColoringRegion(
          id: 'bg_cloud_br',
          pathBuilder: ShapeBuilders.cloud(0.86, 0.66, 0.115),
          strokeWidth: 2.2,
        ),
        ColoringRegion(
          id: 'bg_star_1',
          pathBuilder: ShapeBuilders.star(0.12, 0.16, 0.042),
          strokeWidth: 1.9,
        ),
        ColoringRegion(
          id: 'bg_star_2',
          pathBuilder: ShapeBuilders.star(0.88, 0.16, 0.042),
          strokeWidth: 1.9,
        ),
        ColoringRegion(
          id: 'bg_heart_bl',
          pathBuilder: ShapeBuilders.heart(0.12, 0.86, 0.038),
          strokeWidth: 1.9,
        ),
        ColoringRegion(
          id: 'bg_heart_br',
          pathBuilder: ShapeBuilders.heart(0.88, 0.86, 0.038),
          strokeWidth: 1.9,
        ),
      ]);
  }
}

void _appendStorybookFace(
  StorybookFaceData face,
  List<ColoringRegion> regions,
  List<ColoringDetailLine> details,
) {
  final fw = face.faceWidth;

  // 1. Colorable lips region (kids can tap to paint pink/red lipstick!)
  if (face.outerLips.length >= 6) {
    regions.add(
      ColoringRegion(
        id: 'person_lips',
        pathBuilder: _smoothMultiLoopPolygonBuilder([face.outerLips]),
        strokeWidth: 1.85,
      ),
    );
  }
  if (face.innerLips.length >= 4) {
    details.add(
      ColoringDetailLine(
        pathBuilder: _smoothOpenLineBuilder(face.innerLips),
        strokeWidth: 1.35,
        behindOverlay: true,
      ),
    );
  }

  // 2. Soft rosy blush ovals on cheeks
  final cheekRx = (fw * 0.088).clamp(0.010, 0.038);
  final cheekRy = (fw * 0.056).clamp(0.007, 0.025);
  for (final c in [face.lCheek, face.rCheek]) {
    if (c == null) continue;
    details.add(
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.oval(c.$1, c.$2, cheekRx, cheekRy),
        filled: true,
        color: const Color(0x36FF6B9D),
        behindOverlay: true,
      ),
    );
  }

  // 3. Arched storybook eyebrows
  if (face.lBrow.length >= 4) {
    details.add(
      ColoringDetailLine(
        pathBuilder: _smoothOpenLineBuilder(face.lBrow),
        strokeWidth: 2.0,
        behindOverlay: true,
      ),
    );
  }
  if (face.rBrow.length >= 4) {
    details.add(
      ColoringDetailLine(
        pathBuilder: _smoothOpenLineBuilder(face.rBrow),
        strokeWidth: 2.0,
        behindOverlay: true,
      ),
    );
  }

  // 4. Sparkling storybook eyes: colorable linked irises (`person_eyes`),
  //    white sclera ring (evenOdd window around iris so face skin never tints
  //    eye whites and eye color shines cleanly through!), dark pupil, 2 white
  //    sparkle catchlights, crisp eye contour, and dainty outer lash!
  ({double cx, double cy, double r, double eyeW, double eyeH, double minX, double maxX, double minY, double maxY})?
      computeEyeGeom(List<double> eyeLoop, (double, double)? irisPt) {
    if (eyeLoop.length < 6) return null;
    var minX = double.infinity;
    var maxX = -double.infinity;
    var minY = double.infinity;
    var maxY = -double.infinity;
    for (var i = 0; i + 1 < eyeLoop.length; i += 2) {
      final x = eyeLoop[i];
      final y = eyeLoop[i + 1];
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    final eyeW = (maxX - minX).clamp(0.012, 0.14);
    final eyeH = (maxY - minY).clamp(0.006, 0.08);
    // Keep iris strictly inside the eye opening so evenOdd sclera ring stays crisp!
    final irisR = math.min(eyeH * 0.45, eyeW * 0.24).clamp(0.0025, 0.022);
    final rawCx = irisPt?.$1 ?? (minX + maxX) * 0.5;
    final rawCy = irisPt?.$2 ?? (minY + maxY) * 0.5;
    final padX = math.min(irisR * 1.05, eyeW * 0.45);
    final padY = math.min(irisR * 1.05, eyeH * 0.45);
    final cx = rawCx.clamp(minX + padX, maxX - padX);
    final cy = rawCy.clamp(minY + padY, maxY - padY);
    return (
      cx: cx,
      cy: cy,
      r: irisR,
      eyeW: eyeW,
      eyeH: eyeH,
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
    );
  }

  final lEyeG = computeEyeGeom(face.lEye, face.lIris);
  final rEyeG = computeEyeGeom(face.rEye, face.rIris);

  // Single linked colorable `person_eyes` region so tapping EITHER iris colors
  // BOTH eyes matching blue, green, brown, or magical violet in one tap!
  if (lEyeG != null || rEyeG != null) {
    regions.add(
      ColoringRegion(
        id: 'person_eyes',
        pathBuilder: (Size s) {
          final p = Path();
          for (final g in [lEyeG, rEyeG]) {
            if (g == null) continue;
            p.addOval(
              Rect.fromCircle(
                center: Offset(g.cx * s.width, g.cy * s.height),
                radius: g.r * s.shortestSide,
              ),
            );
          }
          return p;
        },
        strokeWidth: 1.4,
      ),
    );
  }

  void addEyeDetails(
    List<double> eyeLoop,
    ({double cx, double cy, double r, double eyeW, double eyeH, double minX, double maxX, double minY, double maxY})? g, {
    required bool isRight,
  }) {
    if (g == null) return;

    // White sclera with iris punched out via evenOdd so painting skin never
    // tints eye whites AND painting `person_eyes` shows cleanly through!
    details.add(
      ColoringDetailLine(
        pathBuilder: (Size s) {
          final sclera = _smoothMultiLoopPolygonBuilder([eyeLoop])(s)
            ..fillType = PathFillType.evenOdd
            ..addOval(
              Rect.fromCircle(
                center: Offset(g.cx * s.width, g.cy * s.height),
                radius: g.r * s.shortestSide,
              ),
            );
          return sclera;
        },
        filled: true,
        color: Colors.white,
        behindOverlay: true,
      ),
    );

    // Iris outline + crisp dark pupil center
    details.add(
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.circle(g.cx, g.cy, g.r),
        strokeWidth: 1.35,
        behindOverlay: true,
      ),
    );
    details.add(
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.circle(g.cx, g.cy, g.r * 0.48),
        filled: true,
        color: const Color(0xFF2B2D42),
        behindOverlay: true,
      ),
    );
    // Primary + secondary white sparkle catchlights
    details.add(
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.circle(
          g.cx - g.r * 0.34,
          g.cy - g.r * 0.34,
          g.r * 0.32,
        ),
        filled: true,
        color: Colors.white,
        behindOverlay: true,
      ),
    );
    details.add(
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.circle(
          g.cx + g.r * 0.30,
          g.cy + g.r * 0.28,
          g.r * 0.16,
        ),
        filled: true,
        color: Colors.white,
        behindOverlay: true,
      ),
    );

    // Crisp eye outline
    details.add(
      ColoringDetailLine(
        pathBuilder: _smoothMultiLoopPolygonBuilder([eyeLoop]),
        strokeWidth: 1.85,
        behindOverlay: true,
      ),
    );

    // Subtle dainty outer corner lash flick
    final outerX = isRight ? g.maxX : g.minX;
    final outerY = (g.minY + g.maxY) * 0.45;
    final dir = isRight ? 1.0 : -1.0;
    details.add(
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.linePath([
          (outerX, outerY),
          (outerX + dir * g.eyeW * 0.18, outerY - g.eyeH * 0.28),
        ]),
        strokeWidth: 1.65,
        behindOverlay: true,
      ),
    );
  }

  addEyeDetails(face.lEye, lEyeG, isRight: false);
  addEyeDetails(face.rEye, rEyeG, isRight: true);

  // 5. Dainty curved storybook nose (gentle upturned arc under noseTip)
  if (face.noseTip != null) {
    final nt = face.noseTip!;
    final halfW = (face.noseL != null && face.noseR != null)
        ? ((face.noseR!.$1 - face.noseL!.$1).abs() * 0.34).clamp(0.008, 0.032)
        : (fw * 0.065).clamp(0.008, 0.030);
    final drop = halfW * 0.38;
    details.add(
      ColoringDetailLine(
        pathBuilder: _smoothOpenLineBuilder([
          nt.$1 - halfW,
          nt.$2 + drop * 0.25,
          nt.$1,
          nt.$2 + drop,
          nt.$1 + halfW,
          nt.$2 + drop * 0.25,
        ]),
        strokeWidth: 1.65,
        behindOverlay: true,
      ),
    );
  }
}
