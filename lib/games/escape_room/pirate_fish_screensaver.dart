import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

class PirateFishScreensaver extends StatefulWidget {
  const PirateFishScreensaver({
    super.key,
    required this.onWake,
  });

  final VoidCallback onWake;

  @override
  State<PirateFishScreensaver> createState() => _PirateFishScreensaverState();
}

class _FlyingPirateFish {
  _FlyingPirateFish({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.colorIndex,
    required this.phase,
  });

  double x;
  double y;
  double vx;
  double vy;
  final double size;
  int colorIndex;
  double phase;
}

class _Bubble {
  _Bubble({
    required this.x,
    required this.y,
    required this.r,
    required this.life,
  });

  double x;
  double y;
  final double r;
  double life;
}

class _PirateFishScreensaverState extends State<PirateFishScreensaver>
    with SingleTickerProviderStateMixin {
  static const _palette = [
    Color(0xFFFF595E), // Coral red
    Color(0xFFFFCA3A), // Pirate gold
    Color(0xFF06D6A0), // Seafoam mint
    Color(0xFF38BDF8), // Electric cyan
    Color(0xFFC084FC), // Neon orchid
    Color(0xFFFF85A1), // Flamingo pink
    Color(0xFFFB923C), // Sunset orange
  ];

  late final Ticker _ticker;
  final math.Random _rng = math.Random();
  Duration? _lastTick;
  double _time = 0;
  bool _initialized = false;
  Size _area = const Size(800, 600);

  final List<_FlyingPirateFish> _fish = [];
  final List<_Bubble> _bubbles = [];
  double _bubbleCooldown = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _initFishIfNeeded(Size size) {
    if (_initialized || size.width <= 0 || size.height <= 0) return;
    _initialized = true;
    _area = size;
    final unit = size.shortestSide;
    final big = (unit * 0.22).clamp(88.0, 150.0);
    final med = (unit * 0.16).clamp(66.0, 114.0);
    final sml = (unit * 0.13).clamp(54.0, 92.0);

    _fish
      ..clear()
      ..addAll([
        _FlyingPirateFish(
          x: size.width * 0.28,
          y: size.height * 0.34,
          vx: 145,
          vy: 105,
          size: big,
          colorIndex: 1,
          phase: 0.0,
        ),
        _FlyingPirateFish(
          x: size.width * 0.70,
          y: size.height * 0.62,
          vx: -120,
          vy: -95,
          size: med,
          colorIndex: 3,
          phase: 2.1,
        ),
        _FlyingPirateFish(
          x: size.width * 0.52,
          y: size.height * 0.22,
          vx: 110,
          vy: -130,
          size: sml,
          colorIndex: 2,
          phase: 4.3,
        ),
      ]);
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null || !_initialized) return;

    final dt = ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.04);
    _time += dt;

    for (final f in _fish) {
      f.x += f.vx * dt;
      f.y += f.vy * dt;
      f.phase += dt * 7.5;

      final halfW = f.size * 0.60;
      final halfH = f.size * 0.44;
      var bounced = false;

      if (f.x - halfW < 0) {
        f.x = halfW;
        f.vx = f.vx.abs();
        bounced = true;
      } else if (f.x + halfW > _area.width) {
        f.x = _area.width - halfW;
        f.vx = -f.vx.abs();
        bounced = true;
      }

      if (f.y - halfH < 0) {
        f.y = halfH;
        f.vy = f.vy.abs();
        bounced = true;
      } else if (f.y + halfH > _area.height) {
        f.y = _area.height - halfH;
        f.vy = -f.vy.abs();
        bounced = true;
      }

      if (bounced) {
        f.colorIndex = (f.colorIndex + 1 + _rng.nextInt(_palette.length - 1)) %
            _palette.length;
      }
    }

    _bubbleCooldown -= dt;
    if (_bubbleCooldown <= 0 && _fish.isNotEmpty) {
      _bubbleCooldown = 0.22;
      final f = _fish[_rng.nextInt(_fish.length)];
      final tailSide = f.vx >= 0 ? -1.0 : 1.0;
      _bubbles.add(
        _Bubble(
          x: f.x + tailSide * f.size * 0.48,
          y: f.y + (_rng.nextDouble() - 0.5) * 14,
          r: 2.5 + _rng.nextDouble() * 4.5,
          life: 1.0,
        ),
      );
      if (_bubbles.length > 35) _bubbles.removeAt(0);
    }

    for (var i = _bubbles.length - 1; i >= 0; i--) {
      final b = _bubbles[i];
      b.y -= 34 * dt;
      b.life -= dt * 0.55;
      if (b.life <= 0) _bubbles.removeAt(i);
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onHover: (_) => widget.onWake(),
      child: GestureDetector(
        key: const ValueKey('screensaver_wake_area'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onWake,
        onPanDown: (_) => widget.onWake(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            _area = size;
            _initFishIfNeeded(size);

            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _PirateScreensaverPainter(
                    fish: _fish,
                    bubbles: _bubbles,
                    palette: _palette,
                    time: _time,
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 24,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Text(
                        'Tryk eller bevæg musen for at logge ind',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PirateScreensaverPainter extends CustomPainter {
  const _PirateScreensaverPainter({
    required this.fish,
    required this.bubbles,
    required this.palette,
    required this.time,
  });

  final List<_FlyingPirateFish> fish;
  final List<_Bubble> bubbles;
  final List<Color> palette;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    // Pitch-dark deep ocean screensaver backdrop
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment.center,
          radius: 1.1,
          colors: [Color(0xFF0A1428), Color(0xFF030712)],
        ).createShader(Offset.zero & size),
    );

    // Subtle twinkling stars / plankton specks
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.18);
    for (var i = 0; i < 36; i++) {
      final sx = ((i * 97 + 31) % 100) / 100.0 * size.width;
      final sy = ((i * 53 + 17) % 100) / 100.0 * size.height;
      final twinkle = 0.5 + 0.5 * math.sin(time * 2.0 + i);
      starPaint.color = Colors.white.withValues(alpha: 0.08 + 0.16 * twinkle);
      canvas.drawCircle(Offset(sx, sy), i % 3 == 0 ? 1.8 : 1.1, starPaint);
    }

    // Bubbles
    for (final b in bubbles) {
      canvas.drawCircle(
        Offset(b.x, b.y),
        b.r,
        Paint()
          ..color = const Color(0xFF7DD3FC).withValues(alpha: b.life * 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }

    // Flying Pirate Fish!
    for (final f in fish) {
      final color = palette[f.colorIndex % palette.length];
      canvas.save();
      canvas.translate(f.x, f.y);
      if (f.vx < 0) {
        canvas.scale(-1, 1);
      }
      drawPirateFish(canvas, f.size, color, tailWag: math.sin(f.phase) * 0.14);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PirateScreensaverPainter oldDelegate) => true;
}

/// Reusable vector Pirate Fish illustration (used both in the flying
/// screensaver and as the PiratOS avatar on the login screen!).
void drawPirateFish(
  Canvas canvas,
  double size,
  Color bodyColor, {
  double tailWag = 0.0,
}) {
  final r = size * 0.42;
  final darker = Color.lerp(bodyColor, Colors.black, 0.25)!;
  final lighter = Color.lerp(bodyColor, Colors.white, 0.35)!;

  // Soft outer glow
  canvas.drawOval(
    Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 1.45),
    Paint()
      ..color = bodyColor.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
  );

  // Forked swishing tail fin (left side, fish faces right)
  canvas.save();
  canvas.translate(-r * 0.85, 0);
  canvas.rotate(tailWag);
  final tail = Path()
    ..moveTo(0, 0)
    ..lineTo(-r * 0.65, -r * 0.56)
    ..quadraticBezierTo(-r * 0.40, 0, -r * 0.65, r * 0.56)
    ..close();
  canvas.drawPath(tail, Paint()..color = darker);
  canvas.restore();

  // Bottom fin
  final bottomFin = Path()
    ..moveTo(-r * 0.15, r * 0.52)
    ..quadraticBezierTo(-r * 0.30, r * 0.92, r * 0.15, r * 0.62)
    ..close();
  canvas.drawPath(bottomFin, Paint()..color = darker);

  // Fish body (plump glowing gradient oval)
  final bodyRect = Rect.fromCenter(
    center: Offset.zero,
    width: r * 2.0,
    height: r * 1.24,
  );
  canvas.drawOval(
    bodyRect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [lighter, bodyColor, darker],
      ).createShader(bodyRect),
  );

  // Cute stripes on tail half
  final stripePaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.24)
    ..strokeWidth = r * 0.11
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  canvas.drawArc(
    Rect.fromCenter(center: Offset(-r * 0.12, 0), width: r * 0.55, height: r * 1.05),
    -0.8,
    1.6,
    false,
    stripePaint,
  );
  canvas.drawArc(
    Rect.fromCenter(center: Offset(-r * 0.42, 0), width: r * 0.48, height: r * 0.85),
    -0.8,
    1.6,
    false,
    stripePaint,
  );

  // Side pectoral fin
  final sideFin = Path()
    ..moveTo(r * 0.05, r * 0.10)
    ..quadraticBezierTo(-r * 0.35, r * 0.38, -r * 0.05, r * 0.44)
    ..close();
  canvas.drawPath(sideFin, Paint()..color = lighter.withValues(alpha: 0.8));

  // Cheeky pirate grin
  final grin = Path()
    ..moveTo(r * 0.48, r * 0.24)
    ..quadraticBezierTo(r * 0.72, r * 0.34, r * 0.90, r * 0.16);
  canvas.drawPath(
    grin,
    Paint()
      ..color = const Color(0xFF111827)
      ..strokeWidth = r * 0.08
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke,
  );

  // Golden pirate earring hoop
  canvas.drawCircle(
    Offset(r * 0.18, r * 0.28),
    r * 0.11,
    Paint()
      ..color = const Color(0xFFFFD166)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.06,
  );

  // Black pirate eyepatch + diagonal strap!
  final strapPaint = Paint()
    ..color = const Color(0xFF111827)
    ..strokeWidth = r * 0.08;
  canvas.drawLine(
    Offset(-r * 0.10, -r * 0.52),
    Offset(r * 0.86, -r * 0.08),
    strapPaint,
  );
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(r * 0.42, -r * 0.14),
      width: r * 0.42,
      height: r * 0.36,
    ),
    Paint()..color = const Color(0xFF111827),
  );
  // Subtle highlight on eyepatch
  canvas.drawCircle(
    Offset(r * 0.36, -r * 0.20),
    r * 0.055,
    Paint()..color = Colors.white.withValues(alpha: 0.3),
  );

  // Pirate Tricorne Hat perched on top!
  final hat = Path()
    ..moveTo(-r * 0.62, -r * 0.46)
    ..quadraticBezierTo(-r * 0.35, -r * 1.15, r * 0.10, -r * 1.05)
    ..quadraticBezierTo(r * 0.55, -r * 1.12, r * 0.68, -r * 0.44)
    ..quadraticBezierTo(r * 0.05, -r * 0.30, -r * 0.62, -r * 0.46)
    ..close();
  canvas.drawPath(hat, Paint()..color = const Color(0xFF1E293B));
  canvas.drawPath(
    hat,
    Paint()
      ..color = const Color(0xFFFFD166)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.075
      ..strokeJoin = StrokeJoin.round,
  );

  // Tiny white skull + crossbones on hat front
  final skullCenter = Offset(r * 0.06, -r * 0.72);
  final bonePaint = Paint()
    ..color = Colors.white
    ..strokeWidth = r * 0.055
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(
    skullCenter + Offset(-r * 0.16, -r * 0.10),
    skullCenter + Offset(r * 0.16, r * 0.12),
    bonePaint,
  );
  canvas.drawLine(
    skullCenter + Offset(r * 0.16, -r * 0.10),
    skullCenter + Offset(-r * 0.16, r * 0.12),
    bonePaint,
  );
  canvas.drawCircle(skullCenter, r * 0.12, Paint()..color = Colors.white);
  canvas.drawCircle(
    skullCenter + Offset(-r * 0.04, -r * 0.01),
    r * 0.028,
    Paint()..color = const Color(0xFF1E293B),
  );
  canvas.drawCircle(
    skullCenter + Offset(r * 0.04, -r * 0.01),
    r * 0.028,
    Paint()..color = const Color(0xFF1E293B),
  );
}
