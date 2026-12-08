import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:playbox/core/game_models.dart';
import 'package:playbox/games/woodoku/woodoku_engine.dart';
import 'package:playbox/games/woodoku/woodoku_game.dart';

void main() {
  group('WoodokuEngine', () {
    test('all difficulty catalogs reference valid shapes', () {
      for (final diff in Difficulty.values) {
        final ids = WoodokuCatalog.idsFor(diff);
        expect(ids, isNotEmpty);
        for (final id in ids) {
          final piece = WoodokuCatalog.byId(id);
          expect(piece, isNotNull, reason: 'Missing shape $id');
          expect(piece!.cells, isNotEmpty);
          expect(piece.width, inInclusiveRange(1, 5));
          expect(piece.height, inInclusiveRange(1, 5));
        }
      }
    });

    test('validates bounds and overlapping cells accurately', () {
      final engine = WoodokuEngine(random: math.Random(1));
      final h3 = WoodokuCatalog.byId('h3')!;

      expect(engine.canPlace(h3, 0, 0), isTrue);
      expect(engine.canPlace(h3, 0, 6), isTrue);
      expect(engine.canPlace(h3, 0, 7), isFalse); // out of bounds right
      expect(engine.canPlace(h3, -1, 0), isFalse);
      expect(engine.canPlace(h3, 9, 0), isFalse);

      final board = List.generate(9, (_) => List.filled(9, 0));
      board[0][2] = 1;
      engine.loadCustomState(board: board, tray: [h3, null, null]);
      expect(engine.canPlace(h3, 0, 0), isFalse); // overlaps (0,2)
      expect(engine.canPlace(h3, 0, 3), isTrue);
    });

    test('clears full row, full column, and full 3x3 box simultaneously', () {
      final engine = WoodokuEngine(random: math.Random(2));
      final board = List.generate(9, (_) => List.filled(9, 0));

      // Fill row 1 except (1,1)
      for (var c = 0; c < 9; c++) {
        if (c != 1) board[1][c] = 1;
      }
      // Fill col 1 except (1,1)
      for (var r = 0; r < 9; r++) {
        if (r != 1) board[r][1] = 2;
      }
      // Fill top-left 3x3 box except (1,1)
      for (var r = 0; r < 3; r++) {
        for (var c = 0; c < 3; c++) {
          if (r != 1 || c != 1) board[r][c] = 3;
        }
      }

      final dot = WoodokuCatalog.byId('dot', tintIndex: 0)!;
      engine.loadCustomState(board: board, tray: [dot, dot, dot]);

      final preview = engine.previewClears(dot, 1, 1);
      expect(preview.rows, [1]);
      expect(preview.cols, [1]);
      expect(preview.boxes, [0]);
      expect(preview.totalGroups, 3);

      final res = engine.placePiece(0, 1, 1);
      expect(res, isNotNull);
      expect(res!.comboCount, 3);
      expect(res.streakCount, 1);
      expect(res.pointsEarned, greaterThan(50));
      expect(engine.totalLinesCleared, 2);
      expect(engine.totalBoxesCleared, 1);

      // Entire board should now be empty!
      for (var r = 0; r < 9; r++) {
        for (var c = 0; c < 9; c++) {
          expect(engine.cellAt(r, c), 0, reason: 'Cell ($r,$c) not cleared');
        }
      }
    });

    test('tracks streak bonus across consecutive clears and resets on miss', () {
      final engine = WoodokuEngine(random: math.Random(3));
      final board = List.generate(9, (_) => List.filled(9, 0));
      // Row 0 missing (0,0); Row 2 missing (2,0)
      for (var c = 1; c < 9; c++) {
        board[0][c] = 1;
        board[2][c] = 1;
      }
      final dot = WoodokuCatalog.byId('dot')!;
      engine.loadCustomState(board: board, tray: [dot, dot, dot]);

      final r1 = engine.placePiece(0, 0, 0)!;
      expect(r1.streakCount, 1);

      final r2 = engine.placePiece(1, 2, 0)!;
      expect(r2.streakCount, 2);
      expect(r2.pointsEarned, greaterThan(r1.pointsEarned));

      // Non-clearing move resets streak
      final r3 = engine.placePiece(2, 5, 5)!;
      expect(r3.streakCount, 0);
      expect(r3.refilledTray, isTrue);
      expect(engine.tray.every((p) => p != null), isTrue);
    });

    test('detects game over when no tray piece fits', () {
      final engine = WoodokuEngine(random: math.Random(4));
      // Checkerboard full enough that 2x2 cannot fit anywhere
      final board = List.generate(
        9,
        (r) => List.generate(9, (c) => (r + c).isEven ? 1 : 0),
      );
      final sq2 = WoodokuCatalog.byId('sq2')!;
      engine.loadCustomState(board: board, tray: [sq2, null, null]);

      expect(engine.canPlaceAnywhere(sq2), isFalse);
      expect(engine.hasAnyValidMove(), isFalse);
      expect(engine.isGameOver, isTrue);
    });

    test('serializes and restores board, tray, and score faithfully', () {
      final engine = WoodokuEngine(difficulty: Difficulty.normal, random: math.Random(7));
      final first = engine.tray[0]!;
      // Find first valid spot and place it
      var placed = false;
      for (var r = 0; r < 9 && !placed; r++) {
        for (var c = 0; c < 9 && !placed; c++) {
          if (engine.canPlace(first, r, c)) {
            engine.placePiece(0, r, c);
            placed = true;
          }
        }
      }
      expect(placed, isTrue);

      final encoded = engine.serialize();
      final restored = WoodokuEngine(random: math.Random(99));
      expect(restored.tryRestore(encoded), isTrue);
      expect(restored.score, engine.score);
      expect(restored.difficulty, engine.difficulty);
      expect(restored.tray[0], isNull);
      expect(restored.tray[1]?.id, engine.tray[1]?.id);
      for (var r = 0; r < 9; r++) {
        for (var c = 0; c < 9; c++) {
          expect(restored.cellAt(r, c), engine.cellAt(r, c));
        }
      }
    });
  });

  group('WoodokuGame Widget', () {
    testWidgets('renders cleanly across phone, tablet, and landscape viewports',
        (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final size in const [
        Size(390, 844),
        Size(900, 900),
        Size(1024, 650),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(const MaterialApp(home: WoodokuGame()));
        await tester.pumpAndSettle();
        expect(find.text('Trædoku'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow/error at ${size.width}x${size.height}',
        );
      }
    });

    testWidgets('supports tap-to-select and tap-board placement plus difficulty switch',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: WoodokuGame()));
      await tester.pumpAndSettle();

      // Switch to Mellem (8+)
      await tester.tap(find.text('Mellem (8+)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Tap first tray slot area (bottom third of screen, left slot)
      await tester.tapAt(const Offset(150, 770));
      await tester.pump();

      // Tap center of 9x9 board to place the selected piece
      await tester.tapAt(const Offset(300, 360));
      await tester.pumpAndSettle();

      // Score should now be > 0 (not '0' in both pills)
      expect(find.text('0'), isNot(findsNWidgets(2)));
    });

    testWidgets('supports full pointer drag-and-drop placement and restart',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: WoodokuGame()));
      await tester.pumpAndSettle();

      // Start fresh via Restart icon
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pumpAndSettle();

      // Drag center tray piece onto center of 9x9 board
      final gesture = await tester.startGesture(const Offset(300, 770));
      await tester.pump();
      await gesture.moveTo(const Offset(300, 360));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Score increased from 0 after valid drag drop
      expect(find.text('0'), isNot(findsNWidgets(2)));

      // Dragging an empty drop off-board does not throw
      final badGesture = await tester.startGesture(const Offset(150, 770));
      await tester.pump();
      await badGesture.moveTo(const Offset(10, 10));
      await tester.pump();
      await badGesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Restart resets score back to 0
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pumpAndSettle();
      expect(find.text('0'), findsAtLeastNWidgets(1));
    });
  });
}
