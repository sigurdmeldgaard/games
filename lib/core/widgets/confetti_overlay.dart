import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({
    super.key,
    required this.burstKey,
  });

  final int burstKey;

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  List<_ConfettiPiece> _pieces = const [];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.burstKey > 0) {
      _trigger();
    }
  }

  @override
  void didUpdateWidget(covariant ConfettiOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.burstKey != oldWidget.burstKey && widget.burstKey > 0) {
      _trigger();
    }
  }

  void _trigger() {
    final rng = math.Random(widget.burstKey * 9973);
    const colors = [
      Color(0xFFFF6B6B),
      Color(0xFFFFD166),
      Color(0xFF06D6A0),
      Color(0xFF118AB2),
      Color(0xFF8338EC),
      Color(0xFFFF9F1C),
    ];
    _pieces = List.generate(48, (i) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * 1.9;
      final speed = 0.35 + rng.nextDouble() * 0.75;
      return _ConfettiPiece(
        startX: 0.2 + rng.nextDouble() * 0.6,
        startY: 0.35 + rng.nextDouble() * 0.15,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        spin: (rng.nextDouble() - 0.5) * 10,
        size: 6 + rng.nextDouble() * 7,
        color: colors[i % colors.length],
        isCircle: i % 3 == 0,
      );
    });
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_pieces.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.value >= 1.0) return const SizedBox.shrink();
          return CustomPaint(
            painter: _ConfettiPainter(_pieces, _controller.value),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _ConfettiPiece {
  const _ConfettiPiece({
    required this.startX,
    required this.startY,
    required this.vx,
    required this.vy,
    required this.spin,
    required this.size,
    required this.color,
    required this.isCircle,
  });

  final double startX;
  final double startY;
  final double vx;
  final double vy;
  final double spin;
  final double size;
  final Color color;
  final bool isCircle;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter(this.pieces, this.t);

  final List<_ConfettiPiece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1.0 - ((t - 0.65) / 0.35).clamp(0.0, 1.0));
    final paint = Paint();
    for (final p in pieces) {
      final x = (p.startX + p.vx * t * 0.75) * size.width;
      final y = (p.startY + p.vy * t * 0.75 + 0.55 * t * t) * size.height;
      paint.color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => oldDelegate.t != t;
}
