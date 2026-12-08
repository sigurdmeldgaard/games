import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/game_models.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/confetti_overlay.dart';
import '../../core/widgets/difficulty_bar.dart';
import '../../core/widgets/game_scaffold.dart';
import 'woodoku_engine.dart';

class WoodokuGame extends StatefulWidget {
  const WoodokuGame({super.key});

  @override
  State<WoodokuGame> createState() => _WoodokuGameState();
}

class _ClearingTile {
  const _ClearingTile({
    required this.row,
    required this.col,
    required this.tintValue,
  });

  final int row;
  final int col;
  final int tintValue;
}

class _FloatingCallout {
  const _FloatingCallout({
    required this.text,
    required this.subtext,
    required this.color,
  });

  final String text;
  final String? subtext;
  final Color color;
}

class _WoodokuGameState extends State<WoodokuGame>
    with TickerProviderStateMixin {
  static const _gameId = 'traedoku';
  static const _saveKey = 'traedoku_saved_state';

  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _boardKey = GlobalKey();

  late WoodokuEngine _engine;
  late final AnimationController _clearAnim;
  late final AnimationController _calloutAnim;
  late final AnimationController _pickupAnim;
  final ValueNotifier<Offset?> _dragPos = ValueNotifier<Offset?>(null);

  int _bestScore = 0;
  int _confettiKey = 0;

  // Dragging state
  int? _draggingIndex;
  bool _dragIsTouch = false;
  GridCell? _hoverAnchor;
  WoodokuClearPreview _hoverClearPreview = WoodokuClearPreview.empty;

  // Tap-to-place selection fallback
  int? _selectedTrayIndex;

  // Visual effects
  List<_ClearingTile> _clearingTiles = const [];
  _FloatingCallout? _callout;

  double _lastCellSize = 36.0;

  @override
  void initState() {
    super.initState();
    _bestScore = PlayBoxStorage.instance.getBestScore(_gameId);
    _engine = WoodokuEngine(difficulty: Difficulty.easy);

    final saved = PlayBoxStorage.instance.getString(_saveKey);
    if (saved != null && saved.isNotEmpty) {
      if (!_engine.tryRestore(saved) || _engine.isGameOver) {
        _engine.reset(difficulty: Difficulty.easy);
      }
    }

    _clearAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _clearingTiles = const []);
        }
      });

    _calloutAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _callout = null);
        }
      });

    _pickupAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
    );
  }

  @override
  void dispose() {
    _clearAnim.dispose();
    _calloutAnim.dispose();
    _pickupAnim.dispose();
    _dragPos.dispose();
    super.dispose();
  }

  void _startNewGame({Difficulty? difficulty}) {
    _dragPos.value = null;
    setState(() {
      _engine.reset(difficulty: difficulty ?? _engine.difficulty);
      _draggingIndex = null;
      _hoverAnchor = null;
      _hoverClearPreview = WoodokuClearPreview.empty;
      _selectedTrayIndex = null;
      _clearingTiles = const [];
      _callout = null;
    });
    _saveState();
  }

  void _saveState() {
    if (_engine.isGameOver) {
      PlayBoxStorage.instance.setString(_saveKey, '');
    } else {
      PlayBoxStorage.instance.setString(_saveKey, _engine.serialize());
    }
  }

  double get _dragLiftY => _dragIsTouch ? _lastCellSize * 2.15 : _lastCellSize * 0.15;

  void _beginDrag(int trayIndex, Offset globalPos, PointerDeviceKind? kind) {
    final piece = _engine.tray[trayIndex];
    if (piece == null || _engine.isGameOver) return;
    if (!_engine.canPlaceAnywhere(piece)) {
      SoundEngine.instance.playWrong();
      return;
    }
    SoundEngine.instance.playTone(
      260,
      duration: 0.055,
      wave: 'triangle',
      volume: 0.13,
      endFrequency: 340,
    );
    _dragIsTouch = kind == PointerDeviceKind.touch;
    _dragPos.value = globalPos;
    _pickupAnim.forward(from: 0);
    setState(() {
      _draggingIndex = trayIndex;
      _selectedTrayIndex = trayIndex;
    });
    _updateHoverFromGlobal(globalPos);
  }

  void _updateDrag(Offset globalPos) {
    if (_draggingIndex == null) return;
    // Update ValueNotifier directly for 60/120fps GPU-translated drag movement
    // without triggering full widget-tree rebuilds on every pixel!
    _dragPos.value = globalPos;
    _updateHoverFromGlobal(globalPos);
  }

  void _endDrag() {
    final idx = _draggingIndex;
    final anchor = _hoverAnchor;
    if (idx != null && anchor != null) {
      _commitPlacement(idx, anchor.row, anchor.col);
    }
    _dragPos.value = null;
    setState(() {
      _draggingIndex = null;
      _hoverAnchor = null;
      _hoverClearPreview = WoodokuClearPreview.empty;
    });
  }

  void _cancelDrag() {
    _dragPos.value = null;
    setState(() {
      _draggingIndex = null;
      _hoverAnchor = null;
      _hoverClearPreview = WoodokuClearPreview.empty;
    });
  }

  void _updateHoverFromGlobal(Offset globalPos) {
    final idx = _draggingIndex;
    if (idx == null) return;
    final piece = _engine.tray[idx];
    if (piece == null) return;

    final boardBox =
        _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (boardBox == null || !boardBox.hasSize) return;

    final boardSize = boardBox.size.width;
    final cellSize = boardSize / WoodokuEngine.boardSize;
    _lastCellSize = cellSize;

    final local = boardBox.globalToLocal(globalPos);
    final liftedCenter = Offset(local.dx, local.dy - _dragLiftY);
    final topLeft = liftedCenter -
        Offset(piece.width * cellSize * 0.5, piece.height * cellSize * 0.5);

    final rawCol = topLeft.dx / cellSize;
    final rawRow = topLeft.dy / cellSize;

    final best = _findSnappedAnchor(piece, rawRow, rawCol);
    final preview = best != null
        ? _engine.previewClears(piece, best.row, best.col)
        : WoodokuClearPreview.empty;

    if (best != _hoverAnchor ||
        preview.totalGroups != _hoverClearPreview.totalGroups) {
      setState(() {
        _hoverAnchor = best;
        _hoverClearPreview = preview;
      });
    }
  }

  GridCell? _findSnappedAnchor(
    WoodokuPiece piece,
    double rawRow,
    double rawCol,
  ) {
    final baseR = rawRow.round();
    final baseC = rawCol.round();

    // Exact nearest cell first
    if (_engine.canPlace(piece, baseR, baseC)) {
      return GridCell(baseR, baseC);
    }

    // Gentle magnetic snap within 0.55 cells if user is right next to a valid slot
    GridCell? best;
    double bestDistSq = 0.58 * 0.58;
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final r = baseR + dr;
        final c = baseC + dc;
        if (!_engine.canPlace(piece, r, c)) continue;
        final distSq = math.pow(r - rawRow, 2) + math.pow(c - rawCol, 2);
        if (distSq < bestDistSq) {
          bestDistSq = distSq.toDouble();
          best = GridCell(r, c);
        }
      }
    }
    return best;
  }

  void _onTapBoard(Offset localPos, double boardSize) {
    final idx = _selectedTrayIndex;
    if (idx == null || _engine.isGameOver) return;
    final piece = _engine.tray[idx];
    if (piece == null) return;

    final cellSize = boardSize / WoodokuEngine.boardSize;
    final tapCol = localPos.dx / cellSize;
    final tapRow = localPos.dy / cellSize;

    final rawRow = tapRow - piece.height * 0.5;
    final rawCol = tapCol - piece.width * 0.5;
    final snapped = _findSnappedAnchor(piece, rawRow, rawCol);
    if (snapped != null) {
      _commitPlacement(idx, snapped.row, snapped.col);
    } else {
      SoundEngine.instance.playWrong();
    }
  }

  void _commitPlacement(int trayIndex, int anchorRow, int anchorCol) {
    final piece = _engine.tray[trayIndex];
    if (piece == null) return;

    // Snapshot tint values of cells that will clear for pop animation
    final preview = _engine.previewClears(piece, anchorRow, anchorCol);
    final placedTint = (piece.tintIndex % 4) + 1;
    final tilesToAnimate = <_ClearingTile>[];
    if (preview.hasClears) {
      for (final c in preview.cells) {
        final existing = _engine.cellAt(c.row, c.col);
        tilesToAnimate.add(
          _ClearingTile(
            row: c.row,
            col: c.col,
            tintValue: existing != 0 ? existing : placedTint,
          ),
        );
      }
    }

    final result = _engine.placePiece(trayIndex, anchorRow, anchorCol);
    if (result == null) return;

    _selectedTrayIndex = null;

    // Best score & stars
    if (_engine.score > _bestScore) {
      _bestScore = _engine.score;
      PlayBoxStorage.instance.recordHighScore(_gameId, _bestScore);
    }

    if (result.comboCount > 0) {
      _clearingTiles = tilesToAnimate;
      _clearAnim.forward(from: 0);

      if (result.comboCount >= 2) {
        _confettiKey += 1;
        PlayBoxStorage.instance.addStars(_gameId, result.comboCount >= 3 ? 2 : 1);
        SoundEngine.instance.playWin();
      } else if (result.streakCount >= 2) {
        SoundEngine.instance.playBonus();
      } else {
        SoundEngine.instance.playMatch();
      }

      final label = switch (result.comboCount) {
        >= 4 => 'Mester-træk! ×${result.comboCount}',
        3 => 'Super Kombo ×3!',
        2 => 'Kombo ×2!',
        _ => result.streakCount >= 2
            ? 'Stime ×${result.streakCount}! 🔥'
            : '+${result.pointsEarned} point!',
      };
      final sub = result.comboCount >= 2 && result.streakCount >= 2
          ? 'Stime ×${result.streakCount} • +${result.pointsEarned}'
          : (result.comboCount >= 2 ? '+${result.pointsEarned} point' : null);

      _callout = _FloatingCallout(
        text: label,
        subtext: sub,
        color: result.comboCount >= 2
            ? const Color(0xFFFF9F1C)
            : const Color(0xFF06D6A0),
      );
      _calloutAnim.forward(from: 0);
    } else {
      // Crisp wooden thock sound on placement
      SoundEngine.instance.playTone(
        195,
        duration: 0.065,
        wave: 'triangle',
        volume: 0.16,
        endFrequency: 135,
      );
    }

    if (result.isGameOver) {
      if (_engine.score >= 120) {
        PlayBoxStorage.instance.addStars(_gameId, 1);
      }
      SoundEngine.instance.playGameOver();
    }

    _saveState();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Trædoku',
      accentColor: const Color(0xFFB4692E),
      onRestart: _startNewGame,
      trailing: [
        StatPill(
          icon: Icons.star_rounded,
          label: '${_engine.score}',
          color: AppTheme.sunny,
        ),
        const SizedBox(width: 6),
        StatPill(
          icon: Icons.emoji_events_rounded,
          label: '$_bestScore',
          color: const Color(0xFFB4692E),
        ),
      ],
      body: Stack(
        key: _stackKey,
        children: [
          Column(
            children: [
              // Difficulty bar + streak indicator
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DifficultyBar(
                      selected: _engine.difficulty,
                      accentColor: const Color(0xFFB4692E),
                      onChanged: (d) => _startNewGame(difficulty: d),
                    ),
                    if (_engine.streak >= 2)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3CD),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFFB703)),
                        ),
                        child: Text(
                          '🔥 Stime ×${_engine.streak}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF9A3412),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              // 9x9 Wooden Sudoku Grid
              Expanded(
                flex: 7,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final boardW = constraints.maxWidth;
                          _lastCellSize =
                              (boardW - 16) / WoodokuEngine.boardSize;
                          final ghostPiece = _draggingIndex != null
                              ? _engine.tray[_draggingIndex!]
                              : null;

                          return Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF8B5A2B), Color(0xFF5C3A1E)],
                              ),
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF5C3A1E)
                                      .withValues(alpha: 0.30),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(15),
                              child: GestureDetector(
                                onTapUp: (d) =>
                                    _onTapBoard(d.localPosition, boardW - 16),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    RepaintBoundary(
                                      child: AnimatedBuilder(
                                        animation: _clearAnim,
                                        builder: (context, _) {
                                          return CustomPaint(
                                            key: _boardKey,
                                            painter: _WoodokuBoardPainter(
                                              engine: _engine,
                                              ghostPiece: ghostPiece,
                                              ghostAnchor: _hoverAnchor,
                                              clearPreview: _hoverClearPreview,
                                              clearingTiles: _clearingTiles,
                                              clearProgress: _clearAnim.value,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    // Floating combo callout
                                    if (_callout != null)
                                      IgnorePointer(
                                        child: AnimatedBuilder(
                                          animation: _calloutAnim,
                                          builder: (context, _) {
                                            final t = _calloutAnim.value;
                                            final opacity = t < 0.15
                                                ? (t / 0.15)
                                                : (1.0 -
                                                    ((t - 0.55) / 0.45)
                                                        .clamp(0.0, 1.0));
                                            final dy = -48 * Curves.easeOut.transform(t);
                                            return Center(
                                              child: Transform.translate(
                                                offset: Offset(0, dy),
                                                child: Opacity(
                                                  opacity: opacity.clamp(0.0, 1.0),
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                      horizontal: 18,
                                                      vertical: 10,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: _callout!.color,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        20,
                                                      ),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: Colors.black
                                                              .withValues(
                                                            alpha: 0.25,
                                                          ),
                                                          blurRadius: 12,
                                                          offset:
                                                              const Offset(0, 4),
                                                        ),
                                                      ],
                                                    ),
                                                    child: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Text(
                                                          _callout!.text,
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 22,
                                                            fontWeight:
                                                                FontWeight.w900,
                                                          ),
                                                        ),
                                                        if (_callout!.subtext !=
                                                            null)
                                                          Text(
                                                            _callout!.subtext!,
                                                            style:
                                                                const TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontSize: 13,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    // Game Over overlay
                                    if (_engine.isGameOver)
                                      Container(
                                        color: const Color(0xFF2B1B10)
                                            .withValues(alpha: 0.78),
                                        child: Center(
                                          child: Container(
                                            margin: const EdgeInsets.all(20),
                                            padding: const EdgeInsets.all(24),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFF8EE),
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Text(
                                                  '🪵 Ikke mere plads!',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 24,
                                                    fontWeight: FontWeight.w900,
                                                    color: AppTheme.ink,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  'Point: ${_engine.score}  •  Rekord: $_bestScore',
                                                  style: const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w800,
                                                    color: Color(0xFFB4692E),
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  'Linjer: ${_engine.totalLinesCleared}  •  3×3 bokse: ${_engine.totalBoxesCleared}',
                                                  style: const TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.mutedInk,
                                                  ),
                                                ),
                                                const SizedBox(height: 18),
                                                ElevatedButton.icon(
                                                  onPressed: _startNewGame,
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                    backgroundColor:
                                                        const Color(0xFFB4692E),
                                                    foregroundColor:
                                                        Colors.white,
                                                  ),
                                                  icon: const Icon(
                                                    Icons.replay_rounded,
                                                  ),
                                                  label:
                                                      const Text('Spil igen'),
                                                ),
                                              ],
                                            ),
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
              const SizedBox(height: 8),
              // 3-Piece Wooden Tray + Next Piece Preview ("Næste")
              Expanded(
                flex: 3,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: Row(
                        children: [
                          // 3 playable pieces repository
                          Expanded(
                            flex: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF6E7CE),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: const Color(0xFFD6B98C),
                                  width: 2,
                                ),
                              ),
                              child: Row(
                                children: List.generate(WoodokuEngine.traySize, (i) {
                                  final piece = _engine.tray[i];
                                  final isDraggingThis = _draggingIndex == i;
                                  final isSelected = _selectedTrayIndex == i;
                                  final canFit = piece != null &&
                                      _engine.canPlaceAnywhere(piece);

                                  return Expanded(
                                    child: piece == null
                                        ? const SizedBox.expand()
                                        : Listener(
                                            key: ValueKey('tray_slot_$i'),
                                            behavior: HitTestBehavior.opaque,
                                            onPointerDown: (e) => _beginDrag(
                                              i,
                                              e.position,
                                              e.kind,
                                            ),
                                            onPointerMove: (e) =>
                                                _updateDrag(e.position),
                                            onPointerUp: (_) => _endDrag(),
                                            onPointerCancel: (_) =>
                                                _cancelDrag(),
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 140,
                                              ),
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isSelected &&
                                                        !isDraggingThis
                                                    ? const Color(0xFFFFD166)
                                                        .withValues(alpha: 0.35)
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                border: isSelected &&
                                                        !isDraggingThis
                                                    ? Border.all(
                                                        color: const Color(
                                                          0xFFB4692E,
                                                        ),
                                                        width: 2,
                                                      )
                                                    : null,
                                              ),
                                              child: Opacity(
                                                opacity: isDraggingThis
                                                    ? 0.15
                                                    : (canFit ? 1.0 : 0.35),
                                                child: Center(
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.all(6),
                                                    child: AnimatedSwitcher(
                                                      duration: const Duration(
                                                        milliseconds: 220,
                                                      ),
                                                      transitionBuilder: (
                                                        child,
                                                        anim,
                                                      ) {
                                                        return ScaleTransition(
                                                          scale: CurvedAnimation(
                                                            parent: anim,
                                                            curve: Curves
                                                                .easeOutBack,
                                                          ),
                                                          child: FadeTransition(
                                                            opacity: anim,
                                                            child: child,
                                                          ),
                                                        );
                                                      },
                                                      child: KeyedSubtree(
                                                        key: ValueKey(
                                                          'slot_${i}_${_engine.slotVersion(i)}',
                                                        ),
                                                        child:
                                                            _TrayPiecePreview(
                                                          piece: piece,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                  );
                                }),
                              ),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 3),
                            child: Icon(
                              Icons.arrow_back_rounded,
                              size: 18,
                              color: Color(0xFFB4692E),
                            ),
                          ),
                          // Upcoming next piece preview box
                          Expanded(
                            flex: 4,
                            child: Container(
                              key: const ValueKey('next_piece_preview'),
                              padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEBD6B3),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFFC5A06B),
                                  width: 2,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFB4692E)
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text(
                                      'Næste',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF7A441C),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Expanded(
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 220,
                                          ),
                                          transitionBuilder: (child, anim) {
                                            return ScaleTransition(
                                              scale: CurvedAnimation(
                                                parent: anim,
                                                curve: Curves.easeOutBack,
                                              ),
                                              child: FadeTransition(
                                                opacity: anim,
                                                child: child,
                                              ),
                                            );
                                          },
                                          child: KeyedSubtree(
                                            key: ValueKey(
                                              'next_${_engine.nextVersion}',
                                            ),
                                            child: _TrayPiecePreview(
                                              piece: _engine.nextPiece,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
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
            ],
          ),
          // Floating full-scale dragged wooden piece overlay (GPU-translated)
          if (_draggingIndex != null && _engine.tray[_draggingIndex!] != null)
            _buildDraggedPieceOverlay(),
          ConfettiOverlay(burstKey: _confettiKey),
        ],
      ),
    );
  }

  Widget _buildDraggedPieceOverlay() {
    final piece = _engine.tray[_draggingIndex!]!;
    final cell = _lastCellSize;
    final w = piece.width * cell;
    final h = piece.height * cell;

    final pieceWidget = RepaintBoundary(
      child: CustomPaint(
        size: Size(w, h),
        painter: _FloatingPiecePainter(
          piece: piece,
          cellSize: cell,
          glow: _hoverClearPreview.hasClears,
        ),
      ),
    );

    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: Listenable.merge([_dragPos, _pickupAnim]),
          child: pieceWidget,
          builder: (context, child) {
            final globalPos = _dragPos.value;
            final stackBox =
                _stackKey.currentContext?.findRenderObject() as RenderBox?;
            if (globalPos == null || stackBox == null) {
              return const SizedBox.shrink();
            }
            final local = stackBox.globalToLocal(globalPos);
            final t = Curves.easeOutCubic.transform(_pickupAnim.value);
            final lift = _dragLiftY * t;
            final scale = 0.68 + 0.32 * t;
            final tx = local.dx - w * 0.5;
            final ty = local.dy - lift - h * 0.5;

            return Align(
              alignment: Alignment.topLeft,
              child: Transform.translate(
                offset: Offset(tx, ty),
                child: Transform.scale(
                  scale: scale,
                  child: child,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TrayPiecePreview extends StatelessWidget {
  const _TrayPiecePreview({required this.piece});

  final WoodokuPiece piece;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxDim = math.max(piece.width, piece.height);
        final cellByW = constraints.maxWidth / math.max(3, maxDim);
        final cellByH = constraints.maxHeight / math.max(3, maxDim);
        final cell = math.min(cellByW, cellByH).clamp(11.0, 26.0);
        return CustomPaint(
          size: Size(piece.width * cell, piece.height * cell),
          painter: _FloatingPiecePainter(
            piece: piece,
            cellSize: cell,
            glow: false,
            shadow: false,
          ),
        );
      },
    );
  }
}

class _WoodPalette {
  static const List<(Color base, Color light, Color dark)> tones = [
    (Color(0xFFC87A3B), Color(0xFFE3A262), Color(0xFF945322)), // Warm Oak
    (Color(0xFFA85B2A), Color(0xFFC87D49), Color(0xFF763B16)), // Rich Walnut
    (Color(0xFFD69044), Color(0xFFEFB66D), Color(0xFFA36423)), // Golden Maple
    (Color(0xFF9E4B28), Color(0xFFC26C44), Color(0xFF6E2E14)), // Cherry Cedar
  ];

  static void drawWoodTile(
    Canvas canvas,
    Rect rect,
    int tintValue, {
    double opacity = 1.0,
    bool goldenGlow = false,
  }) {
    final (base, light, dark) = tones[(tintValue - 1).abs() % tones.length];
    final inset = rect.deflate(1.3);
    final radius = Radius.circular((inset.width * 0.18).clamp(3.0, 8.0));
    final rrect = RRect.fromRectAndRadius(inset, radius);

    // Base fill
    final fillColor = goldenGlow
        ? Color.lerp(base, const Color(0xFFFFCA3A), 0.55)!
        : base;
    canvas.drawRRect(
      rrect,
      Paint()..color = fillColor.withValues(alpha: opacity),
    );

    // Top-left glossy bevel
    final topBevel = Rect.fromLTWH(
      inset.left + 2,
      inset.top + 2,
      inset.width - 4,
      inset.height * 0.30,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(topBevel, Radius.circular(radius.x * 0.6)),
      Paint()
        ..color = (goldenGlow ? Colors.white : light)
            .withValues(alpha: 0.42 * opacity),
    );

    // Subtle wood grain streaks
    final grainPaint = Paint()
      ..color = dark.withValues(alpha: 0.16 * opacity)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(inset.left + inset.width * 0.18, inset.top + inset.height * 0.52),
      Offset(inset.right - inset.width * 0.18, inset.top + inset.height * 0.48),
      grainPaint,
    );
    canvas.drawLine(
      Offset(inset.left + inset.width * 0.24, inset.top + inset.height * 0.72),
      Offset(inset.right - inset.width * 0.22, inset.top + inset.height * 0.70),
      grainPaint,
    );

    // Crisp outer wooden bevel stroke
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = (goldenGlow ? const Color(0xFFFFF3B0) : dark)
            .withValues(alpha: (goldenGlow ? 0.95 : 0.65) * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = goldenGlow ? 2.2 : 1.4,
    );
  }
}

class _FloatingPiecePainter extends CustomPainter {
  const _FloatingPiecePainter({
    required this.piece,
    required this.cellSize,
    required this.glow,
    this.shadow = true,
  });

  final WoodokuPiece piece;
  final double cellSize;
  final bool glow;
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final tintVal = (piece.tintIndex % 4) + 1;
    for (final c in piece.cells) {
      final rect = Rect.fromLTWH(
        c.col * cellSize,
        c.row * cellSize,
        cellSize,
        cellSize,
      );
      if (shadow) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(1.5).shift(const Offset(0, 5)),
            const Radius.circular(6),
          ),
          Paint()..color = Colors.black.withValues(alpha: 0.24),
        );
      }
      _WoodPalette.drawWoodTile(canvas, rect, tintVal, goldenGlow: glow);
    }
  }

  @override
  bool shouldRepaint(covariant _FloatingPiecePainter oldDelegate) =>
      oldDelegate.piece != piece ||
      oldDelegate.cellSize != cellSize ||
      oldDelegate.glow != glow;
}

class _WoodokuBoardPainter extends CustomPainter {
  const _WoodokuBoardPainter({
    required this.engine,
    required this.ghostPiece,
    required this.ghostAnchor,
    required this.clearPreview,
    required this.clearingTiles,
    required this.clearProgress,
  });

  final WoodokuEngine engine;
  final WoodokuPiece? ghostPiece;
  final GridCell? ghostAnchor;
  final WoodokuClearPreview clearPreview;
  final List<_ClearingTile> clearingTiles;
  final double clearProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / WoodokuEngine.boardSize;

    // 1. Alternating 3x3 wooden sub-box backgrounds
    final lightBox = Paint()..color = const Color(0xFFF6E7C8);
    final darkBox = Paint()..color = const Color(0xFFE7CE9F);

    for (var r = 0; r < WoodokuEngine.boardSize; r++) {
      for (var c = 0; c < WoodokuEngine.boardSize; c++) {
        final boxIdx = (r ~/ 3) + (c ~/ 3);
        final rect = Rect.fromLTWH(c * cell, r * cell, cell + 0.4, cell + 0.4);
        canvas.drawRect(rect, boxIdx.isEven ? lightBox : darkBox);
      }
    }

    // 2. Thin cell gridlines & bold 3x3 sub-box dividers
    final thinGrid = Paint()
      ..color = const Color(0xFFCBB082)
      ..strokeWidth = 1.0;
    final boldGrid = Paint()
      ..color = const Color(0xFF9C7245)
      ..strokeWidth = 2.4;

    for (var i = 1; i < WoodokuEngine.boardSize; i++) {
      final pos = i * cell;
      final paint = i % 3 == 0 ? boldGrid : thinGrid;
      canvas.drawLine(Offset(pos, 0), Offset(pos, size.height), paint);
      canvas.drawLine(Offset(0, pos), Offset(size.width, pos), paint);
    }

    // 3. Highlight cells about to clear on hover
    if (clearPreview.hasClears) {
      final glowFill = Paint()
        ..color = const Color(0xFFFFD166).withValues(alpha: 0.45);
      for (final cellCoord in clearPreview.cells) {
        canvas.drawRect(
          Rect.fromLTWH(cellCoord.col * cell, cellCoord.row * cell, cell, cell),
          glowFill,
        );
      }
    }

    // 4. Existing placed wooden blocks
    for (var r = 0; r < WoodokuEngine.boardSize; r++) {
      for (var c = 0; c < WoodokuEngine.boardSize; c++) {
        final v = engine.cellAt(r, c);
        if (v == 0) continue;
        final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell);
        final willClear = clearPreview.cells.contains(GridCell(r, c));
        _WoodPalette.drawWoodTile(
          canvas,
          rect,
          v,
          goldenGlow: willClear,
        );
      }
    }

    // 5. Ghost placement preview
    if (ghostPiece != null && ghostAnchor != null) {
      final tintVal = (ghostPiece!.tintIndex % 4) + 1;
      for (final offset in ghostPiece!.cells) {
        final r = ghostAnchor!.row + offset.row;
        final c = ghostAnchor!.col + offset.col;
        final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell);
        _WoodPalette.drawWoodTile(
          canvas,
          rect,
          tintVal,
          opacity: 0.52,
          goldenGlow: clearPreview.hasClears,
        );
      }
    }

    // 6. Pop-and-sparkle clearing tiles animation
    if (clearingTiles.isNotEmpty && clearProgress < 1.0) {
      final ease = Curves.easeInBack.transform(clearProgress);
      final scale = (1.0 - ease * 0.95).clamp(0.05, 1.0);
      final fade = (1.0 - clearProgress).clamp(0.0, 1.0);

      for (final tile in clearingTiles) {
        final center = Offset((tile.col + 0.5) * cell, (tile.row + 0.5) * cell);
        final rect = Rect.fromCenter(
          center: center,
          width: cell * scale,
          height: cell * scale,
        );
        _WoodPalette.drawWoodTile(
          canvas,
          rect,
          tile.tintValue,
          opacity: fade,
          goldenGlow: true,
        );
        // Sparkle burst ring
        canvas.drawCircle(
          center,
          cell * (0.25 + clearProgress * 0.4),
          Paint()
            ..color = const Color(0xFFFFD166).withValues(alpha: fade * 0.5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WoodokuBoardPainter oldDelegate) => true;
}
