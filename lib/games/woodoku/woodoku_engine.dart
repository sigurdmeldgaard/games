import 'dart:convert';
import 'dart:math' as math;

import '../../core/game_models.dart';

class GridCell {
  const GridCell(this.row, this.col);

  final int row;
  final int col;

  @override
  bool operator ==(Object other) =>
      other is GridCell && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => '($row,$col)';
}

class WoodokuPiece {
  const WoodokuPiece({
    required this.id,
    required this.cells,
    required this.tintIndex,
  });

  final String id;
  final List<GridCell> cells;
  final int tintIndex;

  int get width {
    var maxC = 0;
    for (final c in cells) {
      if (c.col > maxC) maxC = c.col;
    }
    return maxC + 1;
  }

  int get height {
    var maxR = 0;
    for (final c in cells) {
      if (c.row > maxR) maxR = c.row;
    }
    return maxR + 1;
  }

  int get blockCount => cells.length;

  Map<String, Object> toJson() => {
        'id': id,
        'tint': tintIndex,
      };
}

class WoodokuClearPreview {
  const WoodokuClearPreview({
    required this.rows,
    required this.cols,
    required this.boxes,
    required this.cells,
  });

  static const empty = WoodokuClearPreview(
    rows: [],
    cols: [],
    boxes: [],
    cells: {},
  );

  final List<int> rows;
  final List<int> cols;
  final List<int> boxes; // 0..8 where box = (r~/3)*3 + (c~/3)
  final Set<GridCell> cells;

  int get totalGroups => rows.length + cols.length + boxes.length;
  bool get hasClears => totalGroups > 0;
}

class WoodokuPlacementResult {
  const WoodokuPlacementResult({
    required this.placedCells,
    required this.clearPreview,
    required this.pointsEarned,
    required this.comboCount,
    required this.streakCount,
    required this.refilledTray,
    required this.isGameOver,
  });

  final List<GridCell> placedCells;
  final WoodokuClearPreview clearPreview;
  final int pointsEarned;
  final int comboCount;
  final int streakCount;
  final bool refilledTray;
  final bool isGameOver;
}

class WoodokuCatalog {
  WoodokuCatalog._();

