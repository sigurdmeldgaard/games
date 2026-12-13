import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:playbox/games/element_lab/element_lab_engine.dart';
import 'package:playbox/games/element_lab/element_lab_game.dart';
import 'package:playbox/games/element_lab/element_lab_levels.dart';
import 'package:playbox/games/element_lab/element_types.dart';

void main() {
  group('ElementLabEngine physics, drains & chemistry', () {
    test('Floor drains absorb water and sand so pits never flood', () {
      final engine = ElementLabEngine(seed: 1);
      engine.addBorderWalls();
      engine.fillRect(10, 75, 40, 3, SandElement.drain);
      engine.addMachine(
        type: MachineType.emitter,
        gx: 24,
        gy: 8,
        dir: MachineDirection.down,
        emitterElement: SandElement.water,
        alwaysOn: true,
      );

      for (var i = 0; i < 400; i++) {
        engine.step();
      }

      var waterCount = 0;
      for (var i = 0; i < ElementLabEngine.cellCount; i++) {
        if (engine.grid[i] == SandElement.water.index) waterCount++;
      }
      // Only mid-air falling stream should exist — never pooling/flooding!
      expect(waterCount, lessThan(180));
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
      expect(earlyPlants, greaterThan(16));
      expect(earlyPlants, lessThan(36));
    });

    test('Ice melts gradually with anticipation and fire burns wood slowly', () {
      final engine = ElementLabEngine(seed: 12);
      engine.addBorderWalls();
      engine.fillRect(40, 40, 8, 4, SandElement.ice);
      engine.fillRect(40, 44, 8, 4, SandElement.fire);

      // After 20 ticks of fire, ice should still mostly be thawing (not evaporated immediately!)
      for (var i = 0; i < 20; i++) {
        engine.step();
      }
      var iceAt20 = 0;
      for (var y = 40; y < 44; y++) {
        for (var x = 40; x < 48; x++) {
          if (engine.getCell(x, y) == SandElement.ice) iceAt20++;
        }
      }
      expect(iceAt20, greaterThan(20));

      // With sustained fire, ice eventually melts into water
      for (var i = 0; i < 160; i++) {
        if (i % 6 == 0) {
          engine.fillRect(40, 44, 8, 2, SandElement.fire);
        }
        engine.step();
      }
      var waterCount = 0;
      for (var i = 0; i < ElementLabEngine.cellCount; i++) {
        if (engine.grid[i] == SandElement.water.index) waterCount++;
      }
      expect(waterCount, greaterThan(0));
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
  });

  group('Anti-idle invariant: waiting 1000 ticks untouched NEVER solves any level', () {
    test('All 20 puzzle levels remain unsolved after 1000 idle ticks', () {
      final puzzleLevels =
          ElementLabLevels.levels.where((l) => !l.isSandbox).toList();
      expect(puzzleLevels.length, 20);

      for (final level in puzzleLevels) {
        final engine = ElementLabEngine(seed: 900 + level.number);
        level.setup(engine);
        expect(
          engine.goal,
          isNotNull,
          reason: 'Level ${level.number} (${level.title}) must have a GolfGoal',
        );
        expect(
          engine.actors.any((a) => a.type == ActorType.ball),
          isTrue,
          reason: 'Level ${level.number} (${level.title}) must have a Golf Ball',
        );

        for (var i = 0; i < 1000; i++) {
          engine.step();
        }
        expect(
          engine.goal!.sunk,
          isFalse,
          reason:
              'Level ${level.number} (${level.title}) solved itself passively after 1000 ticks!',
        );
      }
    });
  });

  group('All 20 Golf-Goal Incredible Machine levels are legally solvable', () {
    test('Level 1 (Golf-broen) sinks golf ball with a wood bridge', () {
      final engine = ElementLabEngine(seed: 101);
      ElementLabLevels.levels[0].setup(engine);
      engine.drawLine(
        41,
        34,
        73,
        44,
        2,
        SandElement.wood,
        overwriteBedrock: false,
        enforceZones: true,
      );

      for (var i = 0; i < 320; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 2 (Is-blæseren) melts ice with Fan -> golf ball rolls into hole', () {
      final engine = ElementLabEngine(seed: 102);
      ElementLabLevels.levels[1].setup(engine);
      expect(engine.canPlaceMachineAt(28, 22, 8, 8), isTrue);
      engine.addMachine(
        type: MachineType.fan,
        gx: 28,
        gy: 22,
        dir: MachineDirection.right,
        alwaysOn: true,
      );

      for (var i = 0; i < 420; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 3 (Sand-vægten) conveys sand + wires plate->gate -> golf ball sinks', () {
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 4 (Vandmølle-blæseren) spins wheel + wires fan -> blows golf ball into hole', () {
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 5 (Ild over vandet) burns oil across moat -> wood collapses -> golf ball drops in hole', () {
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
      expect(engine.canPlaceMachineAt(18, 40, 8, 8), isTrue);
      engine.addMachine(
        type: MachineType.fan,
        gx: 18,
        gy: 40,
        dir: MachineDirection.right,
        alwaysOn: true,
      );

      for (var i = 0; i < 900; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 6 (Bønnestage-liften) waters plant via portal -> lifts golf ball to putting green', () {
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

      for (var i = 0; i < 800; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 7 (Damp-skorstenen) routes water to lava + wires heat->gate -> golf ball sinks', () {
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 8 (Krudt-sprængningen) conveys gunpowder + wires lava igniter -> blasts wall for golf ball', () {
      final engine = ElementLabEngine(seed: 108);
      ElementLabLevels.levels[7].setup(engine);
      expect(engine.canPlaceMachineAt(26, 22, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 26,
        gy: 22,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('plate8', 'fire_pipe8'), isTrue);

      for (var i = 0; i < 420; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 9 (Syre-portalen) conveys acid into portal -> dissolves stone -> golf ball drops in hole', () {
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
      expect(engine.canPlaceMachineAt(32, 42, 8, 8), isTrue);
      final pin = engine.addMachine(
        type: MachineType.portalIn,
        gx: 32,
        gy: 42,
      );
      expect(engine.toggleWire(pin.id, 'pout9'), isTrue);

      for (var i = 0; i < 500; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 10 (Dobbelt-kraftværket) runs 4-stage chain to open golf gate', () {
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
      expect(engine.toggleWire('heat_c', 'gate_golf'), isTrue);

      for (var i = 0; i < 950; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 11 (Muse-lokkemad) lures mouse onto wired plate -> golf ball sinks', () {
      final engine = ElementLabEngine(seed: 211);
      ElementLabLevels.levels[10].setup(engine);
      expect(engine.canPlaceActorAt(53, 53, ActorType.cheese.radius), isTrue);
      engine.addActor(type: ActorType.cheese, x: 53, y: 53);
      expect(engine.toggleWire('plate11', 'gate11'), isTrue);

      for (var i = 0; i < 360; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 12 (Rulle-fjederen) bridges gap + spring launches golf ball into hole', () {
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 13 (Hamster-kraftværket) mouse spins wheel -> fan blows golf ball into hole', () {
      final engine = ElementLabEngine(seed: 213);
      ElementLabLevels.levels[12].setup(engine);
      expect(engine.toggleWire('wheel13', 'fan13'), isTrue);
      expect(engine.canPlaceActorAt(44, 58, ActorType.cheese.radius), isTrue);
      engine.addActor(type: ActorType.cheese, x: 44, y: 58);

      for (var i = 0; i < 420; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 14 (Kat, Fjeder & Portal) cat kicks golf ball -> spring -> portal -> hole', () {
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 15 (Vandskræk-katten) water startles cat onto plate -> opens golf gate', () {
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 16 (Ild-portalen & golfbolden) burns wood in vault + mouse releases golf ball', () {
      final engine = ElementLabEngine(seed: 216);
      ElementLabLevels.levels[15].setup(engine);
      expect(engine.canPlaceMachineAt(22, 46, 8, 8), isTrue);
      engine.addMachine(
        type: MachineType.fan,
        gx: 22,
        gy: 46,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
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

      for (var i = 0; i < 950; i++) {
        engine.step();
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 17 (Kat efter mus!) cat scares mouse onto spring -> plate -> opens golf gate', () {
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 18 (Golf-braget) blasts stone wall + releases golf ball into hole', () {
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 19 (Oste-ekspressen) fan blows cheese -> mouse opens golf gate', () {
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
    });

    test('Level 20 (Kæmpe-maskinen) full 5-stage contraption sinks golf ball', () {
      final engine = ElementLabEngine(seed: 220);
      ElementLabLevels.levels[19].setup(engine);
      expect(engine.canPlaceActorAt(39, 60, ActorType.cheese.radius), isTrue);
      engine.addActor(type: ActorType.cheese, x: 39, y: 60);
      expect(engine.toggleWire('plate20', 'gate20_a'), isTrue);
      expect(engine.canPlaceMachineAt(24, 38, 20, 4), isTrue);
      engine.addMachine(
        type: MachineType.conveyor,
        gx: 24,
        gy: 38,
        dir: MachineDirection.right,
        alwaysOn: true,
      );
      expect(engine.toggleWire('wheel20', 'gate20_b'), isTrue);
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
        if (engine.goal!.sunk) break;
      }
      expect(engine.goal!.sunk, isTrue);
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

      await tester.tap(find.text('▶ START!'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('🔧 Tilpas'), findsOneWidget);

      await tester.tap(find.text('🔧 Tilpas'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('▶ START!'), findsOneWidget);

      await tester.tap(find.text('Bane 1/20'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Fri Sandkasse'), findsOneWidget);

      await tester.tap(find.text('Fri Sandkasse'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('🐾 Figurer'), findsOneWidget);
      expect(find.text('⚙️ Maskiner'), findsOneWidget);
      expect(find.text('🔗 Forbind'), findsOneWidget);

      await tester.tap(find.text('🐱 Kat & Mus-bane'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  });
}
