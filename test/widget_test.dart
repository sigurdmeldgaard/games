import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:playbox/core/storage.dart';
import 'package:playbox/games/game_registry.dart';
import 'package:playbox/main.dart';

void main() {
  testWidgets('Home screen lists all 12 Danish games and filters by category', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1024, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const PlayBoxApp());
    await tester.pumpAndSettle();

    expect(find.text('SpilleKassen'), findsOneWidget);
    for (final game in GameRegistry.games) {
      expect(find.text(game.title), findsOneWidget);
    }

    // Filter to Hjernegymnastik
    await tester.tap(find.text('Hjernegymnastik'));
    await tester.pumpAndSettle();
    expect(find.text('Trædoku'), findsOneWidget);
    expect(find.text('Vendespil'), findsOneWidget);
    expect(find.text('Labyrint'), findsOneWidget);
    expect(find.text('Klods-knuser'), findsNothing);

    // Filter back to Alle spil
    await tester.tap(find.text('Alle spil'));
    await tester.pumpAndSettle();
    expect(find.text('Klods-knuser'), findsOneWidget);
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
