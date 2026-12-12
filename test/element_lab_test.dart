import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:playbox/games/element_lab/element_lab_engine.dart';
import 'package:playbox/games/element_lab/element_lab_game.dart';
import 'package:playbox/games/element_lab/element_lab_levels.dart';
import 'package:playbox/games/element_lab/element_types.dart';

void main() {
  group('ElementLabEngine physics & chemistry', () {
    test('Sand falls under gravity and sinks through water', () {
      final engine = ElementLabEngine(seed: 1);
      engine.addBorderWalls();
      engine.fillRect(40, 50, 20, 15, SandElement.water);
      engine.fillRect(48, 35, 4, 3, SandElement.sand);

      for (var i = 0; i < 80; i++) {
        engine.step();
      }

      var deepSand = 0;
      for (var y = 65; y < 78; y++) {
        for (var x = 20; x < 100; x++) {
          if (engine.getCell(x, y) == SandElement.sand) deepSand++;
        }
      }
      expect(deepSand, greaterThan(5));
    });

    test('Oil floats on water and burns slowly rather than exploding', () {
      final engine = ElementLabEngine(seed: 2);
      engine.addBorderWalls();
      engine.fillRect(40, 50, 3, 28, SandElement.bedrock);
      engine.fillRect(60, 50, 3, 28, SandElement.bedrock);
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
      expect(oilY / oilCount, lessThan(waterY / waterCount));

      // Ignite the left edge of oil and verify it burns steadily (not wiped out in 5 ticks!)
      engine.paintBrush(45, 58, 2, SandElement.fire);
      for (var i = 0; i < 10; i++) {
        engine.step();
      }
      var remainingOil = 0;
      for (var y = 50; y < 78; y++) {
        for (var x = 43; x < 60; x++) {
          if (engine.getCell(x, y) == SandElement.oil) remainingOil++;
        }
      }
      expect(remainingOil, greaterThan(oilCount ~/ 2));
    });

    test('Acid dissolves stone 1:1 and is consumed, preserving glass', () {
      final engine = ElementLabEngine(seed: 5);
      engine.addBorderWalls();
      engine.fillRect(40, 60, 10, 4, SandElement.stone);
      engine.fillRect(40, 64, 10, 4, SandElement.glass);
      // Drop exactly 10 cells of acid onto 40 cells of stone -> at most 10 stone dissolved!
      engine.fillRect(40, 58, 10, 1, SandElement.acid);

      for (var i = 0; i < 80; i++) {
        engine.step();
      }

      var remainingStone = 0;
      var remainingGlass = 0;
      var remainingAcid = 0;
      for (var y = 50; y < 70; y++) {
        for (var x = 35; x < 55; x++) {
          final e = engine.getCell(x, y);
          if (e == SandElement.stone) remainingStone++;
          if (e == SandElement.glass) remainingGlass++;
          if (e == SandElement.acid) remainingAcid++;
        }
      }
      expect(remainingStone, greaterThanOrEqualTo(30));
      expect(remainingStone, lessThan(40));
      expect(remainingAcid, equals(0));
      expect(remainingGlass, equals(40));
    });

    test('Plants grow steadily (not explosively) when watered', () {
      final engine = ElementLabEngine(seed: 7);
      engine.addBorderWalls();
      engine.fillRect(55, 65, 4, 4, SandElement.plant);
      engine.fillRect(55, 61, 4, 3, SandElement.water);

      for (var i = 0; i < 12; i++) {
        engine.step();
      }
      var earlyPlants = 0;
      for (var y = 10; y < 75; y++) {
        for (var x = 40; x < 80; x++) {
          if (engine.getCell(x, y) == SandElement.plant) earlyPlants++;
        }
      }
      // Should have grown modestly from 16 initial cells, not exploded to 60+
      expect(earlyPlants, greaterThan(16));
      expect(earlyPlants, lessThan(36));
    });

    test('NoBuildZone blocks painting/machines/actors and Snapshot restores blueprint', () {
      final engine = ElementLabEngine(seed: 9);
      engine.addBorderWalls();
      engine.addNoBuildZone(60, 10, 40, 60);

      expect(engine.canPlaceMachineAt(70, 20, 8, 8), isFalse);
      expect(engine.canPlaceMachineAt(20, 20, 8, 8), isTrue);
      expect(engine.canPlaceActorAt(75, 30, 3), isFalse);
      expect(engine.canPlaceActorAt(25, 30, 3), isTrue);

      final allowed = engine.paintBrush(
        75,
        30,
        3,
        SandElement.wood,
        enforceZones: true,
      );
      expect(allowed, isFalse);
      expect(engine.getCell(75, 30), SandElement.empty);

      // Snapshot & restore preserves player-placed machines & resets moved ball
      engine.addMachine(type: MachineType.fan, gx: 20, gy: 30);
      final ball = engine.addActor(type: ActorType.ball, x: 30, y: 20);
      final snap = engine.takeSnapshot();

      for (var i = 0; i < 40; i++) {
        engine.step();
      }
      expect(ball.y, greaterThan(25));

      engine.restoreSnapshot(snap);
      expect(engine.machines.length, 1);
      expect(engine.actors.length, 1);
      expect(engine.actors.first.y, closeTo(20, 0.01));
    });

    test('Gunpowder explodes from spark through wire and blasts stone', () {
      final engine = ElementLabEngine(seed: 6);
      engine.addBorderWalls();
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
    });
  });

  group('All 20 multi-step Incredible Machine levels are legally solvable', () {
    test('Level 1 (Vandfaldet) unlocks via bridge -> water -> goal button', () {
      final engine = ElementLabEngine(seed: 101);
      ElementLabLevels.levels[0].setup(engine);
      engine.drawLine(
        43,
        34,
        73,
        44,
        2,
        SandElement.wood,
        overwriteBedrock: false,
        enforceZones: true,
      );

      for (var i = 0; i < 360; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 2 (Is-blæseren) unlocks via Fan -> Fire Pipe -> Ice -> Goal Button', () {
      final engine = ElementLabEngine(seed: 102);
      ElementLabLevels.levels[1].setup(engine);
      expect(engine.canPlaceMachineAt(30, 18, 8, 8), isTrue);
      engine.addMachine(
        type: MachineType.fan,
        gx: 30,
        gy: 18,
        dir: MachineDirection.right,
        alwaysOn: true,
      );

      for (var i = 0; i < 420; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 3 (Lednings-låsen) unlocks via Sand Conveyor + Wire Plate->Gate -> Goal Button', () {
      final engine = ElementLabEngine(seed: 103);
      ElementLabLevels.levels[2].setup(engine);
      expect(engine.canPlaceMachineAt(14, 34, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 14,
        gy: 34,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('plate3', 'gate3'), isTrue);

      for (var i = 0; i < 360; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 4 (Vandmølle-kæden) unlocks via Conveyor->Wheel + Wire Wheel->Fan -> Goal Button', () {
      final engine = ElementLabEngine(seed: 104);
      ElementLabLevels.levels[3].setup(engine);
      expect(engine.canPlaceMachineAt(8, 22, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 8,
        gy: 22,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('wheel4', 'fan4'), isTrue);

      for (var i = 0; i < 420; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 5 (Ild over vandet) unlocks via Oil Conveyor + Fire Fan -> Burning Oil -> Goal Heat', () {
      final engine = ElementLabEngine(seed: 105);
      ElementLabLevels.levels[4].setup(engine);
      expect(engine.canPlaceMachineAt(12, 24, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 12,
        gy: 24,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      // Place fan blowing flames right onto the oil spilling into the water moat
      expect(engine.canPlaceMachineAt(18, 40, 8, 8), isTrue);
      engine.addMachine(
        type: MachineType.fan,
        gx: 18,
        gy: 40,
        dir: MachineDirection.right,
        alwaysOn: true,
      );

      for (var i = 0; i < 720; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 6 (Portal-drivhuset) unlocks via Conveyor + Portal In wired to Portal Out -> Plant', () {
      final engine = ElementLabEngine(seed: 106);
      ElementLabLevels.levels[5].setup(engine);
      expect(engine.canPlaceMachineAt(10, 32, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 10,
        gy: 32,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.canPlaceMachineAt(30, 42, 8, 8), isTrue);
      final pin = engine.addMachine(
        type: MachineType.portalIn,
        gx: 30,
        gy: 42,
      );
      expect(engine.toggleWire(pin.id, 'pout6'), isTrue);

      for (var i = 0; i < 700; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 7 (Damp-skorstenen) unlocks via Water Conveyor->Lava + Wire Heat->Gate -> Goal Button', () {
      final engine = ElementLabEngine(seed: 107);
      ElementLabLevels.levels[6].setup(engine);
      expect(engine.canPlaceMachineAt(8, 22, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 8,
        gy: 22,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('heat7', 'gate7'), isTrue);

      for (var i = 0; i < 420; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 8 (Krudt-ekspressen) unlocks via Gunpowder Conveyor + Wire Plate->Fire Pipe -> Blast -> Goal', () {
      final engine = ElementLabEngine(seed: 108);
      ElementLabLevels.levels[7].setup(engine);
      expect(engine.canPlaceMachineAt(28, 38, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 28,
        gy: 38,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('plate8', 'fire_pipe8'), isTrue);

      for (var i = 0; i < 420; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 9 (Portal-kemi) unlocks via Acid Conveyor + Wire Sand Plate->Water Pipe -> Goal Button', () {
      final engine = ElementLabEngine(seed: 109);
      ElementLabLevels.levels[8].setup(engine);
      expect(engine.canPlaceMachineAt(12, 32, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 12,
        gy: 32,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('plate9', 'water_pipe9'), isTrue);

      for (var i = 0; i < 680; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 10 (Dobbelt-kraftværket) unlocks via Conveyor + 2-stage wiring chain', () {
      final engine = ElementLabEngine(seed: 110);
      ElementLabLevels.levels[9].setup(engine);
      expect(engine.canPlaceMachineAt(8, 28, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 8,
        gy: 28,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('plate_a', 'gate_a'), isTrue);
      expect(engine.toggleWire('wheel_b', 'fan_b'), isTrue);
      expect(engine.toggleWire('wheel_b', 'fire_pipe'), isTrue);

      for (var i = 0; i < 560; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 11 (Muse-lokkemad) unlocks via Cheese->Mouse->Plate wired to Gate -> Goal Button', () {
      final engine = ElementLabEngine(seed: 211);
      ElementLabLevels.levels[10].setup(engine);
      expect(engine.canPlaceActorAt(54, 53, ActorType.cheese.radius), isTrue);
      engine.addActor(type: ActorType.cheese, x: 54, y: 53);
      expect(engine.toggleWire('plate11', 'gate11'), isTrue);

      for (var i = 0; i < 360; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 12 (Rulle-fjederen) unlocks via Bridge + Spring Launcher into locked Diamond basket', () {
      final engine = ElementLabEngine(seed: 212);
      ElementLabLevels.levels[11].setup(engine);
      engine.drawLine(
        34,
        32,
        56,
        52,
        2,
        SandElement.wood,
        overwriteBedrock: false,
        enforceZones: true,
      );
      expect(engine.canPlaceMachineAt(66, 48, 10, 4), isTrue);
      engine.addMachine(
        type: MachineType.launcher,
        gx: 66,
        gy: 48,
        dir: MachineDirection.right,
        alwaysOn: true,
      );

      for (var i = 0; i < 360; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 13 (Hamster-kraftværket) unlocks via Cheese->Mouse->Wheel wired to Fan -> Goal Button', () {
      final engine = ElementLabEngine(seed: 213);
      ElementLabLevels.levels[12].setup(engine);
      expect(engine.toggleWire('wheel13', 'fan13'), isTrue);
      expect(engine.canPlaceActorAt(44, 58, ActorType.cheese.radius), isTrue);
      engine.addActor(type: ActorType.cheese, x: 44, y: 58);
      engine.addActor(type: ActorType.mouse, x: 20, y: 58, facing: 1);

      for (var i = 0; i < 420; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 14 (Kat, Fjeder & Portal) unlocks via Cat -> Ball -> Spring -> Portal -> Diamond', () {
      final engine = ElementLabEngine(seed: 214);
      ElementLabLevels.levels[13].setup(engine);
      expect(engine.canPlaceActorAt(18, 56, ActorType.cat.radius), isTrue);
      engine.addActor(type: ActorType.cat, x: 18, y: 56, facing: 1);
      expect(engine.canPlaceMachineAt(58, 58, 10, 4), isTrue);
      engine.addMachine(
        type: MachineType.launcher,
        gx: 58,
        gy: 58,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.canPlaceMachineAt(72, 34, 8, 8), isTrue);
      final pin = engine.addMachine(
        type: MachineType.portalIn,
        gx: 72,
        gy: 34,
      );
      expect(engine.toggleWire(pin.id, 'pout14'), isTrue);

      for (var i = 0; i < 360; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 15 (Vandskræk-katten) unlocks via Water Conveyor->Cat->Plate wired to Ball Gate', () {
      final engine = ElementLabEngine(seed: 215);
      ElementLabLevels.levels[14].setup(engine);
      expect(engine.canPlaceMachineAt(8, 22, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 8,
        gy: 22,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('plate15', 'gate15'), isTrue);

      for (var i = 0; i < 380; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 16 (Ild-portalen & bolden) unlocks via Fire Fan + Ball Conveyor + Mouse Gate', () {
      final engine = ElementLabEngine(seed: 216);
      ElementLabLevels.levels[15].setup(engine);
      // Fan blows rising flames from fire_pipe16 into pin16
      expect(engine.canPlaceMachineAt(22, 46, 8, 8), isTrue);
      engine.addMachine(
        type: MachineType.fan,
        gx: 22,
        gy: 46,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      // Conveyor guides released ball into pin16
      expect(engine.canPlaceMachineAt(28, 34, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 28,
        gy: 34,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.canPlaceActorAt(46, 61, ActorType.cheese.radius), isTrue);
      engine.addActor(type: ActorType.cheese, x: 46, y: 61);
      expect(engine.toggleWire('plate16', 'gate16'), isTrue);

      for (var i = 0; i < 650; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 17 (Kat efter mus!) unlocks via Cat + Spring + Wire Plate->Gate -> Goal Button', () {
      final engine = ElementLabEngine(seed: 217);
      ElementLabLevels.levels[16].setup(engine);
      expect(engine.canPlaceActorAt(14, 61, ActorType.cat.radius), isTrue);
      engine.addActor(type: ActorType.cat, x: 14, y: 61, facing: 1);
      expect(engine.canPlaceMachineAt(44, 62, 10, 4), isTrue);
      engine.addMachine(
        type: MachineType.launcher,
        gx: 44,
        gy: 62,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('plate17', 'gate17'), isTrue);

      for (var i = 0; i < 360; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 18 (Bowling-braget) unlocks via Powder Conveyor + Mouse wired to Fire & Ball Gate', () {
      final engine = ElementLabEngine(seed: 218);
      ElementLabLevels.levels[17].setup(engine);
      expect(engine.canPlaceMachineAt(26, 22, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 26,
        gy: 22,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.canPlaceActorAt(39, 61, ActorType.cheese.radius), isTrue);
      engine.addActor(type: ActorType.cheese, x: 39, y: 61);
      expect(engine.toggleWire('plate18', 'fire_pipe18'), isTrue);
      expect(engine.toggleWire('plate18', 'gate18'), isTrue);

      for (var i = 0; i < 420; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 19 (Oste-ekspressen) unlocks via Fan blowing Cheese + Wire Plate->Ball Gate', () {
      final engine = ElementLabEngine(seed: 219);
      ElementLabLevels.levels[18].setup(engine);
      expect(engine.canPlaceMachineAt(24, 21, 8, 8), isTrue);
      engine.addMachine(
        type: MachineType.fan,
        gx: 24,
        gy: 21,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.canPlaceActorAt(38, 24, ActorType.cheese.radius), isTrue);
      engine.addActor(type: ActorType.cheese, x: 38, y: 24);
      expect(engine.toggleWire('plate19', 'gate19'), isTrue);

      for (var i = 0; i < 380; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });

    test('Level 20 (Kæmpe-maskinen) unlocks via full 5-stage contraption setup', () {
      final engine = ElementLabEngine(seed: 220);
      ElementLabLevels.levels[19].setup(engine);
      // 1) Cheese lures Mouse onto plate20
      expect(engine.canPlaceActorAt(39, 60, ActorType.cheese.radius), isTrue);
      engine.addActor(type: ActorType.cheese, x: 39, y: 60);
      // 2) Wire plate20 -> gate20_a
      expect(engine.toggleWire('plate20', 'gate20_a'), isTrue);
      // 3) Conveyor carries Ball & Water from gate20_a into wheel20
      expect(engine.canPlaceMachineAt(24, 38, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 24,
        gy: 38,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      // 4) Wire wheel20 -> gate20_b
      expect(engine.toggleWire('wheel20', 'gate20_b'), isTrue);
      // 5) Spring bounces Ball up into pin20 -> drops through gate20_b onto Diamond!
      expect(engine.canPlaceMachineAt(54, 58, 10, 4), isTrue);
      engine.addMachine(
        type: MachineType.launcher,
        gx: 54,
        gy: 58,
        dir: MachineDirection.right,
        alwaysOn: true,
      );

      for (var i = 0; i < 560; i++) {
        engine.step();
        if (engine.diamond!.unlocked) break;
      }
      expect(engine.diamond!.unlocked, isTrue);
    });
  });

  group('ElementLabGame Build -> Start -> Tweak & Sandbox widget tests', () {
    testWidgets('Starts in Build Mode, toggles Start/Tweak, opens Sandbox', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: ElementLabGame()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Element-Lab'), findsOneWidget);
      expect(find.text('Bane 1/20'), findsOneWidget);
      expect(find.text('🔧 BYG-TILSTAND'), findsOneWidget);
      expect(find.text('▶ START!'), findsOneWidget);

      // Press START! -> enters running mode with Tilpas button
      await tester.tap(find.text('▶ START!'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.textContaining('🔧 Tilpas'), findsOneWidget);

      // Press Tilpas -> restores blueprint back to Build Mode
      await tester.tap(find.textContaining('🔧 Tilpas'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('▶ START!'), findsOneWidget);

      // Open level picker and select Fri Sandkasse
      await tester.tap(find.text('Bane 1/20'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Fri Sandkasse'), findsOneWidget);

      await tester.tap(find.text('Fri Sandkasse'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Sandbox tabs (Elementer, Figurer, Maskiner, Forbind) should be visible
      expect(find.text('🐾 Figurer'), findsOneWidget);
      expect(find.text('⚙️ Maskiner'), findsOneWidget);
      expect(find.text('🔗 Forbind'), findsOneWidget);

      // Load Cat & Mouse sandbox preset
      await tester.tap(find.text('🐱 Kat & Mus-bane'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  });
}
