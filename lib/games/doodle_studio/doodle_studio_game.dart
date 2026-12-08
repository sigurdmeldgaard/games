import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../../core/app_theme.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/game_scaffold.dart';

class DoodleStudioGame extends StatefulWidget {
  const DoodleStudioGame({super.key});

  @override
  State<DoodleStudioGame> createState() => _DoodleStudioGameState();
}

enum _BrushMode { normal, rainbow, neon, eraser, stamp }

enum _ColoringTemplate {
  blank('Blank'),
  rocket('Raket'),
  castle('Slot'),
  butterfly('Sommerfugl'),
  rainbow('Regnbue');

  const _ColoringTemplate(this.label);
  final String label;
}

class _StrokeItem {
  _StrokeItem({
    required this.points,
    required this.color,
    required this.width,
    required this.mode,
    this.hueStart = 0,
  });

  final List<Offset> points;
  final Color color;
  final double width;
  final _BrushMode mode;
  final double hueStart;
}

class _StampItem {
  const _StampItem({
    required this.position,
    required this.emoji,
    required this.size,
  });

  final Offset position;
  final String emoji;
  final double size;
}

class _DoodleStudioGameState extends State<DoodleStudioGame> {
  static const _palette = [
    Color(0xFFEF476F),
    Color(0xFFFF9F1C),
    Color(0xFFFFD166),
    Color(0xFF06D6A0),
    Color(0xFF118AB2),
    Color(0xFF3A86FF),
    Color(0xFF8338EC),
    Color(0xFFFF66C4),
    Color(0xFF2B2D42),
    Color(0xFFFFFFFF),
  ];

  static const _stamps = ['⭐', '❤️', '🚀', '🦖', '🦋', '🌈', '🐱', '👑'];

  final GlobalKey _canvasKey = GlobalKey();
  final List<Object> _items = []; // _StrokeItem or _StampItem
  _StrokeItem? _activeStroke;

  Color _selectedColor = _palette.first;
  _BrushMode _mode = _BrushMode.normal;
  double _brushWidth = 12.0;
  String _selectedStamp = _stamps.first;
  bool _darkPaper = false;
  _ColoringTemplate _template = _ColoringTemplate.blank;
  double _hueCounter = 0;

