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

enum _BonusKind {
  strawberry('🍓', 'Jordbær', 25, Color(0xFFFF4D6D), 9.0, 0),
  cupcake('🧁', 'Cupcake', 30, Color(0xFFFF85A1), 9.0, 1),
  watermelon('🍉', 'Vandmelon', 35, Color(0xFF06D6A0), 8.5, 0),
  star('⭐', 'Guldstjerne', 40, Color(0xFFFFB703), 8.0, 0),
  iceCream('🍦', 'Kølig fart!', 20, Color(0xFF38BDF8), 9.0, 0),
  rainbow('🌈', 'Regnbue 2×!', 30, Color(0xFFA855F7), 8.5, 0),
  diamond('💎', 'Diamant!', 60, Color(0xFF00BBF9), 6.5, 0);

  const _BonusKind(
    this.emoji,
    this.callout,
    this.points,
    this.glowColor,
    this.lifetime,
    this.extraGrowth,
  );

  final String emoji;
  final String callout;
  final int points;
  final Color glowColor;
  final double lifetime;
  final int extraGrowth;
}

class _BonusTreat {
  _BonusTreat({
    required this.pos,
    required this.kind,
    required this.timeLeft,
    required this.maxTime,
  });

  final math.Point<int> pos;
  final _BonusKind kind;
  double timeLeft;
  final double maxTime;
}

class _FloatingSnackPopup {
  _FloatingSnackPopup({
    required this.text,
    required this.gridX,
    required this.gridY,
    required this.color,
  });

  final String text;
  final double gridX;
  final double gridY;
  final Color color;
  double age = 0;
}

