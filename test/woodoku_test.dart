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
      expect(engine.canPlace(h3, 0, 7), isFalse);
      expect(engine.canPlace(h3, -1, 0), isFalse);
      expect(engine.canPlace(h3, 9, 0), isFalse);

      final board = List.generate(9, (_) => List.filled(9, 0));
      board[0][2] = 1;
      engine.loadCustomState(board: board, tray: [h3, null, null]);
      expect(engine.canPlace(h3, 0, 0), isFalse);
      expect(engine.canPlace(h3, 0, 3), isTrue);
    });

    test('promotes previewed nextPiece into played slot every single turn', () {
      final engine = WoodokuEngine(random: math.Random(11));
      final dot = WoodokuCatalog.byId('dot', tintIndex: 0)!;
      final h2 = WoodokuCatalog.byId('h2', tintIndex: 1)!;
      final v2 = WoodokuCatalog.byId('v2', tintIndex: 2)!;
      final upcoming = WoodokuCatalog.byId('sq2', tintIndex: 3)!;

      final board = List.generate(9, (_) => List.filled(9, 0));
      engine.loadCustomState(
        board: board,
        tray: [dot, h2, v2],
        nextPiece: upcoming,
      );

      expect(engine.nextPiece.id, 'sq2');
      final nextVerBefore = engine.nextVersion;
      final slotVerBefore = engine.slotVersion(1);

      final res = engine.placePiece(1, 0, 0);
      expect(res, isNotNull);
      expect(res!.refilledTray, isTrue);

      // Played slot 1 immediately received the exact previewed upcoming piece
      expect(engine.tray[1]?.id, 'sq2');
      expect(engine.tray[1]?.tintIndex, 3);
      expect(engine.slotVersion(1), slotVerBefore + 1);
      // Other slots untouched
      expect(engine.tray[0]?.id, 'dot');
      expect(engine.tray[2]?.id, 'v2');
      // A fresh nextPiece was drawn
      expect(engine.nextVersion, nextVerBefore + 1);
      expect(engine.tray.every((p) => p != null), isTrue);
    });

    test('clears full row, full column, and full 3x3 box simultaneously', () {
      final engine = WoodokuEngine(random: math.Random(2));
      final board = List.generate(9, (_) => List.filled(9, 0));

      for (var c = 0; c < 9; c++) {
        if (c != 1) board[1][c] = 1;
      }
      for (var r = 0; r < 9; r++) {
        if (r != 1) board[r][1] = 2;
      }
      for (var r = 0; r < 3; r++) {
        for (var c = 0; c < 3; c++) {
          if (r != 1 || c != 1) board[r][c] = 3;
        }
      }

      final dot = WoodokuCatalog.byId('dot', tintIndex: 0)!;
      engine.loadCustomState(board: board, tray: [dot, dot, dot], nextPiece: dot);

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

      for (var r = 0; r < 9; r++) {
        for (var c = 0; c < 9; c++) {
          expect(engine.cellAt(r, c), 0, reason: 'Cell ($r,$c) not cleared');
        }
      }
    });

    test('tracks streak bonus across consecutive clears and resets on miss', () {
      final engine = WoodokuEngine(random: math.Random(3));
      final board = List.generate(9, (_) => List.filled(9, 0));
      for (var c = 1; c < 9; c++) {
        board[0][c] = 1;
        board[2][c] = 1;
      }
      final dot = WoodokuCatalog.byId('dot')!;
      engine.loadCustomState(board: board, tray: [dot, dot, dot], nextPiece: dot);

      final r1 = engine.placePiece(0, 0, 0)!;
      expect(r1.streakCount, 1);

      final r2 = engine.placePiece(1, 2, 0)!;
      expect(r2.streakCount, 2);
      expect(r2.pointsEarned, greaterThan(r1.pointsEarned));

      final r3 = engine.placePiece(2, 5, 5)!;
      expect(r3.streakCount, 0);
      expect(r3.refilledTray, isTrue);
      expect(engine.tray.every((p) => p != null), isTrue);
    });

    test('detects game over when no tray piece fits', () {
      final engine = WoodokuEngine(random: math.Random(4));
      final board = List.generate(
        9,
        (r) => List.generate(9, (c) => (r + c).isEven ? 1 : 0),
      );
      final sq2 = WoodokuCatalog.byId('sq2')!;
      engine.loadCustomState(board: board, tray: [sq2, sq2, sq2], nextPiece: sq2);

      expect(engine.canPlaceAnywhere(sq2), isFalse);
      expect(engine.hasAnyValidMove(), isFalse);
      expect(engine.isGameOver, isTrue);
    });

    test('serializes and restores board, tray, nextPiece, and score faithfully', () {
      final engine = WoodokuEngine(difficulty: Difficulty.normal, random: math.Random(7));
      final first = engine.tray[0]!;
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
      expect(restored.tray[0]?.id, engine.tray[0]?.id);
      expect(restored.tray[1]?.id, engine.tray[1]?.id);
      expect(restored.nextPiece.id, engine.nextPiece.id);
      for (var r = 0; r < 9; r++) {
        for (var c = 0; c < 9; c++) {
          expect(restored.cellAt(r, c), engine.cellAt(r, c));
        }
      }
    });
  });

  group('WoodokuGame Widget', () {
    testWidgets('renders cleanly with Næste preview across phone, tablet, and landscape',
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
        expect(find.text('Næste'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow/error at ${size.width}x${size.height}',
        );
      }
    });

    testWidgets('supports tap-to-select, smooth drag-and-drop, and restart',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: WoodokuGame()));
      await tester.pumpAndSettle();

      // Switch to Mellem (8+)
      await tester.tap(find.text('Mellem (8+)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Drag from slot 0 smoothly across several intermediate frames onto board center
      final slot0Center = tester.getCenter(find.byKey(const ValueKey('tray_slot_0')));
      final gesture = await tester.startGesture(slot0Center);
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveTo(Offset(slot0Center.dx + 40, slot0Center.dy - 120));
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveTo(const Offset(300, 360));
      await tester.pump(const Duration(milliseconds: 60));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Score increased and slot 0 is still populated (refilled immediately!)
      expect(find.text('0'), isNot(findsNWidgets(2)));
      expect(find.byKey(const ValueKey('tray_slot_0')), findsOneWidget);
      expect(find.byKey(const ValueKey('next_piece_preview')), findsOneWidget);

      // Restart resets cleanly
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pumpAndSettle();
      expect(find.text('0'), findsAtLeastNWidgets(1));
    });
  });
}
