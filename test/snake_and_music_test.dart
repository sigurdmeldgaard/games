import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:playbox/games/music_pad/music_pad_game.dart';
import 'package:playbox/games/snake/snake_game.dart';

void main() {
  group('SnakeGame hold-and-move & bonus treats', () {
    testWidgets('responds cleanly to continuous hold-down pointer steering', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(420, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: SnakeGame()));
      await tester.pump();

      final board = find.byKey(const ValueKey('snake_board_listener'));
      expect(board, findsOneWidget);
      final center = tester.getCenter(board);

      // Hold finger down and trace continuous turns: down -> left -> up -> right
      final g = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 50));
      await g.moveTo(center + const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 220));
      await g.moveTo(center + const Offset(-35, 30));
      await tester.pump(const Duration(milliseconds: 220));
      await g.moveTo(center + const Offset(-35, -10));
      await tester.pump(const Duration(milliseconds: 220));
      await g.moveTo(center + const Offset(20, -10));
      await tester.pump(const Duration(milliseconds: 220));
      await g.up();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
    });
  });

  group('MusicPadGame instruments & Melodi-ekko lives', () {
    testWidgets('supports all 8 instruments and Melodi-ekko lives UI', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(900, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: MusicPadGame()));
      await tester.pumpAndSettle();

      // Switch through instruments
      for (final inst in [
        'piano',
        'chime',
        'synth',
        'guitar',
        'flute',
        'arcade',
        'boing',
        'xylophone',
      ]) {
        final finder = find.byKey(ValueKey('inst_$inst'));
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pump(const Duration(milliseconds: 300));
      }

      // Switch to Melodi-ekko mode — shows 3 starting lives!
      await tester.tap(find.text('Melodi-ekko'));
      await tester.pumpAndSettle();
      expect(find.text('3'), findsOneWidget);
      expect(find.byIcon(Icons.favorite_rounded), findsAtLeastNWidgets(3));

      // Start round and let initial demo finish cleanly
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 1200));
      expect(tester.takeException(), isNull);
    });
  });
}