  static final Map<String, List<GridCell>> _shapes = {
    // Singles & dominoes
    'dot': const [GridCell(0, 0)],
    'h2': const [GridCell(0, 0), GridCell(0, 1)],
    'v2': const [GridCell(0, 0), GridCell(1, 0)],

    // Bars (3, 4, 5)
    'h3': const [GridCell(0, 0), GridCell(0, 1), GridCell(0, 2)],
    'v3': const [GridCell(0, 0), GridCell(1, 0), GridCell(2, 0)],
    'h4': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(0, 2),
      GridCell(0, 3),
    ],
    'v4': const [
      GridCell(0, 0),
      GridCell(1, 0),
      GridCell(2, 0),
      GridCell(3, 0),
    ],
    'h5': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(0, 2),
      GridCell(0, 3),
      GridCell(0, 4),
    ],
    'v5': const [
      GridCell(0, 0),
      GridCell(1, 0),
      GridCell(2, 0),
      GridCell(3, 0),
      GridCell(4, 0),
    ],

    // Squares
    'sq2': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(1, 0),
      GridCell(1, 1),
    ],
    'sq3': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(0, 2),
      GridCell(1, 0),
      GridCell(1, 1),
      GridCell(1, 2),
      GridCell(2, 0),
      GridCell(2, 1),
      GridCell(2, 2),
    ],

    // Small 3-cell corners
    'c3_tl': const [GridCell(0, 0), GridCell(0, 1), GridCell(1, 0)],
    'c3_tr': const [GridCell(0, 0), GridCell(0, 1), GridCell(1, 1)],
    'c3_bl': const [GridCell(0, 0), GridCell(1, 0), GridCell(1, 1)],
    'c3_br': const [GridCell(0, 1), GridCell(1, 0), GridCell(1, 1)],

    // Big 5-cell corners
    'c5_tl': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(0, 2),
      GridCell(1, 0),
      GridCell(2, 0),
    ],
    'c5_tr': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(0, 2),
      GridCell(1, 2),
      GridCell(2, 2),
    ],
    'c5_bl': const [
      GridCell(0, 0),
      GridCell(1, 0),
      GridCell(2, 0),
      GridCell(2, 1),
      GridCell(2, 2),
    ],
    'c5_br': const [
      GridCell(0, 2),
      GridCell(1, 2),
      GridCell(2, 0),
      GridCell(2, 1),
      GridCell(2, 2),
    ],

    // T-shapes (4-cell)
    't_down': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(0, 2),
      GridCell(1, 1),
    ],
    't_up': const [
      GridCell(0, 1),
      GridCell(1, 0),
      GridCell(1, 1),
      GridCell(1, 2),
    ],
    't_right': const [
      GridCell(0, 0),
      GridCell(1, 0),
      GridCell(2, 0),
      GridCell(1, 1),
    ],
    't_left': const [
      GridCell(0, 1),
      GridCell(1, 0),
      GridCell(1, 1),
      GridCell(2, 1),
    ],

    // L/J tetrominoes (4-cell)
    'l4_a': const [
      GridCell(0, 0),
      GridCell(1, 0),
      GridCell(2, 0),
      GridCell(2, 1),
    ],
    'l4_b': const [
      GridCell(0, 1),
      GridCell(1, 1),
      GridCell(2, 1),
      GridCell(2, 0),
    ],
    'l4_c': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(0, 2),
      GridCell(1, 0),
    ],
    'l4_d': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(0, 2),
      GridCell(1, 2),
    ],

    // S/Z zigzags
    'z_h': const [
      GridCell(0, 0),
      GridCell(0, 1),
      GridCell(1, 1),
      GridCell(1, 2),
    ],
    's_h': const [
      GridCell(0, 1),
      GridCell(0, 2),
      GridCell(1, 0),
      GridCell(1, 1),
    ],
    'z_v': const [
      GridCell(0, 1),
      GridCell(1, 0),
      GridCell(1, 1),
      GridCell(2, 0),
    ],
    's_v': const [
      GridCell(0, 0),
      GridCell(1, 0),
      GridCell(1, 1),
      GridCell(2, 1),
    ],

    // Diagonals (classic Woodoku spice!)
    'diag2_a': const [GridCell(0, 0), GridCell(1, 1)],
    'diag2_b': const [GridCell(0, 1), GridCell(1, 0)],
    'diag3_a': const [GridCell(0, 0), GridCell(1, 1), GridCell(2, 2)],
    'diag3_b': const [GridCell(0, 2), GridCell(1, 1), GridCell(2, 0)],

    // Cross / Plus (5-cell, Hard)
    'plus': const [
      GridCell(0, 1),
      GridCell(1, 0),
      GridCell(1, 1),
      GridCell(1, 2),
      GridCell(2, 1),
    ],
  };

  static const List<String> easyIds = [
    'dot',
    'dot',
    'h2',
    'v2',
    'h3',
    'v3',
    'h4',
    'v4',
    'sq2',
    'sq2',
    'c3_tl',
    'c3_tr',
    'c3_bl',
    'c3_br',
    't_down',
    't_up',
    't_right',
    't_left',
    'l4_a',
    'l4_b',
  ];

  static const List<String> normalIds = [
    'dot',
    'h2',
    'v2',
    'h3',
    'v3',
    'h4',
    'v4',
    'h5',
    'v5',
    'sq2',
    'sq3',
    'c3_tl',
    'c3_tr',
    'c3_bl',
    'c3_br',
    'c5_tl',
    'c5_tr',
    'c5_bl',
    'c5_br',
    't_down',
    't_up',
    't_right',
    't_left',
    'l4_a',
    'l4_b',
    'l4_c',
    'l4_d',
    'z_h',
    's_h',
    'z_v',
    's_v',
    'diag2_a',
    'diag2_b',
  ];

  static const List<String> hardIds = [
    ...normalIds,
    'sq3',
    'h5',
    'v5',
    'diag3_a',
    'diag3_b',
    'plus',
    'c5_tl',
    'c5_br',
  ];

  static WoodokuPiece? byId(String id, {int tintIndex = 0}) {
    final cells = _shapes[id];
    if (cells == null) return null;
    return WoodokuPiece(id: id, cells: cells, tintIndex: tintIndex);
  }

  static List<String> idsFor(Difficulty difficulty) => switch (difficulty) {
        Difficulty.easy => easyIds,
        Difficulty.normal => normalIds,
        Difficulty.hard => hardIds,
      };
}

