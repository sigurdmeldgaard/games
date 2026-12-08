import 'dart:collection';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';
import '../../core/game_models.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/confetti_overlay.dart';
import '../../core/widgets/difficulty_bar.dart';
import '../../core/widgets/game_scaffold.dart';

class MazeGame extends StatefulWidget {
  const MazeGame({super.key});

  @override
  State<MazeGame> createState() => _MazeGameState();
}

class _MazeCell {
  bool top = true;
  bool right = true;
  bool bottom = true;
  bool left = true;
}

class _MazeGameState extends State<MazeGame> {
  static const _gameId = 'maze_explorer';

  final FocusNode _focusNode = FocusNode();
  Difficulty _difficulty = Difficulty.easy;
  bool _flashlightMode = false;

  late List<List<_MazeCell>> _grid;
  math.Point<int> _player = const math.Point(0, 0);
  late math.Point<int> _goal;
  final Set<math.Point<int>> _visited = {};
  List<math.Point<int>> _hintPath = [];

  int _steps = 0;
  int _mazesCleared = 0;
  int _confettiKey = 0;
  bool _won = false;

  int get _size => switch (_difficulty) {
        Difficulty.easy => 9,
        Difficulty.normal => 14,
        Difficulty.hard => 19,
      };

  @override
  void initState() {
    super.initState();
    _mazesCleared = PlayBoxStorage.instance.getInt('${_gameId}_cleared');
    _generateMaze();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _generateMaze() {
    final n = _size;
    final rng = math.Random();
    final grid = List.generate(n, (_) => List.generate(n, (_) => _MazeCell()));
    final seen = List.generate(n, (_) => List.filled(n, false));

    final stack = <math.Point<int>>[const math.Point(0, 0)];
    seen[0][0] = true;

    while (stack.isNotEmpty) {
      final cur = stack.last;
      final neighbors = <(math.Point<int>, int)>[];
      // 0=up, 1=right, 2=down, 3=left
      if (cur.y > 0 && !seen[cur.y - 1][cur.x]) {
        neighbors.add((math.Point(cur.x, cur.y - 1), 0));
      }
      if (cur.x < n - 1 && !seen[cur.y][cur.x + 1]) {
        neighbors.add((math.Point(cur.x + 1, cur.y), 1));
      }
      if (cur.y < n - 1 && !seen[cur.y + 1][cur.x]) {
        neighbors.add((math.Point(cur.x, cur.y + 1), 2));
      }
      if (cur.x > 0 && !seen[cur.y][cur.x - 1]) {
        neighbors.add((math.Point(cur.x - 1, cur.y), 3));
      }

      if (neighbors.isEmpty) {
        stack.removeLast();
        continue;
      }

      final (next, dir) = neighbors[rng.nextInt(neighbors.length)];
      if (dir == 0) {
        grid[cur.y][cur.x].top = false;
        grid[next.y][next.x].bottom = false;
      } else if (dir == 1) {
        grid[cur.y][cur.x].right = false;
        grid[next.y][next.x].left = false;
      } else if (dir == 2) {
        grid[cur.y][cur.x].bottom = false;
        grid[next.y][next.x].top = false;
      } else {
        grid[cur.y][cur.x].left = false;
        grid[next.y][next.x].right = false;
      }
      seen[next.y][next.x] = true;
      stack.add(next);
    }

    setState(() {
      _grid = grid;
      _player = const math.Point(0, 0);
      _goal = math.Point(n - 1, n - 1);
      _visited
        ..clear()
        ..add(_player);
      _hintPath = [];
      _steps = 0;
      _won = false;
    });
  }

  bool _canStep(math.Point<int> from, int dx, int dy) {
    final nx = from.x + dx;
    final ny = from.y + dy;
    if (nx < 0 || ny < 0 || nx >= _size || ny >= _size) return false;
    final cell = _grid[from.y][from.x];
    if (dx == 1 && cell.right) return false;
    if (dx == -1 && cell.left) return false;
    if (dy == 1 && cell.bottom) return false;
    if (dy == -1 && cell.top) return false;
    return true;
  }

  void _move(int dx, int dy) {
    if (_won) return;
    if (!_canStep(_player, dx, dy)) {
      SoundEngine.instance.playWrong();
      return;
    }
    _applyStep(math.Point(_player.x + dx, _player.y + dy));
  }

  void _applyStep(math.Point<int> next) {
    setState(() {
      _player = next;
      _visited.add(next);
      _steps += 1;
      if (_hintPath.isNotEmpty && _hintPath.first == next) {
        _hintPath.removeAt(0);
      }
    });
    SoundEngine.instance.playClick();

    if (_player == _goal) {
      _won = true;
      _mazesCleared += 1;
      _confettiKey += 1;
      PlayBoxStorage.instance.setInt('${_gameId}_cleared', _mazesCleared);
      PlayBoxStorage.instance.addStars(
        _gameId,
        _difficulty == Difficulty.hard ? 3 : (_difficulty == Difficulty.normal ? 2 : 1),
      );
      SoundEngine.instance.playWin();
      setState(() {});
    }
  }

  void _showHint() {
    if (_won) return;
    // BFS shortest path from player to goal
    final queue = Queue<math.Point<int>>()..add(_player);
    final parent = <math.Point<int>, math.Point<int>?>{_player: null};

    while (queue.isNotEmpty) {
      final cur = queue.removeFirst();
      if (cur == _goal) break;
      for (final (dx, dy) in const [(0, -1), (1, 0), (0, 1), (-1, 0)]) {
        if (!_canStep(cur, dx, dy)) continue;
        final next = math.Point(cur.x + dx, cur.y + dy);
        if (!parent.containsKey(next)) {
          parent[next] = cur;
          queue.add(next);
        }
      }
    }

    final fullPath = <math.Point<int>>[];
    math.Point<int>? node = _goal;
    while (node != null && node != _player) {
      fullPath.add(node);
      node = parent[node];
    }
    final forward = fullPath.reversed.take(5).toList();
    SoundEngine.instance.playBonus();
    setState(() => _hintPath = forward);
  }

  void _handlePointerMove(Offset localPos, double boardSize) {
    if (_won) return;
    final cellSize = boardSize / _size;
    final tx = (localPos.dx / cellSize).floor().clamp(0, _size - 1);
    final ty = (localPos.dy / cellSize).floor().clamp(0, _size - 1);
    final target = math.Point(tx, ty);
    if (target == _player) return;

    final dx = target.x - _player.x;
    final dy = target.y - _player.y;
    if (dx.abs() + dy.abs() == 1 && _canStep(_player, dx, dy)) {
      _applyStep(target);
    } else if ((dx == 0 || dy == 0) && (dx.abs() + dy.abs() <= 4)) {
      // Allow smooth sliding along straight corridor segments
      final sx = dx.sign;
      final sy = dy.sign;
      var cur = _player;
      while (cur != target && _canStep(cur, sx, sy)) {
        cur = math.Point(cur.x + sx, cur.y + sy);
        _applyStep(cur);
        if (_won) break;
      }
    }
  }

  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) {
      _move(0, -1);
    } else if (k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.keyS) {
      _move(0, 1);
    } else if (k == LogicalKeyboardKey.arrowLeft ||
        k == LogicalKeyboardKey.keyA) {
      _move(-1, 0);
    } else if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.keyD) {
      _move(1, 0);
    } else if (k == LogicalKeyboardKey.enter && _won) {
      _generateMaze();
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: GameScaffold(
        title: 'Labyrint',
        accentColor: const Color(0xFF0096C7),
        darkBackground: _flashlightMode,
        onRestart: _generateMaze,
        trailing: [
          StatPill(
            icon: Icons.directions_walk_rounded,
            label: '$_steps',
            color: const Color(0xFF0096C7),
            dark: _flashlightMode,
          ),
          const SizedBox(width: 6),
          StatPill(
            icon: Icons.flag_rounded,
            label: '$_mazesCleared',
            color: AppTheme.sunny,
            dark: _flashlightMode,
          ),
        ],
        body: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DifficultyBar(
                        selected: _difficulty,
                        accentColor: const Color(0xFF0096C7),
                        dark: _flashlightMode,
                        labels: const {
                          Difficulty.easy: '9×9 (6+)',
                          Difficulty.normal: '14×14 (8+)',
                          Difficulty.hard: '19×19 (10+)',
                        },
                        onChanged: (d) {
                          _difficulty = d;
                          _generateMaze();
                        },
                      ),
                      FilterChip(
                        selected: _flashlightMode,
                        selectedColor: const Color(0xFFFFB703),
                        backgroundColor: _flashlightMode
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.white,
                        avatar: Icon(
                          Icons.flashlight_on_rounded,
                          size: 18,
                          color: _flashlightMode
                              ? const Color(0xFF13182B)
                              : AppTheme.ink,
                        ),
                        label: Text(
                          'Lommelygte',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: _flashlightMode
                                ? const Color(0xFF13182B)
                                : AppTheme.ink,
                          ),
                        ),
                        onSelected: (v) {
                          SoundEngine.instance.playClick();
                          setState(() => _flashlightMode = v);
                        },
                      ),
                      ActionChip(
                        backgroundColor: _flashlightMode
                            ? Colors.white.withValues(alpha: 0.14)
                            : Colors.white,
                        avatar: const Icon(
                          Icons.lightbulb_rounded,
                          size: 18,
                          color: AppTheme.sunny,
                        ),
                        label: Text(
                          'Hjælp',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color:
                                _flashlightMode ? Colors.white : AppTheme.ink,
                          ),
                        ),
                        onPressed: _showHint,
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
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final boardSize = constraints.maxWidth;
                            return GestureDetector(
                              onPanStart: (d) => _handlePointerMove(
                                d.localPosition,
                                boardSize,
                              ),
                              onPanUpdate: (d) => _handlePointerMove(
                                d.localPosition,
                                boardSize,
                              ),
                              onTapDown: (d) => _handlePointerMove(
                                d.localPosition,
                                boardSize,
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(22),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.12),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(22),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      CustomPaint(
                                        painter: _MazePainter(
                                          grid: _grid,
                                          sizeN: _size,
                                          player: _player,
                                          goal: _goal,
                                          visited: _visited,
                                          hintPath: _hintPath,
                                          flashlightMode: _flashlightMode,
                                        ),
                                      ),
                                      if (_won)
                                        Container(
                                          color: Colors.black
                                              .withValues(alpha: 0.56),
                                          child: Center(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Text(
                                                  '🏆 Skatten er fundet!',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 28,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  'Klaret på $_steps skridt',
                                                  style: const TextStyle(
                                                    color: Color(0xFFFFD166),
                                                    fontSize: 17,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                                const SizedBox(height: 18),
                                                ElevatedButton.icon(
                                                  onPressed: _generateMaze,
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor:
                                                        const Color(0xFF06D6A0),
                                                    foregroundColor:
                                                        Colors.white,
                                                  ),
                                                  icon: const Icon(
                                                      Icons.auto_awesome_rounded),
                                                  label:
                                                      const Text('Næste labyrint'),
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
                // Compact directional buttons for tapping
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _MazeDirBtn(
                        icon: Icons.arrow_back_rounded,
                        dark: _flashlightMode,
                        onTap: () => _move(-1, 0),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _MazeDirBtn(
                            icon: Icons.arrow_upward_rounded,
                            dark: _flashlightMode,
                            onTap: () => _move(0, -1),
                          ),
                          const SizedBox(height: 6),
                          _MazeDirBtn(
                            icon: Icons.arrow_downward_rounded,
                            dark: _flashlightMode,
                            onTap: () => _move(0, 1),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      _MazeDirBtn(
                        icon: Icons.arrow_forward_rounded,
                        dark: _flashlightMode,
                        onTap: () => _move(1, 0),
                      ),
                    ],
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

class _MazeDirBtn extends StatelessWidget {
  const _MazeDirBtn({
    required this.icon,
    required this.dark,
    required this.onTap,
  });

  final IconData icon;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: dark ? Colors.white.withValues(alpha: 0.14) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: dark ? 0 : 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 48,
          height: 40,
          child: Icon(
            icon,
            color: dark ? Colors.white : AppTheme.ink,
          ),
        ),
      ),
    );
  }
}

class _MazePainter extends CustomPainter {
  const _MazePainter({
    required this.grid,
    required this.sizeN,
    required this.player,
    required this.goal,
    required this.visited,
    required this.hintPath,
    required this.flashlightMode,
  });

  final List<List<_MazeCell>> grid;
  final int sizeN;
  final math.Point<int> player;
  final math.Point<int> goal;
  final Set<math.Point<int>> visited;
  final List<math.Point<int>> hintPath;
  final bool flashlightMode;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / sizeN;

    // Background floor
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color =
            flashlightMode ? const Color(0xFF1F2937) : const Color(0xFFFDF8F0),
    );

    // Visited breadcrumbs
    final trailPaint = Paint()
      ..color = flashlightMode
          ? const Color(0xFF38BDF8).withValues(alpha: 0.25)
          : const Color(0xFFBAE6FD).withValues(alpha: 0.65);
    for (final p in visited) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            p.x * cell + cell * 0.18,
            p.y * cell + cell * 0.18,
            cell * 0.64,
            cell * 0.64,
          ),
          Radius.circular(cell * 0.22),
        ),
        trailPaint,
      );
    }

    // Hint dots
    final hintPaint = Paint()..color = const Color(0xFFFFB703);
    for (final h in hintPath) {
      canvas.drawCircle(
        Offset((h.x + 0.5) * cell, (h.y + 0.5) * cell),
        cell * 0.18,
        hintPaint,
      );
    }

    // Goal star/treasure
    final goalCenter = Offset((goal.x + 0.5) * cell, (goal.y + 0.5) * cell);
    canvas.drawCircle(
      goalCenter,
      cell * 0.36,
      Paint()..color = const Color(0xFFFFD166).withValues(alpha: 0.38),
    );
    canvas.drawCircle(
      goalCenter,
      cell * 0.24,
      Paint()..color = const Color(0xFFFFB703),
    );

    // Maze walls
    final wallPaint = Paint()
      ..color =
          flashlightMode ? const Color(0xFF94A3B8) : const Color(0xFF2B2D42)
      ..strokeWidth = (cell * 0.13).clamp(2.0, 4.5)
      ..strokeCap = StrokeCap.round;

    for (var y = 0; y < sizeN; y++) {
      for (var x = 0; x < sizeN; x++) {
        final c = grid[y][x];
        final l = x * cell;
        final t = y * cell;
        final r = l + cell;
        final b = t + cell;
        if (c.top) canvas.drawLine(Offset(l, t), Offset(r, t), wallPaint);
        if (c.right) canvas.drawLine(Offset(r, t), Offset(r, b), wallPaint);
        if (c.bottom) canvas.drawLine(Offset(l, b), Offset(r, b), wallPaint);
        if (c.left) canvas.drawLine(Offset(l, t), Offset(l, b), wallPaint);
      }
    }

    // Explorer avatar
    final playerCenter =
        Offset((player.x + 0.5) * cell, (player.y + 0.5) * cell);
    canvas.drawCircle(
      playerCenter,
      cell * 0.34,
      Paint()..color = const Color(0xFFFF6B6B),
    );
    canvas.drawCircle(
      playerCenter,
      cell * 0.34,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // Cute eyes on explorer
    final eyePaint = Paint()..color = Colors.white;
    canvas.drawCircle(
      playerCenter + Offset(-cell * 0.09, -cell * 0.04),
      cell * 0.06,
      eyePaint,
    );
    canvas.drawCircle(
      playerCenter + Offset(cell * 0.09, -cell * 0.04),
      cell * 0.06,
      eyePaint,
    );

    // Optional Flashlight fog-of-war overlay
    if (flashlightMode) {
      final radius = cell * 3.1;
      final fogPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.transparent,
            const Color(0xFF0B1020).withValues(alpha: 0.72),
            const Color(0xFF0B1020).withValues(alpha: 0.96),
          ],
          stops: const [0.35, 0.78, 1.0],
        ).createShader(Rect.fromCircle(center: playerCenter, radius: radius));
      canvas.drawRect(Offset.zero & size, fogPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MazePainter oldDelegate) => true;
}
