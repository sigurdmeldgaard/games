import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../celebration_prefs.dart';

/// Lazily loads and caches the GPU fragment shader programs used by
/// [CelebrationStage]. Safe to call multiple times.
class CelebrationShaders {
  CelebrationShaders._();

  static ui.FragmentProgram? _fxProgram;
  static ui.FragmentProgram? _warpProgram;
  static Future<void>? _loading;

  static ui.FragmentProgram? get fxProgram => _fxProgram;
  static ui.FragmentProgram? get warpProgram => _warpProgram;

  static Future<void> preload() {
    if (_fxProgram != null && _warpProgram != null) {
      return Future<void>.value();
    }
    return _loading ??= _loadAll();
  }

  static Future<void> _loadAll() async {
    try {
      final results = await Future.wait<ui.FragmentProgram>([
        ui.FragmentProgram.fromAsset('shaders/celebration_fx.frag'),
        ui.FragmentProgram.fromAsset('shaders/celebration_warp.frag'),
      ]);
      _fxProgram = results[0];
      _warpProgram = results[1];
    } catch (_) {
      // Gracefully fall back to Canvas painters if shaders are unavailable.
    } finally {
      if (_fxProgram == null || _warpProgram == null) {
        _loading = null;
      }
    }
  }
}

/// Wraps a whole screen (typically inside [GameScaffold] or [HomeScreen]) so
/// celebrations can shake, warp, spin, melt, or illuminate the entire image
/// using GPU fragment shaders.
class CelebrationStage extends StatefulWidget {
  const CelebrationStage({
    super.key,
    required this.child,
    this.burstKey = 0,
  });

  final Widget child;
  final int burstKey;

  static CelebrationStageState? of(BuildContext context) {
    return context.findAncestorStateOfType<CelebrationStageState>();
  }

  @override
  State<CelebrationStage> createState() => CelebrationStageState();
}