class WoodokuEngine {
  WoodokuEngine({
    Difficulty difficulty = Difficulty.normal,
    math.Random? random,
  })  : _difficulty = difficulty,
        _rng = random ?? math.Random() {
    reset(difficulty: difficulty);
  }

  static const int boardSize = 9;
  static const int traySize = 3;

  final math.Random _rng;
  Difficulty _difficulty;

  /// `0` means empty; `1..4` represents the wood block tint index + 1.
  late List<List<int>> _board;
  late List<WoodokuPiece?> _tray;
  late WoodokuPiece _nextPiece;
  final List<int> _slotVersions = [0, 0, 0];
  int _nextVersion = 0;

  int _score = 0;
  int _streak = 0;
  int _totalLinesCleared = 0;
  int _totalBoxesCleared = 0;
  bool _gameOver = false;

  Difficulty get difficulty => _difficulty;
  int get score => _score;
  int get streak => _streak;
  int get totalLinesCleared => _totalLinesCleared;
  int get totalBoxesCleared => _totalBoxesCleared;
  bool get isGameOver => _gameOver;
  List<WoodokuPiece?> get tray => List.unmodifiable(_tray);
  WoodokuPiece get nextPiece => _nextPiece;
  int slotVersion(int index) => _slotVersions[index];
  int get nextVersion => _nextVersion;

  int cellAt(int row, int col) => _board[row][col];

  void reset({Difficulty? difficulty}) {
    if (difficulty != null) _difficulty = difficulty;
    _board = List.generate(boardSize, (_) => List.filled(boardSize, 0));
    _score = 0;
    _streak = 0;
    _totalLinesCleared = 0;
    _totalBoxesCleared = 0;
    _gameOver = false;
    _tray = List.filled(traySize, null);
    _dealInitialTray();
  }

  /// Helper primarily for unit tests to inspect/setup custom board states.
  void loadCustomState({
    required List<List<int>> board,
    required List<WoodokuPiece?> tray,
    WoodokuPiece? nextPiece,
    int score = 0,
    int streak = 0,
  }) {
    assert(board.length == boardSize);
    _board = [
      for (final row in board) List<int>.of(row),
    ];
    _tray = List<WoodokuPiece?>.of(tray);
    _nextPiece = nextPiece ?? _drawRandomPiece();
    _score = score;
    _streak = streak;
    _gameOver = !hasAnyValidMove();
  }

  bool canPlace(WoodokuPiece piece, int anchorRow, int anchorCol) {
    for (final c in piece.cells) {
      final r = anchorRow + c.row;
      final col = anchorCol + c.col;
      if (r < 0 || r >= boardSize || col < 0 || col >= boardSize) {
        return false;
      }
      if (_board[r][col] != 0) {
        return false;
      }
    }
    return true;
  }

  bool canPlaceAnywhere(WoodokuPiece piece) {
    final maxR = boardSize - piece.height;
    final maxC = boardSize - piece.width;
    for (var r = 0; r <= maxR; r++) {
      for (var c = 0; c <= maxC; c++) {
        if (canPlace(piece, r, c)) return true;
      }
    }
    return false;
  }

  bool hasAnyValidMove() {
    for (final piece in _tray) {
      if (piece != null && canPlaceAnywhere(piece)) {
        return true;
      }
    }
    return false;
  }

