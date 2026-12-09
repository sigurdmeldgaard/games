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

  static ColoringRegion _hill(double topY, {String id = 'ground'}) =>
      ColoringRegion(
        id: id,
        pathBuilder: (s) => Path()
          ..moveTo(0, s.height)
          ..lineTo(0, topY * s.height)
          ..quadraticBezierTo(
            0.5 * s.width,
            (topY - 0.08) * s.height,
            s.width,
            topY * s.height,
          )
          ..lineTo(s.width, s.height)
          ..close(),
      );

  static List<ColoringDetailLine> _cuteFace(
    double cx,
    double cy, {
    double eyeSpread = 0.038,
    double eyeY = -0.008,
    double smileY = 0.032,
  }) =>
      [
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.circle(cx - eyeSpread, cy + eyeY, 0.011),
          filled: true,
        ),
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.circle(cx + eyeSpread, cy + eyeY, 0.011),
          filled: true,
        ),
        // Eyelashes
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.linePath([
            (cx - eyeSpread - 0.012, cy + eyeY - 0.010),
            (cx - eyeSpread - 0.020, cy + eyeY - 0.017),
          ]),
          strokeWidth: 1.8,
        ),
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.linePath([
            (cx + eyeSpread + 0.012, cy + eyeY - 0.010),
            (cx + eyeSpread + 0.020, cy + eyeY - 0.017),
          ]),
          strokeWidth: 1.8,
        ),
        // Smile
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.smile(cx, cy + smileY, 0.044, 0.022),
          strokeWidth: 2.2,
        ),
      ];

  // 1. Balkjole-prinsesse
  static ColoringPageTemplate _ballgownPrincess() {
    return ColoringPageTemplate(
      id: 'prinsesse_bal',
      title: 'Balkjole-prinsesse',
      emoji: '👸',
      category: 'Prinsesser',
      regions: [
        _sky(),
        _hill(0.84),
        ColoringRegion(id: 'cloud_l', pathBuilder: ShapeBuilders.cloud(0.18, 0.16, 0.10)),
        ColoringRegion(id: 'cloud_r', pathBuilder: ShapeBuilders.cloud(0.83, 0.18, 0.095)),
        ColoringRegion(id: 'star_l', pathBuilder: ShapeBuilders.star(0.15, 0.36, 0.048)),
        ColoringRegion(id: 'star_r', pathBuilder: ShapeBuilders.star(0.85, 0.35, 0.048)),
        // Flowing hair behind head/shoulders
        ColoringRegion(
          id: 'hair_back',
          pathBuilder: (s) => Path()
            ..moveTo(0.37 * s.width, 0.25 * s.height)
            ..quadraticBezierTo(0.28 * s.width, 0.42 * s.height, 0.32 * s.width, 0.56 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.62 * s.height, 0.68 * s.width, 0.56 * s.height)
            ..quadraticBezierTo(0.72 * s.width, 0.42 * s.height, 0.63 * s.width, 0.25 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.14 * s.height, 0.37 * s.width, 0.25 * s.height)
            ..close(),
        ),
        // Full ballgown skirt
        ColoringRegion(
          id: 'skirt_main',
          pathBuilder: (s) => Path()
            ..moveTo(0.41 * s.width, 0.51 * s.height)
            ..lineTo(0.59 * s.width, 0.51 * s.height)
            ..quadraticBezierTo(0.79 * s.width, 0.72 * s.height, 0.81 * s.width, 0.89 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.95 * s.height, 0.19 * s.width, 0.89 * s.height)
            ..quadraticBezierTo(0.21 * s.width, 0.72 * s.height, 0.41 * s.width, 0.51 * s.height)
            ..close(),
        ),
        // Center skirt panel
        ColoringRegion(
          id: 'skirt_center',
          pathBuilder: (s) => Path()
            ..moveTo(0.45 * s.width, 0.53 * s.height)
            ..lineTo(0.55 * s.width, 0.53 * s.height)
            ..lineTo(0.62 * s.width, 0.91 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.94 * s.height, 0.38 * s.width, 0.91 * s.height)
            ..close(),
        ),
        // Left & right draped peplum overskirt
        ColoringRegion(
          id: 'peplum_l',
          pathBuilder: (s) => Path()
            ..moveTo(0.41 * s.width, 0.51 * s.height)
            ..lineTo(0.50 * s.width, 0.52 * s.height)
            ..quadraticBezierTo(0.44 * s.width, 0.68 * s.height, 0.29 * s.width, 0.68 * s.height)
            ..quadraticBezierTo(0.32 * s.width, 0.57 * s.height, 0.41 * s.width, 0.51 * s.height)
            ..close(),
        ),
        ColoringRegion(
          id: 'peplum_r',
          pathBuilder: (s) => Path()
            ..moveTo(0.59 * s.width, 0.51 * s.height)
            ..lineTo(0.50 * s.width, 0.52 * s.height)
            ..quadraticBezierTo(0.56 * s.width, 0.68 * s.height, 0.71 * s.width, 0.68 * s.height)
            ..quadraticBezierTo(0.68 * s.width, 0.57 * s.height, 0.59 * s.width, 0.51 * s.height)
            ..close(),
        ),
        // Arms
        ColoringRegion(
          id: 'arm_l',
          pathBuilder: ShapeBuilders.petal(0.34, 0.48, 0.025, 0.085, 0.55),
        ),
        ColoringRegion(
          id: 'arm_r',
          pathBuilder: ShapeBuilders.petal(0.66, 0.48, 0.025, 0.085, -0.55),
        ),
        // Puffed sleeves
        ColoringRegion(id: 'sleeve_l', pathBuilder: ShapeBuilders.circle(0.38, 0.43, 0.056)),
        ColoringRegion(id: 'sleeve_r', pathBuilder: ShapeBuilders.circle(0.62, 0.43, 0.056)),
        // Bodice
        ColoringRegion(
          id: 'bodice',
          pathBuilder: ShapeBuilders.polygon([
            (0.41, 0.39),
            (0.59, 0.39),
            (0.57, 0.52),
            (0.43, 0.52),
          ]),
        ),
        // Waist sash & heart brooch
        ColoringRegion(id: 'sash', pathBuilder: ShapeBuilders.rrect(0.415, 0.495, 0.17, 0.036, radius: 0.014)),
        ColoringRegion(id: 'heart_gem', pathBuilder: ShapeBuilders.heart(0.50, 0.45, 0.034)),
        // Neck & face
        ColoringRegion(id: 'neck', pathBuilder: ShapeBuilders.rrect(0.47, 0.34, 0.06, 0.065, radius: 0.02)),
        ColoringRegion(id: 'face', pathBuilder: ShapeBuilders.oval(0.50, 0.285, 0.092, 0.098)),
        // Bangs
        ColoringRegion(
          id: 'hair_bangs',
          pathBuilder: (s) => Path()
            ..moveTo(0.405 * s.width, 0.27 * s.height)
            ..quadraticBezierTo(0.44 * s.width, 0.175 * s.height, 0.50 * s.width, 0.185 * s.height)
            ..quadraticBezierTo(0.56 * s.width, 0.175 * s.height, 0.595 * s.width, 0.27 * s.height)
            ..quadraticBezierTo(0.53 * s.width, 0.23 * s.height, 0.50 * s.width, 0.245 * s.height)
            ..quadraticBezierTo(0.47 * s.width, 0.23 * s.height, 0.405 * s.width, 0.27 * s.height)
            ..close(),
        ),
        // Royal Crown + center gem
        ColoringRegion(id: 'crown', pathBuilder: ShapeBuilders.crown(0.50, 0.145, 0.16, 0.085)),
        ColoringRegion(id: 'crown_gem', pathBuilder: ShapeBuilders.circle(0.50, 0.155, 0.019)),
        // Skirt flowers/hearts
        ColoringRegion(id: 'skirt_heart', pathBuilder: ShapeBuilders.heart(0.50, 0.74, 0.044)),
        ColoringRegion(id: 'flower_l', pathBuilder: ShapeBuilders.circle(0.14, 0.87, 0.035)),
        ColoringRegion(id: 'flower_r', pathBuilder: ShapeBuilders.circle(0.86, 0.87, 0.035)),
      ],
      details: [
        ..._cuteFace(0.50, 0.295),
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.linePath([(0.34, 0.67), (0.28, 0.89)]),
          strokeWidth: 1.8,
        ),
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.linePath([(0.66, 0.67), (0.72, 0.89)]),
          strokeWidth: 1.8,
        ),
      ],
    );
  }

  // 2. Fe-prinsesse
  static ColoringPageTemplate _fairyPrincess() {
    return ColoringPageTemplate(
      id: 'prinsesse_fe',
      title: 'Fe-prinsesse',
      emoji: '🧚',
      category: 'Prinsesser',
      regions: [
        _sky(),
        _hill(0.86),
        // Upper fairy wings
        ColoringRegion(id: 'wing_ul', pathBuilder: ShapeBuilders.petal(0.28, 0.40, 0.19, 0.11, 0.45)),
        ColoringRegion(id: 'wing_ur', pathBuilder: ShapeBuilders.petal(0.72, 0.40, 0.19, 0.11, -0.45)),
        // Lower fairy wings
        ColoringRegion(id: 'wing_ll', pathBuilder: ShapeBuilders.petal(0.32, 0.57, 0.14, 0.085, -0.42)),
        ColoringRegion(id: 'wing_lr', pathBuilder: ShapeBuilders.petal(0.68, 0.57, 0.14, 0.085, 0.42)),
        // Wing medallions
        ColoringRegion(id: 'wing_dot_l', pathBuilder: ShapeBuilders.circle(0.24, 0.37, 0.045)),
        ColoringRegion(id: 'wing_dot_r', pathBuilder: ShapeBuilders.circle(0.76, 0.37, 0.045)),
        // Hair back
        ColoringRegion(id: 'hair_back', pathBuilder: ShapeBuilders.oval(0.50, 0.31, 0.135, 0.13)),
        // Legs
        ColoringRegion(id: 'leg_l', pathBuilder: ShapeBuilders.rrect(0.445, 0.72, 0.04, 0.14, radius: 0.02)),
        ColoringRegion(id: 'leg_r', pathBuilder: ShapeBuilders.rrect(0.515, 0.72, 0.04, 0.14, radius: 0.02)),
        // Fairy petal skirt (3 overlapping petals!)
        ColoringRegion(
          id: 'skirt_l',
          pathBuilder: ShapeBuilders.petal(0.41, 0.64, 0.085, 0.14, 0.28),
        ),
        ColoringRegion(
          id: 'skirt_r',
          pathBuilder: ShapeBuilders.petal(0.59, 0.64, 0.085, 0.14, -0.28),
        ),
        ColoringRegion(
          id: 'skirt_c',
          pathBuilder: ShapeBuilders.petal(0.50, 0.65, 0.095, 0.15, 0),
        ),
        // Bodice & belt
        ColoringRegion(
          id: 'bodice',
          pathBuilder: ShapeBuilders.polygon([
            (0.42, 0.41),
            (0.58, 0.41),
            (0.56, 0.54),
            (0.44, 0.54),
          ]),
        ),
        ColoringRegion(id: 'belt', pathBuilder: ShapeBuilders.rrect(0.42, 0.515, 0.16, 0.032, radius: 0.015)),
        // Face & bangs
        ColoringRegion(id: 'face', pathBuilder: ShapeBuilders.oval(0.50, 0.30, 0.09, 0.095)),
        ColoringRegion(
          id: 'bangs',
          pathBuilder: (s) => Path()
            ..moveTo(0.41 * s.width, 0.28 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.17 * s.height, 0.59 * s.width, 0.28 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.24 * s.height, 0.41 * s.width, 0.28 * s.height)
            ..close(),
        ),
        // Crown
        ColoringRegion(id: 'crown', pathBuilder: ShapeBuilders.crown(0.50, 0.165, 0.14, 0.075)),
        // Magic wand star
        ColoringRegion(id: 'wand_star', pathBuilder: ShapeBuilders.star(0.84, 0.22, 0.072)),
        // Sparkle stars
        ColoringRegion(id: 'sparkle_1', pathBuilder: ShapeBuilders.star(0.16, 0.18, 0.045)),
        ColoringRegion(id: 'sparkle_2', pathBuilder: ShapeBuilders.heart(0.16, 0.72, 0.042)),
        ColoringRegion(id: 'sparkle_3', pathBuilder: ShapeBuilders.star(0.84, 0.73, 0.045)),
      ],
      details: [
        ..._cuteFace(0.50, 0.31),
        // Wand stick
        ColoringDetailLine(
          pathBuilder: ShapeBuilders.linePath([(0.60, 0.46), (0.81, 0.26)]),
          strokeWidth: 3.4,
        ),
      ],
    );
  }

  // 3. Havfrue-prinsesse
  static ColoringPageTemplate _mermaidPrincess() {
    return ColoringPageTemplate(
      id: 'havfrue',
      title: 'Havfrue-prinsesse',
      emoji: '🧜‍♀️',
      category: 'Prinsesser',
      regions: [
        _sky(id: 'ocean'),
        _hill(0.85, id: 'seabed'),
        // Bubbles
        ColoringRegion(id: 'bubble_1', pathBuilder: ShapeBuilders.circle(0.16, 0.18, 0.045)),
        ColoringRegion(id: 'bubble_2', pathBuilder: ShapeBuilders.circle(0.24, 0.28, 0.030)),
        ColoringRegion(id: 'bubble_3', pathBuilder: ShapeBuilders.circle(0.83, 0.20, 0.048)),
        ColoringRegion(id: 'bubble_4', pathBuilder: ShapeBuilders.circle(0.77, 0.32, 0.028)),
        // Seaweed / coral
        ColoringRegion(id: 'coral_l', pathBuilder: ShapeBuilders.petal(0.12, 0.76, 0.045, 0.12, -0.18)),
        ColoringRegion(id: 'coral_r', pathBuilder: ShapeBuilders.petal(0.88, 0.76, 0.045, 0.12, 0.18)),
        // Flowing mermaid hair
        ColoringRegion(
          id: 'hair_back',
          pathBuilder: (s) => Path()
            ..moveTo(0.35 * s.width, 0.24 * s.height)
            ..quadraticBezierTo(0.22 * s.width, 0.44 * s.height, 0.28 * s.width, 0.62 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.56 * s.height, 0.72 * s.width, 0.62 * s.height)
            ..quadraticBezierTo(0.78 * s.width, 0.44 * s.height, 0.65 * s.width, 0.24 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.13 * s.height, 0.35 * s.width, 0.24 * s.height)
            ..close(),
        ),
        // Tail fin left & right flukes
        ColoringRegion(
          id: 'fin_l',
          pathBuilder: ShapeBuilders.petal(0.62, 0.80, 0.11, 0.055, -0.55),
        ),
        ColoringRegion(
          id: 'fin_r',
          pathBuilder: ShapeBuilders.petal(0.73, 0.74, 0.11, 0.055, 0.42),
        ),
        // Curving mermaid tail body
        ColoringRegion(
          id: 'tail_body',
          pathBuilder: (s) => Path()
            ..moveTo(0.41 * s.width, 0.52 * s.height)
            ..lineTo(0.59 * s.width, 0.52 * s.height)
            ..quadraticBezierTo(0.63 * s.width, 0.70 * s.height, 0.68 * s.width, 0.76 * s.height)
            ..quadraticBezierTo(0.56 * s.width, 0.87 * s.height, 0.39 * s.width, 0.82 * s.height)
            ..quadraticBezierTo(0.32 * s.width, 0.70 * s.height, 0.41 * s.width, 0.52 * s.height)
            ..close(),
        ),
        // Waist peplum fins
        ColoringRegion(id: 'hip_fin_l', pathBuilder: ShapeBuilders.petal(0.44, 0.53, 0.058, 0.032, 0.3)),
        ColoringRegion(id: 'hip_fin_r', pathBuilder: ShapeBuilders.petal(0.56, 0.53, 0.058, 0.032, -0.3)),
        // Torso
        ColoringRegion(
          id: 'torso',
          pathBuilder: ShapeBuilders.polygon([
            (0.43, 0.39),
            (0.57, 0.39),
            (0.57, 0.52),
            (0.43, 0.52),
          ]),
        ),
        // Seashell top
        ColoringRegion(id: 'shell_l', pathBuilder: ShapeBuilders.circle(0.46, 0.44, 0.042)),
        ColoringRegion(id: 'shell_r', pathBuilder: ShapeBuilders.circle(0.54, 0.44, 0.042)),
        // Face & bangs
        ColoringRegion(id: 'face', pathBuilder: ShapeBuilders.oval(0.50, 0.29, 0.092, 0.096)),
        ColoringRegion(
          id: 'bangs',
          pathBuilder: (s) => Path()
            ..moveTo(0.408 * s.width, 0.27 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.165 * s.height, 0.592 * s.width, 0.27 * s.height)
            ..quadraticBezierTo(0.50 * s.width, 0.23 * s.height, 0.408 * s.width, 0.27 * s.height)
            ..close(),
        ),
        // Crown
        ColoringRegion(id: 'crown', pathBuilder: ShapeBuilders.crown(0.50, 0.155, 0.15, 0.075)),
        // Starfish on seabed
        ColoringRegion(id: 'starfish', pathBuilder: ShapeBuilders.star(0.24, 0.87, 0.062)),
      ],
      details: [
        ..._cuteFace(0.50, 0.30),
        // Tail scale arcs
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.48, 0.62, 0.09, 0.035), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.50, 0.70, 0.11, 0.035), strokeWidth: 1.8),
      ],
    );
  }

  // 4. Vinter-prinsesse
  static ColoringPageTemplate _winterPrincess() {
    return ColoringPageTemplate(
      id: 'vinter_prinsesse',
      title: 'Vinter-prinsesse',
      emoji: '❄️',
      category: 'Prinsesser',
      regions: [
        _sky(),
        _hill(0.82),
        // Pine trees in background
        ColoringRegion(id: 'tree_l', pathBuilder: ShapeBuilders.polygon([(0.12, 0.56), (0.04, 0.83), (0.20, 0.83)])),
        ColoringRegion(id: 'tree_r', pathBuilder: ShapeBuilders.polygon([(0.88, 0.56), (0.80, 0.83), (0.96, 0.83)])),
        // Snowflakes & Moon
        ColoringRegion(id: 'moon', pathBuilder: ShapeBuilders.circle(0.17, 0.17, 0.068)),
        ColoringRegion(id: 'flake_r', pathBuilder: ShapeBuilders.star(0.84, 0.20, 0.065, points: 6, innerRatio: 0.5)),
        ColoringRegion(id: 'flake_l', pathBuilder: ShapeBuilders.star(0.20, 0.40, 0.048, points: 6, innerRatio: 0.5)),
        // Flowing royal winter cape behind dress
        ColoringRegion(
          id: 'cape',
          pathBuilder: (s) => Path()
            ..moveTo(0.39 * s.width, 0.40 * s.height)
            ..quadraticBezierTo(0.18 * s.width, 0.64 * s.height, 0.16 * s.width, 0.90 * s.height)
            ..lineTo(0.84 * s.width, 0.90 * s.height)
            ..quadraticBezierTo(0.82 * s.width, 0.64 * s.height, 0.61 * s.width, 0.40 * s.height)
            ..close(),
        ),
        // Long braided hair
        ColoringRegion(id: 'hair', pathBuilder: ShapeBuilders.oval(0.50, 0.30, 0.125, 0.12)),
        ColoringRegion(id: 'braid', pathBuilder: ShapeBuilders.petal(0.60, 0.47, 0.036, 0.11, -0.25)),
        // Crystal gown skirt
        ColoringRegion(
          id: 'gown_skirt',
          pathBuilder: ShapeBuilders.polygon([
            (0.42, 0.51),
            (0.58, 0.51),
            (0.73, 0.90),
            (0.27, 0.90),
          ]),
        ),
        // Big snowflake medallion on dress
        ColoringRegion(
          id: 'dress_flake',
          pathBuilder: ShapeBuilders.star(0.50, 0.72, 0.085, points: 6, innerRatio: 0.48),
        ),
        // Bodice & fur collar
        ColoringRegion(
          id: 'bodice',
          pathBuilder: ShapeBuilders.polygon([
            (0.41, 0.40),
            (0.59, 0.40),
            (0.57, 0.52),
            (0.43, 0.52),
          ]),
        ),
        ColoringRegion(id: 'fur_collar', pathBuilder: ShapeBuilders.rrect(0.37, 0.375, 0.26, 0.055, radius: 0.028)),
        // Face & tiara
        ColoringRegion(id: 'face', pathBuilder: ShapeBuilders.oval(0.50, 0.285, 0.088, 0.094)),
        ColoringRegion(id: 'tiara', pathBuilder: ShapeBuilders.crown(0.50, 0.155, 0.15, 0.08)),
        ColoringRegion(id: 'tiara_gem', pathBuilder: ShapeBuilders.polygon([(0.50, 0.125), (0.525, 0.16), (0.50, 0.19), (0.475, 0.16)])),
      ],
      details: _cuteFace(0.50, 0.295),
    );
  }

  // 5. Eventyr-slot
  static ColoringPageTemplate _fairytaleCastle() {
    return ColoringPageTemplate(
      id: 'eventyr_slot',
      title: 'Eventyr-slot',
      emoji: '🏰',
      category: 'Eventyr',
      regions: [
        _sky(),
        _hill(0.82),
        ColoringRegion(id: 'sun', pathBuilder: ShapeBuilders.circle(0.84, 0.16, 0.078)),
        ColoringRegion(id: 'cloud_l', pathBuilder: ShapeBuilders.cloud(0.20, 0.16, 0.11)),
        ColoringRegion(id: 'cloud_m', pathBuilder: ShapeBuilders.cloud(0.62, 0.13, 0.08)),
        // Center tall tower
        ColoringRegion(id: 'tower_c', pathBuilder: ShapeBuilders.rrect(0.41, 0.27, 0.18, 0.30)),
        ColoringRegion(id: 'roof_c', pathBuilder: ShapeBuilders.polygon([(0.50, 0.10), (0.38, 0.28), (0.62, 0.28)])),
        ColoringRegion(id: 'flag_c', pathBuilder: ShapeBuilders.polygon([(0.50, 0.04), (0.61, 0.075), (0.50, 0.11)])),
        // Left & right side towers
        ColoringRegion(id: 'tower_l', pathBuilder: ShapeBuilders.rrect(0.16, 0.42, 0.16, 0.42)),
        ColoringRegion(id: 'roof_l', pathBuilder: ShapeBuilders.polygon([(0.24, 0.24), (0.13, 0.42), (0.35, 0.42)])),
        ColoringRegion(id: 'flag_l', pathBuilder: ShapeBuilders.polygon([(0.24, 0.18), (0.34, 0.21), (0.24, 0.245)])),
        ColoringRegion(id: 'tower_r', pathBuilder: ShapeBuilders.rrect(0.68, 0.42, 0.16, 0.42)),
        ColoringRegion(id: 'roof_r', pathBuilder: ShapeBuilders.polygon([(0.76, 0.24), (0.65, 0.42), (0.87, 0.42)])),
        ColoringRegion(id: 'flag_r', pathBuilder: ShapeBuilders.polygon([(0.76, 0.18), (0.86, 0.21), (0.76, 0.245)])),
        // Main castle wall
        ColoringRegion(id: 'wall_main', pathBuilder: ShapeBuilders.rrect(0.30, 0.50, 0.40, 0.34)),
        // Arched drawbridge gate
        ColoringRegion(id: 'gate', pathBuilder: ShapeBuilders.arch(0.42, 0.62, 0.16, 0.22)),
        // Windows
        ColoringRegion(id: 'win_c', pathBuilder: ShapeBuilders.arch(0.46, 0.34, 0.08, 0.12)),
        ColoringRegion(id: 'win_l', pathBuilder: ShapeBuilders.arch(0.205, 0.52, 0.07, 0.11)),
        ColoringRegion(id: 'win_r', pathBuilder: ShapeBuilders.arch(0.725, 0.52, 0.07, 0.11)),
        // Royal banner heart above gate
        ColoringRegion(id: 'heart_crest', pathBuilder: ShapeBuilders.heart(0.50, 0.56, 0.034)),
        // Castle path
        ColoringRegion(
          id: 'path',
          pathBuilder: ShapeBuilders.polygon([(0.43, 0.84), (0.57, 0.84), (0.66, 1.0), (0.34, 1.0)]),
        ),
      ],
      details: [
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.50, 0.62), (0.50, 0.84)]), strokeWidth: 2.2),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.50, 0.04), (0.50, 0.12)]), strokeWidth: 2.4),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.24, 0.18), (0.24, 0.25)]), strokeWidth: 2.4),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.76, 0.18), (0.76, 0.25)]), strokeWidth: 2.4),
      ],
    );
  }

  // 6. Enhjørning
  static ColoringPageTemplate _magicalUnicorn() {
    return ColoringPageTemplate(
      id: 'enhjoerning',
      title: 'Enhjørning',
      emoji: '🦄',
      category: 'Dyr & Magi',
      regions: [
        _sky(),
        // Background 3-band rainbow
        ColoringRegion(id: 'rb_1', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.84, 0.48, 0.41)),
        ColoringRegion(id: 'rb_2', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.84, 0.41, 0.34)),
        ColoringRegion(id: 'rb_3', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.84, 0.34, 0.27)),
        _hill(0.80),
        // Flowing tail (2 locks)
        ColoringRegion(id: 'tail_1', pathBuilder: ShapeBuilders.petal(0.75, 0.58, 0.11, 0.055, 0.72)),
        ColoringRegion(id: 'tail_2', pathBuilder: ShapeBuilders.petal(0.80, 0.65, 0.095, 0.048, 0.95)),
        // Legs & hooves
        ColoringRegion(id: 'leg_1', pathBuilder: ShapeBuilders.rrect(0.36, 0.63, 0.06, 0.21, radius: 0.02)),
        ColoringRegion(id: 'leg_2', pathBuilder: ShapeBuilders.rrect(0.45, 0.64, 0.06, 0.20, radius: 0.02)),
        ColoringRegion(id: 'leg_3', pathBuilder: ShapeBuilders.rrect(0.58, 0.63, 0.06, 0.21, radius: 0.02)),
        ColoringRegion(id: 'leg_4', pathBuilder: ShapeBuilders.rrect(0.66, 0.64, 0.06, 0.20, radius: 0.02)),
        ColoringRegion(id: 'hoof_1', pathBuilder: ShapeBuilders.rrect(0.36, 0.79, 0.06, 0.05, radius: 0.01)),
        ColoringRegion(id: 'hoof_2', pathBuilder: ShapeBuilders.rrect(0.45, 0.79, 0.06, 0.05, radius: 0.01)),
        ColoringRegion(id: 'hoof_3', pathBuilder: ShapeBuilders.rrect(0.58, 0.79, 0.06, 0.05, radius: 0.01)),
        ColoringRegion(id: 'hoof_4', pathBuilder: ShapeBuilders.rrect(0.66, 0.79, 0.06, 0.05, radius: 0.01)),
        // Body
        ColoringRegion(id: 'body', pathBuilder: ShapeBuilders.oval(0.54, 0.58, 0.20, 0.125)),
        // Flowing mane locks (3 colorable locks!)
        ColoringRegion(id: 'mane_1', pathBuilder: ShapeBuilders.petal(0.44, 0.34, 0.085, 0.045, 0.55)),
        ColoringRegion(id: 'mane_2', pathBuilder: ShapeBuilders.petal(0.47, 0.42, 0.085, 0.045, 0.45)),
        ColoringRegion(id: 'mane_3', pathBuilder: ShapeBuilders.petal(0.49, 0.49, 0.075, 0.042, 0.35)),
        // Neck & head
        ColoringRegion(
          id: 'neck',
          pathBuilder: ShapeBuilders.polygon([(0.34, 0.34), (0.45, 0.36), (0.47, 0.56), (0.35, 0.56)]),
        ),
        ColoringRegion(id: 'ear', pathBuilder: ShapeBuilders.polygon([(0.34, 0.22), (0.39, 0.29), (0.32, 0.31)])),
        ColoringRegion(id: 'head', pathBuilder: ShapeBuilders.oval(0.31, 0.36, 0.115, 0.075)),
        ColoringRegion(id: 'muzzle', pathBuilder: ShapeBuilders.oval(0.225, 0.38, 0.052, 0.054)),
        // Spiral unicorn horn
        ColoringRegion(id: 'horn', pathBuilder: ShapeBuilders.polygon([(0.19, 0.16), (0.31, 0.30), (0.25, 0.33)])),
        // Heart cutie-mark & stars
        ColoringRegion(id: 'cutie_star', pathBuilder: ShapeBuilders.star(0.62, 0.57, 0.052)),
        ColoringRegion(id: 'sky_star', pathBuilder: ShapeBuilders.star(0.14, 0.16, 0.048)),
      ],
      details: [
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.30, 0.345, 0.013), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.22, 0.395, 0.045, 0.022), strokeWidth: 2.2),
        // Horn stripes
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.225, 0.22), (0.265, 0.24)]), strokeWidth: 2.0),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.245, 0.265), (0.290, 0.285)]), strokeWidth: 2.0),
      ],
    );
  }

  // 7. Prinsesse-karet
  static ColoringPageTemplate _royalCarriage() {
    return ColoringPageTemplate(
      id: 'karet',
      title: 'Prinsesse-karet',
      emoji: '👑',
      category: 'Eventyr',
      regions: [
        _sky(),
        _hill(0.82),
        ColoringRegion(id: 'cloud_l', pathBuilder: ShapeBuilders.cloud(0.20, 0.16, 0.10)),
        ColoringRegion(id: 'cloud_r', pathBuilder: ShapeBuilders.cloud(0.80, 0.18, 0.10)),
        ColoringRegion(id: 'star_1', pathBuilder: ShapeBuilders.star(0.50, 0.10, 0.045)),
        // Carriage base chassis
        ColoringRegion(id: 'chassis', pathBuilder: ShapeBuilders.rrect(0.18, 0.72, 0.64, 0.065, radius: 0.03)),
        // Pumpkin carriage body (3 vertical ribs!)
        ColoringRegion(id: 'coach_l', pathBuilder: ShapeBuilders.oval(0.35, 0.52, 0.16, 0.22)),
        ColoringRegion(id: 'coach_r', pathBuilder: ShapeBuilders.oval(0.65, 0.52, 0.16, 0.22)),
        ColoringRegion(id: 'coach_c', pathBuilder: ShapeBuilders.oval(0.50, 0.51, 0.15, 0.24)),
        // Heart window
        ColoringRegion(id: 'window', pathBuilder: ShapeBuilders.heart(0.50, 0.49, 0.088)),
        // Roof crown
        ColoringRegion(id: 'roof_crown', pathBuilder: ShapeBuilders.crown(0.50, 0.245, 0.20, 0.095)),
        // Left & right big wheels + hubs
        ColoringRegion(id: 'wheel_l', pathBuilder: ShapeBuilders.circle(0.30, 0.76, 0.125)),
        ColoringRegion(id: 'wheel_l_in', pathBuilder: ShapeBuilders.circle(0.30, 0.76, 0.082)),
        ColoringRegion(id: 'hub_l', pathBuilder: ShapeBuilders.circle(0.30, 0.76, 0.032)),
        ColoringRegion(id: 'wheel_r', pathBuilder: ShapeBuilders.circle(0.70, 0.76, 0.125)),
        ColoringRegion(id: 'wheel_r_in', pathBuilder: ShapeBuilders.circle(0.70, 0.76, 0.082)),
        ColoringRegion(id: 'hub_r', pathBuilder: ShapeBuilders.circle(0.70, 0.76, 0.032)),
        // Side lanterns
        ColoringRegion(id: 'lantern_l', pathBuilder: ShapeBuilders.circle(0.17, 0.50, 0.038)),
        ColoringRegion(id: 'lantern_r', pathBuilder: ShapeBuilders.circle(0.83, 0.50, 0.038)),
      ],
      details: [
        // Wheel spokes
        for (final cx in [0.30, 0.70]) ...[
          ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(cx - 0.08, 0.76), (cx + 0.08, 0.76)]), strokeWidth: 2.0),
          ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(cx, 0.68), (cx, 0.84)]), strokeWidth: 2.0),
          ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(cx - 0.056, 0.704), (cx + 0.056, 0.816)]), strokeWidth: 2.0),
          ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(cx + 0.056, 0.704), (cx - 0.056, 0.816)]), strokeWidth: 2.0),
        ],
      ],
    );
  }

  // 8. Kongelig krone & juveler
  static ColoringPageTemplate _royalCrown() {
    return ColoringPageTemplate(
      id: 'krone',
      title: 'Kongelig krone',
      emoji: '💎',
      category: 'Skatte',
      regions: [
        _sky(),
        // Decorative sparkles & hearts
        ColoringRegion(id: 'bg_heart_l', pathBuilder: ShapeBuilders.heart(0.16, 0.20, 0.055)),
        ColoringRegion(id: 'bg_heart_r', pathBuilder: ShapeBuilders.heart(0.84, 0.20, 0.055)),
        ColoringRegion(id: 'bg_star_t', pathBuilder: ShapeBuilders.star(0.50, 0.12, 0.055)),
        // Royal velvet cushion
        ColoringRegion(id: 'cushion', pathBuilder: ShapeBuilders.rrect(0.14, 0.66, 0.72, 0.22, radius: 0.09)),
        ColoringRegion(id: 'tassel_l', pathBuilder: ShapeBuilders.circle(0.12, 0.77, 0.045)),
        ColoringRegion(id: 'tassel_r', pathBuilder: ShapeBuilders.circle(0.88, 0.77, 0.045)),
        // Big ornate crown body
        ColoringRegion(id: 'crown_body', pathBuilder: ShapeBuilders.crown(0.50, 0.44, 0.64, 0.34)),
        // Crown pearls on tips
        ColoringRegion(id: 'pearl_l', pathBuilder: ShapeBuilders.circle(0.16, 0.33, 0.036)),
        ColoringRegion(id: 'pearl_c', pathBuilder: ShapeBuilders.circle(0.50, 0.24, 0.044)),
        ColoringRegion(id: 'pearl_r', pathBuilder: ShapeBuilders.circle(0.84, 0.33, 0.036)),
        // Crown lower band
        ColoringRegion(id: 'crown_band', pathBuilder: ShapeBuilders.rrect(0.18, 0.56, 0.64, 0.11, radius: 0.03)),
        // 5 big faceted gemstones
        ColoringRegion(id: 'gem_heart', pathBuilder: ShapeBuilders.heart(0.50, 0.47, 0.068)),
        ColoringRegion(id: 'gem_l', pathBuilder: ShapeBuilders.polygon([(0.29, 0.43), (0.34, 0.48), (0.29, 0.53), (0.24, 0.48)])),
        ColoringRegion(id: 'gem_r', pathBuilder: ShapeBuilders.polygon([(0.71, 0.43), (0.76, 0.48), (0.71, 0.53), (0.66, 0.48)])),
        ColoringRegion(id: 'band_gem_1', pathBuilder: ShapeBuilders.circle(0.30, 0.615, 0.030)),
        ColoringRegion(id: 'band_gem_2', pathBuilder: ShapeBuilders.circle(0.50, 0.615, 0.034)),
        ColoringRegion(id: 'band_gem_3', pathBuilder: ShapeBuilders.circle(0.70, 0.615, 0.030)),
        // Cushion center emblem
        ColoringRegion(id: 'cushion_star', pathBuilder: ShapeBuilders.star(0.50, 0.78, 0.058)),
      ],
    );
  }

  // 9. Prinsesse-kat
  static ColoringPageTemplate _princessKitty() {
    return ColoringPageTemplate(
      id: 'prinsesse_kat',
      title: 'Prinsesse-kat',
      emoji: '🐱',
      category: 'Dyr & Magi',
      regions: [
        _sky(),
        ColoringRegion(id: 'heart_l', pathBuilder: ShapeBuilders.heart(0.17, 0.22, 0.052)),
        ColoringRegion(id: 'heart_r', pathBuilder: ShapeBuilders.heart(0.83, 0.22, 0.052)),
        // Royal pillow
        ColoringRegion(id: 'pillow', pathBuilder: ShapeBuilders.rrect(0.16, 0.74, 0.68, 0.17, radius: 0.08)),
        // Curving tail
        ColoringRegion(id: 'tail', pathBuilder: ShapeBuilders.petal(0.74, 0.66, 0.12, 0.042, -0.55)),
        // Body & belly
        ColoringRegion(id: 'body', pathBuilder: ShapeBuilders.oval(0.50, 0.64, 0.175, 0.16)),
        ColoringRegion(id: 'belly', pathBuilder: ShapeBuilders.oval(0.50, 0.67, 0.10, 0.10)),
        // Paws
        ColoringRegion(id: 'paw_l', pathBuilder: ShapeBuilders.oval(0.41, 0.76, 0.055, 0.036)),
        ColoringRegion(id: 'paw_r', pathBuilder: ShapeBuilders.oval(0.59, 0.76, 0.055, 0.036)),
        // Ears (outer + inner)
        ColoringRegion(id: 'ear_l', pathBuilder: ShapeBuilders.polygon([(0.34, 0.36), (0.33, 0.20), (0.45, 0.28)])),
        ColoringRegion(id: 'ear_r', pathBuilder: ShapeBuilders.polygon([(0.66, 0.36), (0.67, 0.20), (0.55, 0.28)])),
        ColoringRegion(id: 'ear_l_in', pathBuilder: ShapeBuilders.polygon([(0.36, 0.33), (0.355, 0.24), (0.425, 0.29)])),
        ColoringRegion(id: 'ear_r_in', pathBuilder: ShapeBuilders.polygon([(0.64, 0.33), (0.645, 0.24), (0.575, 0.29)])),
        // Head
        ColoringRegion(id: 'head', pathBuilder: ShapeBuilders.oval(0.50, 0.39, 0.165, 0.14)),
        // Nose
        ColoringRegion(id: 'nose', pathBuilder: ShapeBuilders.polygon([(0.475, 0.405), (0.525, 0.405), (0.50, 0.43)])),
        // Royal bow collar
        ColoringRegion(id: 'bow_l', pathBuilder: ShapeBuilders.petal(0.43, 0.535, 0.068, 0.038, 0.22)),
        ColoringRegion(id: 'bow_r', pathBuilder: ShapeBuilders.petal(0.57, 0.535, 0.068, 0.038, -0.22)),
        ColoringRegion(id: 'bow_c', pathBuilder: ShapeBuilders.circle(0.50, 0.535, 0.032)),
        // Mini tiara
        ColoringRegion(id: 'crown', pathBuilder: ShapeBuilders.crown(0.50, 0.215, 0.18, 0.095)),
        ColoringRegion(id: 'crown_gem', pathBuilder: ShapeBuilders.circle(0.50, 0.23, 0.022)),
        // Yarn ball
        ColoringRegion(id: 'yarn', pathBuilder: ShapeBuilders.circle(0.20, 0.72, 0.065)),
      ],
      details: [
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.435, 0.37, 0.016), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.565, 0.37, 0.016), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.475, 0.435, 0.05, 0.022), strokeWidth: 2.2),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.525, 0.435, 0.05, 0.022), strokeWidth: 2.2),
        // Whiskers
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.30, 0.39), (0.40, 0.405)]), strokeWidth: 2.0),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.30, 0.43), (0.40, 0.425)]), strokeWidth: 2.0),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.70, 0.39), (0.60, 0.405)]), strokeWidth: 2.0),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.70, 0.43), (0.60, 0.425)]), strokeWidth: 2.0),
      ],
    );
  }

  // 10. Sommerfugle-have
  static ColoringPageTemplate _butterflyGarden() {
    return ColoringPageTemplate(
      id: 'sommerfugl',
      title: 'Sommerfugle-have',
      emoji: '🦋',
      category: 'Natur',
      regions: [
        _sky(),
        _hill(0.82),
        ColoringRegion(id: 'sun', pathBuilder: ShapeBuilders.circle(0.15, 0.15, 0.072)),
        // Giant upper wings
        ColoringRegion(id: 'wing_ul', pathBuilder: ShapeBuilders.petal(0.29, 0.38, 0.21, 0.155, 0.42)),
        ColoringRegion(id: 'wing_ur', pathBuilder: ShapeBuilders.petal(0.71, 0.38, 0.21, 0.155, -0.42)),
        // Lower wings
        ColoringRegion(id: 'wing_ll', pathBuilder: ShapeBuilders.petal(0.34, 0.60, 0.15, 0.125, -0.35)),
        ColoringRegion(id: 'wing_lr', pathBuilder: ShapeBuilders.petal(0.66, 0.60, 0.15, 0.125, 0.35)),
        // Pattern medallions on wings
        ColoringRegion(id: 'pat_ul', pathBuilder: ShapeBuilders.circle(0.24, 0.34, 0.068)),
        ColoringRegion(id: 'pat_ur', pathBuilder: ShapeBuilders.circle(0.76, 0.34, 0.068)),
        ColoringRegion(id: 'pat_ll', pathBuilder: ShapeBuilders.heart(0.32, 0.61, 0.052)),
        ColoringRegion(id: 'pat_lr', pathBuilder: ShapeBuilders.heart(0.68, 0.61, 0.052)),
        ColoringRegion(id: 'dot_ul', pathBuilder: ShapeBuilders.circle(0.36, 0.41, 0.032)),
        ColoringRegion(id: 'dot_ur', pathBuilder: ShapeBuilders.circle(0.64, 0.41, 0.032)),
        // Body & head
        ColoringRegion(id: 'body', pathBuilder: ShapeBuilders.oval(0.50, 0.53, 0.045, 0.19)),
        ColoringRegion(id: 'head', pathBuilder: ShapeBuilders.circle(0.50, 0.30, 0.055)),
        // Two garden flowers
        ColoringRegion(id: 'fl_l_1', pathBuilder: ShapeBuilders.circle(0.14, 0.78, 0.042)),
        ColoringRegion(id: 'fl_l_2', pathBuilder: ShapeBuilders.circle(0.20, 0.78, 0.042)),
        ColoringRegion(id: 'fl_l_c', pathBuilder: ShapeBuilders.circle(0.17, 0.78, 0.025)),
        ColoringRegion(id: 'fl_r_1', pathBuilder: ShapeBuilders.circle(0.80, 0.78, 0.042)),
        ColoringRegion(id: 'fl_r_2', pathBuilder: ShapeBuilders.circle(0.86, 0.78, 0.042)),
        ColoringRegion(id: 'fl_r_c', pathBuilder: ShapeBuilders.circle(0.83, 0.78, 0.025)),
      ],
      details: [
        // Antennae
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.48, 0.25), (0.41, 0.15)]), strokeWidth: 2.6),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.52, 0.25), (0.59, 0.15)]), strokeWidth: 2.6),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.41, 0.15, 0.012), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.59, 0.15, 0.012), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.48, 0.295, 0.009), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.52, 0.295, 0.009), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.50, 0.315, 0.036, 0.018), strokeWidth: 2.0),
        // Flower stems
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.17, 0.82), (0.17, 0.94)]), strokeWidth: 3.0),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.83, 0.82), (0.83, 0.94)]), strokeWidth: 3.0),
      ],
    );
  }

  // 11. Venlig drage
  static ColoringPageTemplate _friendlyDragon() {
    return ColoringPageTemplate(
      id: 'drage',
      title: 'Venlig drage',
      emoji: '🐉',
      category: 'Dyr & Magi',
      regions: [
        _sky(),
        _hill(0.83),
        ColoringRegion(id: 'cloud', pathBuilder: ShapeBuilders.cloud(0.20, 0.16, 0.10)),
        ColoringRegion(id: 'star', pathBuilder: ShapeBuilders.star(0.82, 0.17, 0.052)),
        // Dragon wings
        ColoringRegion(
          id: 'wing_l',
          pathBuilder: ShapeBuilders.polygon([(0.44, 0.47), (0.18, 0.30), (0.16, 0.56), (0.34, 0.58)]),
        ),
        ColoringRegion(
          id: 'wing_r',
          pathBuilder: ShapeBuilders.polygon([(0.56, 0.47), (0.82, 0.30), (0.84, 0.56), (0.66, 0.58)]),
        ),
        // Tail & heart tip
        ColoringRegion(id: 'tail', pathBuilder: ShapeBuilders.petal(0.72, 0.72, 0.14, 0.048, -0.35)),
        ColoringRegion(id: 'tail_heart', pathBuilder: ShapeBuilders.heart(0.85, 0.66, 0.048)),
        // Body & belly
        ColoringRegion(id: 'body', pathBuilder: ShapeBuilders.oval(0.50, 0.64, 0.185, 0.175)),
        ColoringRegion(id: 'belly', pathBuilder: ShapeBuilders.oval(0.50, 0.67, 0.115, 0.13)),
        // Feet
        ColoringRegion(id: 'foot_l', pathBuilder: ShapeBuilders.oval(0.38, 0.81, 0.068, 0.045)),
        ColoringRegion(id: 'foot_r', pathBuilder: ShapeBuilders.oval(0.62, 0.81, 0.068, 0.045)),
        // Cute horns
        ColoringRegion(id: 'horn_l', pathBuilder: ShapeBuilders.polygon([(0.40, 0.29), (0.36, 0.17), (0.46, 0.25)])),
        ColoringRegion(id: 'horn_r', pathBuilder: ShapeBuilders.polygon([(0.60, 0.29), (0.64, 0.17), (0.54, 0.25)])),
        // Head & snout
        ColoringRegion(id: 'head', pathBuilder: ShapeBuilders.oval(0.50, 0.37, 0.15, 0.125)),
        ColoringRegion(id: 'snout', pathBuilder: ShapeBuilders.oval(0.50, 0.42, 0.095, 0.055)),
        // Cute crown or heart on chest
        ColoringRegion(id: 'chest_heart', pathBuilder: ShapeBuilders.heart(0.50, 0.63, 0.048)),
      ],
      details: [
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.44, 0.34, 0.015), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.56, 0.34, 0.015), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.47, 0.41, 0.008), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.53, 0.41, 0.008), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.50, 0.435, 0.075, 0.028), strokeWidth: 2.4),
        // Belly stripes
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.41, 0.71), (0.59, 0.71)]), strokeWidth: 1.8),
        ColoringDetailLine(pathBuilder: ShapeBuilders.linePath([(0.42, 0.76), (0.58, 0.76)]), strokeWidth: 1.8),
      ],
    );
  }

  // 12. Regnbue-slot i skyerne
  static ColoringPageTemplate _rainbowCloudKingdom() {
    return ColoringPageTemplate(
      id: 'regnbue_skyer',
      title: 'Regnbue-skyer',
      emoji: '🌈',
      category: 'Eventyr',
      regions: [
        _sky(),
        // 5-band rainbow!
        ColoringRegion(id: 'band_1', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.80, 0.46, 0.40)),
        ColoringRegion(id: 'band_2', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.80, 0.40, 0.34)),
        ColoringRegion(id: 'band_3', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.80, 0.34, 0.28)),
        ColoringRegion(id: 'band_4', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.80, 0.28, 0.22)),
        ColoringRegion(id: 'band_5', pathBuilder: ShapeBuilders.rainbowBand(0.50, 0.80, 0.22, 0.16)),
        // Mini cloud castle at top of rainbow
        ColoringRegion(id: 'mini_tower_l', pathBuilder: ShapeBuilders.rrect(0.39, 0.23, 0.06, 0.14)),
        ColoringRegion(id: 'mini_roof_l', pathBuilder: ShapeBuilders.polygon([(0.42, 0.15), (0.375, 0.235), (0.465, 0.235)])),
        ColoringRegion(id: 'mini_tower_r', pathBuilder: ShapeBuilders.rrect(0.55, 0.23, 0.06, 0.14)),
        ColoringRegion(id: 'mini_roof_r', pathBuilder: ShapeBuilders.polygon([(0.58, 0.15), (0.535, 0.235), (0.625, 0.235)])),
        ColoringRegion(id: 'mini_wall', pathBuilder: ShapeBuilders.rrect(0.44, 0.25, 0.12, 0.12)),
        ColoringRegion(id: 'mini_roof_c', pathBuilder: ShapeBuilders.polygon([(0.50, 0.12), (0.43, 0.255), (0.57, 0.255)])),
        ColoringRegion(id: 'mini_door', pathBuilder: ShapeBuilders.arch(0.475, 0.30, 0.05, 0.07)),
        // Big fluffy clouds at both ends
        ColoringRegion(id: 'cloud_l', pathBuilder: ShapeBuilders.cloud(0.20, 0.78, 0.19)),
        ColoringRegion(id: 'cloud_r', pathBuilder: ShapeBuilders.cloud(0.80, 0.78, 0.19)),
        // Sun & stars
        ColoringRegion(id: 'sun', pathBuilder: ShapeBuilders.circle(0.16, 0.17, 0.085)),
        ColoringRegion(id: 'star_1', pathBuilder: ShapeBuilders.star(0.84, 0.18, 0.058)),
        ColoringRegion(id: 'heart_c', pathBuilder: ShapeBuilders.heart(0.50, 0.72, 0.065)),
      ],
      details: [
        // Smiling sun face
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.135, 0.155, 0.010), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.circle(0.185, 0.155, 0.010), filled: true),
        ColoringDetailLine(pathBuilder: ShapeBuilders.smile(0.16, 0.18, 0.042, 0.020), strokeWidth: 2.0),
        // Sun rays
        for (var i = 0; i < 8; i++)
          ColoringDetailLine(
            pathBuilder: ShapeBuilders.linePath([
              (0.16 + math.cos(i * math.pi / 4) * 0.105, 0.17 + math.sin(i * math.pi / 4) * 0.105),
              (0.16 + math.cos(i * math.pi / 4) * 0.135, 0.17 + math.sin(i * math.pi / 4) * 0.135),
            ]),
            strokeWidth: 2.2,
          ),
      ],
    );
  }
}