class CelebrationStageState extends State<CelebrationStage>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  late final AnimationController _controller;

  CelebrationStyle? _activeStyle;
  ui.Image? _snapshot;
  ui.FragmentShader? _activeShader;
  double _seed = 1.0;
  int _activationToken = 0;

  @override
  void initState() {
    super.initState();
    CelebrationShaders.preload();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..addStatusListener(_handleStatus);

    if (widget.burstKey > 0) {
      trigger();
    }
  }

  @override
  void didUpdateWidget(covariant CelebrationStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.burstKey != oldWidget.burstKey && widget.burstKey > 0) {
      trigger();
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _disposeEffectResources();
      if (mounted) {
        setState(() {
          _activeStyle = null;
        });
      }
    }
  }

  void _disposeEffectResources() {
    final oldShader = _activeShader;
    _activeShader = null;
    oldShader?.dispose();

    final oldSnapshot = _snapshot;
    _snapshot = null;
    oldSnapshot?.dispose();
  }

  /// Triggers a celebration across the whole stage. When [style] is omitted,
  /// [CelebrationPrefs.instance.nextStyle] picks the next effect.
  void trigger({CelebrationStyle? style}) {
    final chosen = style ?? CelebrationPrefs.instance.nextStyle();
    final token = ++_activationToken;
    _seed = (_seed * 1.37 + 2.71) % 97.0 + 1.0;

    CelebrationShaders.preload();

    if (!chosen.usesWarpCapture) {
      _disposeEffectResources();
      _activeShader = CelebrationShaders.fxProgram?.fragmentShader();
      _startAnimation(chosen);
      if (_activeShader == null) {
        CelebrationShaders.preload().then((_) {
          if (!mounted || token != _activationToken || _activeStyle == null) {
            return;
          }
          if (_activeShader == null && !_activeStyle!.usesWarpCapture) {
            _activeShader = CelebrationShaders.fxProgram?.fragmentShader();
            if (_activeShader != null) setState(() {});
          }
        });
      }
      return;
    }

    // Wait until the end of the current frame so the RepaintBoundary has been
    // painted cleanly with the latest winning state before taking a single
    // GPU texture snapshot.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _activationToken) return;
      final captured = _captureSnapshot();
      _disposeEffectResources();
      _snapshot = captured;
      if (captured != null) {
        _activeShader = CelebrationShaders.warpProgram?.fragmentShader();
      }
      _startAnimation(chosen);
      if (captured != null && _activeShader == null) {
        CelebrationShaders.preload().then((_) {
          if (!mounted || token != _activationToken || _activeStyle == null) {
            return;
          }
          if (_activeShader == null &&
              _activeStyle!.usesWarpCapture &&
              _snapshot != null) {
            _activeShader = CelebrationShaders.warpProgram?.fragmentShader();
            if (_activeShader != null) setState(() {});
          }
        });
      }
    });
  }

  void _startAnimation(CelebrationStyle style) {
    if (!mounted) return;
    _controller.duration = style.duration;
    setState(() {
      _activeStyle = style;
    });
    _controller.forward(from: 0);
  }

  ui.Image? _captureSnapshot() {
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null || !boundary.hasSize || boundary.size.isEmpty) {
        return null;
      }
      if (boundary.debugNeedsPaint) {
        return null;
      }
      final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
      final maxSide = math.max(boundary.size.width, boundary.size.height);
      final targetRatio =
          math.min(dpr.clamp(1.0, 1.5), 1440.0 / math.max(maxSide, 1.0));
      return boundary.toImageSync(pixelRatio: targetRatio.clamp(0.5, 1.5));
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _activationToken += 1;
    _controller.removeStatusListener(_handleStatus);
    _controller.dispose();
    _disposeEffectResources();
    super.dispose();
  }

  Matrix4 _computeStageTransform() {
    final style = _activeStyle;
    final t = _controller.value;
    if (style == null || t <= 0.0 || t >= 1.0) {
      return Matrix4.identity();
    }

    switch (style) {
      case CelebrationStyle.shockShake:
        // Damped high-energy camera shake with micro-zoom so edges stay filled.
        final decay = math.exp(-t * 3.8) * (1.0 - t);
        final burst2 =
            t > 0.14 ? math.exp(-(t - 0.14) * 5.2) * 0.65 : 0.0;
        final amp = (decay + burst2).clamp(0.0, 1.2);
        final dx = (math.sin(t * 78.0 + _seed) * 0.65 +
                math.cos(t * 123.0 + _seed * 2.1) * 0.35) *
            13.0 *
            amp;
        final dy = (math.cos(t * 89.0 + _seed * 1.7) * 0.65 +
                math.sin(t * 137.0 - _seed) * 0.35) *
            11.0 *
            amp;
        final rot = math.sin(t * 54.0 + _seed) * 0.018 * amp;
        final zoom = 1.0 + 0.048 * amp;
        return Matrix4.identity()
          ..translateByDouble(dx, dy, 0.0, 1.0)
          ..rotateZ(rot)
          ..scaleByDouble(zoom, zoom, 1.0, 1.0);

      case CelebrationStyle.fireworks:
        // Crisp camera bass-thump synchronized with each shell detonation.
        const burstTimes = [0.16, 0.27, 0.38, 0.49, 0.60];
        var jolt = 0.0;
        for (var i = 0; i < burstTimes.length; i++) {
          final dt = t - burstTimes[i];
          if (dt >= 0 && dt < 0.18) {
            jolt += math.exp(-dt * 26.0) * math.sin(dt * 95.0 + i * 1.9);
          }
        }
        final mag = jolt.abs().clamp(0.0, 1.0);
        if (mag < 0.002) return Matrix4.identity();
        final zoom = 1.0 + 0.018 * mag;
        return Matrix4.identity()
          ..translateByDouble(jolt * 5.5, jolt * 4.2, 0.0, 1.0)
          ..scaleByDouble(zoom, zoom, 1.0, 1.0);

      case CelebrationStyle.lensFlare:
        final swell = math.sin(t * math.pi);
        final zoom = 1.0 + 0.022 * swell;
        return Matrix4.identity()..scaleByDouble(zoom, zoom, 1.0, 1.0);

      case CelebrationStyle.vortexSpin:
        // If GPU warp snapshot is active, add a subtle elastic bounce at settle;
        // otherwise perform a live 360-degree spin fallback!
        if (_snapshot != null && CelebrationShaders.warpProgram != null) {
          if (t < 0.84) return Matrix4.identity();
          final u = ((t - 0.84) / 0.16).clamp(0.0, 1.0);
          final pop = math.sin(u * math.pi) * 0.028;
          return Matrix4.identity()
            ..scaleByDouble(1.0 + pop, 1.0 + pop, 1.0, 1.0);
        }
        final smoothT = t * t * (3.0 - 2.0 * t);
        final env = math.sin(t * math.pi);
        final scale = 1.0 - 0.14 * env;
        return Matrix4.identity()
          ..rotateZ(smoothT * math.pi * 2.0)
          ..scaleByDouble(scale, scale, 1.0, 1.0);

      case CelebrationStyle.liquidMelt:
        // Brief gooey jiggle right as the melt begins.
        if (t > 0.22) return Matrix4.identity();
        final u = t / 0.22;
        final wobble = math.sin(u * math.pi * 3.0) * (1.0 - u) * 0.016;
        return Matrix4.identity()
          ..scaleByDouble(1.0 + wobble, 1.0 - wobble, 1.0, 1.0);

      case CelebrationStyle.prismRipple:
        final env = math.sin(t * math.pi);
        final pulse = 1.0 + 0.02 * env;
        return Matrix4.identity()..scaleByDouble(pulse, pulse, 1.0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stageStack = Stack(
      fit: StackFit.passthrough,
      children: [
        RepaintBoundary(
          key: _boundaryKey,
          child: widget.child,
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final style = _activeStyle;
                final t = _controller.value;
                if (style == null || t <= 0.0 || t >= 1.0) {
                  return const SizedBox.shrink();
                }

                final shader = _activeShader;
                if (style.usesWarpCapture) {
                  final snapshot = _snapshot;
                  if (shader != null && snapshot != null) {
                    return CustomPaint(
                      painter: _WarpShaderPainter(
                        shader: shader,
                        snapshot: snapshot,
                        time: t,
                        seed: _seed,
                        mode: style.shaderMode,
                      ),
                    );
                  }
                } else {
                  if (shader != null) {
                    return CustomPaint(
                      painter: _FxShaderPainter(
                        shader: shader,
                        time: t,
                        seed: _seed,
                        mode: style.shaderMode,
                      ),
                    );
                  }
                }

                return CustomPaint(
                  painter: _FallbackCelebrationPainter(
                    style: style,
                    time: t,
                    seed: _seed,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );

    return ClipRect(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final matrix = _computeStageTransform();
          if (matrix.isIdentity()) return child!;
          return Transform(
            alignment: Alignment.center,
            transform: matrix,
            child: child,
          );
        },
        child: stageStack,
      ),
    );
  }
}

class _FxShaderPainter extends CustomPainter {
  const _FxShaderPainter({
    required this.shader,
    required this.time,
    required this.seed,
    required this.mode,
  });

  final ui.FragmentShader shader;
  final double time;
  final double seed;
  final double mode;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, seed)
      ..setFloat(4, mode);

    final paint = Paint()..shader = shader;
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _FxShaderPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.mode != mode ||
        oldDelegate.seed != seed ||
        oldDelegate.shader != shader;
  }
}

class _WarpShaderPainter extends CustomPainter {
  const _WarpShaderPainter({
    required this.shader,
    required this.snapshot,
    required this.time,
    required this.seed,
    required this.mode,
  });

  final ui.FragmentShader shader;
  final ui.Image snapshot;
  final double time;
  final double seed;
  final double mode;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, seed)
      ..setFloat(4, mode)
      ..setImageSampler(0, snapshot);

    final paint = Paint()..shader = shader;
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _WarpShaderPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.mode != mode ||
        oldDelegate.seed != seed ||
        oldDelegate.snapshot != snapshot ||
        oldDelegate.shader != shader;
  }
}

