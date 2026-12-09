import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'coloring_models.dart';

class PrincessColoringTemplates {
  PrincessColoringTemplates._();

  static final List<ColoringPageTemplate> all = [
    _ballgownPrincess(),
    _fairyPrincess(),
    _mermaidPrincess(),
    _winterPrincess(),
    _fairytaleCastle(),
    _magicalUnicorn(),
    _royalCarriage(),
    _royalCrown(),
    _princessKitty(),
    _butterflyGarden(),
    _friendlyDragon(),
    _rainbowCloudKingdom(),
  ];

  static ColoringRegion _sky({String id = 'sky'}) => ColoringRegion(
        id: id,
        pathBuilder: ShapeBuilders.rrect(0, 0, 1, 1),
        drawOutline: false,
      );

  static ColoringRegion _rollingHill(
    double leftY,
    double peakY,
    double rightY, {
    String id = 'ground',
  }) =>
      ColoringRegion(
        id: id,
        pathBuilder: (s) => Path()
          ..moveTo(0, s.height)
          ..lineTo(0, leftY * s.height)
          ..quadraticBezierTo(
            0.5 * s.width,
            peakY * s.height,
            s.width,
            rightY * s.height,
          )
          ..lineTo(s.width, s.height)
          ..close(),
      );

  /// Expressive fairy-tale princess face details (almond eyes, catchlights,
  /// triple lashes, arched brows, dainty nose, and sweet smile).
  static List<ColoringDetailLine> _storybookPrincessFace(
    double cx,
    double cy, {
    double spread = 0.036,
  }) {
    final lx = cx - spread;
    final rx = cx + spread;
    final ey = cy - 0.008;
    return [
      // Eyebrows
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.curvePath(
          lx - 0.018,
          ey - 0.024,
          lx,
          ey - 0.034,
          lx + 0.018,
          ey - 0.025,
        ),
        strokeWidth: 1.6,
      ),
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.curvePath(
          rx - 0.018,
          ey - 0.025,
          rx,
          ey - 0.034,
          rx + 0.018,
          ey - 0.024,
        ),
        strokeWidth: 1.6,
      ),
      // Expressive eyes
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.oval(lx, ey, 0.013, 0.015),
        filled: true,
      ),
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.oval(rx, ey, 0.013, 0.015),
        filled: true,
      ),
      // White sparkle catchlights in eyes
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.circle(lx - 0.004, ey - 0.005, 0.0045),
        filled: true,
        color: Colors.white,
      ),
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.circle(rx - 0.004, ey - 0.005, 0.0045),
        filled: true,
        color: Colors.white,
      ),
      // Delicate lashes
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.linePath([(lx - 0.012, ey - 0.008), (lx - 0.022, ey - 0.016)]),
        strokeWidth: 1.5,
      ),
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.linePath([(lx - 0.009, ey - 0.013), (lx - 0.017, ey - 0.022)]),
        strokeWidth: 1.4,
      ),
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.linePath([(rx + 0.012, ey - 0.008), (rx + 0.022, ey - 0.016)]),
        strokeWidth: 1.5,
      ),
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.linePath([(rx + 0.009, ey - 0.013), (rx + 0.017, ey - 0.022)]),
        strokeWidth: 1.4,
      ),
      // Dainty nose & rosy smile
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.smile(cx, cy + 0.010, 0.010, 0.006),
        strokeWidth: 1.4,
      ),
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.smile(cx, cy + 0.028, 0.040, 0.020),
        strokeWidth: 2.0,
      ),
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.oval(lx - 0.014, cy + 0.016, 0.014, 0.008),
        filled: true,
        color: const Color(0x44FF6B9D),
      ),
      ColoringDetailLine(
        pathBuilder: ShapeBuilders.oval(rx + 0.014, cy + 0.016, 0.014, 0.008),
        filled: true,
        color: const Color(0x44FF6B9D),
      ),
    ];
  }

  static List<ColoringDetailLine> _snowflakeFiligree(
    double cx,
    double cy,
    double r,
  ) {
    final lines = <ColoringDetailLine>[];
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final x2 = cx + math.cos(a) * r;
      final y2 = cy + math.sin(a) * r;
      lines.add(
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.linePath([(cx, cy), (x2, y2)]),
          strokeWidth: 1.6,
        ),
      );
      final mx = cx + math.cos(a) * r * 0.62;
      final my = cy + math.sin(a) * r * 0.62;
      for (final side in [-0.55, 0.55]) {
        lines.add(
          ColoringDetailLine(
            pathBuilder: ShapeBuilders.linePath([
              (mx, my),
              (mx + math.cos(a + side) * r * 0.28, my + math.sin(a + side) * r * 0.28),
            ]),
            strokeWidth: 1.4,
          ),
        );
      }
    }
    return lines;
  }

  // ---------------------------------------------------------------------------
  // 1. Balkjole-prinsesse — Ornate Royal Ballgown Princess
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _ballgownPrincess() {
    return ColoringPageTemplate(
      id: 'prinsesse_bal',
      title: 'Balkjole-prinsesse',
      emoji: '👸',
      category: 'Prinsesser',
      regions: [
        _sky(),
        _rollingHill(0.84, 0.77, 0.85, id: 'hill_back'),
        _rollingHill(0.90, 0.85, 0.88, id: 'hill_front'),
        ColoringRegion(id: 'cloud_l', pathBuilder: ShapeBuilders.cloud(0.17, 0.14, 0.095)),
        ColoringRegion(id: 'cloud_r', pathBuilder: ShapeBuilders.cloud(0.83, 0.16, 0.095)),
        ColoringRegion(id: 'star_1', pathBuilder: ShapeBuilders.star(0.14, 0.34, 0.044)),
        ColoringRegion(id: 'star_2', pathBuilder: ShapeBuilders.star(0.86, 0.34, 0.044)),
        ColoringRegion(id: 'star_3', pathBuilder: ShapeBuilders.star(0.24, 0.26, 0.026)),
        ColoringRegion(id: 'star_4', pathBuilder: ShapeBuilders.star(0.76, 0.26, 0.026)),
        // Flowing sculpted wavy princess hair
        ColoringRegion(
          id: 'hair_back',
          pathBuilder: (s) => Path()
            ..moveTo(0.37 * s.width, 0.23 * s.height)
            ..cubicTo(0.24 * s.width, 0.30 * s.height, 0.25 * s.width, 0.45 * s.height, 0.30 * s.width, 0.57 * s.height)
            ..quadraticBezierTo(0.36 * s.width, 0.63 * s.height, 0.43 * s.width, 0.56 * s.height)
            ..lineTo(0.57 * s.width, 0.56 * s.height)
            ..quadraticBezierTo(0.64 * s.width, 0.63 * s.height, 0.70 * s.width, 0.57 * s.height)
            ..cubicTo(0.75 * s.width, 0.45 * s.height, 0.76 * s.width, 0.30 * s.height, 0.63 * s.width, 0.23 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.13 * s.height, 0.37 * s.width, 0.23 * s.height)
            ..close(),
        ),
        // Bottom lace underskirt ruffle
        ColoringRegion(
          id: 'lace_hem',
          pathBuilder: ShapeBuilders.scallopedGown(
            waistY: 0.78,
            hemY: 0.915,
            waistHalfW: 0.27,
            hemHalfW: 0.33,
            scallops: 7,
            scallopDepth: 0.026,
          ),
        ),
        // Main sweeping scalloped ballgown
        ColoringRegion(
          id: 'skirt_main',
          pathBuilder: ShapeBuilders.scallopedGown(
            waistY: 0.51,
            hemY: 0.875,
            waistHalfW: 0.085,
            hemHalfW: 0.315,
            scallops: 6,
            scallopDepth: 0.024,
          ),
        ),
        // Ornate center satin overskirt panel
        ColoringRegion(
          id: 'skirt_center',
          pathBuilder: (s) => Path()
            ..moveTo(0.45 * s.width, 0.52 * s.height)
            ..lineTo(0.55 * s.width, 0.52 * s.height)
            ..cubicTo(0.58 * s.width, 0.66 * s.height, 0.61 * s.width, 0.78 * s.height, 0.63 * s.width, 0.88 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.92 * s.height, 0.37 * s.width, 0.88 * s.height)
            ..cubicTo(0.39 * s.width, 0.78 * s.height, 0.42 * s.width, 0.66 * s.height, 0.45 * s.width, 0.52 * s.height)
            ..close(),
        ),
        // Draped royal bustle swags (left & right)
        ColoringRegion(
          id: 'swag_l',
          pathBuilder: (s) => Path()
            ..moveTo(0.415 * s.width, 0.51 * s.height)
            ..lineTo(0.50 * s.width, 0.52 * s.height)
            ..cubicTo(0.45 * s.width, 0.65 * s.height, 0.35 * s.width, 0.71 * s.height, 0.255 * s.width, 0.68 * s.height)
            ..cubicTo(0.28 * s.width, 0.59 * s.height, 0.34 * s.width, 0.53 * s.height, 0.415 * s.width, 0.51 * s.height)
            ..close(),
        ),
        ColoringRegion(
          id: 'swag_r',
          pathBuilder: (s) => Path()
            ..moveTo(0.585 * s.width, 0.51 * s.height)
            ..lineTo(0.50 * s.width, 0.52 * s.height)
            ..cubicTo(0.55 * s.width, 0.65 * s.height, 0.65 * s.width, 0.71 * s.height, 0.745 * s.width, 0.68 * s.height)
            ..cubicTo(0.72 * s.width, 0.59 * s.height, 0.66 * s.width, 0.53 * s.height, 0.585 * s.width, 0.51 * s.height)
            ..close(),
        ),
        // Center skirt jewel medallion & flowers
        ColoringRegion(id: 'skirt_heart', pathBuilder: ShapeBuilders.heart(0.50, 0.73, 0.044)),
        ColoringRegion(id: 'skirt_gem_l', pathBuilder: ShapeBuilders.diamond(0.33, 0.76, 0.024, 0.032)),
        ColoringRegion(id: 'skirt_gem_r', pathBuilder: ShapeBuilders.diamond(0.67, 0.76, 0.024, 0.032)),
        // Graceful arms & royal elbow gloves
        ColoringRegion(id: 'arm_l', pathBuilder: ShapeBuilders.petal(0.355, 0.47, 0.022, 0.068, 0.45)),
        ColoringRegion(id: 'arm_r', pathBuilder: ShapeBuilders.petal(0.645, 0.47, 0.022, 0.068, -0.45)),
        ColoringRegion(id: 'glove_l', pathBuilder: ShapeBuilders.petal(0.315, 0.525, 0.020, 0.055, 0.62)),
        ColoringRegion(id: 'glove_r', pathBuilder: ShapeBuilders.petal(0.685, 0.525, 0.020, 0.055, -0.62)),
        // Puffed royal sleeves
        ColoringRegion(id: 'sleeve_l', pathBuilder: ShapeBuilders.oval(0.382, 0.422, 0.056, 0.048)),
        ColoringRegion(id: 'sleeve_r', pathBuilder: ShapeBuilders.oval(0.618, 0.422, 0.056, 0.048)),
        // Sweetheart corset bodice
        ColoringRegion(
          id: 'bodice',
          pathBuilder: ShapeBuilders.sweetheartBodice(
            topY: 0.39,
            waistY: 0.515,
            topHalfW: 0.088,
            waistHalfW: 0.072,
          ),
        ),
        // Satin waist sash & bow gem
        ColoringRegion(id: 'sash', pathBuilder: ShapeBuilders.rrect(0.42, 0.495, 0.16, 0.032, radius: 0.014)),
        ColoringRegion(id: 'waist_gem', pathBuilder: ShapeBuilders.heart(0.50, 0.512, 0.026)),
        // Neck & teardrop royal necklace
        ColoringRegion(id: 'neck', pathBuilder: ShapeBuilders.rrect(0.474, 0.34, 0.052, 0.062, radius: 0.02)),
        ColoringRegion(id: 'necklace_gem', pathBuilder: ShapeBuilders.teardrop(0.50, 0.395, 0.016, 0.022)),
        // Sculpted face & wavy parted bangs
        ColoringRegion(id: 'face', pathBuilder: ShapeBuilders.oval(0.50, 0.28, 0.088, 0.094)),
        ColoringRegion(
          id: 'bangs_l',
          pathBuilder: (s) => Path()
            ..moveTo(0.405 * s.width, 0.275 * s.height)
            ..cubicTo(0.41 * s.width, 0.185 * s.height, 0.47 * s.width, 0.17 * s.height, 0.505 * s.width, 0.195 * s.height)
            ..quadraticBezierTo(0.465 * s.width, 0.24 * s.height, 0.405 * s.width, 0.275 * s.height)
            ..close(),
        ),
        ColoringRegion(
          id: 'bangs_r',
          pathBuilder: (s) => Path()
            ..moveTo(0.595 * s.width, 0.275 * s.height)
            ..cubicTo(0.59 * s.width, 0.185 * s.height, 0.53 * s.width, 0.17 * s.height, 0.495 * s.width, 0.195 * s.height)
            ..quadraticBezierTo(0.535 * s.width, 0.24 * s.height, 0.595 * s.width, 0.275 * s.height)
            ..close(),
        ),
        // Ornate 5-peak royal tiara + 3 gems
        ColoringRegion(id: 'crown', pathBuilder: ShapeBuilders.ornateCrown(0.50, 0.142, 0.185, 0.092)),
        ColoringRegion(id: 'crown_gem_c', pathBuilder: ShapeBuilders.diamond(0.50, 0.148, 0.017, 0.024)),
        ColoringRegion(id: 'crown_gem_l', pathBuilder: ShapeBuilders.circle(0.448, 0.162, 0.012)),
        ColoringRegion(id: 'crown_gem_r', pathBuilder: ShapeBuilders.circle(0.552, 0.162, 0.012)),
        // Corner garden roses
        ColoringRegion(id: 'rose_l', pathBuilder: ShapeBuilders.flower(0.11, 0.87, 0.048, petals: 6)),
        ColoringRegion(id: 'rose_l_c', pathBuilder: ShapeBuilders.circle(0.11, 0.87, 0.018)),
        ColoringRegion(id: 'rose_r', pathBuilder: ShapeBuilders.flower(0.89, 0.87, 0.048, petals: 6)),
        ColoringRegion(id: 'rose_r_c', pathBuilder: ShapeBuilders.circle(0.89, 0.87, 0.018)),
      ],
      details: [
        ..._storybookPrincessFace(0.50, 0.288),
        // Corset lacing lines
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.47, 0.425), (0.53, 0.455)]), strokeWidth: 1.4),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.53, 0.425), (0.47, 0.455)]), strokeWidth: 1.4),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.475, 0.455), (0.525, 0.485)]), strokeWidth: 1.4),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.525, 0.455), (0.475, 0.485)]), strokeWidth: 1.4),
        // Flowing gown fold pleats
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.36, 0.67, 0.31, 0.77, 0.28, 0.87), strokeWidth: 1.6),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.64, 0.67, 0.69, 0.77, 0.72, 0.87), strokeWidth: 1.6),
        // Hair wave lines
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.32, 0.34, 0.29, 0.42, 0.33, 0.50), strokeWidth: 1.5),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.68, 0.34, 0.71, 0.42, 0.67, 0.50), strokeWidth: 1.5),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Fe-prinsesse — Ornate Butterfly-Wing Fairy Princess
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _fairyPrincess() {
    return ColoringPageTemplate(
      id: 'prinsesse_fe',
      title: 'Fe-prinsesse',
      emoji: '🧚',
      category: 'Prinsesser',
      regions: [
        _sky(),
        _rollingHill(0.86, 0.80, 0.86),
        ColoringRegion(id: 'moon', pathBuilder: ShapeBuilders.circle(0.14, 0.15, 0.062)),
        // Sculpted ornate upper & lower fairy wings
        ColoringRegion(
          id: 'wing_ul',
          pathBuilder: ShapeBuilders.fairyWing(
            attachX: 0.44,
            attachY: 0.44,
            spanX: 0.38,
            spanY: 0.26,
            isUpper: true,
            isRight: false,
          ),
        ),
        ColoringRegion(
          id: 'wing_ur',
          pathBuilder: ShapeBuilders.fairyWing(
            attachX: 0.56,
            attachY: 0.44,
            spanX: 0.38,
            spanY: 0.26,
            isUpper: true,
            isRight: true,
          ),
        ),
        ColoringRegion(
          id: 'wing_ll',
          pathBuilder: ShapeBuilders.fairyWing(
            attachX: 0.45,
            attachY: 0.50,
            spanX: 0.28,
            spanY: 0.24,
            isUpper: false,
            isRight: false,
          ),
        ),
        ColoringRegion(
          id: 'wing_lr',
          pathBuilder: ShapeBuilders.fairyWing(
            attachX: 0.55,
            attachY: 0.50,
            spanX: 0.28,
            spanY: 0.24,
            isUpper: false,
            isRight: true,
          ),
        ),
        // Inner stained-glass wing panels & teardrop jewels
        ColoringRegion(id: 'wing_gem_ul', pathBuilder: ShapeBuilders.teardrop(0.22, 0.35, 0.055, 0.075, angleRad: -0.7)),
        ColoringRegion(id: 'wing_gem_ur', pathBuilder: ShapeBuilders.teardrop(0.78, 0.35, 0.055, 0.075, angleRad: 0.7)),
        ColoringRegion(id: 'wing_gem_ll', pathBuilder: ShapeBuilders.heart(0.30, 0.61, 0.036)),
        ColoringRegion(id: 'wing_gem_lr', pathBuilder: ShapeBuilders.heart(0.70, 0.61, 0.036)),
        // Flowing fairy hair
        ColoringRegion(
          id: 'hair_back',
          pathBuilder: (s) => Path()
            ..moveTo(0.37 * s.width, 0.24 * s.height)
            ..cubicTo(0.29 * s.width, 0.34 * s.height, 0.31 * s.width, 0.46 * s.height, 0.37 * s.width, 0.50 * s.height)
            ..lineTo(0.63 * s.width, 0.50 * s.height)
            ..cubicTo(0.69 * s.width, 0.46 * s.height, 0.71 * s.width, 0.34 * s.height, 0.63 * s.width, 0.24 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.14 * s.height, 0.37 * s.width, 0.24 * s.height)
            ..close(),
        ),
        // Graceful fairy legs & ballet slippers
        ColoringRegion(id: 'leg_l', pathBuilder: ShapeBuilders.petal(0.455, 0.78, 0.022, 0.10, 0.08)),
        ColoringRegion(id: 'leg_r', pathBuilder: ShapeBuilders.petal(0.545, 0.78, 0.022, 0.10, -0.08)),
        ColoringRegion(id: 'shoe_l', pathBuilder: ShapeBuilders.oval(0.445, 0.875, 0.030, 0.018)),
        ColoringRegion(id: 'shoe_r', pathBuilder: ShapeBuilders.oval(0.555, 0.875, 0.030, 0.018)),
        // 5-petal layered fairy flower skirt!
        ColoringRegion(id: 'petal_1', pathBuilder: ShapeBuilders.teardrop(0.36, 0.63, 0.068, 0.12, angleRad: 0.48)),
        ColoringRegion(id: 'petal_5', pathBuilder: ShapeBuilders.teardrop(0.64, 0.63, 0.068, 0.12, angleRad: -0.48)),
        ColoringRegion(id: 'petal_2', pathBuilder: ShapeBuilders.teardrop(0.43, 0.65, 0.070, 0.135, angleRad: 0.22)),
        ColoringRegion(id: 'petal_4', pathBuilder: ShapeBuilders.teardrop(0.57, 0.65, 0.070, 0.135, angleRad: -0.22)),
        ColoringRegion(id: 'petal_3', pathBuilder: ShapeBuilders.teardrop(0.50, 0.66, 0.072, 0.145, angleRad: 0)),
        // Sweetheart bodice & petal waist garland
        ColoringRegion(
          id: 'bodice',
          pathBuilder: ShapeBuilders.sweetheartBodice(
            topY: 0.39,
            waistY: 0.53,
            topHalfW: 0.082,
            waistHalfW: 0.068,
          ),
        ),
        ColoringRegion(id: 'waist_flower', pathBuilder: ShapeBuilders.flower(0.50, 0.535, 0.036, petals: 5)),
        // Face, bangs & floral tiara
        ColoringRegion(id: 'face', pathBuilder: ShapeBuilders.oval(0.50, 0.29, 0.086, 0.092)),
        ColoringRegion(
          id: 'bangs',
          pathBuilder: (s) => Path()
            ..moveTo(0.41 * s.width, 0.275 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.165 * s.height, 0.59 * s.width, 0.275 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.23 * s.height, 0.41 * s.width, 0.275 * s.height)
            ..close(),
        ),
        ColoringRegion(id: 'crown', pathBuilder: ShapeBuilders.ornateCrown(0.50, 0.16, 0.155, 0.078)),
        ColoringRegion(id: 'crown_fl_l', pathBuilder: ShapeBuilders.flower(0.42, 0.19, 0.025, petals: 5)),
        ColoringRegion(id: 'crown_fl_r', pathBuilder: ShapeBuilders.flower(0.58, 0.19, 0.025, petals: 5)),
        // Magic wand star & stardust
        ColoringRegion(id: 'wand_star', pathBuilder: ShapeBuilders.star(0.86, 0.17, 0.068)),
        ColoringRegion(id: 'dust_1', pathBuilder: ShapeBuilders.star(0.75, 0.12, 0.028)),
        ColoringRegion(id: 'dust_2', pathBuilder: ShapeBuilders.star(0.90, 0.29, 0.026)),
        ColoringRegion(id: 'meadow_fl_l', pathBuilder: ShapeBuilders.flower(0.16, 0.87, 0.044, petals: 6)),
        ColoringRegion(id: 'meadow_fl_r', pathBuilder: ShapeBuilders.flower(0.84, 0.87, 0.044, petals: 6)),
      ],
      details: [
        ..._storybookPrincessFace(0.50, 0.298),
        // Wand shaft & sparkle swirl
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.58, 0.45), (0.82, 0.21)]), strokeWidth: 3.0),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.82, 0.11, 0.68, 0.07, 0.62, 0.16), strokeWidth: 1.6),
        // Delicate wing filigree veins
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.41, 0.43, 0.28, 0.34, 0.13, 0.31), strokeWidth: 1.5),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.59, 0.43, 0.72, 0.34, 0.87, 0.31), strokeWidth: 1.5),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Havfrue-prinsesse — Ornate Underwater Mermaid Princess
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _mermaidPrincess() {
    return ColoringPageTemplate(
      id: 'havfrue',
      title: 'Havfrue-prinsesse',
      emoji: '🧜‍♀️',
      category: 'Prinsesser',
      regions: [
        _sky(id: 'ocean'),
        _rollingHill(0.82, 0.78, 0.86, id: 'seabed_back'),
        _rollingHill(0.89, 0.85, 0.90, id: 'seabed_front'),
        // Bubbles & sunlit rays
        ColoringRegion(id: 'bubble_1', pathBuilder: ShapeBuilders.circle(0.14, 0.16, 0.046)),
        ColoringRegion(id: 'bubble_2', pathBuilder: ShapeBuilders.circle(0.22, 0.26, 0.030)),
        ColoringRegion(id: 'bubble_3', pathBuilder: ShapeBuilders.circle(0.84, 0.17, 0.050)),
        ColoringRegion(id: 'bubble_4', pathBuilder: ShapeBuilders.circle(0.77, 0.29, 0.028)),
        // Branching sea coral & kelp
        ColoringRegion(id: 'kelp_l1', pathBuilder: ShapeBuilders.teardrop(0.10, 0.72, 0.042, 0.13, angleRad: -0.22)),
        ColoringRegion(id: 'kelp_l2', pathBuilder: ShapeBuilders.teardrop(0.17, 0.76, 0.036, 0.10, angleRad: 0.18)),
        ColoringRegion(id: 'kelp_r1', pathBuilder: ShapeBuilders.teardrop(0.90, 0.72, 0.042, 0.13, angleRad: 0.22)),
        ColoringRegion(id: 'kelp_r2', pathBuilder: ShapeBuilders.teardrop(0.83, 0.76, 0.036, 0.10, angleRad: -0.18)),
        // Long flowing wavy mermaid hair
        ColoringRegion(
          id: 'hair_back',
          pathBuilder: (s) => Path()
            ..moveTo(0.35 * s.width, 0.22 * s.height)
            ..cubicTo(0.18 * s.width, 0.34 * s.height, 0.20 * s.width, 0.54 * s.height, 0.30 * s.width, 0.64 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.56 * s.height, 0.70 * s.width, 0.64 * s.height)
            ..cubicTo(0.80 * s.width, 0.54 * s.height, 0.82 * s.width, 0.34 * s.height, 0.65 * s.width, 0.22 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.12 * s.height, 0.35 * s.width, 0.22 * s.height)
            ..close(),
        ),
        // Ornate 3-lobed mermaid tail fluke fin
        ColoringRegion(id: 'fin_upper', pathBuilder: ShapeBuilders.teardrop(0.76, 0.70, 0.068, 0.115, angleRad: 1.05)),
        ColoringRegion(id: 'fin_lower', pathBuilder: ShapeBuilders.teardrop(0.68, 0.82, 0.068, 0.115, angleRad: 2.35)),
        ColoringRegion(id: 'fin_mid', pathBuilder: ShapeBuilders.teardrop(0.75, 0.77, 0.046, 0.085, angleRad: 1.65)),
        // Graceful curving mermaid tail
        ColoringRegion(
          id: 'tail_body',
          pathBuilder: (s) => Path()
            ..moveTo(0.415 * s.width, 0.51 * s.height)
            ..lineTo(0.585 * s.width, 0.51 * s.height)
            ..cubicTo(0.61 * s.width, 0.66 * s.height, 0.64 * s.width, 0.73 * s.height, 0.70 * s.width, 0.76 * s.height)
            ..cubicTo(0.58 * s.width, 0.88 * s.height, 0.37 * s.width, 0.86 * s.height, 0.35 * s.width, 0.72 * s.height)
            ..cubicTo(0.34 * s.width, 0.63 * s.height, 0.38 * s.width, 0.56 * s.height, 0.415 * s.width, 0.51 * s.height)
            ..close(),
        ),
        // Scalloped waist hip fins
        ColoringRegion(id: 'hip_l', pathBuilder: ShapeBuilders.teardrop(0.43, 0.53, 0.056, 0.044, angleRad: 0.65)),
        ColoringRegion(id: 'hip_r', pathBuilder: ShapeBuilders.teardrop(0.57, 0.53, 0.056, 0.044, angleRad: -0.65)),
        ColoringRegion(id: 'hip_c', pathBuilder: ShapeBuilders.diamond(0.50, 0.525, 0.028, 0.032)),
        // Arms & torso
        ColoringRegion(id: 'arm_l', pathBuilder: ShapeBuilders.petal(0.35, 0.47, 0.022, 0.075, 0.55)),
        ColoringRegion(id: 'arm_r', pathBuilder: ShapeBuilders.petal(0.65, 0.47, 0.022, 0.075, -0.55)),
        ColoringRegion(
          id: 'torso',
          pathBuilder: ShapeBuilders.polygon([(0.43, 0.38), (0.57, 0.38), (0.57, 0.515), (0.43, 0.515)]),
        ),
        // Ornate seashell bodice top
        ColoringRegion(id: 'shell_l', pathBuilder: ShapeBuilders.flower(0.455, 0.435, 0.044, petals: 5)),
        ColoringRegion(id: 'shell_r', pathBuilder: ShapeBuilders.flower(0.545, 0.435, 0.044, petals: 5)),
        // Pearl necklace
        ColoringRegion(id: 'pearl_1', pathBuilder: ShapeBuilders.circle(0.465, 0.385, 0.012)),
        ColoringRegion(id: 'pearl_2', pathBuilder: ShapeBuilders.circle(0.50, 0.394, 0.015)),
        ColoringRegion(id: 'pearl_3', pathBuilder: ShapeBuilders.circle(0.535, 0.385, 0.012)),
        // Face, bangs & shell tiara
        ColoringRegion(id: 'face', pathBuilder: ShapeBuilders.oval(0.50, 0.282, 0.088, 0.094)),
        ColoringRegion(
          id: 'bangs',
          pathBuilder: (s) => Path()
            ..moveTo(0.408 * s.width, 0.268 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.16 * s.height, 0.592 * s.width, 0.268 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.225 * s.height, 0.408 * s.width, 0.268 * s.height)
            ..close(),
        ),
        ColoringRegion(id: 'crown', pathBuilder: ShapeBuilders.ornateCrown(0.50, 0.148, 0.165, 0.082)),
        ColoringRegion(id: 'crown_pearl', pathBuilder: ShapeBuilders.circle(0.50, 0.155, 0.020)),
        // Seabed starfish & clam pearl
        ColoringRegion(id: 'starfish', pathBuilder: ShapeBuilders.star(0.24, 0.87, 0.062)),
        ColoringRegion(id: 'clam', pathBuilder: ShapeBuilders.flower(0.48, 0.90, 0.044, petals: 5)),
      ],
      details: [
        ..._storybookPrincessFace(0.50, 0.290),
        // Shimmering overlapping mermaid tail scales
        for (final (sx, sy) in [
          (0.44, 0.60),
          (0.52, 0.60),
          (0.41, 0.66),
          (0.49, 0.66),
          (0.56, 0.66),
          (0.44, 0.72),
          (0.52, 0.72),
          (0.48, 0.78),
        ])
          ColoringDetailLine(
            pathBuilder: ShapeBuilders.smile(sx, sy, 0.068, 0.028),
            strokeWidth: 1.6,
          ),
        // Hair waves
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.28, 0.36, 0.24, 0.46, 0.30, 0.56), strokeWidth: 1.5),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.72, 0.36, 0.76, 0.46, 0.70, 0.56), strokeWidth: 1.5),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Vinter-prinsesse — Ornate Snow Queen Princess
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _winterPrincess() {
    return ColoringPageTemplate(
      id: 'vinter_prinsesse',
      title: 'Vinter-prinsesse',
      emoji: '❄️',
      category: 'Prinsesser',
      regions: [
        _sky(),
        _rollingHill(0.82, 0.77, 0.82, id: 'snow_back'),
        // Layered snow pine trees
        ColoringRegion(id: 'pine_l1', pathBuilder: ShapeBuilders.polygon([(0.12, 0.62), (0.03, 0.83), (0.21, 0.83)])),
        ColoringRegion(id: 'pine_l2', pathBuilder: ShapeBuilders.polygon([(0.12, 0.50), (0.05, 0.68), (0.19, 0.68)])),
        ColoringRegion(id: 'pine_r1', pathBuilder: ShapeBuilders.polygon([(0.88, 0.62), (0.79, 0.83), (0.97, 0.83)])),
        ColoringRegion(id: 'pine_r2', pathBuilder: ShapeBuilders.polygon([(0.88, 0.50), (0.81, 0.68), (0.95, 0.68)])),
        // Moon & crystalline snowflake medallions
        ColoringRegion(id: 'moon', pathBuilder: ShapeBuilders.circle(0.16, 0.16, 0.066)),
        ColoringRegion(id: 'flake_r', pathBuilder: ShapeBuilders.star(0.84, 0.18, 0.068, points: 6, innerRatio: 0.46)),
        ColoringRegion(id: 'flake_l', pathBuilder: ShapeBuilders.star(0.18, 0.38, 0.050, points: 6, innerRatio: 0.46)),
        // Sweeping royal snowflake cape
        ColoringRegion(
          id: 'cape',
          pathBuilder: (s) => Path()
            ..moveTo(0.39 * s.width, 0.38 * s.height)
            ..cubicTo(0.20 * s.width, 0.54 * s.height, 0.15 * s.width, 0.74 * s.height, 0.14 * s.width, 0.90 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.96 * s.height, 0.86 * s.width, 0.90 * s.height)
            ..cubicTo(0.85 * s.width, 0.74 * s.height, 0.80 * s.width, 0.54 * s.height, 0.61 * s.width, 0.38 * s.height)
            ..close(),
        ),
        // High crystalline snow-queen collar
        ColoringRegion(
          id: 'high_collar',
          pathBuilder: ShapeBuilders.polygon([
            (0.38, 0.38),
            (0.34, 0.27),
            (0.44, 0.32),
            (0.56, 0.32),
            (0.66, 0.27),
            (0.62, 0.38),
          ]),
        ),
        // Hair & long side braid segments
        ColoringRegion(id: 'hair_top', pathBuilder: ShapeBuilders.oval(0.50, 0.28, 0.118, 0.112)),
        // Crystal scalloped ballgown
        ColoringRegion(
          id: 'gown_skirt',
          pathBuilder: ShapeBuilders.scallopedGown(
            waistY: 0.51,
            hemY: 0.89,
            waistHalfW: 0.08,
            hemHalfW: 0.26,
            scallops: 5,
            scallopDepth: 0.024,
          ),
        ),
        // Icicle overskirt
        ColoringRegion(
          id: 'icicle_skirt',
          pathBuilder: ShapeBuilders.polygon([
            (0.42, 0.51),
            (0.58, 0.51),
            (0.66, 0.67),
            (0.58, 0.61),
            (0.50, 0.70),
            (0.42, 0.61),
            (0.34, 0.67),
          ]),
        ),
        ColoringRegion(id: 'dress_flake', pathBuilder: ShapeBuilders.star(0.50, 0.77, 0.072, points: 6, innerRatio: 0.45)),
        // Sweetheart ice bodice & plush fur trim
        ColoringRegion(
          id: 'bodice',
          pathBuilder: ShapeBuilders.sweetheartBodice(
            topY: 0.39,
            waistY: 0.515,
            topHalfW: 0.086,
            waistHalfW: 0.070,
          ),
        ),
        ColoringRegion(id: 'fur_trim', pathBuilder: ShapeBuilders.rrect(0.38, 0.372, 0.24, 0.048, radius: 0.024)),
        ColoringRegion(id: 'bodice_gem', pathBuilder: ShapeBuilders.diamond(0.50, 0.455, 0.025, 0.036)),
        // Sculpted side braid with 3 sections
        ColoringRegion(id: 'braid_1', pathBuilder: ShapeBuilders.oval(0.59, 0.39, 0.034, 0.036)),
        ColoringRegion(id: 'braid_2', pathBuilder: ShapeBuilders.oval(0.615, 0.45, 0.032, 0.034)),
        ColoringRegion(id: 'braid_3', pathBuilder: ShapeBuilders.teardrop(0.635, 0.515, 0.026, 0.042, angleRad: -0.25)),
        // Face & faceted ice tiara
        ColoringRegion(id: 'face', pathBuilder: ShapeBuilders.oval(0.50, 0.28, 0.085, 0.090)),
        ColoringRegion(id: 'tiara', pathBuilder: ShapeBuilders.ornateCrown(0.50, 0.145, 0.175, 0.088)),
        ColoringRegion(id: 'tiara_gem', pathBuilder: ShapeBuilders.diamond(0.50, 0.15, 0.020, 0.030)),
      ],
      details: [
        ..._storybookPrincessFace(0.50, 0.288),
        ..._snowflakeFiligree(0.84, 0.18, 0.056),
        ..._snowflakeFiligree(0.50, 0.77, 0.060),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 5. Eventyr-slot — Grand 5-Tower Fairytale Palace
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _fairytaleCastle() {
    return ColoringPageTemplate(
      id: 'eventyr_slot',
      title: 'Eventyr-slot',
      emoji: '🏰',
      category: 'Eventyr',
      regions: [
        _sky(),
        _rollingHill(0.81, 0.74, 0.81, id: 'hill_back'),
        _rollingHill(0.87, 0.82, 0.87, id: 'hill_front'),
        ColoringRegion(id: 'sun', pathBuilder: ShapeBuilders.circle(0.85, 0.14, 0.072)),
        ColoringRegion(id: 'cloud_l', pathBuilder: ShapeBuilders.cloud(0.18, 0.15, 0.105)),
        ColoringRegion(id: 'cloud_r', pathBuilder: ShapeBuilders.cloud(0.64, 0.13, 0.075)),
        // Tall central royal spire
        ColoringRegion(id: 'tower_c', pathBuilder: ShapeBuilders.rrect(0.425, 0.25, 0.15, 0.30)),
        ColoringRegion(id: 'roof_c', pathBuilder: ShapeBuilders.polygon([(0.50, 0.07), (0.40, 0.255), (0.60, 0.255)])),
        ColoringRegion(id: 'flag_c', pathBuilder: ShapeBuilders.polygon([(0.50, 0.025), (0.60, 0.055), (0.50, 0.085)])),
        // Two inner mid-spires
        ColoringRegion(id: 'tower_ml', pathBuilder: ShapeBuilders.rrect(0.285, 0.35, 0.125, 0.28)),
        ColoringRegion(id: 'roof_ml', pathBuilder: ShapeBuilders.polygon([(0.347, 0.19), (0.265, 0.355), (0.43, 0.355)])),
        ColoringRegion(id: 'flag_ml', pathBuilder: ShapeBuilders.polygon([(0.347, 0.145), (0.425, 0.17), (0.347, 0.195)])),
        ColoringRegion(id: 'tower_mr', pathBuilder: ShapeBuilders.rrect(0.59, 0.35, 0.125, 0.28)),
        ColoringRegion(id: 'roof_mr', pathBuilder: ShapeBuilders.polygon([(0.653, 0.19), (0.57, 0.355), (0.735, 0.355)])),
        ColoringRegion(id: 'flag_mr', pathBuilder: ShapeBuilders.polygon([(0.653, 0.145), (0.73, 0.17), (0.653, 0.195)])),
        // Outer crenellated bastion towers
        ColoringRegion(id: 'tower_ol', pathBuilder: ShapeBuilders.battlementWall(0.11, 0.45, 0.16, 0.39, merlons: 3)),
        ColoringRegion(id: 'roof_ol', pathBuilder: ShapeBuilders.polygon([(0.19, 0.30), (0.10, 0.45), (0.28, 0.45)])),
        ColoringRegion(id: 'tower_or', pathBuilder: ShapeBuilders.battlementWall(0.73, 0.45, 0.16, 0.39, merlons: 3)),
        ColoringRegion(id: 'roof_or', pathBuilder: ShapeBuilders.polygon([(0.81, 0.30), (0.72, 0.45), (0.90, 0.45)])),
        // Grand battlemented curtain wall
        ColoringRegion(id: 'wall_main', pathBuilder: ShapeBuilders.battlementWall(0.25, 0.50, 0.50, 0.34, merlons: 6)),
        // Gothic arched drawbridge gate + frame
        ColoringRegion(id: 'gate_frame', pathBuilder: ShapeBuilders.arch(0.40, 0.59, 0.20, 0.25, pointed: true)),
        ColoringRegion(id: 'gate_door', pathBuilder: ShapeBuilders.arch(0.425, 0.62, 0.15, 0.22, pointed: true)),
        // Rose window & gothic windows
        ColoringRegion(id: 'rose_win', pathBuilder: ShapeBuilders.circle(0.50, 0.35, 0.044)),
        ColoringRegion(id: 'win_ml', pathBuilder: ShapeBuilders.arch(0.32, 0.41, 0.055, 0.085, pointed: true)),
        ColoringRegion(id: 'win_mr', pathBuilder: ShapeBuilders.arch(0.625, 0.41, 0.055, 0.085, pointed: true)),
        ColoringRegion(id: 'win_ol', pathBuilder: ShapeBuilders.arch(0.16, 0.56, 0.06, 0.10, pointed: true)),
        ColoringRegion(id: 'win_or', pathBuilder: ShapeBuilders.arch(0.78, 0.56, 0.06, 0.10, pointed: true)),
        // Cobblestone winding castle path
        ColoringRegion(
          id: 'path',
          pathBuilder: (s) => Path()
            ..moveTo(0.43 * s.width, 0.84 * s.height)
            ..lineTo(0.57 * s.width, 0.84 * s.height)
            ..quadraticBezierTo(0.62 * s.width, 0.92 * s.height, 0.72 * s.width, s.height)
            ..lineTo(0.28 * s.width, s.height)
            ..quadraticBezierTo(0.38 * s.width, 0.92 * s.height, 0.43 * s.width, 0.84 * s.height)
            ..close(),
        ),
        // Royal rose bushes
        ColoringRegion(id: 'bush_l', pathBuilder: ShapeBuilders.cloud(0.12, 0.84, 0.095)),
        ColoringRegion(id: 'bush_r', pathBuilder: ShapeBuilders.cloud(0.88, 0.84, 0.095)),
        ColoringRegion(id: 'bush_fl_l', pathBuilder: ShapeBuilders.flower(0.12, 0.84, 0.032, petals: 5)),
        ColoringRegion(id: 'bush_fl_r', pathBuilder: ShapeBuilders.flower(0.88, 0.84, 0.032, petals: 5)),
      ],
      details: [
        // Double door center & planks
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.50, 0.62), (0.50, 0.84)]), strokeWidth: 2.2),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.43, 0.73), (0.57, 0.73)]), strokeWidth: 1.6),
        // Rose window spokes
        ..._snowflakeFiligree(0.50, 0.35, 0.040),
        // Spire roof diagonal stripes
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.44, 0.18), (0.56, 0.18)]), strokeWidth: 1.5),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.42, 0.22), (0.58, 0.22)]), strokeWidth: 1.5),
        // Flagpoles
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.50, 0.025), (0.50, 0.09)]), strokeWidth: 2.2),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.347, 0.145), (0.347, 0.20)]), strokeWidth: 2.0),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.653, 0.145), (0.653, 0.20)]), strokeWidth: 2.0),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Enhjørning — Majestic Storybook Unicorn with Floral Wreath & Rainbow
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _magicalUnicorn() {
    return ColoringPageTemplate(
      id: 'enhjoerning',
      title: 'Enhjørning',
      emoji: '🦄',
      category: 'Dyr & Magi',
      regions: [
        _sky(),
        // 4-band sweeping rainbow
        ColoringRegion(id: 'rb_1', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.83, 0.48, 0.42)),
        ColoringRegion(id: 'rb_2', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.83, 0.42, 0.36)),
        ColoringRegion(id: 'rb_3', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.83, 0.36, 0.30)),
        ColoringRegion(id: 'rb_4', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.83, 0.30, 0.24)),
        _rollingHill(0.81, 0.76, 0.82),
        ColoringRegion(id: 'cloud_l', pathBuilder: ShapeBuilders.cloud(0.14, 0.77, 0.095)),
        ColoringRegion(id: 'cloud_r', pathBuilder: ShapeBuilders.cloud(0.86, 0.77, 0.095)),
        // Flowing 3-lock wavy unicorn tail
        ColoringRegion(id: 'tail_1', pathBuilder: ShapeBuilders.teardrop(0.78, 0.56, 0.060, 0.115, angleRad: -0.95)),
        ColoringRegion(id: 'tail_2', pathBuilder: ShapeBuilders.teardrop(0.81, 0.63, 0.056, 0.105, angleRad: -0.65)),
        ColoringRegion(id: 'tail_3', pathBuilder: ShapeBuilders.teardrop(0.77, 0.69, 0.048, 0.095, angleRad: -0.35)),
        // Graceful tapered legs + hooves
        ColoringRegion(id: 'leg_1', pathBuilder: ShapeBuilders.rrect(0.365, 0.62, 0.052, 0.22, radius: 0.022)),
        ColoringRegion(id: 'leg_2', pathBuilder: ShapeBuilders.rrect(0.45, 0.63, 0.052, 0.21, radius: 0.022)),
        ColoringRegion(id: 'leg_3', pathBuilder: ShapeBuilders.rrect(0.585, 0.62, 0.052, 0.22, radius: 0.022)),
        ColoringRegion(id: 'leg_4', pathBuilder: ShapeBuilders.rrect(0.66, 0.63, 0.052, 0.21, radius: 0.022)),
        ColoringRegion(id: 'hoof_1', pathBuilder: ShapeBuilders.rrect(0.365, 0.795, 0.052, 0.045, radius: 0.012)),
        ColoringRegion(id: 'hoof_2', pathBuilder: ShapeBuilders.rrect(0.45, 0.795, 0.052, 0.045, radius: 0.012)),
        ColoringRegion(id: 'hoof_3', pathBuilder: ShapeBuilders.rrect(0.585, 0.795, 0.052, 0.045, radius: 0.012)),
        ColoringRegion(id: 'hoof_4', pathBuilder: ShapeBuilders.rrect(0.66, 0.795, 0.052, 0.045, radius: 0.012)),
        // Sculpted equine body + royal saddle cloth
        ColoringRegion(id: 'body', pathBuilder: ShapeBuilders.oval(0.54, 0.58, 0.195, 0.118)),
        ColoringRegion(
          id: 'saddle',
          pathBuilder: (s) => Path()
            ..moveTo(0.47 * s.width, 0.475 * s.height)
            ..quadraticBezierTo(0.56 * s.width, 0.495 * s.height, 0.64 * s.width, 0.475 * s.height)
            ..lineTo(0.63 * s.width, 0.61 * s.height)
            ..quadraticBezierTo(0.555 * s.width, 0.65 * s.height, 0.48 * s.width, 0.61 * s.height)
            ..close(),
        ),
        ColoringRegion(id: 'saddle_star', pathBuilder: ShapeBuilders.star(0.555, 0.555, 0.042)),
        // 4 layered rainbow mane locks!
        ColoringRegion(id: 'mane_1', pathBuilder: ShapeBuilders.teardrop(0.44, 0.30, 0.048, 0.082, angleRad: -0.95)),
        ColoringRegion(id: 'mane_2', pathBuilder: ShapeBuilders.teardrop(0.47, 0.37, 0.048, 0.082, angleRad: -0.82)),
        ColoringRegion(id: 'mane_3', pathBuilder: ShapeBuilders.teardrop(0.485, 0.44, 0.046, 0.078, angleRad: -0.72)),
        ColoringRegion(id: 'mane_4', pathBuilder: ShapeBuilders.teardrop(0.32, 0.27, 0.036, 0.062, angleRad: 0.55)),
        // Arched neck, head, ear, muzzle
        ColoringRegion(
          id: 'neck',
          pathBuilder: (s) => Path()
            ..moveTo(0.34 * s.width, 0.33 * s.height)
            ..quadraticBezierTo(0.43 * s.width, 0.33 * s.height, 0.47 * s.width, 0.52 * s.height)
            ..lineTo(0.35 * s.width, 0.56 * s.height)
            ..quadraticBezierTo(0.33 * s.width, 0.44 * s.height, 0.34 * s.width, 0.33 * s.height)
            ..close(),
        ),
        ColoringRegion(id: 'ear', pathBuilder: ShapeBuilders.teardrop(0.355, 0.25, 0.028, 0.055, angleRad: -0.15)),
        ColoringRegion(id: 'head', pathBuilder: ShapeBuilders.oval(0.305, 0.355, 0.105, 0.070)),
        ColoringRegion(id: 'muzzle', pathBuilder: ShapeBuilders.oval(0.22, 0.375, 0.048, 0.048)),
        // Floral neck wreath!
        ColoringRegion(id: 'wreath_1', pathBuilder: ShapeBuilders.flower(0.37, 0.48, 0.028, petals: 5)),
        ColoringRegion(id: 'wreath_2', pathBuilder: ShapeBuilders.flower(0.42, 0.50, 0.028, petals: 5)),
        // Spiral unicorn horn
        ColoringRegion(id: 'horn', pathBuilder: ShapeBuilders.polygon([(0.17, 0.14), (0.305, 0.295), (0.248, 0.325)])),
        ColoringRegion(id: 'sky_star', pathBuilder: ShapeBuilders.star(0.14, 0.16, 0.048)),
        ColoringRegion(id: 'sky_star_r', pathBuilder: ShapeBuilders.star(0.86, 0.18, 0.044)),
      ],
      details: [
        ColoringDetailLine(pathBuilder: ShapeBuilders.oval(0.298, 0.342, 0.013, 0.015), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.294, 0.337, 0.0045), filled: true, color: Colors.white),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.308, 0.330), (0.320, 0.322)]), strokeWidth: 1.5),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.218, 0.392, 0.042, 0.018), strokeWidth: 2.0),
        // Spiral horn grooves
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.205, 0.20), (0.245, 0.215)]), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.228, 0.245), (0.275, 0.262)]), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.248, 0.285), (0.295, 0.302)]), strokeWidth: 1.8),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 7. Prinsesse-karet — Ornate Cinderella Pumpkin Carriage
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _royalCarriage() {
    return ColoringPageTemplate(
      id: 'karet',
      title: 'Prinsesse-karet',
      emoji: '👑',
      category: 'Eventyr',
      regions: [
        _sky(),
        _rollingHill(0.82, 0.79, 0.82),
        ColoringRegion(id: 'cloud_l', pathBuilder: ShapeBuilders.cloud(0.19, 0.15, 0.095)),
        ColoringRegion(id: 'cloud_r', pathBuilder: ShapeBuilders.cloud(0.81, 0.16, 0.095)),
        ColoringRegion(id: 'star_c', pathBuilder: ShapeBuilders.star(0.50, 0.09, 0.045)),
        // Scrolled royal undercarriage
        ColoringRegion(
          id: 'chassis',
          pathBuilder: (s) => Path()
            ..moveTo(0.14 * s.width, 0.72 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.80 * s.height, 0.86 * s.width, 0.72 * s.height)
            ..lineTo(0.84 * s.width, 0.78 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.84 * s.height, 0.16 * s.width, 0.78 * s.height)
            ..close(),
        ),
        // Ornate 5-ribbed Cinderella pumpkin body
        ColoringRegion(id: 'rib_ol', pathBuilder: ShapeBuilders.oval(0.30, 0.51, 0.135, 0.20)),
        ColoringRegion(id: 'rib_or', pathBuilder: ShapeBuilders.oval(0.70, 0.51, 0.135, 0.20)),
        ColoringRegion(id: 'rib_il', pathBuilder: ShapeBuilders.oval(0.39, 0.505, 0.14, 0.22)),
        ColoringRegion(id: 'rib_ir', pathBuilder: ShapeBuilders.oval(0.61, 0.505, 0.14, 0.22)),
        ColoringRegion(id: 'rib_c', pathBuilder: ShapeBuilders.oval(0.50, 0.50, 0.145, 0.235)),
        // Arched royal window + draped curtains inside
        ColoringRegion(id: 'window_bg', pathBuilder: ShapeBuilders.arch(0.41, 0.38, 0.18, 0.22, pointed: true)),
        ColoringRegion(
          id: 'curtain_l',
          pathBuilder: (s) => Path()
            ..moveTo(0.41 * s.width, 0.44 * s.height)
            ..quadraticBezierTo(0.46 * s.width, 0.44 * s.height, 0.47 * s.width, 0.50 * s.height)
            ..quadraticBezierTo(0.43 * s.width, 0.54 * s.height, 0.41 * s.width, 0.58 * s.height)
            ..close(),
        ),
        ColoringRegion(
          id: 'curtain_r',
          pathBuilder: (s) => Path()
            ..moveTo(0.59 * s.width, 0.44 * s.height)
            ..quadraticBezierTo(0.54 * s.width, 0.44 * s.height, 0.53 * s.width, 0.50 * s.height)
            ..quadraticBezierTo(0.57 * s.width, 0.54 * s.height, 0.59 * s.width, 0.58 * s.height)
            ..close(),
        ),
        // Door lower panel heart emblem
        ColoringRegion(id: 'door_heart', pathBuilder: ShapeBuilders.heart(0.50, 0.655, 0.036)),
        // Ornate roof crown finial + jewel
        ColoringRegion(id: 'roof_crown', pathBuilder: ShapeBuilders.ornateCrown(0.50, 0.23, 0.22, 0.105)),
        ColoringRegion(id: 'roof_gem', pathBuilder: ShapeBuilders.diamond(0.50, 0.24, 0.022, 0.030)),
        // Hanging side coach lanterns
        ColoringRegion(id: 'lantern_l', pathBuilder: ShapeBuilders.diamond(0.15, 0.49, 0.036, 0.052)),
        ColoringRegion(id: 'lantern_r', pathBuilder: ShapeBuilders.diamond(0.85, 0.49, 0.036, 0.052)),
        // Ornate spoked royal wheels (outer rim, rosette ring, hub)
        ColoringRegion(id: 'wheel_l', pathBuilder: ShapeBuilders.circle(0.29, 0.76, 0.132)),
        ColoringRegion(id: 'wheel_l_mid', pathBuilder: ShapeBuilders.circle(0.29, 0.76, 0.095)),
        ColoringRegion(id: 'hub_l', pathBuilder: ShapeBuilders.flower(0.29, 0.76, 0.038, petals: 6)),
        ColoringRegion(id: 'wheel_r', pathBuilder: ShapeBuilders.circle(0.71, 0.76, 0.132)),
        ColoringRegion(id: 'wheel_r_mid', pathBuilder: ShapeBuilders.circle(0.71, 0.76, 0.095)),
        ColoringRegion(id: 'hub_r', pathBuilder: ShapeBuilders.flower(0.71, 0.76, 0.038, petals: 6)),
      ],
      details: [
        for (final cx in [0.29, 0.71]) ..._snowflakeFiligree(cx, 0.76, 0.092),
        // Scrollwork flourish arms to lanterns
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.19, 0.42, 0.14, 0.39, 0.15, 0.44), strokeWidth: 2.2),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.81, 0.42, 0.86, 0.39, 0.85, 0.44), strokeWidth: 2.2),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 8. Kongelig krone — Baroque Faceted Tiara & Velvet Cushion
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _royalCrown() {
    return ColoringPageTemplate(
      id: 'krone',
      title: 'Kongelig krone',
      emoji: '💎',
      category: 'Skatte',
      regions: [
        _sky(),
        // Decorative corner medallions & sparkles
        ColoringRegion(id: 'bg_heart_l', pathBuilder: ShapeBuilders.heart(0.15, 0.18, 0.054)),
        ColoringRegion(id: 'bg_heart_r', pathBuilder: ShapeBuilders.heart(0.85, 0.18, 0.054)),
        ColoringRegion(id: 'bg_star_c', pathBuilder: ShapeBuilders.star(0.50, 0.10, 0.052)),
        ColoringRegion(id: 'bg_star_l', pathBuilder: ShapeBuilders.star(0.28, 0.14, 0.028)),
        ColoringRegion(id: 'bg_star_r', pathBuilder: ShapeBuilders.star(0.72, 0.14, 0.028)),
        // Plush velvet royal cushion + corner tassels
        ColoringRegion(id: 'tassel_l', pathBuilder: ShapeBuilders.teardrop(0.11, 0.81, 0.044, 0.068, angleRad: 0.35)),
        ColoringRegion(id: 'tassel_r', pathBuilder: ShapeBuilders.teardrop(0.89, 0.81, 0.044, 0.068, angleRad: -0.35)),
        ColoringRegion(id: 'cushion', pathBuilder: ShapeBuilders.rrect(0.14, 0.65, 0.72, 0.23, radius: 0.095)),
        ColoringRegion(id: 'cushion_trim', pathBuilder: ShapeBuilders.rrect(0.18, 0.69, 0.64, 0.15, radius: 0.065)),
        ColoringRegion(id: 'cushion_star', pathBuilder: ShapeBuilders.star(0.50, 0.765, 0.058)),
        // Grand 5-peak filigree royal crown
        ColoringRegion(id: 'crown_body', pathBuilder: ShapeBuilders.ornateCrown(0.50, 0.42, 0.68, 0.36)),
        // 5 pearled crown peak finials
        ColoringRegion(id: 'pearl_1', pathBuilder: ShapeBuilders.circle(0.145, 0.34, 0.030)),
        ColoringRegion(id: 'pearl_2', pathBuilder: ShapeBuilders.circle(0.322, 0.275, 0.036)),
        ColoringRegion(id: 'pearl_3', pathBuilder: ShapeBuilders.circle(0.50, 0.215, 0.044)),
        ColoringRegion(id: 'pearl_4', pathBuilder: ShapeBuilders.circle(0.678, 0.275, 0.036)),
        ColoringRegion(id: 'pearl_5', pathBuilder: ShapeBuilders.circle(0.855, 0.34, 0.030)),
        // Ornate lower headband
        ColoringRegion(id: 'crown_band', pathBuilder: ShapeBuilders.rrect(0.17, 0.555, 0.66, 0.11, radius: 0.032)),
        // Big faceted gemstones!
        ColoringRegion(id: 'gem_center', pathBuilder: ShapeBuilders.heart(0.50, 0.455, 0.072)),
        ColoringRegion(id: 'gem_l', pathBuilder: ShapeBuilders.diamond(0.32, 0.455, 0.048, 0.064)),
        ColoringRegion(id: 'gem_r', pathBuilder: ShapeBuilders.diamond(0.68, 0.455, 0.048, 0.064)),
        ColoringRegion(id: 'band_gem_1', pathBuilder: ShapeBuilders.diamond(0.27, 0.61, 0.030, 0.034)),
        ColoringRegion(id: 'band_gem_2', pathBuilder: ShapeBuilders.circle(0.385, 0.61, 0.025)),
        ColoringRegion(id: 'band_gem_3', pathBuilder: ShapeBuilders.diamond(0.50, 0.61, 0.038, 0.038)),
        ColoringRegion(id: 'band_gem_4', pathBuilder: ShapeBuilders.circle(0.615, 0.61, 0.025)),
        ColoringRegion(id: 'band_gem_5', pathBuilder: ShapeBuilders.diamond(0.73, 0.61, 0.030, 0.034)),
      ],
      details: [
        // Gemstone internal facet lines for jewel brilliance!
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.32, 0.415), (0.345, 0.455), (0.32, 0.495), (0.295, 0.455), (0.32, 0.415)]), strokeWidth: 1.5),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.68, 0.415), (0.705, 0.455), (0.68, 0.495), (0.655, 0.455), (0.68, 0.415)]), strokeWidth: 1.5),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.455, 0.43, 0.50, 0.40, 0.545, 0.43), strokeWidth: 1.5),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 9. Prinsesse-kat — Fluffy Royal Princess Kitty on Jeweled Cushion
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _princessKitty() {
    return ColoringPageTemplate(
      id: 'prinsesse_kat',
      title: 'Prinsesse-kat',
      emoji: '🐱',
      category: 'Dyr & Magi',
      regions: [
        _sky(),
        // Royal draped curtains in corners
        ColoringRegion(
          id: 'drape_l',
          pathBuilder: (s) => Path()
            ..moveTo(0, 0)
            ..lineTo(0.24 * s.width, 0)
            ..quadraticBezierTo(0.20 * s.width, 0.25 * s.height, 0, 0.42 * s.height)
            ..close(),
        ),
        ColoringRegion(
          id: 'drape_r',
          pathBuilder: (s) => Path()
            ..moveTo(s.width, 0)
            ..lineTo(0.76 * s.width, 0)
            ..quadraticBezierTo(0.80 * s.width, 0.25 * s.height, s.width, 0.42 * s.height)
            ..close(),
        ),
        ColoringRegion(id: 'heart_l', pathBuilder: ShapeBuilders.heart(0.22, 0.26, 0.044)),
        ColoringRegion(id: 'heart_r', pathBuilder: ShapeBuilders.heart(0.78, 0.26, 0.044)),
        // Royal pillow & trim
        ColoringRegion(id: 'pillow', pathBuilder: ShapeBuilders.rrect(0.15, 0.74, 0.70, 0.17, radius: 0.085)),
        ColoringRegion(id: 'pillow_band', pathBuilder: ShapeBuilders.rrect(0.20, 0.79, 0.60, 0.07, radius: 0.035)),
        // Fluffy curling tail
        ColoringRegion(id: 'tail', pathBuilder: ShapeBuilders.teardrop(0.75, 0.64, 0.060, 0.14, angleRad: 0.78)),
        // Fluffy body, belly & paws
        ColoringRegion(id: 'body', pathBuilder: ShapeBuilders.oval(0.50, 0.64, 0.175, 0.155)),
        ColoringRegion(id: 'belly', pathBuilder: ShapeBuilders.oval(0.50, 0.67, 0.098, 0.098)),
        ColoringRegion(id: 'paw_l', pathBuilder: ShapeBuilders.oval(0.41, 0.76, 0.056, 0.036)),
        ColoringRegion(id: 'paw_r', pathBuilder: ShapeBuilders.oval(0.59, 0.76, 0.056, 0.036)),
        // Outer & inner ears
        ColoringRegion(id: 'ear_l', pathBuilder: ShapeBuilders.polygon([(0.34, 0.36), (0.315, 0.19), (0.45, 0.275)])),
        ColoringRegion(id: 'ear_r', pathBuilder: ShapeBuilders.polygon([(0.66, 0.36), (0.685, 0.19), (0.55, 0.275)])),
        ColoringRegion(id: 'ear_l_in', pathBuilder: ShapeBuilders.polygon([(0.36, 0.33), (0.345, 0.235), (0.425, 0.285)])),
        ColoringRegion(id: 'ear_r_in', pathBuilder: ShapeBuilders.polygon([(0.64, 0.33), (0.655, 0.235), (0.575, 0.285)])),
        // Cheek fluff tufts + head
        ColoringRegion(id: 'head', pathBuilder: ShapeBuilders.oval(0.50, 0.39, 0.168, 0.138)),
        ColoringRegion(id: 'nose', pathBuilder: ShapeBuilders.heart(0.50, 0.415, 0.022)),
        // Lacy ruffled royal collar + big satin bow + heart locket
        ColoringRegion(id: 'collar_l', pathBuilder: ShapeBuilders.flower(0.42, 0.535, 0.055, petals: 5)),
        ColoringRegion(id: 'collar_r', pathBuilder: ShapeBuilders.flower(0.58, 0.535, 0.055, petals: 5)),
        ColoringRegion(id: 'bow_l', pathBuilder: ShapeBuilders.teardrop(0.435, 0.535, 0.040, 0.068, angleRad: 1.35)),
        ColoringRegion(id: 'bow_r', pathBuilder: ShapeBuilders.teardrop(0.565, 0.535, 0.040, 0.068, angleRad: -1.35)),
        ColoringRegion(id: 'locket', pathBuilder: ShapeBuilders.heart(0.50, 0.565, 0.036)),
        // Ornate mini crown + gem
        ColoringRegion(id: 'crown', pathBuilder: ShapeBuilders.ornateCrown(0.50, 0.21, 0.19, 0.10)),
        ColoringRegion(id: 'crown_gem', pathBuilder: ShapeBuilders.diamond(0.50, 0.22, 0.020, 0.028)),
        // Yarn ball
        ColoringRegion(id: 'yarn', pathBuilder: ShapeBuilders.circle(0.19, 0.72, 0.062)),
      ],
      details: [
        // Big sparkling anime kitty eyes
        ColoringDetailLine(pathBuilder: ShapeBuilders.oval(0.432, 0.372, 0.020, 0.024), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.oval(0.568, 0.372, 0.020, 0.024), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.426, 0.364, 0.007), filled: true, color: Colors.white),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.562, 0.364, 0.007), filled: true, color: Colors.white),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.438, 0.380, 0.004), filled: true, color: Colors.white),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.574, 0.380, 0.004), filled: true, color: Colors.white),
        // Kitty mouth & whiskers
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.476, 0.438, 0.048, 0.020), strokeWidth: 2.0),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.524, 0.438, 0.048, 0.020), strokeWidth: 2.0),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.29, 0.39), (0.39, 0.405)]), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.29, 0.43), (0.39, 0.425)]), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.71, 0.39), (0.61, 0.405)]), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.71, 0.43), (0.61, 0.425)]), strokeWidth: 1.8),
        // Yarn texture curves
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.14, 0.70, 0.19, 0.67, 0.24, 0.71), strokeWidth: 1.5),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.15, 0.75, 0.20, 0.72, 0.24, 0.75), strokeWidth: 1.5),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 10. Sommerfugle-have — Stained-Glass Jewel Butterfly & Blooming Roses
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _butterflyGarden() {
    return ColoringPageTemplate(
      id: 'sommerfugl',
      title: 'Sommerfugle-have',
      emoji: '🦋',
      category: 'Natur',
      regions: [
        _sky(),
        _rollingHill(0.82, 0.78, 0.82),
        ColoringRegion(id: 'sun', pathBuilder: ShapeBuilders.circle(0.14, 0.14, 0.068)),
        ColoringRegion(id: 'cloud_r', pathBuilder: ShapeBuilders.cloud(0.84, 0.14, 0.09)),
        // Ornate sculpted butterfly wings
        ColoringRegion(
          id: 'wing_ul',
          pathBuilder: ShapeBuilders.fairyWing(
            attachX: 0.47,
            attachY: 0.44,
            spanX: 0.40,
            spanY: 0.28,
            isUpper: true,
            isRight: false,
          ),
        ),
        ColoringRegion(
          id: 'wing_ur',
          pathBuilder: ShapeBuilders.fairyWing(
            attachX: 0.53,
            attachY: 0.44,
            spanX: 0.40,
            spanY: 0.28,
            isUpper: true,
            isRight: true,
          ),
        ),
        ColoringRegion(
          id: 'wing_ll',
          pathBuilder: ShapeBuilders.fairyWing(
            attachX: 0.47,
            attachY: 0.50,
            spanX: 0.31,
            spanY: 0.28,
            isUpper: false,
            isRight: false,
          ),
        ),
        ColoringRegion(
          id: 'wing_lr',
          pathBuilder: ShapeBuilders.fairyWing(
            attachX: 0.53,
            attachY: 0.50,
            spanX: 0.31,
            spanY: 0.28,
            isUpper: false,
            isRight: true,
          ),
        ),
        // Symmetrical stained-glass mosaic wing panels
        ColoringRegion(id: 'pat_ul_1', pathBuilder: ShapeBuilders.teardrop(0.22, 0.33, 0.062, 0.088, angleRad: -0.82)),
        ColoringRegion(id: 'pat_ur_1', pathBuilder: ShapeBuilders.teardrop(0.78, 0.33, 0.062, 0.088, angleRad: 0.82)),
        ColoringRegion(id: 'pat_ul_2', pathBuilder: ShapeBuilders.diamond(0.35, 0.42, 0.044, 0.056)),
        ColoringRegion(id: 'pat_ur_2', pathBuilder: ShapeBuilders.diamond(0.65, 0.42, 0.044, 0.056)),
        ColoringRegion(id: 'pat_ul_3', pathBuilder: ShapeBuilders.circle(0.17, 0.44, 0.030)),
        ColoringRegion(id: 'pat_ur_3', pathBuilder: ShapeBuilders.circle(0.83, 0.44, 0.030)),
        ColoringRegion(id: 'pat_ll_1', pathBuilder: ShapeBuilders.heart(0.32, 0.62, 0.050)),
        ColoringRegion(id: 'pat_lr_1', pathBuilder: ShapeBuilders.heart(0.68, 0.62, 0.050)),
        ColoringRegion(id: 'pat_ll_2', pathBuilder: ShapeBuilders.circle(0.38, 0.72, 0.028)),
        ColoringRegion(id: 'pat_lr_2', pathBuilder: ShapeBuilders.circle(0.62, 0.72, 0.028)),
        // Segmented body, head & mini crown
        ColoringRegion(id: 'body', pathBuilder: ShapeBuilders.oval(0.50, 0.53, 0.042, 0.185)),
        ColoringRegion(id: 'head', pathBuilder: ShapeBuilders.circle(0.50, 0.30, 0.052)),
        // Blooming garden roses + leaves
        ColoringRegion(id: 'leaf_l', pathBuilder: ShapeBuilders.teardrop(0.11, 0.88, 0.032, 0.055, angleRad: -0.9)),
        ColoringRegion(id: 'leaf_r', pathBuilder: ShapeBuilders.teardrop(0.89, 0.88, 0.032, 0.055, angleRad: 0.9)),
        ColoringRegion(id: 'rose_l', pathBuilder: ShapeBuilders.flower(0.16, 0.80, 0.062, petals: 6)),
        ColoringRegion(id: 'rose_l_c', pathBuilder: ShapeBuilders.circle(0.16, 0.80, 0.026)),
        ColoringRegion(id: 'rose_r', pathBuilder: ShapeBuilders.flower(0.84, 0.80, 0.062, petals: 6)),
        ColoringRegion(id: 'rose_r_c', pathBuilder: ShapeBuilders.circle(0.84, 0.80, 0.026)),
      ],
      details: [
        // Swirling antennae
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.48, 0.25, 0.43, 0.16, 0.38, 0.17), strokeWidth: 2.4),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.52, 0.25, 0.57, 0.16, 0.62, 0.17), strokeWidth: 2.4),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.38, 0.17, 0.012), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.62, 0.17, 0.012), filled: true),
        // Cute face & body segments
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.48, 0.295, 0.009), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.52, 0.295, 0.009), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.50, 0.315, 0.036, 0.018), strokeWidth: 1.9),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.465, 0.46), (0.535, 0.46)]), strokeWidth: 1.6),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.46, 0.54), (0.54, 0.54)]), strokeWidth: 1.6),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.465, 0.62), (0.535, 0.62)]), strokeWidth: 1.6),
        // Stems
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.16, 0.86), (0.16, 0.96)]), strokeWidth: 2.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.84, 0.86), (0.84, 0.96)]), strokeWidth: 2.8),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 11. Venlig drage — Royal Fairytale Dragon with Scalloped Wings & Crown
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _friendlyDragon() {
    return ColoringPageTemplate(
      id: 'drage',
      title: 'Venlig drage',
      emoji: '🐉',
      category: 'Dyr & Magi',
      regions: [
        _sky(),
        _rollingHill(0.83, 0.78, 0.83),
        ColoringRegion(id: 'cloud', pathBuilder: ShapeBuilders.cloud(0.18, 0.15, 0.095)),
        ColoringRegion(id: 'star_1', pathBuilder: ShapeBuilders.star(0.84, 0.16, 0.052)),
        ColoringRegion(id: 'fire_heart', pathBuilder: ShapeBuilders.heart(0.16, 0.36, 0.048)),
        // Scalloped bat-like fairytale dragon wings
        ColoringRegion(
          id: 'wing_l',
          pathBuilder: (s) => Path()
            ..moveTo(0.43 * s.width, 0.48 * s.height)
            ..quadraticBezierTo(0.28 * s.width, 0.30 * s.height, 0.13 * s.width, 0.30 * s.height)
            ..quadraticBezierTo(0.14 * s.width, 0.46 * s.height, 0.15 * s.width, 0.59 * s.height)
            ..quadraticBezierTo(0.22 * s.width, 0.53 * s.height, 0.27 * s.width, 0.60 * s.height)
            ..quadraticBezierTo(0.34 * s.width, 0.54 * s.height, 0.40 * s.width, 0.58 * s.height)
            ..close(),
        ),
        ColoringRegion(
          id: 'wing_r',
          pathBuilder: (s) => Path()
            ..moveTo(0.57 * s.width, 0.48 * s.height)
            ..quadraticBezierTo(0.72 * s.width, 0.30 * s.height, 0.87 * s.width, 0.30 * s.height)
            ..quadraticBezierTo(0.86 * s.width, 0.46 * s.height, 0.85 * s.width, 0.59 * s.height)
            ..quadraticBezierTo(0.78 * s.width, 0.53 * s.height, 0.73 * s.width, 0.60 * s.height)
            ..quadraticBezierTo(0.66 * s.width, 0.54 * s.height, 0.60 * s.width, 0.58 * s.height)
            ..close(),
        ),
        // Curling dragon tail + spine spikes + spade-heart tip
        ColoringRegion(id: 'tail', pathBuilder: ShapeBuilders.teardrop(0.74, 0.72, 0.056, 0.15, angleRad: 1.15)),
        ColoringRegion(id: 'tail_heart', pathBuilder: ShapeBuilders.heart(0.86, 0.65, 0.050)),
        // Body & armored belly plates
        ColoringRegion(id: 'body', pathBuilder: ShapeBuilders.oval(0.50, 0.64, 0.185, 0.172)),
        ColoringRegion(id: 'belly', pathBuilder: ShapeBuilders.oval(0.50, 0.67, 0.115, 0.132)),
        ColoringRegion(id: 'chest_heart', pathBuilder: ShapeBuilders.heart(0.50, 0.62, 0.046)),
        // Feet & claws
        ColoringRegion(id: 'foot_l', pathBuilder: ShapeBuilders.oval(0.38, 0.81, 0.068, 0.044)),
        ColoringRegion(id: 'foot_r', pathBuilder: ShapeBuilders.oval(0.62, 0.81, 0.068, 0.044)),
        // Cute curved horns + tiny royal dragon crown
        ColoringRegion(id: 'horn_l', pathBuilder: ShapeBuilders.teardrop(0.39, 0.22, 0.026, 0.065, angleRad: -0.35)),
        ColoringRegion(id: 'horn_r', pathBuilder: ShapeBuilders.teardrop(0.61, 0.22, 0.026, 0.065, angleRad: 0.35)),
        ColoringRegion(id: 'crown', pathBuilder: ShapeBuilders.ornateCrown(0.50, 0.20, 0.13, 0.072)),
        // Head & snout
        ColoringRegion(id: 'head', pathBuilder: ShapeBuilders.oval(0.50, 0.37, 0.148, 0.122)),
        ColoringRegion(id: 'snout', pathBuilder: ShapeBuilders.oval(0.50, 0.422, 0.095, 0.054)),
      ],
      details: [
        // Wing ribs
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.39, 0.46, 0.28, 0.43, 0.16, 0.45), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.39, 0.49, 0.31, 0.51, 0.27, 0.59), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.61, 0.46, 0.72, 0.43, 0.84, 0.45), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.61, 0.49, 0.69, 0.51, 0.73, 0.59), strokeWidth: 1.8),
        // Sparkling friendly dragon eyes
        ColoringDetailLine(pathBuilder: ShapeBuilders.oval(0.438, 0.34, 0.017, 0.020), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.oval(0.562, 0.34, 0.017, 0.020), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.433, 0.333, 0.006), filled: true, color: Colors.white),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.557, 0.333, 0.006), filled: true, color: Colors.white),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.47, 0.41, 0.008), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.53, 0.41, 0.008), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.50, 0.435, 0.075, 0.028), strokeWidth: 2.2),
        // Belly scales
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.41, 0.71, 0.50, 0.73, 0.59, 0.71), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.curvePath(0.42, 0.76, 0.50, 0.78, 0.58, 0.76), strokeWidth: 1.8),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 12. Regnbue-skyer — Cloud Kingdom, 6-Band Rainbow & Fairytale Balloon
  // ---------------------------------------------------------------------------
  static ColoringPageTemplate _rainbowCloudKingdom() {
    return ColoringPageTemplate(
      id: 'regnbue_skyer',
      title: 'Regnbue-skyer',
      emoji: '🌈',
      category: 'Eventyr',
      regions: [
        _sky(),
        // 6-band sweeping full rainbow!
        ColoringRegion(id: 'band_1', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.82, 0.47, 0.415)),
        ColoringRegion(id: 'band_2', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.82, 0.415, 0.36)),
        ColoringRegion(id: 'band_3', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.82, 0.36, 0.305)),
        ColoringRegion(id: 'band_4', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.82, 0.305, 0.25)),
        ColoringRegion(id: 'band_5', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.82, 0.25, 0.195)),
        ColoringRegion(id: 'band_6', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.82, 0.195, 0.14)),
        // Tiered cloud palace perched atop the rainbow
        ColoringRegion(id: 'mini_tower_l', pathBuilder: ShapeBuilders.rrect(0.37, 0.22, 0.065, 0.15)),
        ColoringRegion(id: 'mini_roof_l', pathBuilder: ShapeBuilders.polygon([(0.402, 0.135), (0.355, 0.225), (0.45, 0.225)])),
        ColoringRegion(id: 'mini_tower_r', pathBuilder: ShapeBuilders.rrect(0.565, 0.22, 0.065, 0.15)),
        ColoringRegion(id: 'mini_roof_r', pathBuilder: ShapeBuilders.polygon([(0.598, 0.135), (0.55, 0.225), (0.645, 0.225)])),
        ColoringRegion(id: 'mini_wall', pathBuilder: ShapeBuilders.battlementWall(0.43, 0.24, 0.14, 0.13, merlons: 3)),
        ColoringRegion(id: 'mini_roof_c', pathBuilder: ShapeBuilders.polygon([(0.50, 0.09), (0.425, 0.245), (0.575, 0.245)])),
        ColoringRegion(id: 'mini_door', pathBuilder: ShapeBuilders.arch(0.472, 0.295, 0.056, 0.075, pointed: true)),
        // Fairytale striped hot-air balloon on right!
        ColoringRegion(id: 'balloon_l', pathBuilder: ShapeBuilders.oval(0.84, 0.21, 0.075, 0.095)),
        ColoringRegion(id: 'balloon_c', pathBuilder: ShapeBuilders.oval(0.84, 0.21, 0.036, 0.095)),
        ColoringRegion(id: 'basket', pathBuilder: ShapeBuilders.rrect(0.815, 0.345, 0.05, 0.04, radius: 0.008)),
        // Big fluffy cloud banks
        ColoringRegion(id: 'cloud_l', pathBuilder: ShapeBuilders.cloud(0.20, 0.79, 0.195)),
        ColoringRegion(id: 'cloud_r', pathBuilder: ShapeBuilders.cloud(0.80, 0.79, 0.195)),
        // Smiling sun & hanging stars + center heart
        ColoringRegion(id: 'sun', pathBuilder: ShapeBuilders.circle(0.15, 0.16, 0.082)),
        ColoringRegion(id: 'star_1', pathBuilder: ShapeBuilders.star(0.32, 0.09, 0.036)),
        ColoringRegion(id: 'star_2', pathBuilder: ShapeBuilders.star(0.68, 0.09, 0.036)),
        ColoringRegion(id: 'heart_c', pathBuilder: ShapeBuilders.heart(0.50, 0.74, 0.068)),
      ],
      details: [
        // Balloon ropes
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.815, 0.30), (0.822, 0.345)]), strokeWidth: 1.6),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.865, 0.30), (0.858, 0.345)]), strokeWidth: 1.6),
        // Smiling sun face & rays
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.125, 0.145, 0.011), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.175, 0.145, 0.011), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.122, 0.141, 0.0035), filled: true, color: Colors.white),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.172, 0.141, 0.0035), filled: true, color: Colors.white),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.15, 0.172, 0.044, 0.020), strokeWidth: 2.0),
        for (var i = 0; i < 10; i++)
          ColoringDetailLine(
            pathBuilder: ShapeBuilders.linePath([
              (0.15 + math.cos(i * math.pi / 5) * 0.10, 0.16 + math.sin(i * math.pi / 5) * 0.10),
              (0.15 + math.cos(i * math.pi / 5) * 0.132, 0.16 + math.sin(i * math.pi / 5) * 0.132),
            ]),
            strokeWidth: 2.0,
          ),
      ],
    );
  }
}
