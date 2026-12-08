import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:playbox/core/storage.dart';
import 'package:playbox/games/game_registry.dart';
import 'package:playbox/main.dart';

void main() {
  testWidgets('Home screen lists all 8 games and filters by category', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1024, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const PlayBoxApp());
    await tester.pumpAndSettle();

    expect(find.text('PlayBox Arcade'), findsOneWidget);
    for (final game in GameRegistry.games) {
      expect(find.text(game.title), findsOneWidget);
    }

    // Filter to Puzzles
    await tester.tap(find.text('Puzzles'));
    await tester.pumpAndSettle();
    expect(find.text('Memory Match'), findsOneWidget);
    expect(find.text('Maze Explorer'), findsOneWidget);
    expect(find.text('Brick Breaker'), findsNothing);

    // Filter back to All Games
    await tester.tap(find.text('All Games'));
    await tester.pumpAndSettle();
    expect(find.text('Brick Breaker'), findsOneWidget);
  });

  testWidgets('Every mini-game launches cleanly on phone and tablet sizes', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final size in const [Size(390, 844), Size(900, 900)]) {
      await tester.binding.setSurfaceSize(size);
      for (final game in GameRegistry.games) {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(builder: game.builder),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.takeException(),
          isNull,
          reason: '${game.id} threw on ${size.width}x${size.height}',
        );
      }
    }
  });

  test('PlayBoxStorage tracks best scores and stars', () {
    final storage = PlayBoxStorage.instance;
    expect(storage.recordHighScore('test_game', 50), isTrue);
    expect(storage.recordHighScore('test_game', 30), isFalse);
    expect(storage.getBestScore('test_game'), 50);

    final before = storage.getStars('test_game');
    storage.addStars('test_game', 3);
    expect(storage.getStars('test_game'), before + 3);
  });
}