class _SnakeGameState extends State<SnakeGame>
    with SingleTickerProviderStateMixin {
  static const _gameId = 'snack_snake';

  late final Ticker _ticker;
  final FocusNode _focusNode = FocusNode();
  final math.Random _rng = math.Random();

  Difficulty _difficulty = Difficulty.easy;
  Duration? _lastTick;
  double _accum = 0.0;
  double _bonusSpawnCooldown = 4.5;

  List<math.Point<int>> _snake = [];
  List<math.Point<int>> _prevSnake = [];
  _Dir _dir = _Dir.right;
  final Queue<_Dir> _dirQueue = Queue<_Dir>();
  int _pendingGrowth = 0;

  math.Point<int> _food = const math.Point(8, 7);
  final List<_BonusTreat> _bonuses = [];
  final List<_FloatingSnackPopup> _popups = [];

  // Active bonus power-up timers
  double _rainbowTimer = 0.0; // 2x points + rainbow snake
  double _chillTimer = 0.0; // Slower calm speed + icy glow

  // Hold-and-move floating touch joystick state
  bool _touchHeld = false;
  Offset? _touchAnchor;
  Offset? _touchCurrent;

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
      Difficulty.hard => 0.108,
    };
    final speedUp = (_snake.length * 0.0018).clamp(0.0, 0.045);
    var step = (base - speedUp).clamp(0.072, 0.25);
    if (_chillTimer > 0) {
      step *= 1.38;
    }
    return step;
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
    _pendingGrowth = 0;
    _score = 0;
    _accum = 0;
    _started = false;
    _gameOver = false;
    _paused = false;
    _bonuses.clear();
    _popups.clear();
    _rainbowTimer = 0;
    _chillTimer = 0;
    _bonusSpawnCooldown = 3.5;
    _touchHeld = false;
    _touchAnchor = null;
    _touchCurrent = null;
    _spawnFood();
    setState(() {});
  }

  List<math.Point<int>> _freeCells() {
    final occupied = <math.Point<int>>{..._snake, _food};
    for (final b in _bonuses) {
      occupied.add(b.pos);
    }
    final free = <math.Point<int>>[];
    for (var y = 0; y < _gridSize; y++) {
      for (var x = 0; x < _gridSize; x++) {
        final p = math.Point(x, y);
        if (!occupied.contains(p)) free.add(p);
      }
    }
    return free;
  }

  void _spawnFood() {
    final occupied = <math.Point<int>>{..._snake};
    for (final b in _bonuses) {
      occupied.add(b.pos);
    }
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

  void _spawnBonusTreat() {
    if (_bonuses.length >= 2) return;
    final free = _freeCells();
    if (free.isEmpty) return;

    // Weighted fun mix of delicious snacks & rare gems
    final roll = _rng.nextDouble();
    final _BonusKind kind;
    if (roll < 0.22) {
      kind = _BonusKind.strawberry;
    } else if (roll < 0.38) {
      kind = _BonusKind.cupcake;
    } else if (roll < 0.54) {
      kind = _BonusKind.watermelon;
    } else if (roll < 0.69) {
      kind = _BonusKind.star;
    } else if (roll < 0.81) {
      kind = _BonusKind.iceCream;
    } else if (roll < 0.93) {
      kind = _BonusKind.rainbow;
    } else {
      kind = _BonusKind.diamond;
    }

    _bonuses.add(
      _BonusTreat(
        pos: free[_rng.nextInt(free.length)],
        kind: kind,
        timeLeft: kind.lifetime,
        maxTime: kind.lifetime,
      ),
    );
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
    } else {
      // Keep touch steering ultra-responsive by replacing stale 2nd queued turn
      final first = _dirQueue.first;
      if (next != first && !_isOpposite(next, first)) {
        _dirQueue.removeLast();
        _dirQueue.addLast(next);
      }
    }
  }

  bool _isOpposite(_Dir a, _Dir b) {
    return (a == _Dir.up && b == _Dir.down) ||
        (a == _Dir.down && b == _Dir.up) ||
        (a == _Dir.left && b == _Dir.right) ||
        (a == _Dir.right && b == _Dir.left);
  }

  void _onPointerDown(Offset localPos) {
    if (_gameOver) return;
    setState(() {
      if (!_started) _started = true;
      _paused = false;
      _touchHeld = true;
      _touchAnchor = localPos;
      _touchCurrent = localPos;
    });
  }

  void _onPointerMove(Offset localPos) {
    if (!_touchHeld || _touchAnchor == null || _gameOver) return;
    const triggerDist = 14.0;
    const trailDist = 12.0;

    final delta = localPos - _touchAnchor!;
    if (delta.distance >= triggerDist) {
      if (delta.dx.abs() >= delta.dy.abs()) {
        _queueDirection(delta.dx > 0 ? _Dir.right : _Dir.left);
      } else {
        _queueDirection(delta.dy > 0 ? _Dir.down : _Dir.up);
      }
      // Pull the floating joystick anchor right behind the finger so the next
      // turn in ANY direction triggers immediately without ever lifting!
      final dirUnit = delta / delta.distance;
      _touchAnchor = localPos - dirUnit * trailDist;
    }
    _touchCurrent = localPos;
    setState(() {});
  }

  void _onPointerEnd() {
    if (!_touchHeld) return;
    setState(() {
      _touchHeld = false;
      _touchAnchor = null;
      _touchCurrent = null;
    });
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null) return;
    if (!_started || _gameOver || _paused) return;

    final dt = ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _accum += dt;

    if (_rainbowTimer > 0) {
      _rainbowTimer = math.max(0, _rainbowTimer - dt);
    }
    if (_chillTimer > 0) {
      _chillTimer = math.max(0, _chillTimer - dt);
    }

    // Update bonus countdowns & periodic bonus spawn
    for (var i = _bonuses.length - 1; i >= 0; i--) {
      _bonuses[i].timeLeft -= dt;
      if (_bonuses[i].timeLeft <= 0) {
        _bonuses.removeAt(i);
      }
    }
    _bonusSpawnCooldown -= dt;
    if (_bonusSpawnCooldown <= 0) {
      _spawnBonusTreat();
      _bonusSpawnCooldown = 4.8 + _rng.nextDouble() * 3.5;
    }

    // Update floating snack popups
    for (var i = _popups.length - 1; i >= 0; i--) {
      _popups[i].age += dt;
      if (_popups[i].age >= 1.15) {
        _popups.removeAt(i);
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
    final bonusIdx = _bonuses.indexWhere((b) => b.pos == nextHead);
    final ateBonus = bonusIdx != -1 ? _bonuses[bonusIdx] : null;
    final willGrow = ateFood || _pendingGrowth > 0;

    final bodyToCheck =
        willGrow ? _snake : _snake.sublist(0, _snake.length - 1);
    if (bodyToCheck.contains(nextHead)) {
      _triggerGameOver();
      return;
    }

    _snake.insert(0, nextHead);
    if (ateFood) {
      final mult = _rainbowTimer > 0 ? 2 : 1;
      final pts = 10 * mult;
      _score += pts;
      SoundEngine.instance.playEat();
      if (mult > 1) {
        _popups.add(
          _FloatingSnackPopup(
            text: '+$pts 🌈',
            gridX: nextHead.x + 0.5,
            gridY: nextHead.y + 0.5,
            color: const Color(0xFFA855F7),
          ),
        );
      }
      _checkBestAndMilestones();
      _spawnFood();
      if (_rng.nextDouble() < 0.42) {
        _spawnBonusTreat();
      }
    } else if (_pendingGrowth > 0) {
      _pendingGrowth -= 1;
    } else {
      _snake.removeLast();
    }

    if (ateBonus != null) {
      _bonuses.removeAt(bonusIdx);
      final k = ateBonus.kind;
      final mult = _rainbowTimer > 0 ? 2 : 1;
      final pts = k.points * mult;
      _score += pts;
      _pendingGrowth += k.extraGrowth;

      if (k == _BonusKind.iceCream) {
        _chillTimer = 6.5;
      } else if (k == _BonusKind.rainbow) {
        _rainbowTimer = 8.5;
      }

      if (k == _BonusKind.star ||
          k == _BonusKind.diamond ||
          k == _BonusKind.rainbow) {
        _confettiKey += 1;
      }
      if (k == _BonusKind.diamond) {
        PlayBoxStorage.instance.addStars(_gameId, 1);
      }

      _popups.add(
        _FloatingSnackPopup(
          text: '${k.emoji} +$pts ${k.callout}',
          gridX: nextHead.x + 0.5,
          gridY: nextHead.y + 0.5,
          color: k.glowColor,
        ),
      );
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
    _touchHeld = false;
    _touchAnchor = null;
    _touchCurrent = null;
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
                      if (_rainbowTimer > 0)
                        _ActiveEffectBadge(
                          text: '🌈 2× Point (${_rainbowTimer.ceil()}s)',
                          color: const Color(0xFFA855F7),
                        ),
                      if (_chillTimer > 0)
                        _ActiveEffectBadge(
                          text: '🍦 Kølig fart (${_chillTimer.ceil()}s)',
                          color: const Color(0xFF0284C7),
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
                        child: Listener(
                          key: const ValueKey('snake_board_listener'),
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (e) => _onPointerDown(e.localPosition),
                          onPointerMove: (e) => _onPointerMove(e.localPosition),
                          onPointerUp: (_) => _onPointerEnd(),
                          onPointerCancel: (_) => _onPointerEnd(),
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
                                      bonuses: _bonuses,
                                      popups: _popups,
                                      wrapWalls: _wrapWalls,
                                      rainbowActive: _rainbowTimer > 0,
                                      chillActive: _chillTimer > 0,
                                      touchAnchor: _touchHeld ? _touchAnchor : null,
                                      touchCurrent: _touchHeld ? _touchCurrent : null,
                                    ),
                                  ),
                                  if (!_started && !_gameOver)
                                    Center(
                                      child: Container(
                                        margin: const EdgeInsets.all(20),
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
                                          'Hold fingeren nede og styr slangen!\n(eller brug pilene / tastaturet)',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 14.5,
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
                // Compact touch D-Pad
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

class _ActiveEffectBadge extends StatelessWidget {
  const _ActiveEffectBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w900,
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
    required this.bonuses,
    required this.popups,
    required this.wrapWalls,
    required this.rainbowActive,
    required this.chillActive,
    required this.touchAnchor,
    required this.touchCurrent,
  });

  final int gridSize;
  final List<math.Point<int>> snake;
  final List<math.Point<int>> prevSnake;
  final double progress;
  final _Dir dir;
  final math.Point<int> food;
  final List<_BonusTreat> bonuses;
  final List<_FloatingSnackPopup> popups;
  final bool wrapWalls;
  final bool rainbowActive;
  final bool chillActive;
  final Offset? touchAnchor;
  final Offset? touchCurrent;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / gridSize;

    // Checkerboard meadow tiles (icy tint when Chill is active!)
    final light = Paint()
      ..color = chillActive ? const Color(0xFFB5ECFA) : const Color(0xFFA7E87A);
    final dark = Paint()
      ..color = chillActive ? const Color(0xFFA3E4F7) : const Color(0xFF99DE6D);
    for (var y = 0; y < gridSize; y++) {
      for (var x = 0; x < gridSize; x++) {
        canvas.drawRect(
          Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5),
          (x + y) % 2 == 0 ? light : dark,
        );
      }
    }

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = wrapWalls
            ? const Color(0xFF06D6A0).withValues(alpha: 0.45)
            : const Color(0xFF2D6A4F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = wrapWalls ? 4 : 7,
    );

    // Classic apple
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
    canvas.drawOval(
      Rect.fromCenter(
        center: appleCenter - Offset(-cell * 0.06, cell * 0.36),
        width: cell * 0.24,
        height: cell * 0.13,
      ),
      Paint()..color = const Color(0xFF1B4332),
    );

    // Fun bonus treats with glowing backdrop & countdown ring
    for (final b in bonuses) {
      final center = Offset((b.pos.x + 0.5) * cell, (b.pos.y + 0.5) * cell);
      final frac = (b.timeLeft / b.maxTime).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        cell * 0.46,
        Paint()..color = b.kind.glowColor.withValues(alpha: 0.30),
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: cell * 0.44),
        -math.pi / 2,
        math.pi * 2 * frac,
        false,
        Paint()
          ..color = b.kind.glowColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: b.kind.emoji,
          style: TextStyle(fontSize: cell * 0.62),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }

    // Interpolated snake segments
    for (var i = snake.length - 1; i >= 0; i--) {
      final cur = snake[i];
      final prev = i < prevSnake.length ? prevSnake[i] : cur;
      final wrapped = (cur.x - prev.x).abs() > 1 || (cur.y - prev.y).abs() > 1;
      final ix = wrapped ? cur.x.toDouble() : prev.x + (cur.x - prev.x) * progress;
      final iy = wrapped ? cur.y.toDouble() : prev.y + (cur.y - prev.y) * progress;
      final center = Offset((ix + 0.5) * cell, (iy + 0.5) * cell);

      final t = i / math.max(1, snake.length - 1);
      final Color color;
      if (rainbowActive) {
        final hue = (i * 28.0) % 360.0;
        color = HSLColor.fromAHSL(1.0, hue, 0.88, 0.54).toColor();
      } else if (chillActive) {
        color = Color.lerp(
          const Color(0xFF0284C7),
          const Color(0xFF7DD3FC),
          t,
        )!;
      } else {
        color = Color.lerp(
          const Color(0xFF2563EB),
          const Color(0xFF60A5FA),
          t,
        )!;
      }

      final radius = cell * (i == 0 ? 0.46 : (0.43 - t * 0.10));
      canvas.drawCircle(center, radius, Paint()..color = color);

      if (i == 0) {
        _drawSnakeEyes(canvas, center, cell, dir);
      }
    }

    // Floating snack score popups
    for (final p in popups) {
      final fade = (1.0 - (p.age / 1.15)).clamp(0.0, 1.0);
      final pos = Offset(
        (p.gridX * cell).clamp(48.0, size.width - 48.0),
        (p.gridY * cell - p.age * 36).clamp(18.0, size.height - 18.0),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: p.text,
          style: TextStyle(
            color: Colors.white.withValues(alpha: fade),
            fontWeight: FontWeight.w900,
            fontSize: 13.5,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.45 * fade),
                blurRadius: 4,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    // Subtle floating hold-to-steer thumbstick ring while finger is down
    if (touchAnchor != null && touchCurrent != null) {
      final delta = touchCurrent! - touchAnchor!;
      final clampedDelta = delta.distance > 26
          ? (delta / delta.distance) * 26
          : delta;
      final knobPos = touchAnchor! + clampedDelta;

      canvas.drawCircle(
        touchAnchor!,
        28,
        Paint()..color = Colors.white.withValues(alpha: 0.22),
      );
      canvas.drawCircle(
        touchAnchor!,
        28,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.60)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawCircle(
        knobPos,
        12,
        Paint()..color = Colors.white.withValues(alpha: 0.78),
      );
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
    final leftEye =
        head + Offset(dx * fwd + perpX * side, dy * fwd + perpY * side);
    final rightEye =
        head + Offset(dx * fwd - perpX * side, dy * fwd - perpY * side);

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

  @override
  bool shouldRepaint(covariant _SnakePainter oldDelegate) => true;
}
