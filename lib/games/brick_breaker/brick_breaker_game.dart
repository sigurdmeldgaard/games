import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';
import '../../core/game_models.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/confetti_overlay.dart';
import '../../core/widgets/difficulty_bar.dart';
import '../../core/widgets/game_scaffold.dart';

class BrickBreakerGame extends StatefulWidget {
  const BrickBreakerGame({super.key});

  @override
  State<BrickBreakerGame> createState() => _BrickBreakerGameState();
}

enum _PowerUpType { wide, multiBall, extraLife }

class _Ball {
  _Ball({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
  });

  double x;
  double y;
  double vx;
  double vy;
  final List<Offset> trail = [];
}

class _Brick {
  _Brick({
    required this.row,
    required this.col,
    required this.rect,
    required this.hp,
    required this.maxHp,
    required this.color,
  });

  final int row;
  final int col;
  final Rect rect;
  int hp;
  final int maxHp;
  final Color color;
}

class _PowerUp {
  _PowerUp({
    required this.x,
    required this.y,
    required this.type,
  });

  double x;
  double y;
  final _PowerUpType type;
}

class _Particle {
  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.life,
  });

  double x;
  double y;
  double vx;
  double vy;
  final Color color;
  double life;
}

class _BrickBreakerGameState extends State<BrickBreakerGame>
    with SingleTickerProviderStateMixin {
  static const _gameId = 'brick_breaker';
  static const _paddleY = 0.91;
  static const _paddleHeight = 0.028;
  static const _ballRadius = 0.017;

  late final Ticker _ticker;
  final FocusNode _focusNode = FocusNode();
  final math.Random _rng = math.Random();

  Duration? _lastTick;
  Difficulty _difficulty = Difficulty.easy;
  int _level = 1;
  int _score = 0;
  int _bestScore = 0;
  int _lives = 4;
  int _confettiKey = 0;

  bool _launched = false;
  bool _gameOver = false;
  bool _paused = false;

  double _paddleX = 0.5;
  double _wideTimer = 0.0;
  bool _leftPressed = false;
  bool _rightPressed = false;

  final List<_Ball> _balls = [];
  final List<_Brick> _bricks = [];
  final List<_PowerUp> _powerUps = [];
  final List<_Particle> _particles = [];

  double get _basePaddleWidth => switch (_difficulty) {
        Difficulty.easy => 0.27,
        Difficulty.normal => 0.20,
        Difficulty.hard => 0.15,
      };

  double get _paddleWidth =>
      (_basePaddleWidth * (_wideTimer > 0 ? 1.4 : 1.0)).clamp(0.14, 0.42);

  double get _baseSpeed {
    final base = switch (_difficulty) {
      Difficulty.easy => 0.54,
      Difficulty.normal => 0.68,
      Difficulty.hard => 0.82,
    };
    return base + ((_level - 1) * 0.035).clamp(0.0, 0.22);
  }

  @override
  void initState() {
    super.initState();
    _bestScore = PlayBoxStorage.instance.getBestScore(_gameId);
    _ticker = createTicker(_onTick)..start();
    _startNewGame();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startNewGame() {
    _level = 1;
    _score = 0;
    _lives = _difficulty == Difficulty.easy ? 4 : 3;
    _gameOver = false;
    _paused = false;
    _wideTimer = 0;
    _loadLevel(_level);
  }

  void _loadLevel(int level) {
    _bricks.clear();
    _powerUps.clear();
    _particles.clear();
    _wideTimer = 0;
    _paddleX = 0.5;
    _resetBallOnPaddle();

    const cols = 8;
    const rows = 6;
    const marginX = 0.04;
    const topY = 0.08;
    const gap = 0.012;
    final brickW = (1.0 - marginX * 2 - gap * (cols - 1)) / cols;
    const brickH = 0.046;

    const palette = [
      Color(0xFFFF595E),
      Color(0xFFFF924C),
      Color(0xFFFFCA3A),
      Color(0xFF8AC926),
      Color(0xFF1982C4),
      Color(0xFF9B5DE5),
    ];

    final pattern = (level - 1) % 5;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final include = switch (pattern) {
          0 => true, // Classic rainbow wall
          1 => (r + c) % 2 == 0 || r == 0 || r == rows - 1, // Checkerboard
          2 => (c - 3.5).abs() + (r - 2.5).abs() <= 4.2, // Diamond
          3 => c < 3 || c > 4 || r == 1 || r == 4, // Twin towers
          _ => !((r == 0 && (c == 0 || c == 7)) ||
              (r == 3 && (c == 3 || c == 4))), // Invader
        };
        if (!include) continue;

        final toughChance = switch (_difficulty) {
          Difficulty.easy => r == 0 && level > 1 ? 1 : 0,
          Difficulty.normal => r <= 1 ? 1 : 0,
          Difficulty.hard => r <= 2 ? 1 : 0,
        };
        final hp = 1 + toughChance;
        final x = marginX + c * (brickW + gap);
        final y = topY + r * (brickH + gap);

        _bricks.add(
          _Brick(
            row: r,
            col: c,
            rect: Rect.fromLTWH(x, y, brickW, brickH),
            hp: hp,
            maxHp: hp,
            color: palette[r % palette.length],
          ),
        );
      }
    }
    setState(() {});
  }

  void _resetBallOnPaddle() {
    _launched = false;
    _balls
      ..clear()
      ..add(_Ball(
        x: _paddleX,
        y: _paddleY - _paddleHeight * 0.5 - _ballRadius - 0.004,
        vx: 0,
        vy: 0,
      ));
  }

  void _launchBall() {
    if (_gameOver) {
      _startNewGame();
      return;
    }
    if (_paused) {
      setState(() => _paused = false);
      return;
    }
    if (_launched || _balls.isEmpty) return;
    final angle = -math.pi / 2 + (_rng.nextDouble() - 0.5) * 0.65;
    final speed = _baseSpeed;
    _balls.first
      ..vx = math.cos(angle) * speed
      ..vy = math.sin(angle) * speed;
    _launched = true;
    SoundEngine.instance.playBounce(pitch: 1.2);
    setState(() {});
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null) return;

    final dt = ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.033);
    if (_gameOver || _paused) return;

    // Keyboard paddle movement
    const keySpeed = 0.95;
    if (_leftPressed) {
      _paddleX -= keySpeed * dt;
    }
    if (_rightPressed) {
      _paddleX += keySpeed * dt;
    }
    final halfW = _paddleWidth * 0.5;
    _paddleX = _paddleX.clamp(halfW + 0.01, 1.0 - halfW - 0.01);

    if (_wideTimer > 0) {
      _wideTimer = math.max(0, _wideTimer - dt);
    }

    // Update particles
    for (var i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 0.9 * dt;
      p.life -= dt * 2.1;
      if (p.life <= 0) _particles.removeAt(i);
    }

    if (!_launched) {
      if (_balls.isNotEmpty) {
        _balls.first.x = _paddleX;
        _balls.first.y = _paddleY - _paddleHeight * 0.5 - _ballRadius - 0.004;
      }
      setState(() {});
      return;
    }

    // Update power-ups
    final paddleRect = Rect.fromCenter(
      center: Offset(_paddleX, _paddleY),
      width: _paddleWidth,
      height: _paddleHeight,
    );
    for (var i = _powerUps.length - 1; i >= 0; i--) {
      final pu = _powerUps[i];
      pu.y += 0.28 * dt;
      if (pu.y > 1.05) {
        _powerUps.removeAt(i);
        continue;
      }
      if (paddleRect.inflate(0.025).contains(Offset(pu.x, pu.y))) {
        _applyPowerUp(pu.type);
        _powerUps.removeAt(i);
      }
    }

    // Update balls
    for (var bIdx = _balls.length - 1; bIdx >= 0; bIdx--) {
      final ball = _balls[bIdx];
      ball.trail.add(Offset(ball.x, ball.y));
      if (ball.trail.length > 7) ball.trail.removeAt(0);

      ball.x += ball.vx * dt;
      ball.y += ball.vy * dt;

      // Wall bounce
      if (ball.x - _ballRadius < 0) {
        ball.x = _ballRadius;
        ball.vx = ball.vx.abs();
        SoundEngine.instance.playBounce(pitch: 0.9);
      } else if (ball.x + _ballRadius > 1.0) {
        ball.x = 1.0 - _ballRadius;
        ball.vx = -ball.vx.abs();
        SoundEngine.instance.playBounce(pitch: 0.9);
      }
      if (ball.y - _ballRadius < 0) {
        ball.y = _ballRadius;
        ball.vy = ball.vy.abs();
        SoundEngine.instance.playBounce(pitch: 0.95);
      }

      // Paddle bounce
      if (ball.vy > 0 &&
          ball.y + _ballRadius >= paddleRect.top &&
          ball.y - _ballRadius <= paddleRect.bottom &&
          ball.x + _ballRadius >= paddleRect.left &&
          ball.x - _ballRadius <= paddleRect.right) {
        final rel = ((ball.x - _paddleX) / (paddleRect.width * 0.5)).clamp(-1.0, 1.0);
        final bounceAngle = -math.pi / 2 + rel * 1.12;
        final speed = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy);
        ball.vx = math.cos(bounceAngle) * speed;
        ball.vy = math.sin(bounceAngle) * speed;
        ball.y = paddleRect.top - _ballRadius - 0.001;
        SoundEngine.instance.playBounce(pitch: 1.15);
      }

      // Brick collisions
      for (var i = _bricks.length - 1; i >= 0; i--) {
        final brick = _bricks[i];
        final closestX = ball.x.clamp(brick.rect.left, brick.rect.right);
        final closestY = ball.y.clamp(brick.rect.top, brick.rect.bottom);
        final dx = ball.x - closestX;
        final dy = ball.y - closestY;
        if (dx * dx + dy * dy <= _ballRadius * _ballRadius) {
          if (dx.abs() > dy.abs()) {
            ball.vx = dx >= 0 ? ball.vx.abs() : -ball.vx.abs();
          } else {
            ball.vy = dy >= 0 ? ball.vy.abs() : -ball.vy.abs();
          }
          brick.hp -= 1;
          SoundEngine.instance.playBrickHit(brick.row);
          if (brick.hp <= 0) {
            _score += 10 * _level;
            _spawnBrickBurst(brick);
            _maybeDropPowerUp(brick.rect.center);
            _bricks.removeAt(i);
            if (_score > _bestScore) {
              _bestScore = _score;
              PlayBoxStorage.instance.recordHighScore(_gameId, _score);
            }
          } else {
            _score += 5;
          }
          break;
        }
      }

      // Lost ball
      if (ball.y - _ballRadius > 1.03) {
        _balls.removeAt(bIdx);
      }
    }

    if (_balls.isEmpty) {
      _lives -= 1;
      if (_lives <= 0) {
        _gameOver = true;
        SoundEngine.instance.playGameOver();
      } else {
        SoundEngine.instance.playWrong();
        _resetBallOnPaddle();
      }
    } else if (_bricks.isEmpty) {
      _level += 1;
      _confettiKey += 1;
      PlayBoxStorage.instance.addStars(_gameId, 1);
      SoundEngine.instance.playWin();
      _loadLevel(_level);
    }

    setState(() {});
  }

  void _spawnBrickBurst(_Brick brick) {
    final c = brick.rect.center;
    for (var i = 0; i < 8; i++) {
      final a = _rng.nextDouble() * math.pi * 2;
      final s = 0.12 + _rng.nextDouble() * 0.25;
      _particles.add(
        _Particle(
          x: c.dx,
          y: c.dy,
          vx: math.cos(a) * s,
          vy: math.sin(a) * s - 0.1,
          color: brick.color,
          life: 1.0,
        ),
      );
    }
  }

  void _maybeDropPowerUp(Offset center) {
    final chance = _difficulty == Difficulty.easy ? 0.24 : 0.16;
    if (_rng.nextDouble() > chance) return;
    final roll = _rng.nextDouble();
    final type = roll < 0.45
        ? _PowerUpType.wide
        : (roll < 0.85 ? _PowerUpType.multiBall : _PowerUpType.extraLife);
    _powerUps.add(_PowerUp(x: center.dx, y: center.dy, type: type));
  }

  void _applyPowerUp(_PowerUpType type) {
    SoundEngine.instance.playBonus();
    switch (type) {
      case _PowerUpType.wide:
        _wideTimer = 11.0;
      case _PowerUpType.extraLife:
        _lives = math.min(5, _lives + 1);
      case _PowerUpType.multiBall:
        if (_balls.isNotEmpty && _balls.length < 6) {
          final src = _balls.first;
          final speed = math.sqrt(src.vx * src.vx + src.vy * src.vy);
          final baseAngle = math.atan2(src.vy, src.vx);
          for (final offset in [-0.32, 0.32]) {
            _balls.add(
              _Ball(
                x: src.x,
                y: src.y,
                vx: math.cos(baseAngle + offset) * speed,
                vy: math.sin(baseAngle + offset) * speed,
              ),
            );
          }
        }
    }
  }

  void _handleKey(KeyEvent event) {
    final isDown = event is KeyDownEvent || event is KeyRepeatEvent;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      _leftPressed = isDown;
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      _rightPressed = isDown;
    } else if (event is KeyDownEvent &&
        (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.enter)) {
      _launchBall();
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: GameScaffold(
        title: 'Klods-knuser',
        accentColor: const Color(0xFFEF476F),
        darkBackground: true,
        onRestart: _startNewGame,
        trailing: [
          StatPill(
            icon: Icons.star_rounded,
            label: '$_score',
            color: AppTheme.sunny,
            dark: true,
          ),
          const SizedBox(width: 6),
          StatPill(
            icon: Icons.favorite_rounded,
            label: '$_lives',
            color: const Color(0xFFFF595E),
            dark: true,
          ),
        ],
        body: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DifficultyBar(
                        selected: _difficulty,
                        accentColor: const Color(0xFFEF476F),
                        dark: true,
                        onChanged: (d) {
                          _difficulty = d;
                          _startNewGame();
                        },
                      ),
                      Text(
                        'Bane $_level  •  Rekord $_bestScore',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: AspectRatio(
                        aspectRatio: 0.78,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final boardW = constraints.maxWidth;
                            void moveTo(double localX) {
                              final halfW = _paddleWidth * 0.5;
                              _paddleX = (localX / boardW)
                                  .clamp(halfW + 0.01, 1.0 - halfW - 0.01);
                            }

                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _launchBall,
                              onPanStart: (d) {
                                moveTo(d.localPosition.dx);
                                if (!_launched && !_gameOver) _launchBall();
                              },
                              onPanUpdate: (d) => moveTo(d.localPosition.dx),
                              child: MouseRegion(
                                onHover: (e) {
                                  if (_launched && !_gameOver && !_paused) {
                                    moveTo(e.localPosition.dx);
                                  }
                                },
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(24),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      CustomPaint(
                                        painter: _BrickBreakerPainter(
                                          bricks: _bricks,
                                          balls: _balls,
                                          powerUps: _powerUps,
                                          particles: _particles,
                                          paddleX: _paddleX,
                                          paddleY: _paddleY,
                                          paddleWidth: _paddleWidth,
                                          paddleHeight: _paddleHeight,
                                          ballRadius: _ballRadius,
                                          wideActive: _wideTimer > 0,
                                        ),
                                      ),
                                      if (!_launched && !_gameOver)
                                        Align(
                                          alignment: const Alignment(0, 0.45),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 18,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black
                                                  .withValues(alpha: 0.52),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.25),
                                              ),
                                            ),
                                            child: const Text(
                                              'Tryk eller brug mellemrum for at skyde!',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (_gameOver)
                                        Container(
                                          color: Colors.black
                                              .withValues(alpha: 0.65),
                                          child: Center(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Text(
                                                  'Godt forsøgt!',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 32,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  'Point: $_score  •  Rekord: $_bestScore',
                                                  style: const TextStyle(
                                                    color: Color(0xFFFFD166),
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                                const SizedBox(height: 20),
                                                ElevatedButton.icon(
                                                  onPressed: _startNewGame,
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor:
                                                        const Color(0xFFEF476F),
                                                    foregroundColor: Colors.white,
                                                  ),
                                                  icon: const Icon(
                                                      Icons.replay_rounded),
                                                  label: const Text('Spil igen'),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            ConfettiOverlay(burstKey: _confettiKey),
          ],
        ),
      ),
    );
  }
}

class _BrickBreakerPainter extends CustomPainter {
  const _BrickBreakerPainter({
    required this.bricks,
    required this.balls,
    required this.powerUps,
    required this.particles,
    required this.paddleX,
    required this.paddleY,
    required this.paddleWidth,
    required this.paddleHeight,
    required this.ballRadius,
    required this.wideActive,
  });

  final List<_Brick> bricks;
  final List<_Ball> balls;
  final List<_PowerUp> powerUps;
  final List<_Particle> particles;
  final double paddleX;
  final double paddleY;
  final double paddleWidth;
  final double paddleHeight;
  final double ballRadius;
  final bool wideActive;

  @override
  void paint(Canvas canvas, Size size) {
    // Space arcade gradient background
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1A1F3D), Color(0xFF0E1226)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // Subtle background stars
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.16);
    for (var i = 0; i < 24; i++) {
      final sx = ((i * 73 + 19) % 100) / 100.0 * size.width;
      final sy = ((i * 41 + 11) % 100) / 100.0 * size.height;
      canvas.drawCircle(Offset(sx, sy), (i % 3 == 0 ? 1.8 : 1.1), starPaint);
    }

    // Bricks
    for (final b in bricks) {
      final rect = Rect.fromLTWH(
        b.rect.left * size.width,
        b.rect.top * size.height,
        b.rect.width * size.width,
        b.rect.height * size.height,
      );
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
      canvas.drawRRect(rrect, Paint()..color = b.color);

      // Gloss highlight
      final glossRect = Rect.fromLTWH(
        rect.left + 2,
        rect.top + 2,
        rect.width - 4,
        rect.height * 0.34,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(glossRect, const Radius.circular(4)),
        Paint()..color = Colors.white.withValues(alpha: 0.28),
      );

      // Tough brick armor pip
      if (b.hp > 1) {
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    // Particles
    for (final p in particles) {
      canvas.drawCircle(
        Offset(p.x * size.width, p.y * size.height),
        3.5 * p.life.clamp(0.2, 1.0),
        Paint()..color = p.color.withValues(alpha: p.life.clamp(0.0, 1.0)),
      );
    }

    // Power-ups
    for (final pu in powerUps) {
      final center = Offset(pu.x * size.width, pu.y * size.height);
      final (color, label) = switch (pu.type) {
        _PowerUpType.wide => (const Color(0xFF06D6A0), 'B'),
        _PowerUpType.multiBall => (const Color(0xFFFFD166), '×3'),
        _PowerUpType.extraLife => (const Color(0xFFFF595E), '+1'),
      };
      canvas.drawCircle(center, 13, Paint()..color = color);
      canvas.drawCircle(
        center,
        13,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Color(0xFF13182B),
            fontWeight: FontWeight.w900,
            fontSize: 11,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }

    // Paddle
    final paddleRect = Rect.fromCenter(
      center: Offset(paddleX * size.width, paddleY * size.height),
      width: paddleWidth * size.width,
      height: paddleHeight * size.height,
    );
    final paddleRRect =
        RRect.fromRectAndRadius(paddleRect, const Radius.circular(12));
    canvas.drawRRect(
      paddleRRect,
      Paint()
        ..shader = LinearGradient(
          colors: wideActive
              ? const [Color(0xFF06D6A0), Color(0xFF118AB2)]
              : const [Color(0xFF38BDF8), Color(0xFF818CF8)],
        ).createShader(paddleRect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          paddleRect.left + 6,
          paddleRect.top + 3,
          paddleRect.width - 12,
          paddleRect.height * 0.3,
        ),
        const Radius.circular(6),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.4),
    );

    // Balls + trails
    final r = ballRadius * size.width;
    for (final ball in balls) {
      for (var i = 0; i < ball.trail.length; i++) {
        final t = (i + 1) / (ball.trail.length + 1);
        final pt = ball.trail[i];
        canvas.drawCircle(
          Offset(pt.dx * size.width, pt.dy * size.height),
          r * (0.4 + 0.5 * t),
          Paint()..color = const Color(0xFFFFD166).withValues(alpha: t * 0.35),
        );
      }
      final pos = Offset(ball.x * size.width, ball.y * size.height);
      canvas.drawCircle(pos, r + 2, Paint()..color = Colors.white.withValues(alpha: 0.25));
      canvas.drawCircle(pos, r, Paint()..color = Colors.white);
      canvas.drawCircle(
        pos - Offset(r * 0.28, r * 0.28),
        r * 0.3,
        Paint()..color = const Color(0xFFFFF3B0),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BrickBreakerPainter oldDelegate) => true;
}
