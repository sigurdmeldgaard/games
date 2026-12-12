import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'element_lab_engine.dart';
import 'element_types.dart';

class ElementLabPainter extends CustomPainter {
  ElementLabPainter({
    required this.engine,
    required this.gridImage,
    required this.wireMode,
    required this.wireSourceId,
    required this.hoverCell,
    required this.brushRadius,
    required this.selectedMachineType,
    required this.eraserMode,
  });

  final ElementLabEngine engine;
  final ui.Image? gridImage;
  final bool wireMode;
  final String? wireSourceId;
  final math.Point<int>? hoverCell;
  final int brushRadius;
  final MachineType? selectedMachineType;
  final bool eraserMode;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / ElementLabEngine.width;
    final sy = size.height / ElementLabEngine.height;

    // 1. Dark blueprint workshop backdrop
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0C1322),
    );
    _paintBlueprintGrid(canvas, size, sx, sy);

    // 2. Active fan wind ribbons (behind pixels)
    _paintWindStreams(canvas, sx, sy);

    // 3. Cellular pixel simulation layer
    if (gridImage != null) {
      canvas.drawImageRect(
        gridImage!,
        Rect.fromLTWH(
          0,
          0,
          ElementLabEngine.width.toDouble(),
          ElementLabEngine.height.toDouble(),
        ),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.none,
      );
    } else {
      _paintFallbackGrid(canvas, sx, sy);
    }

    // 4. Signal cables between connected machines (and required diamond triggers)
    _paintWires(canvas, sx, sy);

    // 5. Machine contraptions
    for (final m in engine.machines) {
      _paintMachine(canvas, m, sx, sy);
    }

    // 6. Diamond Goal
    if (engine.diamond != null) {
      _paintDiamond(canvas, engine.diamond!, sx, sy);
    }

    // 7. Wire mode hints & brush/machine placement hover preview
    if (wireMode) {
      _paintWireModeHighlights(canvas, sx, sy);
    } else if (hoverCell != null) {
      _paintHoverCursor(canvas, hoverCell!, sx, sy);
    }
  }

  void _paintBlueprintGrid(Canvas canvas, Size size, double sx, double sy) {
    final minorPaint = Paint()
      ..color = const Color(0xFF162136)
      ..strokeWidth = 0.8;
    for (var x = 10; x < ElementLabEngine.width; x += 10) {
      final px = x * sx;
      canvas.drawLine(Offset(px, 0), Offset(px, size.height), minorPaint);
    }
    for (var y = 10; y < ElementLabEngine.height; y += 10) {
      final py = y * sy;
      canvas.drawLine(Offset(0, py), Offset(size.width, py), minorPaint);
    }
  }

  void _paintFallbackGrid(Canvas canvas, double sx, double sy) {
    final paint = Paint();
    for (var y = 0; y < ElementLabEngine.height; y++) {
      for (var x = 0; x < ElementLabEngine.width; x++) {
        final e = SandElement.values[engine.grid[y * ElementLabEngine.width + x]];
        if (e == SandElement.empty) continue;
        paint.color = e.color;
        canvas.drawRect(
          Rect.fromLTWH(x * sx, y * sy, sx + 0.4, sy + 0.4),
          paint,
        );
      }
    }
  }

  void _paintWindStreams(Canvas canvas, double sx, double sy) {
    for (final m in engine.machines) {
      if (m.type != MachineType.fan || !m.isActive) continue;
      final dx = m.dir.dx;
      final dy = m.dir.dy;
      final startX = dx > 0
          ? (m.gx + m.w) * sx
          : dx < 0
              ? m.gx * sx
              : m.centerX * sx;
      final startY = dy > 0
          ? (m.gy + m.h) * sy
          : dy < 0
              ? m.gy * sy
              : m.centerY * sy;

      final streamLen = 34.0 * (dx != 0 ? sx : sy);
      final paint = Paint()
        ..color = const Color(0xFF22D3EE).withValues(alpha: 0.28)
        ..strokeWidth = math.max(1.5, sy * 0.6)
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      for (var lane = -1; lane <= 1; lane++) {
        final offset = (engine.tick * 1.4 + lane * 9) % 14;
        for (var seg = 0; seg < 3; seg++) {
          final frac0 = ((offset + seg * 12) % 36) / 36.0;
          final frac1 = (frac0 + 0.16).clamp(0.0, 1.0);
          final perpX = dy != 0 ? lane * (m.w * 0.28) * sx : 0.0;
          final perpY = dx != 0 ? lane * (m.h * 0.28) * sy : 0.0;
          final p0 = Offset(
            startX + perpX + dx * streamLen * frac0,
            startY + perpY + dy * streamLen * frac0,
          );
          final p1 = Offset(
            startX + perpX + dx * streamLen * frac1,
            startY + perpY + dy * streamLen * frac1,
          );
          canvas.drawLine(p0, p1, paint);
        }
      }
    }
  }

  void _paintWires(Canvas canvas, double sx, double sy) {
    for (final src in engine.machines) {
      if (src.targetIds.isEmpty) continue;
      final p0 = Offset(src.centerX * sx, src.centerY * sy);
      for (final tid in src.targetIds) {
        final dst = engine.findMachineById(tid);
        if (dst == null) continue;
        final p1 = Offset(dst.centerX * sx, dst.centerY * sy);
        _drawCable(
          canvas,
          p0,
          p1,
          color: src.channelColor,
          active: src.isActive,
          isPortal: src.type == MachineType.portalIn,
        );
      }
    }

    // Draw power cables from required triggers to Diamond in power-goal levels
    final d = engine.diamond;
    if (d != null &&
        d.type == DiamondGoalType.power &&
        d.requiredTriggerIds.isNotEmpty) {
      final dp = Offset(d.gx * sx, d.gy * sy);
      for (final tid in d.requiredTriggerIds) {
        final src = engine.findMachineById(tid);
        if (src == null) continue;
        final p0 = Offset(src.centerX * sx, src.centerY * sy);
        _drawCable(
          canvas,
          p0,
          dp,
          color: const Color(0xFFFDE047),
          active: src.isActive,
          isPortal: false,
        );
      }
    }
  }

  void _drawCable(
    Canvas canvas,
    Offset p0,
    Offset p1, {
    required Color color,
    required bool active,
    required bool isPortal,
  }) {
    final mid = Offset(
      (p0.dx + p1.dx) / 2,
      (p0.dy + p1.dy) / 2 + (isPortal ? -26.0 : 18.0),
    );
    final path = Path()
      ..moveTo(p0.dx, p0.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, p1.dx, p1.dy);

    // Outer glow when active
    if (active) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.35)
          ..strokeWidth = 6.0
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = active ? color : color.withValues(alpha: 0.35)
        ..strokeWidth = active ? 2.6 : 1.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Animated traveling energy pulse dots along active cables
    if (active) {
      final dotPaint = Paint()..color = Colors.white;
      for (var k = 0; k < 2; k++) {
        final t = ((engine.tick * 0.028) + k * 0.5) % 1.0;
        final inv = 1.0 - t;
        final px = inv * inv * p0.dx + 2 * inv * t * mid.dx + t * t * p1.dx;
        final py = inv * inv * p0.dy + 2 * inv * t * mid.dy + t * t * p1.dy;
        canvas.drawCircle(Offset(px, py), 3.2, dotPaint);
      }
    }
  }

  void _paintMachine(Canvas canvas, MachineNode m, double sx, double sy) {
    final rect = Rect.fromLTWH(m.gx * sx, m.gy * sy, m.w * sx, m.h * sy);

    switch (m.type) {
      case MachineType.pressurePlate:
        _paintPressurePlate(canvas, m, rect);
      case MachineType.waterWheel:
        _paintWaterWheel(canvas, m, rect);
      case MachineType.heatSensor:
        _paintHeatSensor(canvas, m, rect);
      case MachineType.fan:
        _paintFan(canvas, m, rect);
      case MachineType.gate:
        _paintGate(canvas, m, rect);
      case MachineType.conveyor:
        _paintConveyor(canvas, m, rect);
      case MachineType.emitter:
        _paintEmitter(canvas, m, rect);
      case MachineType.launcher:
        _paintLauncher(canvas, m, rect);
      case MachineType.portalIn:
        _paintPortal(canvas, m, rect, isOut: false);
      case MachineType.portalOut:
        _paintPortal(canvas, m, rect, isOut: true);
    }
  }

  void _paintPressurePlate(Canvas canvas, MachineNode m, Rect rect) {
    // Base housing
    final baseRect = Rect.fromLTWH(
      rect.left,
      rect.top + rect.height * 0.45,
      rect.width,
      rect.height * 0.55,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(baseRect, const Radius.circular(4)),
      Paint()..color = const Color(0xFF334155),
    );

    // Depressible top plate
    final pressOffset = rect.height * 0.32 * m.energy;
    final topRect = Rect.fromLTWH(
      rect.left + 2,
      rect.top + pressOffset,
      rect.width - 4,
      rect.height * 0.45,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(topRect, const Radius.circular(3)),
      Paint()
        ..color = m.isActive ? const Color(0xFF4ADE80) : const Color(0xFFF59E0B),
    );

    // Energy LED fill inside base
    final ledWidth = (rect.width - 8) * m.energy.clamp(0.0, 1.0);
    if (ledWidth > 1) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            rect.left + 4,
            baseRect.top + baseRect.height * 0.35,
            ledWidth,
            math.max(2.5, baseRect.height * 0.3),
          ),
          const Radius.circular(2),
        ),
        Paint()..color = m.isActive ? const Color(0xFF86EFAC) : const Color(0xFFFDE047),
      );
    }
  }

  void _paintWaterWheel(Canvas canvas, MachineNode m, Rect rect) {
    final center = rect.center;
    final radius = math.min(rect.width, rect.height) * 0.48;

    if (m.isActive) {
      canvas.drawCircle(
        center,
        radius * 1.18,
        Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.25),
      );
    }

    // Wheel rim
    canvas.drawCircle(
      center,
      radius * 0.72,
      Paint()
        ..color = const Color(0xFF94A3B8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // 6 rotating paddles
    final paddlePaint = Paint()
      ..color = m.isActive ? const Color(0xFF38BDF8) : const Color(0xFFD97706)
      ..strokeWidth = math.max(2.5, radius * 0.18)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      final a = m.phase + i * math.pi / 3;
      canvas.drawLine(
        center,
        Offset(
          center.dx + math.cos(a) * radius,
          center.dy + math.sin(a) * radius,
        ),
        paddlePaint,
      );
    }

    // Center dynamo hub
    canvas.drawCircle(
      center,
      radius * 0.32,
      Paint()..color = m.isActive ? const Color(0xFFFDE047) : const Color(0xFF475569),
    );
    canvas.drawCircle(
      center,
      radius * 0.32,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  void _paintHeatSensor(Canvas canvas, MachineNode m, Rect rect) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
    if (m.isActive) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(3), const Radius.circular(10)),
        Paint()..color = const Color(0xFFFB7185).withValues(alpha: 0.35),
      );
    }
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFF1E293B));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = m.isActive ? const Color(0xFFFB7185) : const Color(0xFF64748B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Thermometer bulb & rising column
    final cx = rect.center.dx;
    final bulbY = rect.bottom - rect.height * 0.28;
    final topY = rect.top + rect.height * 0.18;
    canvas.drawLine(
      Offset(cx, bulbY),
      Offset(cx, topY),
      Paint()
        ..color = const Color(0xFF475569)
        ..strokeWidth = math.max(3.5, rect.width * 0.18)
        ..strokeCap = StrokeCap.round,
    );
    final fillY = bulbY - (bulbY - topY) * m.energy.clamp(0.1, 1.0);
    canvas.drawLine(
      Offset(cx, bulbY),
      Offset(cx, fillY),
      Paint()
        ..color = m.isActive ? const Color(0xFFFF6B35) : const Color(0xFFFB7185)
        ..strokeWidth = math.max(2.5, rect.width * 0.12)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(cx, bulbY),
      rect.width * 0.18,
      Paint()
        ..color = m.isActive ? const Color(0xFFFFB703) : const Color(0xFFFB7185),
    );
  }

  void _paintFan(Canvas canvas, MachineNode m, Rect rect) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(7));
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFF1E293B));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = m.isActive ? const Color(0xFF22D3EE) : const Color(0xFF64748B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Spinning blades
    final c = rect.center;
    final r = math.min(rect.width, rect.height) * 0.34;
    final bladePaint = Paint()
      ..color = m.isActive ? const Color(0xFF67E8F9) : const Color(0xFF94A3B8)
      ..strokeWidth = math.max(2.0, r * 0.35)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final a = m.phase + i * math.pi / 2;
      canvas.drawLine(
        c,
        Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r),
        bladePaint,
      );
    }

    // Directional nozzle accent strip
    final edgePaint = Paint()
      ..color = m.isActive ? const Color(0xFF22D3EE) : const Color(0xFF94A3B8)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    switch (m.dir) {
      case MachineDirection.right:
        canvas.drawLine(rect.topRight, rect.bottomRight, edgePaint);
      case MachineDirection.left:
        canvas.drawLine(rect.topLeft, rect.bottomLeft, edgePaint);
      case MachineDirection.up:
        canvas.drawLine(rect.topLeft, rect.topRight, edgePaint);
      case MachineDirection.down:
        canvas.drawLine(rect.bottomLeft, rect.bottomRight, edgePaint);
    }
  }

  void _paintGate(Canvas canvas, MachineNode m, Rect rect) {
    // Metal end-caps
    final capPaint = Paint()..color = const Color(0xFF64748B);
    final isHorizontal = m.w >= m.h;
    if (isHorizontal) {
      canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.top, 4, rect.height),
        capPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(rect.right - 4, rect.top, 4, rect.height),
        capPaint,
      );
    } else {
      canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.top, rect.width, 4),
        capPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.bottom - 4, rect.width, 4),
        capPaint,
      );
    }

    // Retracting frame outline
    canvas.drawRect(
      rect,
      Paint()
        ..color = m.isActive
            ? const Color(0xFF4ADE80).withValues(alpha: 0.65)
            : const Color(0xFFF59E0B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  void _paintConveyor(Canvas canvas, MachineNode m, Rect rect) {
    final rrect =
        RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2));
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFF312E81));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = m.isActive ? const Color(0xFFA78BFA) : const Color(0xFF64748B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Rotating rollers at both ends
    final rollerR = rect.height * 0.36;
    final rollerPaint = Paint()..color = const Color(0xFFCBD5E1);
    final leftC = Offset(rect.left + rect.height * 0.5, rect.center.dy);
    final rightC = Offset(rect.right - rect.height * 0.5, rect.center.dy);
    canvas.drawCircle(leftC, rollerR, rollerPaint);
    canvas.drawCircle(rightC, rollerR, rollerPaint);

    // Moving belt chevrons
    final dirSign = m.dir == MachineDirection.left ? -1.0 : 1.0;
    final chevPaint = Paint()
      ..color = m.isActive ? const Color(0xFFE9D5FF) : const Color(0xFF94A3B8)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final span = math.max(8.0, rect.width - rect.height);
    const count = 4;
    for (var i = 0; i < count; i++) {
      final raw = ((i / count) + (m.phase * 0.08)) % 1.0;
      final frac = raw < 0 ? raw + 1.0 : raw;
      final cx = rect.left + rect.height * 0.5 + frac * span;
      final cy = rect.center.dy;
      final d = 3.2 * dirSign;
      final path = Path()
        ..moveTo(cx - d, cy - 3)
        ..lineTo(cx + d, cy)
        ..lineTo(cx - d, cy + 3);
      canvas.drawPath(path, chevPaint);
    }
  }

  void _paintEmitter(Canvas canvas, MachineNode m, Rect rect) {
    final elemColor = m.emitterElement.color;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFF1E293B));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = m.isActive ? elemColor : const Color(0xFF64748B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Glowing element core dot
    canvas.drawCircle(
      rect.center,
      math.min(rect.width, rect.height) * 0.28,
      Paint()..color = m.isActive ? elemColor : elemColor.withValues(alpha: 0.4),
    );

    // Nozzle lip in emission direction
    final lipPaint = Paint()
      ..color = elemColor
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    switch (m.dir) {
      case MachineDirection.down:
        canvas.drawLine(
          Offset(rect.left + 4, rect.bottom),
          Offset(rect.right - 4, rect.bottom),
          lipPaint,
        );
      case MachineDirection.up:
        canvas.drawLine(
          Offset(rect.left + 4, rect.top),
          Offset(rect.right - 4, rect.top),
          lipPaint,
        );
      case MachineDirection.right:
        canvas.drawLine(
          Offset(rect.right, rect.top + 3),
          Offset(rect.right, rect.bottom - 3),
          lipPaint,
        );
      case MachineDirection.left:
        canvas.drawLine(
          Offset(rect.left, rect.top + 3),
          Offset(rect.left, rect.bottom - 3),
          lipPaint,
        );
    }
  }

  void _paintLauncher(Canvas canvas, MachineNode m, Rect rect) {
    final stretch = m.springBounce * rect.height * 0.65;
    final topY = rect.top - stretch;
    // Coiled spring zig-zag
    final coilPaint = Paint()
      ..color = const Color(0xFFFBBF24)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(rect.left + rect.width * 0.25, rect.bottom)
      ..lineTo(rect.right - rect.width * 0.25, (rect.bottom + topY) / 2)
      ..lineTo(rect.left + rect.width * 0.25, topY + 3);
    canvas.drawPath(path, coilPaint);

    // Top bounce pad
    final padRect = Rect.fromLTWH(rect.left, topY, rect.width, rect.height * 0.42);
    canvas.drawRRect(
      RRect.fromRectAndRadius(padRect, const Radius.circular(4)),
      Paint()
        ..color = m.isActive ? const Color(0xFF34D399) : const Color(0xFF64748B),
    );
  }

  void _paintPortal(
    Canvas canvas,
    MachineNode m,
    Rect rect, {
    required bool isOut,
  }) {
    final c = rect.center;
    final rx = rect.width * 0.46;
    final ry = rect.height * 0.46;
    final color = isOut ? const Color(0xFFE879F9) : const Color(0xFF06B6D4);

    // Outer glow
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 2.3, height: ry * 2.3),
      Paint()..color = color.withValues(alpha: 0.2),
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 1.9, height: ry * 1.9),
      Paint()..color = const Color(0xFF0F172A),
    );

    // Swirling rings
    for (var ring = 0; ring < 2; ring++) {
      final scale = ring == 0 ? 1.85 : 1.15;
      final start = m.phase * (ring == 0 ? 1.0 : -1.5);
      canvas.drawArc(
        Rect.fromCenter(center: c, width: rx * scale, height: ry * scale),
        start,
        math.pi * 1.35,
        false,
        Paint()
          ..color = ring == 0 ? color : Colors.white.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = ring == 0 ? 2.8 : 1.8
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _paintDiamond(Canvas canvas, DiamondGoal d, double sx, double sy) {
    final center = Offset(d.gx * sx, d.gy * sy);
    final r = d.radius * math.min(sx, sy);
    final pulse = 1.0 + math.sin(d.sparklePhase) * 0.08;

    // Aura glow
    final glowColor =
        d.unlocked ? const Color(0xFFFDE047) : d.type.color;
    canvas.drawCircle(
      center,
      r * (d.unlocked ? 1.55 : 1.2) * pulse,
      Paint()..color = glowColor.withValues(alpha: d.unlocked ? 0.34 : 0.16),
    );

    // Circular progress ring
    final ringRect = Rect.fromCircle(center: center, radius: r * 1.08);
    canvas.drawCircle(
      center,
      r * 1.08,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );
    if (d.progress > 0) {
      canvas.drawArc(
        ringRect,
        -math.pi / 2,
        math.pi * 2 * d.progress,
        false,
        Paint()
          ..color = d.unlocked ? const Color(0xFFFDE047) : d.type.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // Faceted crystal diamond polygon
    final dr = r * 0.72 * pulse;
    final diamondPath = Path()
      ..moveTo(center.dx, center.dy - dr)
      ..lineTo(center.dx + dr * 0.82, center.dy - dr * 0.18)
      ..lineTo(center.dx, center.dy + dr)
      ..lineTo(center.dx - dr * 0.82, center.dy - dr * 0.18)
      ..close();

    final fillGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: d.unlocked
          ? const [Color(0xFFFFFFFF), Color(0xFF7DD3FC), Color(0xFFFDE047)]
          : const [Color(0xFFE0F2FE), Color(0xFF38BDF8), Color(0xFF0284C7)],
    );
    canvas.drawPath(
      diamondPath,
      Paint()..shader = fillGradient.createShader(ringRect),
    );

    // Inner facet lines
    final facetPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawPath(diamondPath, facetPaint);
    canvas.drawLine(
      Offset(center.dx - dr * 0.82, center.dy - dr * 0.18),
      Offset(center.dx + dr * 0.82, center.dy - dr * 0.18),
      facetPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - dr),
      Offset(center.dx - dr * 0.3, center.dy - dr * 0.18),
      facetPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - dr),
      Offset(center.dx + dr * 0.3, center.dy - dr * 0.18),
      facetPaint,
    );

    // Rotating sparkle rays when unlocked
    if (d.unlocked) {
      final rayPaint = Paint()
        ..color = const Color(0xFFFDE047)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final a = d.sparklePhase * 0.6 + i * math.pi / 4;
        canvas.drawLine(
          Offset(
            center.dx + math.cos(a) * r * 1.15,
            center.dy + math.sin(a) * r * 1.15,
          ),
          Offset(
            center.dx + math.cos(a) * r * 1.5,
            center.dy + math.sin(a) * r * 1.5,
          ),
          rayPaint,
        );
      }
    }
  }

  void _paintWireModeHighlights(Canvas canvas, double sx, double sy) {
    final source =
        wireSourceId != null ? engine.findMachineById(wireSourceId!) : null;

    for (final m in engine.machines) {
      final isSelectedSource = m.id == wireSourceId;
      final canBeSource =
          source == null && (m.type.isTrigger || m.type == MachineType.portalIn);
      final canBeTarget = source != null &&
          ((source.type.isTrigger && m.type.isActuator) ||
              (source.type == MachineType.portalIn &&
                  m.type == MachineType.portalOut));

      if (!isSelectedSource && !canBeSource && !canBeTarget) continue;

      final rect =
          Rect.fromLTWH(m.gx * sx, m.gy * sy, m.w * sx, m.h * sy).inflate(4);
      final color = isSelectedSource
          ? const Color(0xFFFDE047)
          : canBeTarget
              ? const Color(0xFF4ADE80)
              : const Color(0xFF38BDF8);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelectedSource ? 3.0 : 2.0,
      );
    }
  }

  void _paintHoverCursor(
    Canvas canvas,
    math.Point<int> cell,
    double sx,
    double sy,
  ) {
    if (selectedMachineType != null) {
      final mt = selectedMachineType!;
      final gx = (cell.x - mt.defaultW ~/ 2)
          .clamp(2, ElementLabEngine.width - mt.defaultW - 2);
      final gy = (cell.y - mt.defaultH ~/ 2)
          .clamp(2, ElementLabEngine.height - mt.defaultH - 2);
      final rect = Rect.fromLTWH(
        gx * sx,
        gy * sy,
        mt.defaultW * sx,
        mt.defaultH * sy,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()..color = mt.accent.withValues(alpha: 0.25),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()
          ..color = mt.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      return;
    }

    final center = Offset((cell.x + 0.5) * sx, (cell.y + 0.5) * sy);
    final r = (brushRadius + 0.5) * math.min(sx, sy);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = eraserMode
            ? Colors.white.withValues(alpha: 0.75)
            : const Color(0xFFFDE047).withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant ElementLabPainter oldDelegate) => true;
}