/// Lightweight canvas fallback used only before shaders finish loading or in
/// headless test environments where snapshot capture is skipped.
class _FallbackCelebrationPainter extends CustomPainter {
  const _FallbackCelebrationPainter({
    required this.style,
    required this.time,
    required this.seed,
  });

  final CelebrationStyle style;
  final double time;
  final double seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final maxR = math.sqrt(size.width * size.width + size.height * size.height) *
        0.55;
    final fade = math.sin(time * math.pi).clamp(0.0, 1.0);

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * (1.0 - time * 0.5)
      ..color = const Color(0xFFFFD166).withValues(alpha: fade * 0.85);
    canvas.drawCircle(center, maxR * time, ringPaint);

    final rng = math.Random(seed.toInt() * 997);
    final sparklePaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 18; i++) {
      final angle = (i / 18.0) * math.pi * 2.0 + rng.nextDouble() * 0.2;
      final dist = maxR * (0.18 + 0.65 * time) * (0.5 + rng.nextDouble() * 0.5);
      final pos = center + Offset(math.cos(angle) * dist, math.sin(angle) * dist);
      final hue = (i * 25.0 + time * 180.0) % 360.0;
      sparklePaint.color =
          HSVColor.fromAHSV(fade, hue, 0.85, 1.0).toColor();
      canvas.drawCircle(pos, 4.5 * fade + 1.5, sparklePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FallbackCelebrationPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.style != style ||
        oldDelegate.seed != seed;
  }
}