  void _onPanStart(DragStartDetails details) {
    final pos = details.localPosition;
    if (_mode == _BrushMode.stamp) {
      SoundEngine.instance.playPop();
      setState(() {
        _items.add(
          _StampItem(
            position: pos,
            emoji: _selectedStamp,
            size: _brushWidth * 2.6 + 18,
          ),
        );
      });
      return;
    }

    final stroke = _StrokeItem(
      points: [pos],
      color: _mode == _BrushMode.eraser
          ? (_darkPaper ? const Color(0xFF161B2E) : Colors.white)
          : _selectedColor,
      width: _mode == _BrushMode.eraser ? _brushWidth * 1.8 : _brushWidth,
      mode: _mode,
      hueStart: _hueCounter,
    );
    _hueCounter = (_hueCounter + 40) % 360;
    setState(() {
      _activeStroke = stroke;
      _items.add(stroke);
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_mode == _BrushMode.stamp || _activeStroke == null) return;
    setState(() {
      _activeStroke!.points.add(details.localPosition);
    });
  }

  void _onPanEnd(DragEndDetails details) {
    _activeStroke = null;
  }

  void _onTapDown(TapDownDetails details) {
    if (_mode == _BrushMode.stamp) {
      SoundEngine.instance.playPop();
      setState(() {
        _items.add(
          _StampItem(
            position: details.localPosition,
            emoji: _selectedStamp,
            size: _brushWidth * 2.6 + 18,
          ),
        );
      });
    }
  }

  void _undo() {
    if (_items.isEmpty) return;
    SoundEngine.instance.playClick();
    setState(() => _items.removeLast());
  }

  void _clearCanvas() {
    SoundEngine.instance.playClick();
    setState(() => _items.clear());
  }

  Future<void> _saveImage() async {
    try {
      final boundary =
          _canvasKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      PlayBoxStorage.instance.downloadPng(
        data.buffer.asUint8List(),
        'spillekassen-tegning.png',
      );
      SoundEngine.instance.playBonus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Din tegning er gemt! 🎨'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {
      // Ignore export error on headless test environments.
    }
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Tegnestue',
      accentColor: const Color(0xFFFF6B6B),
      trailing: [
        IconButton(
          tooltip: 'Fortryd',
          onPressed: _items.isEmpty ? null : _undo,
          icon: const Icon(Icons.undo_rounded),
        ),
        IconButton(
          tooltip: 'Ryd lærred',
          onPressed: _items.isEmpty ? null : _clearCanvas,
          icon: const Icon(Icons.delete_outline_rounded),
        ),
        IconButton(
          tooltip: 'Gem billede',
          onPressed: _saveImage,
          icon: const Icon(Icons.download_rounded),
        ),
      ],
      body: Column(
        children: [
          // Mode & Coloring page toolbar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                _ToolChip(
                  icon: Icons.brush_rounded,
                  label: 'Pensel',
                  selected: _mode == _BrushMode.normal,
                  onTap: () => setState(() => _mode = _BrushMode.normal),
                ),
                const SizedBox(width: 6),
                _ToolChip(
                  icon: Icons.auto_awesome_rounded,
                  label: 'Regnbue',
                  selected: _mode == _BrushMode.rainbow,
                  color: const Color(0xFF8338EC),
                  onTap: () => setState(() => _mode = _BrushMode.rainbow),
                ),
                const SizedBox(width: 6),
                _ToolChip(
                  icon: Icons.bolt_rounded,
                  label: 'Neon',
                  selected: _mode == _BrushMode.neon,
                  color: const Color(0xFF06D6A0),
                  onTap: () => setState(() {
                    _mode = _BrushMode.neon;
                    _darkPaper = true;
                  }),
                ),
                const SizedBox(width: 6),
                _ToolChip(
                  icon: Icons.emoji_emotions_rounded,
                  label: 'Stempler',
                  selected: _mode == _BrushMode.stamp,
                  color: const Color(0xFFFF9F1C),
                  onTap: () => setState(() => _mode = _BrushMode.stamp),
                ),
                const SizedBox(width: 6),
                _ToolChip(
                  icon: Icons.cleaning_services_rounded,
                  label: 'Viskelæder',
                  selected: _mode == _BrushMode.eraser,
                  color: Colors.blueGrey,
                  onTap: () => setState(() => _mode = _BrushMode.eraser),
                ),
                const SizedBox(width: 10),
                _ToolChip(
                  icon: _darkPaper
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  label: _darkPaper ? 'Nat' : 'Papir',
                  selected: _darkPaper,
                  color: const Color(0xFF2B2D42),
                  onTap: () {
                    SoundEngine.instance.playClick();
                    setState(() => _darkPaper = !_darkPaper);
                  },
                ),
                const SizedBox(width: 10),
                // Coloring book stencil picker
                DropdownButtonHideUnderline(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: DropdownButton<_ColoringTemplate>(
                      value: _template,
                      isDense: true,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppTheme.ink,
                      ),
                      items: _ColoringTemplate.values
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text('Malebog: ${t.label}'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          SoundEngine.instance.playClick();
                          setState(() => _template = v);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Drawing canvas
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.09),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: RepaintBoundary(
                    key: _canvasKey,
                    child: GestureDetector(
                      onTapDown: _onTapDown,
                      onPanStart: _onPanStart,
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      child: CustomPaint(
                        painter: _DoodlePainter(
                          items: _items,
                          darkPaper: _darkPaper,
                          template: _template,
                        ),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Bottom color / stamp & brush size tray
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: _mode == _BrushMode.stamp
                        ? Row(
                            children: _stamps.map((emoji) {
                              final active = emoji == _selectedStamp;
                              return GestureDetector(
                                onTap: () {
                                  SoundEngine.instance.playClick();
                                  setState(() => _selectedStamp = emoji);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  margin: const EdgeInsets.only(right: 8),
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? const Color(0xFFFFF3CD)
                                        : const Color(0xFFF3F4F6),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: active
                                          ? const Color(0xFFFF9F1C)
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      emoji,
                                      style: const TextStyle(fontSize: 24),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          )
                        : Row(
                            children: _palette.map((c) {
                              final active = c == _selectedColor &&
                                  _mode != _BrushMode.rainbow &&
                                  _mode != _BrushMode.eraser;
                              return GestureDetector(
                                onTap: () {
                                  SoundEngine.instance.playClick();
                                  setState(() {
                                    _selectedColor = c;
                                    if (_mode == _BrushMode.eraser ||
                                        _mode == _BrushMode.rainbow) {
                                      _mode = _BrushMode.normal;
                                    }
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  margin: const EdgeInsets.only(right: 8),
                                  width: active ? 40 : 34,
                                  height: active ? 40 : 34,
                                  decoration: BoxDecoration(
                                    color: c,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: active
                                          ? AppTheme.ink
                                          : Colors.black12,
                                      width: active ? 3.5 : 1.5,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                ),
                const SizedBox(width: 8),
                // 3 brush sizes
                for (final sz in [6.0, 13.0, 24.0])
                  GestureDetector(
                    onTap: () {
                      SoundEngine.instance.playClick();
                      setState(() => _brushWidth = sz);
                    },
                    child: Container(
                      margin: const EdgeInsets.only(left: 5),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _brushWidth == sz
                            ? AppTheme.ink
                            : const Color(0xFFF3F4F6),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: (sz * 0.72).clamp(6, 18),
                          height: (sz * 0.72).clamp(6, 18),
                          decoration: BoxDecoration(
                            color: _brushWidth == sz
                                ? Colors.white
                                : AppTheme.ink,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolChip extends StatelessWidget {
  const _ToolChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color = AppTheme.coral,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        SoundEngine.instance.playClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : Colors.black12,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? Colors.white : AppTheme.ink,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: selected ? Colors.white : AppTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoodlePainter extends CustomPainter {
  const _DoodlePainter({
    required this.items,
    required this.darkPaper,
    required this.template,
  });

  final List<Object> items;
  final bool darkPaper;
  final _ColoringTemplate template;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = darkPaper ? const Color(0xFF161B2E) : Colors.white,
    );

    for (final item in items) {
      if (item is _StrokeItem) {
        _paintStroke(canvas, item);
      } else if (item is _StampItem) {
        final tp = TextPainter(
          text: TextSpan(
            text: item.emoji,
            style: TextStyle(fontSize: item.size),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          item.position - Offset(tp.width / 2, tp.height / 2),
        );
      }
    }

    if (template != _ColoringTemplate.blank) {
      _paintTemplate(canvas, size, template, darkPaper);
    }
  }

  void _paintStroke(Canvas canvas, _StrokeItem s) {
    if (s.points.isEmpty) return;
    if (s.points.length == 1) {
      canvas.drawCircle(
        s.points.first,
        s.width * 0.5,
        Paint()..color = s.color,
      );
      return;
    }

    if (s.mode == _BrushMode.rainbow) {
      for (var i = 0; i < s.points.length - 1; i++) {
        final hue = (s.hueStart + i * 5.0) % 360.0;
        final c = HSLColor.fromAHSL(1.0, hue, 0.92, 0.54).toColor();
        canvas.drawLine(
          s.points[i],
          s.points[i + 1],
          Paint()
            ..color = c
            ..strokeWidth = s.width
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke,
        );
      }
      return;
    }

    final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
    for (var i = 1; i < s.points.length; i++) {
      path.lineTo(s.points[i].dx, s.points[i].dy);
    }

    if (s.mode == _BrushMode.neon) {
      canvas.drawPath(
        path,
        Paint()
          ..color = s.color.withValues(alpha: 0.45)
          ..strokeWidth = s.width * 2.1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white
          ..strokeWidth = s.width * 0.55
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
      return;
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  void _paintTemplate(
    Canvas canvas,
    Size size,
    _ColoringTemplate t,
    bool dark,
  ) {
    final line = Paint()
      ..color = dark
          ? Colors.white.withValues(alpha: 0.55)
          : const Color(0xFF1F2937).withValues(alpha: 0.78)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final unit = math.min(size.width, size.height) * 0.36;

    switch (t) {
      case _ColoringTemplate.blank:
        return;
      case _ColoringTemplate.rocket:
        // Body
        final body = Path()
          ..moveTo(cx, cy - unit)
          ..quadraticBezierTo(cx + unit * 0.48, cy - unit * 0.25, cx + unit * 0.36, cy + unit * 0.65)
          ..lineTo(cx - unit * 0.36, cy + unit * 0.65)
          ..quadraticBezierTo(cx - unit * 0.48, cy - unit * 0.25, cx, cy - unit);
        canvas.drawPath(body, line);
        // Window
        canvas.drawCircle(Offset(cx, cy - unit * 0.12), unit * 0.22, line);
        canvas.drawCircle(Offset(cx, cy - unit * 0.12), unit * 0.14, line);
        // Fins
        final leftFin = Path()
          ..moveTo(cx - unit * 0.36, cy + unit * 0.2)
          ..lineTo(cx - unit * 0.74, cy + unit * 0.75)
          ..lineTo(cx - unit * 0.36, cy + unit * 0.65);
        final rightFin = Path()
          ..moveTo(cx + unit * 0.36, cy + unit * 0.2)
          ..lineTo(cx + unit * 0.74, cy + unit * 0.75)
          ..lineTo(cx + unit * 0.36, cy + unit * 0.65);
        canvas.drawPath(leftFin, line);
        canvas.drawPath(rightFin, line);
        // Flame
        final flame = Path()
          ..moveTo(cx - unit * 0.22, cy + unit * 0.65)
          ..quadraticBezierTo(cx, cy + unit * 1.15, cx + unit * 0.22, cy + unit * 0.65);
        canvas.drawPath(flame, line);
      case _ColoringTemplate.castle:
        // Main wall
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(cx, cy + unit * 0.25),
            width: unit * 1.1,
            height: unit * 0.9,
          ),
          line,
        );
        // Left & right towers
        for (final sign in [-1.0, 1.0]) {
          final tx = cx + sign * unit * 0.68;
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(tx, cy + unit * 0.15),
              width: unit * 0.34,
              height: unit * 1.1,
            ),
            line,
          );
          final roof = Path()
            ..moveTo(tx - unit * 0.22, cy - unit * 0.4)
            ..lineTo(tx, cy - unit * 0.82)
            ..lineTo(tx + unit * 0.22, cy - unit * 0.4)
            ..close();
          canvas.drawPath(roof, line);
        }
        // Arch door
        final door = Path()
          ..moveTo(cx - unit * 0.2, cy + unit * 0.7)
          ..lineTo(cx - unit * 0.2, cy + unit * 0.3)
          ..arcToPoint(
            Offset(cx + unit * 0.2, cy + unit * 0.3),
            radius: Radius.circular(unit * 0.2),
          )
          ..lineTo(cx + unit * 0.2, cy + unit * 0.7);
        canvas.drawPath(door, line);
      case _ColoringTemplate.butterfly:
        // Body
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx, cy),
            width: unit * 0.2,
            height: unit * 1.1,
          ),
          line,
        );
        // Antennae
        canvas.drawLine(
          Offset(cx - unit * 0.05, cy - unit * 0.55),
          Offset(cx - unit * 0.24, cy - unit * 0.85),
          line,
        );
        canvas.drawLine(
          Offset(cx + unit * 0.05, cy - unit * 0.55),
          Offset(cx + unit * 0.24, cy - unit * 0.85),
          line,
        );
        // Wings
        for (final sign in [-1.0, 1.0]) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(cx + sign * unit * 0.52, cy - unit * 0.24),
              width: unit * 0.84,
              height: unit * 0.66,
            ),
            line,
          );
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(cx + sign * unit * 0.44, cy + unit * 0.36),
              width: unit * 0.66,
              height: unit * 0.56,
            ),
            line,
          );
          canvas.drawCircle(
            Offset(cx + sign * unit * 0.55, cy - unit * 0.24),
            unit * 0.14,
            line,
          );
        }
      case _ColoringTemplate.rainbow:
        // Rainbow arcs
        for (var i = 0; i < 4; i++) {
          final r = unit * (1.05 - i * 0.18);
          canvas.drawArc(
            Rect.fromCircle(center: Offset(cx, cy + unit * 0.45), radius: r),
            math.pi,
            math.pi,
            false,
            line,
          );
        }
        // Fluffy clouds at ends
        for (final sign in [-1.0, 1.0]) {
          final cc = Offset(cx + sign * unit * 0.78, cy + unit * 0.48);
          canvas.drawCircle(cc, unit * 0.22, line);
          canvas.drawCircle(cc + Offset(-unit * 0.18, unit * 0.05), unit * 0.17, line);
          canvas.drawCircle(cc + Offset(unit * 0.18, unit * 0.05), unit * 0.17, line);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _DoodlePainter oldDelegate) => true;
}
