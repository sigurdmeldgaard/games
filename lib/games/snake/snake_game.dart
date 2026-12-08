import 'dart:collection';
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

class SnakeGame extends StatefulWidget {
  const SnakeGame({super.key});

  @override
  State<SnakeGame> createState() => _SnakeGameState();
}

enum _Dir { up, down, left, right }

class _SnakeGameState extends State<SnakeGame>
    with SingleTickerProviderStateMixin {
  static const _gameId = 'snack_snake';

  late final Ticker _ticker;
  final FocusNode _focusNode = FocusNode();
  final math.Random _rng = math.Random();

  Difficulty _difficulty = Difficulty.easy;
  Duration? _lastTick;
  double _accum = 0.0;

  List<math.Point<int>> _snake = [];
  List<math.Point<int>> _prevSnake = [];
  _Dir _dir = _Dir.right;
  final Queue<_Dir> _dirQueue = Queue<_Dir>();

  math.Point<int> _food = const math.Point(8, 7);
  math.Point<int>? _goldenStar;
  double _goldenTimer = 0;

  int _score = 0;
  int _bestScore = 0;
  int _confettiKey = 0;
  bool _started = false;
  bool _gameOver = false;
  bool _paused = false;

  int get _gridSize => switch (_difficulty) {
        Difficulty.easy => 14,
        Difficulty.normal => 16,
        Difficulty.hard => 18,
      };

  double get _stepSeconds {
    final base = switch (_difficulty) {
      Difficulty.easy => 0.21,
      Difficulty.normal => 0.15,
      Difficulty.hard => 0.105,
    };
    final speedUp = (_snake.length * 0.0018).clamp(0.0, 0.045);
    return (base - speedUp).clamp(0.07, 0.25);
  }

  bool get _wrapWalls => _difficulty == Difficulty.easy;

  @override
  void initState() {
    super.initState();
    _bestScore = PlayBoxStorage.instance.getBestScore(_gameId);
    _ticker = createTicker(_onTick)..start();
    _resetGame();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _resetGame() {
    final mid = _gridSize ~/ 2;
    _snake = [
      math.Point(mid, mid),
      math.Point(mid - 1, mid),
      math.Point(mid - 2, mid),
    ];
    _prevSnake = List.of(_snake);
    _dir = _Dir.right;
    _dirQueue.clear();
    _score = 0;
    _accum = 0;
    _started = false;
    _gameOver = false;
    _paused = false;
    _goldenStar = null;
    _goldenTimer = 0;
    _spawnFood();
    setState(() {});
  }

  void _spawnFood() {
    final occupied = <math.Point<int>>{..._snake};
    if (_goldenStar != null) occupied.add(_goldenStar!);
    final free = <math.Point<int>>[];
    for (var y = 0; y < _gridSize; y++) {
      for (var x = 0; x < _gridSize; x++) {
        final p = math.Point(x, y);
        if (!occupied.contains(p)) free.add(p);
      }
    }
    if (free.isEmpty) {
      _gameOver = true;
      _confettiKey += 1;
      SoundEngine.instance.playWin();
      return;
    }
    _food = free[_rng.nextInt(free.length)];
  }

  void _maybeSpawnGolden() {
    if (_goldenStar != null || _rng.nextDouble() > 0.28) return;
    final occupied = <math.Point<int>>{..._snake, _food};
    final free = <math.Point<int>>[];
    for (var y = 0; y < _gridSize; y++) {
      for (var x = 0; x < _gridSize; x++) {
        final p = math.Point(x, y);
        if (!occupied.contains(p)) free.add(p);
      }
    }
    if (free.isNotEmpty) {
      _goldenStar = free[_rng.nextInt(free.length)];
      _goldenTimer = 7.5;
    }
  }

  void _queueDirection(_Dir next) {
    if (_gameOver) return;
    if (!_started) {
      _started = true;
    }
    final last = _dirQueue.isEmpty ? _dir : _dirQueue.last;
    if (next == last || _isOpposite(next, last)) return;
    if (_dirQueue.length < 2) {
      _dirQueue.addLast(next);
    }
  }

  bool _isOpposite(_Dir a, _Dir b) {
    return (a == _Dir.up && b == _Dir.down) ||
        (a == _Dir.down && b == _Dir.up) ||
        (a == _Dir.left && b == _Dir.right) ||
        (a == _Dir.right && b == _Dir.left);
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null) return;
    if (!_started || _gameOver || _paused) return;

    final dt = ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _accum += dt;

    if (_goldenStar != null) {
      _goldenTimer -= dt;
      if (_goldenTimer <= 0) {
        _goldenStar = null;
      }
    }

    final step = _stepSeconds;
    while (_accum >= step) {
      _accum -= step;
      _stepSnake();
      if (_gameOver) break;
    }
    setState(() {});
  }

  void _stepSnake() {
    _prevSnake = List.of(_snake);
    if (_dirQueue.isNotEmpty) {
      _dir = _dirQueue.removeFirst();
    }

    final head = _snake.first;
    var nx = head.x;
    var ny = head.y;
    switch (_dir) {
      case _Dir.up:
        ny -= 1;
      case _Dir.down:
        ny += 1;
      case _Dir.left:
        nx -= 1;
      case _Dir.right:
        nx += 1;
    }

    if (_wrapWalls) {
      nx = (nx + _gridSize) % _gridSize;
      ny = (ny + _gridSize) % _gridSize;
    } else if (nx < 0 || ny < 0 || nx >= _gridSize || ny >= _gridSize) {
      _triggerGameOver();
      return;
    }

    final nextHead = math.Point(nx, ny);
    final ateFood = nextHead == _food;
    final ateGolden = nextHead == _goldenStar;

    // Check self collision (tail moves out unless we grow)
    final bodyToCheck =
        ateFood ? _snake : _snake.sublist(0, _snake.length - 1);
    if (bodyToCheck.contains(nextHead)) {
      _triggerGameOver();
      return;
    }

    _snake.insert(0, nextHead);
    if (ateFood) {
      _score += 10;
      SoundEngine.instance.playEat();
      _checkBestAndMilestones();
      _spawnFood();
      _maybeSpawnGolden();
    } else {
      _snake.removeLast();
    }

    if (ateGolden) {
      _score += 35;
      _goldenStar = null;
      _confettiKey += 1;
      SoundEngine.instance.playBonus();
      _checkBestAndMilestones();
    }
  }

  void _checkBestAndMilestones() {
    if (_score > _bestScore) {
      _bestScore = _score;
      PlayBoxStorage.instance.recordHighScore(_gameId, _score);
    }
    if (_score > 0 && _score % 50 == 0) {
      PlayBoxStorage.instance.addStars(_gameId, 1);
    }
  }

  void _triggerGameOver() {
    _gameOver = true;
    SoundEngine.instance.playGameOver();
  }

  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) {
      _queueDirection(_Dir.up);
    } else if (k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.keyS) {
      _queueDirection(_Dir.down);
    } else if (k == LogicalKeyboardKey.arrowLeft ||
        k == LogicalKeyboardKey.keyA) {
      _queueDirection(_Dir.left);
    } else if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.keyD) {
      _queueDirection(_Dir.right);
    } else if (k == LogicalKeyboardKey.space) {
      if (_gameOver) {
        _resetGame();
      } else if (!_started) {
        setState(() => _started = true);
      } else {
        setState(() => _paused = !_paused);
      }
    }
  }

  Offset? _swipeOrigin;

  @override
  Widget build(BuildContext context) {
    final progress = (_accum / _stepSeconds).clamp(0.0, 1.0);

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: GameScaffold(
        title: 'Slange-spil',
        accentColor: const Color(0xFF06D6A0),
        onRestart: _resetGame,
        trailing: [
          StatPill(
            icon: Icons.apple_rounded,
            label: '$_score',
            color: const Color(0xFFEF476F),
          ),
          const SizedBox(width: 6),
          StatPill(
            icon: Icons.emoji_events_rounded,
            label: '$_bestScore',
            color: AppTheme.sunny,
          ),
        ],
        body: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DifficultyBar(
                        selected: _difficulty,
                        accentColor: const Color(0xFF06D6A0),
                        onChanged: (d) {
                          _difficulty = d;
                          _resetGame();
                        },
                      ),
                      Text(
                        _wrapWalls ? 'Bløde vægge: TIL' : 'Faste vægge',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: GestureDetector(
                          onTap: () {
                            if (!_started && !_gameOver) {
                              setState(() => _started = true);
                            }
                          },
                          onPanStart: (d) => _swipeOrigin = d.localPosition,
                          onPanUpdate: (d) {
                            final origin = _swipeOrigin;
                            if (origin == null) return;
                            final delta = d.localPosition - origin;
                            if (delta.distance < 18) return;
                            if (delta.dx.abs() > delta.dy.abs()) {
                              _queueDirection(
                                delta.dx > 0 ? _Dir.right : _Dir.left,
                              );
                            } else {
                              _queueDirection(
                                delta.dy > 0 ? _Dir.down : _Dir.up,
                              );
                            }
                            _swipeOrigin = d.localPosition;
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CustomPaint(
                                    painter: _SnakePainter(
                                      gridSize: _gridSize,
                                      snake: _snake,
                                      prevSnake: _prevSnake,
                                      progress: _started ? progress : 1.0,
                                      dir: _dir,
                                      food: _food,
                                      goldenStar: _goldenStar,
                                      wrapWalls: _wrapWalls,
                                    ),
                                  ),
                                  if (!_started && !_gameOver)
                                    Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF1F2937)
                                              .withValues(alpha: 0.85),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: const Text(
                                          'Stryg, tryk på pilene eller brug tastaturet!',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (_gameOver)
                                    Container(
                                      color:
                                          Colors.black.withValues(alpha: 0.58),
                                      child: Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'Mums! Flot tur!',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 30,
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
                                            const SizedBox(height: 18),
                                            ElevatedButton.icon(
                                              onPressed: _resetGame,
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    const Color(0xFF06D6A0),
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
                        ),
                      ),
                    ),
                  ),
                ),
                // Kid-friendly touch D-Pad
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: _TouchDPad(
                    onDirection: _queueDirection,
                    color: const Color(0xFF06D6A0),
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

class _TouchDPad extends StatelessWidget {
  const _TouchDPad({required this.onDirection, required this.color});

  final ValueChanged<_Dir> onDirection;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, _Dir dir) {
      return Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onDirection(dir),
          child: SizedBox(
            width: 54,
            height: 44,
            child: Icon(icon, color: AppTheme.ink, size: 28),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(Icons.keyboard_arrow_up_rounded, _Dir.up),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            btn(Icons.keyboard_arrow_left_rounded, _Dir.left),
            const SizedBox(width: 48),
            btn(Icons.keyboard_arrow_right_rounded, _Dir.right),
          ],
        ),
        const SizedBox(height: 6),
        btn(Icons.keyboard_arrow_down_rounded, _Dir.down),
      ],
    );
  }
}