  WoodokuClearPreview previewClears(
    WoodokuPiece piece,
    int anchorRow,
    int anchorCol,
  ) {
    if (!canPlace(piece, anchorRow, anchorCol)) {
      return WoodokuClearPreview.empty;
    }

    final placed = <GridCell>{
      for (final c in piece.cells) GridCell(anchorRow + c.row, anchorCol + c.col),
    };

    bool isFilled(int r, int c) =>
        _board[r][c] != 0 || placed.contains(GridCell(r, c));

    final fullRows = <int>[];
    for (var r = 0; r < boardSize; r++) {
      var full = true;
      for (var c = 0; c < boardSize; c++) {
        if (!isFilled(r, c)) {
          full = false;
          break;
        }
      }
      if (full) fullRows.add(r);
    }

    final fullCols = <int>[];
    for (var c = 0; c < boardSize; c++) {
      var full = true;
      for (var r = 0; r < boardSize; r++) {
        if (!isFilled(r, c)) {
          full = false;
          break;
        }
      }
      if (full) fullCols.add(c);
    }

    final fullBoxes = <int>[];
    for (var br = 0; br < 3; br++) {
      for (var bc = 0; bc < 3; bc++) {
        var full = true;
        for (var dr = 0; dr < 3 && full; dr++) {
          for (var dc = 0; dc < 3; dc++) {
            if (!isFilled(br * 3 + dr, bc * 3 + dc)) {
              full = false;
              break;
            }
          }
        }
        if (full) fullBoxes.add(br * 3 + bc);
      }
    }

    final cells = <GridCell>{};
    for (final r in fullRows) {
      for (var c = 0; c < boardSize; c++) {
        cells.add(GridCell(r, c));
      }
    }
    for (final c in fullCols) {
      for (var r = 0; r < boardSize; r++) {
        cells.add(GridCell(r, c));
      }
    }
    for (final box in fullBoxes) {
      final br = (box ~/ 3) * 3;
      final bc = (box % 3) * 3;
      for (var dr = 0; dr < 3; dr++) {
        for (var dc = 0; dc < 3; dc++) {
          cells.add(GridCell(br + dr, bc + dc));
        }
      }
    }

    return WoodokuClearPreview(
      rows: fullRows,
      cols: fullCols,
      boxes: fullBoxes,
      cells: cells,
    );
  }

  WoodokuPlacementResult? placePiece(
    int trayIndex,
    int anchorRow,
    int anchorCol,
  ) {
    if (_gameOver || trayIndex < 0 || trayIndex >= traySize) return null;
    final piece = _tray[trayIndex];
    if (piece == null || !canPlace(piece, anchorRow, anchorCol)) return null;

    final preview = previewClears(piece, anchorRow, anchorCol);
    final placedCells = <GridCell>[];
    final cellVal = (piece.tintIndex % 4) + 1;

    for (final c in piece.cells) {
      final r = anchorRow + c.row;
      final col = anchorCol + c.col;
      _board[r][col] = cellVal;
      placedCells.add(GridCell(r, col));
    }

    // Promote the previewed next piece directly into the played slot and
    // draw a fresh upcoming preview piece every turn.
    _tray[trayIndex] = _nextPiece;
    _slotVersions[trayIndex] += 1;

    // Clear all completed rows, columns, and 3x3 boxes simultaneously
    for (final cell in preview.cells) {
      _board[cell.row][cell.col] = 0;
    }

    final combo = preview.totalGroups;
    var earned = piece.blockCount;
    if (combo > 0) {
      _streak += 1;
      _totalLinesCleared += preview.rows.length + preview.cols.length;
      _totalBoxesCleared += preview.boxes.length;
      // Classic Woodoku-inspired rewarding combo & streak curve
      final comboBonus = combo * 18 + (combo > 1 ? (combo - 1) * 14 : 0);
      final streakBonus = _streak > 1 ? (_streak - 1) * 10 : 0;
      earned += comboBonus + streakBonus;
    } else {
      _streak = 0;
    }
    _score += earned;

    _nextPiece = _drawNextPiece();
    _nextVersion += 1;
    _gameOver = !hasAnyValidMove();

    return WoodokuPlacementResult(
      placedCells: placedCells,
      clearPreview: preview,
      pointsEarned: earned,
      comboCount: combo,
      streakCount: _streak,
      refilledTray: true,
      isGameOver: _gameOver,
    );
  }

  WoodokuPiece _drawRandomPiece() {
    final pool = WoodokuCatalog.idsFor(_difficulty);
    final id = pool[_rng.nextInt(pool.length)];
    final tint = _rng.nextInt(4);
    return WoodokuCatalog.byId(id, tintIndex: tint)!;
  }

