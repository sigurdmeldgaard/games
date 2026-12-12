import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:playbox/games/element_lab/element_lab_engine.dart';
import 'package:playbox/games/element_lab/element_lab_game.dart';
import 'package:playbox/games/element_lab/element_lab_levels.dart';
import 'package:playbox/games/element_lab/element_types.dart';

void main() {
  group('ElementLabEngine element interactions', () {
    test('Sand falls under gravity and sinks through water', () {
      final engine = ElementLabEngine(seed: 1);
      engine.addBorderWalls();
      // Pool of water in a small cup
      engine.fillRect(40, 50, 20, 15, SandElement.water);
      // Drop sand above the water
      engine.fillRect(48, 35, 4, 3, SandElement.sand);

      for (var i = 0; i < 80; i++) {
        engine.step();
      }

      // Sand should have sunk to the bottom of the pool (near y = 76..77)
      var deepSand = 0;
      for (var y = 65; y < 78; y++) {
        for (var x = 20; x < 100; x++) {
          if (engine.getCell(x, y) == SandElement.sand) deepSand++;
        }
      }
      expect(deepSand, greaterThan(5));
    });

    test('Oil floats on top of water', () {
      final engine = ElementLabEngine(seed: 2);
      engine.addBorderWalls();
      engine.fillRect(40, 50, 3, 28, SandElement.bedrock);
      engine.fillRect(60, 50, 3, 28, SandElement.bedrock);
      // Put oil BELOW water initially — water should sink beneath oil!
      engine.fillRect(44, 68, 15, 8, SandElement.oil);
      engine.fillRect(44, 58, 15, 8, SandElement.water);

      for (var i = 0; i < 120; i++) {
        engine.step();
      }

      var oilY = 0;
      var oilCount = 0;
      var waterY = 0;
      var waterCount = 0;
      for (var y = 50; y < 78; y++) {
        for (var x = 43; x < 60; x++) {
          final e = engine.getCell(x, y);
          if (e == SandElement.oil) {
            oilY += y;
            oilCount++;
          } else if (e == SandElement.water) {
            waterY += y;
            waterCount++;
          }
        }
      }
      expect(oilCount, greaterThan(0));
      expect(waterCount, greaterThan(0));
      // Smaller y is higher up on screen
      expect(oilY / oilCount, lessThan(waterY / waterCount));
    });

    test('Lava + water produces stone and steam; lava + sand produces glass', () {
      final engine = ElementLabEngine(seed: 3);
      engine.addBorderWalls();
      engine.fillRect(20, 60, 12, 6, SandElement.lava);
      engine.fillRect(20, 53, 12, 6, SandElement.water);

      engine.fillRect(60, 60, 10, 6, SandElement.lava);
      engine.fillRect(60, 53, 10, 6, SandElement.sand);

      for (var i = 0; i < 20; i++) {
        engine.step();
      }

      var stones = 0;
      var glass = 0;
      for (var y = 2; y < 78; y++) {
        for (var x = 2; x < 118; x++) {
          final e = engine.getCell(x, y);
          if (e == SandElement.stone) stones++;
          if (e == SandElement.glass) glass++;
        }
      }
      expect(stones, greaterThan(0));
      expect(glass, greaterThan(0));
    });

    test('Fire melts ice into water', () {
      final engine = ElementLabEngine(seed: 4);
      engine.addBorderWalls();
      engine.fillRect(40, 40, 10, 4, SandElement.ice);
      engine.fillRect(40, 45, 10, 4, SandElement.fire);

      for (var i = 0; i < 30; i++) {
        engine.step();
      }

      var waterCount = 0;
      for (var y = 2; y < 78; y++) {
        for (var x = 2; x < 118; x++) {
          if (engine.getCell(x, y) == SandElement.water) waterCount++;
        }
      }
      expect(waterCount, greaterThan(0));
    });

    test('Acid dissolves stone but preserves bedrock and glass', () {
      final engine = ElementLabEngine(seed: 5);
      engine.addBorderWalls();
      engine.fillRect(40, 60, 10, 4, SandElement.stone);
      engine.fillRect(40, 64, 10, 4, SandElement.glass);
      engine.fillRect(40, 48, 10, 10, SandElement.acid);

      for (var i = 0; i < 80; i++) {
        engine.step();
      }

      var remainingStone = 0;
      var remainingGlass = 0;
      for (var y = 60; y < 68; y++) {
        for (var x = 40; x < 50; x++) {
          if (engine.getCell(x, y) == SandElement.stone) remainingStone++;
          if (engine.getCell(x, y) == SandElement.glass) remainingGlass++;
        }
      }
      expect(remainingStone, lessThan(40));
      expect(remainingGlass, equals(40));
    });

    test('Gunpowder explodes from spark through wire and blasts stone', () {
      final engine = ElementLabEngine(seed: 6);
      engine.addBorderWalls();
      // Shelf supporting the gunpowder so it stays connected to the wire
      engine.fillRect(42, 58, 16, 3, SandElement.bedrock);
      engine.fillRect(50, 48, 6, 10, SandElement.stone);
      engine.fillRect(44, 54, 6, 4, SandElement.gunpowder);
      engine.drawLine(30, 56, 43, 56, 1, SandElement.wire);
      engine.paintBrush(30, 56, 2, SandElement.spark);

      var sawExplosion = false;
      for (var i = 0; i < 40; i++) {
        engine.step();
        if (engine.frameEvents.contains(SimSoundEvent.explosion)) {
          sawExplosion = true;
        }
      }
      expect(sawExplosion, isTrue);

      var remainingStone = 0;
      for (var y = 48; y < 58; y++) {
        for (var x = 50; x < 56; x++) {
          if (engine.getCell(x, y) == SandElement.stone) remainingStone++;
        }
      }
      expect(remainingStone, lessThan(60));
    });
  });

  group('Incredible Machine contraptions & wiring', () {
    test('toggleWire connects and disconnects valid machine pairs', () {
      final engine = ElementLabEngine(seed: 10);
      final plate = engine.addMachine(
        id: 'p1',
        type: MachineType.pressurePlate,
        gx: 10,
        gy: 50,
      );
      final gate = engine.addMachine(
        id: 'g1',
        type: MachineType.gate,
        gx: 50,
        gy: 50,
      );

      expect(engine.toggleWire('p1', 'g1'), isTrue);
      expect(plate.targetIds, contains('g1'));
      expect(gate.alwaysOn, isFalse);

      expect(engine.toggleWire('p1', 'g1'), isFalse);
      expect(plate.targetIds, isEmpty);
    });

    test('Portal In teleports falling sand to Portal Out', () {
      final engine = ElementLabEngine(seed: 11);
      engine.addBorderWalls();
      engine.addMachine(
        id: 'in1',
        type: MachineType.portalIn,
        gx: 20,
        gy: 50,
        targetIds: ['out1'],
      );
      engine.addMachine(
        id: 'out1',
        type: MachineType.portalOut,
        gx: 80,
        gy: 15,
      );
      engine.fillRect(21, 35, 6, 8, SandElement.sand);

      for (var i = 0; i < 60; i++) {
        engine.step();
      }

      var rightSideSand = 0;
      for (var y = 15; y < 78; y++) {
        for (var x = 70; x < 110; x++) {
          if (engine.getCell(x, y) == SandElement.sand) rightSideSand++;
        }
      }
      expect(rightSideSand, greaterThan(10));
    });
  });

  group('All 10 diamond-unlock levels are solvable', () {
    test('Level 1 (Vandfaldet) unlocks diamond with a wood bridge', () {
      final engine = ElementLabEngine(seed: 101);
      ElementLabLevels.levels[0].setup(engine);
      // Draw a wooden bridge closing the gap from (44, 34) to (72, 44)
      engine.drawLine(43, 34, 73, 44, 2, SandElement.wood, overwriteBedrock: false);

      for (var i = 0; i < 320; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 2 (Is-fængslet) unlocks diamond by melting ice with fire', () {
      final engine = ElementLabEngine(seed: 102);
      ElementLabLevels.levels[1].setup(engine);

      for (var i = 0; i < 240; i++) {
        if (i < 90 && i % 4 == 0) {
          engine.paintBrush(60, 34, 4, SandElement.fire);
          engine.paintBrush(60, 56, 4, SandElement.fire);
        }
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 3 (Sand-knappen) unlocks diamond by weighing pressure plate', () {
      final engine = ElementLabEngine(seed: 103);
      ElementLabLevels.levels[2].setup(engine);
      engine.fillRect(20, 44, 14, 10, SandElement.sand, overwriteBedrock: false);

      for (var i = 0; i < 220; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 4 (Vandmøllen) unlocks diamond when water spins wheel', () {
      final engine = ElementLabEngine(seed: 104);
      ElementLabLevels.levels[3].setup(engine);

      for (var i = 0; i < 300; i++) {
        if (i % 2 == 0) {
          engine.paintBrush(22, 24, 3, SandElement.water);
        }
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 5 (Ild over vandet) unlocks diamond via floating burning oil', () {
      final engine = ElementLabEngine(seed: 105);
      ElementLabLevels.levels[4].setup(engine);
      // Pour oil layer across the water surface and ignite on the left!
      engine.fillRect(20, 48, 62, 4, SandElement.oil, overwriteBedrock: false);
      engine.paintBrush(24, 48, 3, SandElement.fire);

      for (var i = 0; i < 360; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 6 (Magisk bønnestage) unlocks diamond by watering plant', () {
      final engine = ElementLabEngine(seed: 106);
      ElementLabLevels.levels[5].setup(engine);

      for (var i = 0; i < 360; i++) {
        if (i % 3 == 0) {
          engine.paintBrush(60, 58, 3, SandElement.water);
        }
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 7 (Damp-skorstenen) unlocks diamond via rising steam', () {
      final engine = ElementLabEngine(seed: 107);
      ElementLabLevels.levels[6].setup(engine);

      for (var i = 0; i < 280; i++) {
        if (i < 160 && i % 3 == 0) {
          engine.paintBrush(29, 55, 3, SandElement.water);
        }
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 8 (Krudt-ekspressen) unlocks diamond by blasting stone wall', () {
      final engine = ElementLabEngine(seed: 108);
      ElementLabLevels.levels[7].setup(engine);
      // Drop gunpowder onto conveyor
      engine.fillRect(36, 36, 12, 5, SandElement.gunpowder, overwriteBedrock: false);

      for (var i = 0; i < 320; i++) {
        if (i == 45 || i == 90) {
          engine.paintBrush(48, 38, 3, SandElement.fire);
        }
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 9 (Portal-kemi) unlocks diamond with acid then water through portal', () {
      final engine = ElementLabEngine(seed: 109);
      ElementLabLevels.levels[8].setup(engine);

      for (var i = 0; i < 420; i++) {
        if (i < 160 && i % 2 == 0) {
          engine.paintBrush(28, 48, 3, SandElement.acid);
        } else if (i >= 180 && i < 340 && i % 2 == 0) {
          engine.paintBrush(28, 48, 3, SandElement.water);
        }
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 10 (Den Skøre Maskine) unlocks diamond via full chain reaction', () {
      final engine = ElementLabEngine(seed: 110);
      ElementLabLevels.levels[9].setup(engine);
      // Weigh down pressure plate to kick off the entire Rube Goldberg chain!
      engine.fillRect(12, 22, 13, 10, SandElement.sand, overwriteBedrock: false);

      for (var i = 0; i < 480; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });
  });

  group('ElementLabGame widget tests', () {
    testWidgets('Loads level 1, opens level picker, enters sandbox and switches tools', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: ElementLabGame()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Element-Lab'), findsOneWidget);
      expect(find.text('Bane 1/10'), findsOneWidget);
      expect(find.text('1. Vandfaldet'), findsOneWidget);

      // Open level picker and select Fri Sandkasse
      await tester.tap(find.text('Bane 1/10'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Fri Sandkasse'), findsOneWidget);

      await tester.tap(find.text('Fri Sandkasse'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Sandbox tabs (Elementer, Maskiner, Forbind) should be visible
      expect(find.text('⚙️ Maskiner'), findsOneWidget);
      expect(find.text('🔗 Forbind'), findsOneWidget);

      // Switch to Maskiner tab
      await tester.tap(find.text('⚙️ Maskiner'));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Vægtknap'), findsOneWidget);
      expect(find.text('Vandhjul'), findsOneWidget);

      // Switch to Forbind tab
      await tester.tap(find.text('🔗 Forbind'));
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        find.textContaining('Tryk på en knap, vandhjul'),
        findsOneWidget,
      );

      // Load contraption preset
      await tester.tap(find.text('⚙️ Skør Maskine'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  });
}