class _SnakePainter extends CustomPainter {
  const _SnakePainter({
    required this.gridSize,
    required this.snake,
    required this.prevSnake,
    required this.progress,
    required this.dir,
    required this.food,
    required this.goldenStar,
    required this.wrapWalls,
  });

  final int gridSize;
  final List<math.Point<int>> snake;
  final List<math.Point<int>> prevSnake;
  final double progress;
  final _Dir dir;
  final math.Point<int> food;
  final math.Point<int>? goldenStar;
  final bool wrapWalls;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / gridSize;

    // Checkerboard meadow tiles
    final light = Paint()..color = const Color(0xFFA7E87A);
    final dark = Paint()..color = const Color(0xFF99DE6D);
    for (var y = 0; y < gridSize; y++) {
      for (var x = 0; x < gridSize; x++) {
        canvas.drawRect(
          Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5),
          (x + y) % 2 == 0 ? light : dark,
        );
      }
    }

    // Subtle border cue for solid walls vs wrap walls
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = wrapWalls
            ? const Color(0xFF06D6A0).withValues(alpha: 0.45)
            : const Color(0xFF2D6A4F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = wrapWalls ? 4 : 7,
    );

    // Apple
    final appleCenter = Offset((food.x + 0.5) * cell, (food.y + 0.5) * cell);
    canvas.drawCircle(
      appleCenter + Offset(0, cell * 0.08),
      cell * 0.36,
      Paint()..color = Colors.black.withValues(alpha: 0.14),
    );
    canvas.drawCircle(
      appleCenter,
      cell * 0.37,
      Paint()..color = const Color(0xFFEF476F),
    );
    canvas.drawCircle(
      appleCenter - Offset(cell * 0.12, cell * 0.12),
      cell * 0.11,
      Paint()..color = Colors.white.withValues(alpha: 0.5),
    );
    // Leaf
    canvas.drawOval(
      Rect.fromCenter(
        center: appleCenter - Offset(-cell * 0.06, cell * 0.36),
        width: cell * 0.24,
        height: cell * 0.13,
      ),
      Paint()..color = const Color(0xFF1B4332),
    );

    // Golden bonus star
    if (goldenStar != null) {
      final sc =
          Offset((goldenStar!.x + 0.5) * cell, (goldenStar!.y + 0.5) * cell);
      canvas.drawCircle(
        sc,
        cell * 0.42,
        Paint()..color = const Color(0xFFFFD166).withValues(alpha: 0.35),
      );
      _drawStar(canvas, sc, cell * 0.36, Paint()..color = const Color(0xFFFFB703));
    }

    // Interpolated snake segments (tail to head)
    for (var i = snake.length - 1; i >= 0; i--) {
      final cur = snake[i];
      final prev = i < prevSnake.length ? prevSnake[i] : cur;
      final wrapped = (cur.x - prev.x).abs() > 1 || (cur.y - prev.y).abs() > 1;
      final ix = wrapped ? cur.x.toDouble() : prev.x + (cur.x - prev.x) * progress;
      final iy = wrapped ? cur.y.toDouble() : prev.y + (cur.y - prev.y) * progress;
      final center = Offset((ix + 0.5) * cell, (iy + 0.5) * cell);

      final t = i / math.max(1, snake.length - 1);
      final color = Color.lerp(
        const Color(0xFF2563EB),
        const Color(0xFF60A5FA),
        t,
      )!;
      final radius = cell * (i == 0 ? 0.46 : (0.43 - t * 0.10));
      canvas.drawCircle(center, radius, Paint()..color = color);

      if (i == 0) {
        _drawSnakeEyes(canvas, center, cell, dir);
      }
    }
  }

  void _drawSnakeEyes(Canvas canvas, Offset head, double cell, _Dir dir) {
    final (dx, dy) = switch (dir) {
      _Dir.up => (0.0, -1.0),
      _Dir.down => (0.0, 1.0),
      _Dir.left => (-1.0, 0.0),
      _Dir.right => (1.0, 0.0),
    };
    final perpX = -dy;
    final perpY = dx;
    final fwd = cell * 0.16;
    final side = cell * 0.19;
    final leftEye = head + Offset(dx * fwd + perpX * side, dy * fwd + perpY * side);
    final rightEye = head + Offset(dx * fwd - perpX * side, dy * fwd - perpY * side);

    final white = Paint()..color = Colors.white;
    final pupil = Paint()..color = const Color(0xFF111827);
    final eyeR = cell * 0.12;
    final pupilR = cell * 0.065;
    final look = Offset(dx * cell * 0.035, dy * cell * 0.035);

    canvas.drawCircle(leftEye, eyeR, white);
    canvas.drawCircle(rightEye, eyeR, white);
    canvas.drawCircle(leftEye + look, pupilR, pupil);
    canvas.drawCircle(rightEye + look, pupilR, pupil);
  }

  void _drawStar(Canvas canvas, Offset center, double r, Paint paint) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? r : r * 0.46;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(
        center.dx + math.cos(angle) * rad,
        center.dy + math.sin(angle) * rad,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SnakePainter oldDelegate) => true;
}