  WoodokuPiece _drawNextPiece() {
    final candidate = _drawRandomPiece();
    if (_difficulty == Difficulty.easy && !canPlaceAnywhere(candidate)) {
      final pool = WoodokuCatalog.idsFor(_difficulty).toSet();
      final placeableIds = pool.where((id) {
        final piece = WoodokuCatalog.byId(id);
        return piece != null && canPlaceAnywhere(piece);
      }).toList();
      if (placeableIds.isNotEmpty) {
        final pick = placeableIds[_rng.nextInt(placeableIds.length)];
        return WoodokuCatalog.byId(pick, tintIndex: _rng.nextInt(4))!;
      }
    }
    return candidate;
  }

  void _dealInitialTray() {
    final dealt = List<WoodokuPiece>.generate(
      traySize,
      (_) => _drawRandomPiece(),
    );

    if (_difficulty != Difficulty.hard &&
        !dealt.any((p) => canPlaceAnywhere(p))) {
      final pool = WoodokuCatalog.idsFor(_difficulty).toSet();
      final placeableIds = pool.where((id) {
        final piece = WoodokuCatalog.byId(id);
        return piece != null && canPlaceAnywhere(piece);
      }).toList();
      if (placeableIds.isNotEmpty) {
        final pick = placeableIds[_rng.nextInt(placeableIds.length)];
        dealt[0] = WoodokuCatalog.byId(pick, tintIndex: _rng.nextInt(4))!;
      }
    }

    _tray = List<WoodokuPiece?>.of(dealt);
    for (var i = 0; i < traySize; i++) {
      _slotVersions[i] += 1;
    }
    _nextPiece = _drawNextPiece();
    _nextVersion += 1;
  }

  String serialize() {
    return jsonEncode({
      'difficulty': _difficulty.name,
      'board': _board,
      'tray': _tray.map((p) => p?.toJson()).toList(),
      'next': _nextPiece.toJson(),
      'score': _score,
      'streak': _streak,
      'lines': _totalLinesCleared,
      'boxes': _totalBoxesCleared,
    });
  }

  bool tryRestore(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final diffName = map['difficulty'] as String?;
      final diff = Difficulty.values.firstWhere(
        (d) => d.name == diffName,
        orElse: () => _difficulty,
      );
      final rawBoard = map['board'] as List<dynamic>;
      if (rawBoard.length != boardSize) return false;
      final restoredBoard = <List<int>>[];
      for (final row in rawBoard) {
        final rList = (row as List<dynamic>).map((e) => (e as num).toInt()).toList();
        if (rList.length != boardSize) return false;
        restoredBoard.add(rList);
      }
      final rawTray = map['tray'] as List<dynamic>;
      if (rawTray.length != traySize) return false;
      final restoredTray = <WoodokuPiece?>[];
      for (final item in rawTray) {
        if (item == null) {
          restoredTray.add(null);
        } else {
          final itemMap = item as Map<String, dynamic>;
          final piece = WoodokuCatalog.byId(
            itemMap['id'] as String,
            tintIndex: (itemMap['tint'] as num).toInt(),
          );
          if (piece == null) return false;
          restoredTray.add(piece);
        }
      }
      if (restoredTray.every((p) => p == null)) return false;

      _difficulty = diff;
      _board = restoredBoard;

      // Migrate older saves that had empty tray slots to always-full 3-piece tray
      for (var i = 0; i < traySize; i++) {
        restoredTray[i] ??= _drawRandomPiece();
        _slotVersions[i] += 1;
      }
      _tray = restoredTray;

      final rawNext = map['next'];
      if (rawNext is Map<String, dynamic>) {
        final next = WoodokuCatalog.byId(
          rawNext['id'] as String,
          tintIndex: (rawNext['tint'] as num).toInt(),
        );
        _nextPiece = next ?? _drawNextPiece();
      } else {
        _nextPiece = _drawNextPiece();
      }
      _nextVersion += 1;

      _score = (map['score'] as num?)?.toInt() ?? 0;
      _streak = (map['streak'] as num?)?.toInt() ?? 0;
      _totalLinesCleared = (map['lines'] as num?)?.toInt() ?? 0;
      _totalBoxesCleared = (map['boxes'] as num?)?.toInt() ?? 0;
      _gameOver = !hasAnyValidMove();
      return true;
    } catch (_) {
      return false;
    }
  }
}
