import 'element_lab_engine.dart';
import 'element_types.dart';

class ElementLabLevel {
  const ElementLabLevel({
    required this.id,
    required this.number,
    required this.title,
    required this.hint,
    required this.setup,
    this.allowedElements = const [],
    this.elementBudget,
    this.placeableMachines = const {},
    this.placeableActors = const {},
    this.canWire = false,
    this.isSandbox = false,
  });

  final String id;
  final int number;
  final String title;
  final String hint;
  final List<SandElement> allowedElements;
  final int? elementBudget;
  final Map<MachineType, int> placeableMachines;
  final Map<ActorType, int> placeableActors;
  final bool canWire;
  final bool isSandbox;
  final void Function(ElementLabEngine engine) setup;
}

class SandboxPreset {
  const SandboxPreset({
    required this.id,
    required this.title,
    required this.emoji,
    required this.setup,
  });

  final String id;
  final String title;
  final String emoji;
  final void Function(ElementLabEngine engine) setup;
}

class ElementLabLevels {
  static final List<ElementLabLevel> levels = [
    // Level 1: Golf Bridge over the Pit
    ElementLabLevel(
      id: 'level_1_waterfall',
      number: 1,
      title: 'Golf-broen',
      hint: 'Byg en bro af Træ (eller sæt Båndet) over kløften så golfbolden ruller i hul!',
      allowedElements: const [SandElement.wood],
      elementBudget: 240,
      placeableMachines: const {MachineType.conveyor: 1},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.elementBudget = 240;
        // Putting green & hole on right are locked!
        e.addNoBuildZone(76, 36, 40, 40, label: 'Låst');

        // Left tee ramp
        e.fillRect(6, 12, 3, 14, SandElement.bedrock);
        e.drawLine(8, 22, 42, 34, 2, SandElement.bedrock);

        // Golf ball rolling down the tee ramp
        e.addActor(
          id: 'ball1',
          type: ActorType.ball,
          x: 13,
          y: 17,
          vx: 0.45,
          locked: true,
        );

        // Receiving putting green leading into Golf Hole
        e.drawLine(72, 44, 102, 58, 2, SandElement.bedrock);
        e.fillRect(102, 46, 3, 16, SandElement.bedrock);
        e.goal = GolfGoal(gx: 97, gy: 53);
      },
    ),

    // Level 2: Ice Melter Fan frees Golf Ball!
    ElementLabLevel(
      id: 'level_2_ice_prison',
      number: 2,
      title: 'Is-blæseren',
      hint: 'Sæt en Blæser bag ild-røret så flammerne smelter isvæggen og frigør golfbolden!',
      placeableMachines: const {MachineType.fan: 1},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(54, 4, 62, 72, label: 'Låst');

        e.addMachine(
          id: 'fire_pipe2',
          type: MachineType.emitter,
          gx: 40,
          gy: 32,
          dir: MachineDirection.up,
          emitterElement: SandElement.fire,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(14, 38, 34, 3, SandElement.bedrock);

        // Flat tee behind an Ice Wall: untouched ball sits still; once Fan blows fire to melt Ice,
        // the Fan's wind sweeps straight through and pushes the Golf Ball into the Golf Hole!
        e.fillRect(56, 20, 3, 18, SandElement.ice);
        e.fillRect(56, 36, 16, 4, SandElement.bedrock);
        e.drawLine(70, 38, 104, 48, 2, SandElement.bedrock);
        e.fillRect(104, 34, 3, 17, SandElement.bedrock);
        e.addActor(
          id: 'ball2',
          type: ActorType.ball,
          x: 64,
          y: 32,
          vx: 0,
          locked: true,
        );
        e.goal = GolfGoal(gx: 98, gy: 43);
      },
    ),

    // Level 3: Sand Conveyor + Wire Plate -> Golf Gate (with floor drain so waiting NEVER fills!)
    ElementLabLevel(
      id: 'level_3_sand_button',
      number: 3,
      title: 'Sand-vægten',
      hint: 'Sæt et Transportbånd fra sandet hen til vægtknappen — og FORBIND knappen til porten!',
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(62, 4, 54, 72, label: 'Låst');

        // Sand pipe drips straight into a floor drain unless diverted by Conveyor!
        e.addMachine(
          id: 'sand_pipe3',
          type: MachineType.emitter,
          gx: 14,
          gy: 10,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(6, 75, 24, 3, SandElement.drain);

        // Unwired pressure plate
        e.fillRect(32, 46, 3, 18, SandElement.bedrock);
        e.fillRect(56, 46, 3, 18, SandElement.bedrock);
        e.fillRect(32, 62, 27, 3, SandElement.bedrock);
        e.addMachine(
          id: 'plate3',
          type: MachineType.pressurePlate,
          gx: 36,
          gy: 56,
          w: 18,
          h: 4,
          locked: true,
        );

        // Golf ball held on right ramp by closed gate3 -> Golf Hole!
        e.fillRect(66, 16, 3, 16, SandElement.bedrock);
        e.drawLine(68, 28, 108, 48, 2, SandElement.bedrock);
        e.fillRect(108, 36, 3, 16, SandElement.bedrock);
        e.addActor(
          id: 'ball3',
          type: ActorType.ball,
          x: 73,
          y: 23,
          vx: 0.35,
          locked: true,
        );
        e.addMachine(
          id: 'gate3',
          type: MachineType.gate,
          gx: 82,
          gy: 22,
          w: 4,
          h: 14,
          dir: MachineDirection.down,
          locked: true,
          alwaysOn: false,
        );
        e.goal = GolfGoal(gx: 102, gy: 42);
      },
    ),

    // Level 4: Waterwheel powers Fan -> blows Golf Ball across chasm into Golf Hole!
    ElementLabLevel(
      id: 'level_4_waterwheel',
      number: 4,
      title: 'Vandmølle-blæseren',
      hint: 'Led vandet hen på vandhjulet (med Bånd/Træ) og FORBIND vandhjulet til blæseren!',
      allowedElements: const [SandElement.wood],
      elementBudget: 180,
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.elementBudget = 180;
        e.addNoBuildZone(44, 4, 72, 72, label: 'Låst');

        // Water pipe drains harmlessly into floor grate unless routed onto wheel4!
        e.addMachine(
          id: 'water_pipe4',
          type: MachineType.emitter,
          gx: 8,
          gy: 6,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(4, 75, 42, 3, SandElement.drain);

        // Unwired waterwheel
        e.addMachine(
          id: 'wheel4',
          type: MachineType.waterWheel,
          gx: 26,
          gy: 38,
          w: 12,
          h: 12,
          locked: true,
        );

        // Right side: Unpowered Fan facing Golf Ball on a tee -> across chasm to Golf Hole!
        e.fillRect(46, 44, 24, 4, SandElement.bedrock);
        e.addMachine(
          id: 'fan4',
          type: MachineType.fan,
          gx: 46,
          gy: 34,
          w: 8,
          h: 10,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: false,
        );
        e.addActor(
          id: 'ball4',
          type: ActorType.ball,
          x: 62,
          y: 40,
          vx: 0,
          locked: true,
        );

        // Putting green across the chasm
        e.fillRect(82, 52, 28, 4, SandElement.bedrock);
        e.fillRect(107, 36, 3, 20, SandElement.bedrock);
        e.goal = GolfGoal(gx: 98, gy: 48);
      },
    ),

    // Level 5: Floating Oil Fire burns Wood Wall holding Golf Ball!
    ElementLabLevel(
      id: 'level_5_oil_bridge',
      number: 5,
      title: 'Ild over vandet',
      hint: 'Led olien ud på vandet med et Bånd og blæs flammerne hen på olien så træmuren brænder væk!',
      placeableMachines: const {
        MachineType.conveyor: 1,
        MachineType.fan: 1,
      },
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(44, 18, 72, 58, label: 'Låst');

        // Oil pipe drains into waste grate on far left unless carried onto water moat!
        e.addMachine(
          id: 'oil_pipe5',
          type: MachineType.emitter,
          gx: 10,
          gy: 10,
          dir: MachineDirection.down,
          emitterElement: SandElement.oil,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(4, 75, 38, 3, SandElement.drain);

        // Fire pipe (rising flames need Fan to reach oil on moat!)
        e.addMachine(
          id: 'fire_pipe5',
          type: MachineType.emitter,
          gx: 30,
          gy: 46,
          dir: MachineDirection.up,
          emitterElement: SandElement.fire,
          locked: true,
          alwaysOn: true,
        );

        // Water moat
        e.fillRect(44, 48, 3, 24, SandElement.bedrock);
        e.fillRect(44, 69, 44, 3, SandElement.bedrock);
        e.fillRect(47, 54, 37, 15, SandElement.water);

        // Wooden wall separating moat from Golf Ball ramp!
        e.fillRect(84, 42, 4, 27, SandElement.wood);
        // Sloped golf ramp running through the wood wall into Golf Hole
        e.fillRect(88, 34, 3, 14, SandElement.bedrock);
        // Ball rests on a wooden floor shelf right next to the burning wood wall -> drops to Golf Hole!
        e.fillRect(88, 52, 18, 3, SandElement.wood);
        e.addActor(
          id: 'ball5',
          type: ActorType.ball,
          x: 96,
          y: 48,
          vx: 0,
          locked: true,
        );

        // Golf Hole basin underneath the wooden shelf!
        e.fillRect(88, 69, 22, 3, SandElement.bedrock);
        e.fillRect(107, 42, 3, 30, SandElement.bedrock);
        e.goal = GolfGoal(gx: 97, gy: 65);
      },
    ),

    // Level 6: Magic Beanstalk lifts Golf Ball up to the Putting Green!
    ElementLabLevel(
      id: 'level_6_beanstalk',
      number: 6,
      title: 'Bønnestage-liften',
      hint: 'Led vandet i Portal Ind (FORBIND til Portal Ud) så planten vokser og løfter golfbolden op i hullet!',
      placeableMachines: const {
        MachineType.portalIn: 1,
        MachineType.conveyor: 1,
      },
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(52, 4, 64, 72, label: 'Låst');

        // Water pipe drains harmlessly into floor grate on left unless routed into Portal In!
        e.addMachine(
          id: 'water_pipe6',
          type: MachineType.emitter,
          gx: 10,
          gy: 10,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(4, 75, 44, 3, SandElement.drain);
        e.fillRect(50, 4, 3, 72, SandElement.bedrock);

        // Greenhouse interior: Portal Out above narrow beanstalk elevator shaft!
        e.addMachine(
          id: 'pout6',
          type: MachineType.portalOut,
          gx: 70,
          gy: 20,
          w: 10,
          h: 8,
          locked: true,
        );

        // Narrow shaft walls guiding plant + golf ball straight up to top putting green!
        e.fillRect(67, 46, 3, 28, SandElement.bedrock);
        e.fillRect(82, 46, 3, 28, SandElement.bedrock);
        e.fillRect(67, 72, 18, 3, SandElement.bedrock);
        e.fillRect(70, 62, 12, 10, SandElement.plant);
        // Golf ball perched right on top of the plant!
        e.addActor(
          id: 'ball6',
          type: ActorType.ball,
          x: 76,
          y: 58,
          vx: 0,
          locked: true,
        );

        // Upper putting green sloping right from top of shaft into Golf Hole!
        e.drawLine(82, 46, 108, 56, 2, SandElement.bedrock);
        e.fillRect(108, 42, 3, 18, SandElement.bedrock);
        e.goal = GolfGoal(gx: 102, gy: 51);
      },
    ),

    // Level 7: Steam Chimney -> Heat Sensor -> Golf Gate!
    ElementLabLevel(
      id: 'level_7_steam_chimney',
      number: 7,
      title: 'Damp-skorstenen',
      hint: 'Led vandet ned på lavaen (med Bånd eller Træ) og FORBIND varmesensoren til golf-porten!',
      allowedElements: const [SandElement.wood],
      elementBudget: 160,
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.elementBudget = 160;
        e.addNoBuildZone(26, 6, 20, 14, label: 'Låst');
        e.addNoBuildZone(60, 4, 56, 72, label: 'Låst');

        // Water pipe drains into waste grate unless routed into lava chimney!
        e.addMachine(
          id: 'water_pipe7',
          type: MachineType.emitter,
          gx: 8,
          gy: 8,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(4, 75, 20, 3, SandElement.drain);

        // Chimney with Lava pit at bottom & unwired Heat Sensor at top
        e.fillRect(24, 28, 3, 46, SandElement.bedrock);
        e.fillRect(46, 20, 3, 54, SandElement.bedrock);
        e.fillRect(24, 72, 25, 3, SandElement.bedrock);
        e.fillRect(27, 62, 19, 10, SandElement.lava);
        e.addMachine(
          id: 'heat7',
          type: MachineType.heatSensor,
          gx: 33,
          gy: 10,
          w: 9,
          h: 8,
          locked: true,
        );

        // Right golf ramp held by closed gate7 -> Golf Hole!
        e.fillRect(64, 18, 3, 16, SandElement.bedrock);
        e.drawLine(66, 30, 108, 50, 2, SandElement.bedrock);
        e.fillRect(108, 36, 3, 18, SandElement.bedrock);
        e.addActor(
          id: 'ball7',
          type: ActorType.ball,
          x: 71,
          y: 25,
          vx: 0.35,
          locked: true,
        );
        e.addMachine(
          id: 'gate7',
          type: MachineType.gate,
          gx: 80,
          gy: 24,
          w: 4,
          h: 14,
          dir: MachineDirection.down,
          locked: true,
          alwaysOn: false,
        );
        e.goal = GolfGoal(gx: 102, gy: 44);
      },
    ),

    // Level 8: Gunpowder Blast clears Golf Lane!
    ElementLabLevel(
      id: 'level_8_powder_conveyor',
      number: 8,
      title: 'Krudt-sprængningen',
      hint: 'Sæt et Bånd til krudtet mod stenmuren — og FORBIND sand-knappen til lava-røret så muren sprænges!',
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(48, 12, 68, 64, label: 'Låst');

        e.addMachine(
          id: 'powder_pipe8',
          type: MachineType.emitter,
          gx: 26,
          gy: 6,
          dir: MachineDirection.down,
          emitterElement: SandElement.gunpowder,
          locked: true,
          alwaysOn: true,
        );
        // Drain below the gunpowder pipe so untouched gunpowder disappears cleanly!
        e.fillRect(24, 75, 22, 3, SandElement.drain);

        // Slow sand cup on far left
        e.addMachine(
          id: 'sand_timer8',
          type: MachineType.emitter,
          gx: 8,
          gy: 8,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(6, 58, 3, 14, SandElement.bedrock);
        e.fillRect(20, 58, 3, 14, SandElement.bedrock);
        e.fillRect(6, 70, 17, 3, SandElement.bedrock);
        e.addMachine(
          id: 'plate8',
          type: MachineType.pressurePlate,
          gx: 9,
          gy: 66,
          w: 11,
          h: 4,
          locked: true,
        );

        // Lava igniter directly over the stone wall's left face
        e.addMachine(
          id: 'fire_pipe8',
          type: MachineType.emitter,
          gx: 42,
          gy: 30,
          dir: MachineDirection.down,
          emitterElement: SandElement.lava,
          locked: true,
          alwaysOn: false,
        );

        // Golf ramp sloping from left (x=34, y=46) through stone wall (x=50) to Golf Hole (x=102)!
        e.fillRect(32, 34, 3, 15, SandElement.bedrock);
        e.drawLine(34, 46, 104, 62, 2, SandElement.bedrock);
        e.fillRect(104, 48, 3, 17, SandElement.bedrock);
        e.fillRect(50, 34, 4, 19, SandElement.stone);
        e.addActor(
          id: 'ball8',
          type: ActorType.ball,
          x: 39,
          y: 41,
          vx: 0.35,
          locked: true,
        );
        e.goal = GolfGoal(gx: 98, gy: 57);
      },
    ),

    // Level 9: Acid Portal dissolves Stone Shelf holding Golf Ball!
    ElementLabLevel(
      id: 'level_9_portal_acid',
      number: 9,
      title: 'Syre-portalen',
      hint: 'Send Syre ind i Portal Ind (med et Bånd) og FORBIND til Portal Ud så syren ætser stenhylden under golfbolden!',
      placeableMachines: const {
        MachineType.conveyor: 1,
        MachineType.portalIn: 1,
      },
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(58, 4, 58, 72, label: 'Låst');

        // Acid emitter drains straight into floor grate unless conveyed into Portal In!
        e.addMachine(
          id: 'acid_pipe9',
          type: MachineType.emitter,
          gx: 10,
          gy: 14,
          dir: MachineDirection.down,
          emitterElement: SandElement.acid,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(4, 75, 50, 3, SandElement.drain);

        // Sealed right vault with Portal Out directly over Golf Ball resting on Stone shelf!
        e.fillRect(62, 8, 46, 3, SandElement.bedrock);
        e.fillRect(62, 8, 3, 62, SandElement.bedrock);
        e.fillRect(105, 8, 3, 62, SandElement.bedrock);
        e.fillRect(62, 68, 46, 3, SandElement.bedrock);
        e.addMachine(
          id: 'pout9',
          type: MachineType.portalOut,
          gx: 80,
          gy: 13,
          w: 10,
          h: 8,
          locked: true,
        );
        // Stone shelf holding the Golf Ball above the Golf Hole!
        e.fillRect(65, 36, 40, 2, SandElement.stone);
        e.addActor(
          id: 'ball9',
          type: ActorType.ball,
          x: 85,
          y: 32,
          vx: 0,
          locked: true,
        );

        e.goal = GolfGoal(gx: 85, gy: 63);
      },
    ),

    // Level 10: Double Power Plant (Conveyor + 3-stage Wiring Chain releases Golf Ball!)
    ElementLabLevel(
      id: 'level_10_incredible_machine',
      number: 10,
      title: 'Dobbelt-kraftværket',
      hint: '1) Bånd til sand-knappen → 2) FORBIND knap→port A → 3) FORBIND hjul→blæser+ild → 4) FORBIND varmesensor→golf-port!',
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(56, 4, 60, 72, label: 'Låst');

        // Sand pipe drains into floor grate unless conveyed to plate_a!
        e.addMachine(
          id: 'sand_pipe10',
          type: MachineType.emitter,
          gx: 6,
          gy: 10,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(4, 75, 58, 3, SandElement.drain);

        // Stage 1: Pressure plate (UNWIRED to gate_a!)
        e.fillRect(24, 38, 3, 16, SandElement.bedrock);
        e.fillRect(42, 38, 3, 16, SandElement.bedrock);
        e.fillRect(24, 52, 21, 3, SandElement.bedrock);
        e.addMachine(
          id: 'plate_a',
          type: MachineType.pressurePlate,
          gx: 27,
          gy: 48,
          w: 15,
          h: 4,
          locked: true,
        );

        // Stage 2: Water tank + refill pipe held by gate_a -> spins wheel_b!
        e.fillRect(44, 4, 3, 22, SandElement.bedrock);
        e.fillRect(62, 4, 3, 22, SandElement.bedrock);
        e.fillRect(47, 13, 15, 11, SandElement.water);
        e.addMachine(
          id: 'water_feed_a',
          type: MachineType.emitter,
          gx: 50,
          gy: 5,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          locked: true,
          alwaysOn: true,
        );
        e.addMachine(
          id: 'gate_a',
          type: MachineType.gate,
          gx: 47,
          gy: 24,
          w: 15,
          h: 4,
          locked: true,
          alwaysOn: false,
        );
        e.addMachine(
          id: 'wheel_b',
          type: MachineType.waterWheel,
          gx: 49,
          gy: 38,
          w: 11,
          h: 11,
          locked: true,
        );

        // Stage 3: Fan + Fire Pipe melt Ice wall -> heat_c -> opens gate_golf!
        e.addMachine(
          id: 'fan_b',
          type: MachineType.fan,
          gx: 66,
          gy: 22,
          w: 8,
          h: 8,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: false,
        );
        e.addMachine(
          id: 'fire_pipe',
          type: MachineType.emitter,
          gx: 75,
          gy: 30,
          dir: MachineDirection.up,
          emitterElement: SandElement.fire,
          locked: true,
          alwaysOn: false,
        );
        e.fillRect(66, 36, 38, 3, SandElement.bedrock);
        // Drain melted ice water so it doesn't pool and extinguish the fire tunnel
        e.fillRect(83, 36, 7, 3, SandElement.drain);
        e.fillRect(85, 20, 2, 16, SandElement.ice);
        e.addMachine(
          id: 'heat_c',
          type: MachineType.heatSensor,
          gx: 94,
          gy: 22,
          w: 9,
          h: 8,
          locked: true,
        );

        // Stage 4: Golf Ball waiting behind gate_golf -> rolls into Golf Hole!
        e.fillRect(64, 44, 3, 14, SandElement.bedrock);
        e.drawLine(66, 54, 108, 68, 2, SandElement.bedrock);
        e.fillRect(108, 56, 3, 15, SandElement.bedrock);
        e.addActor(
          id: 'ball10',
          type: ActorType.ball,
          x: 71,
          y: 49,
          vx: 0.35,
          locked: true,
        );
        e.addMachine(
          id: 'gate_golf',
          type: MachineType.gate,
          gx: 80,
          gy: 48,
          w: 4,
          h: 13,
          dir: MachineDirection.down,
          locked: true,
          alwaysOn: false,
        );
        e.goal = GolfGoal(gx: 102, gy: 62);
      },
    ),

    // Level 11: Lure Mouse onto Button + Wire -> Golf Gate!
    ElementLabLevel(
      id: 'level_11_mouse_cheese',
      number: 11,
      title: 'Muse-lokkemad',
      hint: 'Læg Ost så musen løber hen på vægtknappen — og FORBIND knappen til golf-porten!',
      placeableActors: const {ActorType.cheese: 2},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(62, 4, 54, 72, label: 'Låst');

        e.fillRect(6, 58, 54, 4, SandElement.bedrock);
        e.fillRect(57, 44, 3, 18, SandElement.bedrock);
        e.addActor(
          id: 'mouse11',
          type: ActorType.mouse,
          x: 16,
          y: 54,
          facing: 1,
          locked: true,
        );
        // Unwired pressure plate
        e.addMachine(
          id: 'plate11',
          type: MachineType.pressurePlate,
          gx: 38,
          gy: 54,
          w: 14,
          h: 4,
          locked: true,
        );

        // Right golf ramp held by gate11 -> Golf Hole!
        e.fillRect(66, 18, 3, 16, SandElement.bedrock);
        e.drawLine(68, 30, 108, 50, 2, SandElement.bedrock);
        e.fillRect(108, 36, 3, 18, SandElement.bedrock);
        e.addActor(
          id: 'ball11',
          type: ActorType.ball,
          x: 73,
          y: 25,
          vx: 0.35,
          locked: true,
        );
        e.addMachine(
          id: 'gate11',
          type: MachineType.gate,
          gx: 82,
          gy: 24,
          w: 4,
          h: 14,
          dir: MachineDirection.down,
          locked: true,
          alwaysOn: false,
        );
        e.goal = GolfGoal(gx: 102, gy: 44);
      },
    ),

    // Level 12: Golf Bridge + Spring Jump into High Putting Green!
    ElementLabLevel(
      id: 'level_12_rolling_ball',
      number: 12,
      title: 'Rulle-fjederen',
      hint: 'Byg en bro af Træ over første kløft og sæt en Fjeder (→) som skyder golfbolden op i hullet!',
      allowedElements: const [SandElement.wood],
      elementBudget: 160,
      placeableMachines: const {
        MachineType.launcher: 1,
        MachineType.conveyor: 1,
      },
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.elementBudget = 160;
        e.addNoBuildZone(82, 20, 34, 56, label: 'Låst');

        e.drawLine(8, 20, 34, 32, 2, SandElement.bedrock);
        e.fillRect(54, 52, 24, 4, SandElement.bedrock);
        e.fillRect(86, 44, 24, 3, SandElement.bedrock);
        e.fillRect(107, 24, 3, 23, SandElement.bedrock);

        e.addActor(
          id: 'ball12',
          type: ActorType.ball,
          x: 14,
          y: 14,
          vx: 0.55,
          locked: true,
        );
        e.goal = GolfGoal(gx: 98, gy: 39);
      },
    ),

    // Level 13: Mouse Hamster Wheel powers Fan -> blows Golf Ball into Golf Hole!
    ElementLabLevel(
      id: 'level_13_mouse_wheel',
      number: 13,
      title: 'Hamster-kraftværket',
      hint: 'FORBIND vandhjulet til blæseren og lok musen gennem hjulet med Ost så blæseren skyder golfbolden i hul!',
      placeableActors: const {ActorType.cheese: 3, ActorType.mouse: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(48, 4, 68, 72, label: 'Låst');

        e.fillRect(6, 62, 54, 4, SandElement.bedrock);
        e.fillRect(58, 46, 3, 20, SandElement.bedrock);
        e.addActor(
          id: 'mouse13',
          type: ActorType.mouse,
          x: 14,
          y: 58,
          facing: 1,
          locked: true,
        );
        e.addMachine(
          id: 'wheel13',
          type: MachineType.waterWheel,
          gx: 28,
          gy: 50,
          w: 12,
          h: 12,
          locked: true,
        );

        // Upper right: Fan -> Golf Ball on tee -> Chasm -> Putting Green!
        e.fillRect(50, 38, 22, 4, SandElement.bedrock);
        e.addMachine(
          id: 'fan13',
          type: MachineType.fan,
          gx: 50,
          gy: 28,
          w: 8,
          h: 10,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: false,
        );
        e.addActor(
          id: 'ball13',
          type: ActorType.ball,
          x: 65,
          y: 34,
          vx: 0,
          locked: true,
        );

        e.fillRect(84, 48, 26, 4, SandElement.bedrock);
        e.fillRect(107, 30, 3, 22, SandElement.bedrock);
        e.goal = GolfGoal(gx: 98, gy: 44);
      },
    ),

    // Level 14: Cat Bats Golf Ball -> Spring -> Portal -> Golf Hole!
    ElementLabLevel(
      id: 'level_14_cat_kicks_ball',
      number: 14,
      title: 'Kat, Fjeder & Portal',
      hint: '1) Sæt en Kat bag golfbolden → 2) Sæt Fjeder (→) → 3) Sæt Portal Ind i luften og FORBIND til Portal Ud!',
      placeableMachines: const {
        MachineType.launcher: 1,
        MachineType.portalIn: 1,
      },
      placeableActors: const {ActorType.cat: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(82, 4, 34, 72, label: 'Låst');

        e.fillRect(8, 62, 70, 4, SandElement.bedrock);
        e.addActor(
          id: 'ball14',
          type: ActorType.ball,
          x: 40,
          y: 58,
          vx: 0,
          locked: true,
        );

        e.fillRect(84, 8, 26, 3, SandElement.bedrock);
        e.fillRect(84, 8, 3, 62, SandElement.bedrock);
        e.fillRect(107, 8, 3, 62, SandElement.bedrock);
        e.fillRect(84, 68, 26, 3, SandElement.bedrock);
        e.addMachine(
          id: 'pout14',
          type: MachineType.portalOut,
          gx: 92,
          gy: 14,
          w: 10,
          h: 8,
          locked: true,
        );
        e.goal = GolfGoal(gx: 97, gy: 63);
      },
    ),

    // Level 15: Splash Cat with Water -> Cat leaps onto Plate -> Wire -> Golf Gate!
    ElementLabLevel(
      id: 'level_15_wet_cat',
      number: 15,
      title: 'Vandskræk-katten',
      hint: 'Led vandet ned på katten (med Bånd/Træ) og FORBIND knappen til golf-porten!',
      allowedElements: const [SandElement.wood],
      elementBudget: 160,
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.elementBudget = 160;
        e.addNoBuildZone(62, 4, 54, 72, label: 'Låst');

        // Water pipe drains harmlessly into floor grate unless routed onto cat15!
        e.addMachine(
          id: 'water_pipe15',
          type: MachineType.emitter,
          gx: 8,
          gy: 8,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(4, 75, 34, 3, SandElement.drain);

        e.fillRect(16, 28, 3, 32, SandElement.bedrock);
        e.fillRect(21, 60, 17, 4, SandElement.bedrock);
        e.fillRect(36, 56, 24, 4, SandElement.bedrock);
        e.fillRect(58, 40, 3, 20, SandElement.bedrock);
        e.addActor(
          id: 'cat15',
          type: ActorType.cat,
          x: 27,
          y: 55,
          facing: -1,
          locked: true,
        );
        e.addMachine(
          id: 'plate15',
          type: MachineType.pressurePlate,
          gx: 40,
          gy: 52,
          w: 16,
          h: 4,
          locked: true,
        );

        e.fillRect(64, 10, 3, 14, SandElement.bedrock);
        e.drawLine(66, 20, 108, 38, 2, SandElement.bedrock);
        e.fillRect(108, 26, 3, 18, SandElement.bedrock);
        e.addActor(
          id: 'ball15',
          type: ActorType.ball,
          x: 71,
          y: 15,
          vx: 0.35,
          locked: true,
        );
        e.addMachine(
          id: 'gate15',
          type: MachineType.gate,
          gx: 79,
          gy: 14,
          w: 4,
          h: 14,
          dir: MachineDirection.down,
          locked: true,
          alwaysOn: false,
        );

        e.goal = GolfGoal(gx: 102, gy: 32);
      },
    ),

    // Level 16: Fire Portal burns Wood Shelf + Mouse releases Golf Ball!
    ElementLabLevel(
      id: 'level_16_portal_ball',
      number: 16,
      title: 'Ild-portalen & golfbolden',
      hint: 'Blæs ilden ind i portalen for at brænde træet — og lok musen til knappen (FORBIND til porten) for at slippe golfbolden!',
      placeableMachines: const {
        MachineType.fan: 1,
        MachineType.conveyor: 1,
      },
      placeableActors: const {ActorType.cheese: 2},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(64, 4, 52, 72, label: 'Låst');

        e.addMachine(
          id: 'fire_pipe16',
          type: MachineType.emitter,
          gx: 34,
          gy: 54,
          dir: MachineDirection.up,
          emitterElement: SandElement.fire,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(58, 32, 3, 26, SandElement.bedrock);
        e.addMachine(
          id: 'pin16',
          type: MachineType.portalIn,
          gx: 47,
          gy: 44,
          w: 11,
          h: 12,
          locked: true,
          targetIds: ['pout16'],
        );

        e.fillRect(8, 12, 3, 14, SandElement.bedrock);
        e.drawLine(10, 22, 36, 30, 2, SandElement.bedrock);
        e.addActor(
          id: 'ball16',
          type: ActorType.ball,
          x: 15,
          y: 17,
          vx: 0.3,
          locked: true,
        );
        e.addMachine(
          id: 'gate16',
          type: MachineType.gate,
          gx: 24,
          gy: 14,
          w: 4,
          h: 13,
          dir: MachineDirection.down,
          locked: true,
          alwaysOn: false,
        );

        e.fillRect(6, 68, 48, 4, SandElement.bedrock);
        e.fillRect(52, 58, 3, 14, SandElement.bedrock);
        e.addActor(
          id: 'mouse16',
          type: ActorType.mouse,
          x: 12,
          y: 64,
          facing: 1,
          locked: true,
        );
        e.addMachine(
          id: 'plate16',
          type: MachineType.pressurePlate,
          gx: 36,
          gy: 64,
          w: 14,
          h: 4,
          locked: true,
        );

        e.fillRect(66, 8, 44, 3, SandElement.bedrock);
        e.fillRect(66, 8, 3, 62, SandElement.bedrock);
        e.fillRect(107, 8, 3, 62, SandElement.bedrock);
        e.fillRect(66, 68, 44, 3, SandElement.bedrock);
        e.addMachine(
          id: 'pout16',
          type: MachineType.portalOut,
          gx: 83,
          gy: 18,
          w: 10,
          h: 8,
          locked: true,
        );
        e.fillRect(69, 28, 38, 4, SandElement.wood);

        e.goal = GolfGoal(gx: 88, gy: 63);
      },
    ),

    // Level 17: Cat chases Mouse onto Spring -> Upper Plate -> Wire -> Golf Gate!
    ElementLabLevel(
      id: 'level_17_cat_chases_mouse',
      number: 17,
      title: 'Kat efter mus!',
      hint: '1) Sæt en Fjeder (→) på gulvet → 2) Sæt en Kat bag musen → 3) FORBIND knappen til golf-porten!',
      placeableMachines: const {MachineType.launcher: 1},
      placeableActors: const {ActorType.cat: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(58, 4, 58, 72, label: 'Låst');

        e.fillRect(8, 66, 52, 4, SandElement.bedrock);
        e.addActor(
          id: 'mouse17',
          type: ActorType.mouse,
          x: 28,
          y: 62,
          facing: -1,
          locked: true,
        );

        e.fillRect(58, 48, 24, 4, SandElement.bedrock);
        e.fillRect(79, 34, 3, 18, SandElement.bedrock);
        e.addMachine(
          id: 'plate17',
          type: MachineType.pressurePlate,
          gx: 62,
          gy: 44,
          w: 15,
          h: 4,
          locked: true,
        );

        // Upper-right golf chute held by gate17 -> Golf Hole!
        e.fillRect(64, 8, 3, 14, SandElement.bedrock);
        e.drawLine(66, 18, 108, 34, 2, SandElement.bedrock);
        e.fillRect(108, 22, 3, 16, SandElement.bedrock);
        e.addActor(
          id: 'ball17',
          type: ActorType.ball,
          x: 71,
          y: 13,
          vx: 0.35,
          locked: true,
        );
        e.addMachine(
          id: 'gate17',
          type: MachineType.gate,
          gx: 80,
          gy: 12,
          w: 4,
          h: 13,
          dir: MachineDirection.down,
          locked: true,
          alwaysOn: false,
        );
        e.goal = GolfGoal(gx: 102, gy: 28);
      },
    ),

    // Level 18: Gunpowder Conveyor + Mouse Triggered Lava Blast & Golf Ball!
    ElementLabLevel(
      id: 'level_18_bowling_blast',
      number: 18,
      title: 'Golf-braget',
      hint: '1) Bånd til krudt mod muren → 2) Ost til musen → 3) FORBIND knappen til både lava-røret og golf-porten!',
      placeableMachines: const {MachineType.conveyor: 1},
      placeableActors: const {ActorType.cheese: 2},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(48, 12, 68, 64, label: 'Låst');

        e.fillRect(6, 30, 3, 15, SandElement.bedrock);
        e.drawLine(8, 42, 98, 60, 2, SandElement.bedrock);
        e.fillRect(96, 60, 16, 3, SandElement.bedrock);
        e.fillRect(109, 46, 3, 17, SandElement.bedrock);

        e.addActor(
          id: 'ball18',
          type: ActorType.ball,
          x: 13,
          y: 37,
          vx: 0.4,
          locked: true,
        );
        e.addMachine(
          id: 'gate18',
          type: MachineType.gate,
          gx: 20,
          gy: 32,
          w: 4,
          h: 14,
          dir: MachineDirection.down,
          locked: true,
          alwaysOn: false,
        );

        e.addMachine(
          id: 'powder_pipe18',
          type: MachineType.emitter,
          gx: 26,
          gy: 6,
          dir: MachineDirection.down,
          emitterElement: SandElement.gunpowder,
          locked: true,
          alwaysOn: true,
        );
        // Sloped drain grate flush with the ramp under gunpowder pipe so ball rolls smoothly over it!
        e.drawLine(27, 46, 33, 47, 2, SandElement.drain);

        e.addMachine(
          id: 'fire_pipe18',
          type: MachineType.emitter,
          gx: 42,
          gy: 30,
          dir: MachineDirection.down,
          emitterElement: SandElement.lava,
          locked: true,
          alwaysOn: false,
        );

        e.fillRect(50, 34, 4, 19, SandElement.stone);

        e.fillRect(6, 68, 40, 4, SandElement.bedrock);
        e.fillRect(43, 58, 3, 14, SandElement.bedrock);
        e.addActor(
          id: 'mouse18',
          type: ActorType.mouse,
          x: 12,
          y: 64,
          facing: 1,
          locked: true,
        );
        e.addMachine(
          id: 'plate18',
          type: MachineType.pressurePlate,
          gx: 28,
          gy: 64,
          w: 14,
          h: 4,
          locked: true,
        );

        e.goal = GolfGoal(gx: 102, gy: 55);
      },
    ),

    // Level 19: Cheese Express (Fan blows Cheese to Mouse -> Wire -> Golf Gate!)
    ElementLabLevel(
      id: 'level_19_cheese_delivery',
      number: 19,
      title: 'Oste-ekspressen',
      hint: 'Blæs Ost over kløften til musen med en Blæser — og FORBIND vægtknappen til golf-porten!',
      placeableMachines: const {
        MachineType.fan: 1,
        MachineType.conveyor: 1,
      },
      placeableActors: const {ActorType.cheese: 2},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(56, 4, 60, 72, label: 'Låst');

        e.fillRect(8, 30, 38, 4, SandElement.bedrock);

        e.fillRect(58, 40, 52, 4, SandElement.bedrock);
        e.fillRect(58, 37, 3, 7, SandElement.bedrock);
        e.fillRect(107, 20, 3, 24, SandElement.bedrock);
        e.addActor(
          id: 'mouse19',
          type: ActorType.mouse,
          x: 65,
          y: 36,
          facing: 1,
          locked: true,
        );
        e.addMachine(
          id: 'plate19',
          type: MachineType.pressurePlate,
          gx: 75,
          gy: 36,
          w: 16,
          h: 4,
          locked: true,
        );

        e.fillRect(58, 42, 3, 14, SandElement.bedrock);
        e.drawLine(60, 52, 104, 68, 2, SandElement.bedrock);
        e.fillRect(104, 54, 3, 17, SandElement.bedrock);
        e.addActor(
          id: 'ball19',
          type: ActorType.ball,
          x: 65,
          y: 47,
          vx: 0.35,
          locked: true,
        );
        e.addMachine(
          id: 'gate19',
          type: MachineType.gate,
          gx: 74,
          gy: 45,
          w: 4,
          h: 13,
          dir: MachineDirection.down,
          locked: true,
          alwaysOn: false,
        );

        e.goal = GolfGoal(gx: 98, gy: 61);
      },
    ),

    // Level 20: The Ultimate 5-Stage Incredible Golf Machine Finale!
    ElementLabLevel(
      id: 'level_20_grand_finale',
      number: 20,
      title: 'Kæmpe-maskinen',
      hint: 'Byg hele kæden: Ost til mus → FORBIND knap→port A → Bånd til vandhjul → FORBIND hjul→port B → Fjeder til portal!',
      placeableMachines: const {
        MachineType.conveyor: 1,
        MachineType.launcher: 1,
      },
      placeableActors: const {
        ActorType.cheese: 2,
        ActorType.cat: 1,
      },
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addNoBuildZone(86, 4, 30, 72, label: 'Låst');

        e.fillRect(6, 68, 42, 4, SandElement.bedrock);
        e.fillRect(45, 56, 3, 16, SandElement.bedrock);
        e.addActor(
          id: 'mouse20',
          type: ActorType.mouse,
          x: 14,
          y: 64,
          facing: 1,
          locked: true,
        );
        e.addMachine(
          id: 'plate20',
          type: MachineType.pressurePlate,
          gx: 26,
          gy: 64,
          w: 15,
          h: 4,
          locked: true,
        );

        e.fillRect(18, 6, 3, 20, SandElement.bedrock);
        e.fillRect(38, 6, 3, 20, SandElement.bedrock);
        e.fillRect(21, 14, 17, 9, SandElement.water);
        e.addActor(
          id: 'ball20',
          type: ActorType.ball,
          x: 29,
          y: 12,
          locked: true,
        );
        e.addMachine(
          id: 'gate20_a',
          type: MachineType.gate,
          gx: 21,
          gy: 24,
          w: 17,
          h: 4,
          locked: true,
          alwaysOn: false,
        );

        e.addMachine(
          id: 'wheel20',
          type: MachineType.waterWheel,
          gx: 46,
          gy: 36,
          w: 11,
          h: 11,
          locked: true,
        );

        e.fillRect(48, 62, 26, 3, SandElement.bedrock);
        e.addMachine(
          id: 'pin20',
          type: MachineType.portalIn,
          gx: 72,
          gy: 30,
          w: 12,
          h: 12,
          locked: true,
          targetIds: ['pout20'],
        );

        e.fillRect(88, 8, 3, 62, SandElement.bedrock);
        e.fillRect(108, 8, 3, 62, SandElement.bedrock);
        e.fillRect(88, 68, 23, 3, SandElement.bedrock);
        e.addMachine(
          id: 'pout20',
          type: MachineType.portalOut,
          gx: 94,
          gy: 12,
          w: 10,
          h: 8,
          locked: true,
        );
        e.addMachine(
          id: 'gate20_b',
          type: MachineType.gate,
          gx: 91,
          gy: 36,
          w: 17,
          h: 4,
          locked: true,
          alwaysOn: false,
        );

        e.goal = GolfGoal(gx: 99, gy: 63);
      },
    ),

    // Free Sandbox (100% unrestricted, live physics!)
    ElementLabLevel(
      id: 'sandbox_free',
      number: 0,
      title: 'Fri Sandkasse',
      hint: 'Byg dine egne maskiner, forbind dem med ledninger og leg med alle elementer og figurer!',
      allowedElements: SandElement.sandboxElements,
      placeableMachines: {
        for (final m in MachineType.sandboxMachines) m: 99,
      },
      placeableActors: {
        for (final a in ActorType.sandboxActors) a: 99,
      },
      canWire: true,
      isSandbox: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
      },
    ),
  ];

  static final List<SandboxPreset> sandboxPresets = [
    SandboxPreset(
      id: 'blank',
      title: 'Tom sandkasse',
      emoji: '🧹',
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
      },
    ),
    SandboxPreset(
      id: 'volcano',
      title: 'Vulkan & Regn',
      emoji: '🌋',
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.drawLine(34, 75, 55, 36, 4, SandElement.stone);
        e.drawLine(86, 75, 65, 36, 4, SandElement.stone);
        e.fillRect(55, 42, 10, 34, SandElement.lava);
        e.addMachine(
          type: MachineType.emitter,
          gx: 56,
          gy: 34,
          dir: MachineDirection.up,
          emitterElement: SandElement.lava,
          alwaysOn: true,
        );
        e.addMachine(
          type: MachineType.emitter,
          gx: 18,
          gy: 6,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          alwaysOn: true,
        );
        e.addMachine(
          type: MachineType.emitter,
          gx: 94,
          gy: 6,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          alwaysOn: true,
        );
        e.fillRect(4, 68, 28, 9, SandElement.sand);
        e.fillRect(88, 68, 28, 9, SandElement.sand);
        e.fillRect(14, 62, 4, 6, SandElement.plant);
        e.fillRect(102, 62, 4, 6, SandElement.plant);
      },
    ),
    SandboxPreset(
      id: 'contraption',
      title: 'Skør Maskine',
      emoji: '⚙️',
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.addMachine(
          id: 'pipe_sand',
          type: MachineType.emitter,
          gx: 12,
          gy: 10,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          alwaysOn: true,
        );
        e.addMachine(
          id: 'belt_demo',
          type: MachineType.conveyor,
          gx: 10,
          gy: 36,
          w: 28,
          h: 4,
          dir: MachineDirection.right,
          alwaysOn: true,
        );
        e.addMachine(
          id: 'spring_demo',
          type: MachineType.launcher,
          gx: 40,
          gy: 48,
          w: 12,
          h: 4,
          dir: MachineDirection.right,
          alwaysOn: true,
        );
        e.addMachine(
          id: 'pin_demo',
          type: MachineType.portalIn,
          gx: 52,
          gy: 22,
          w: 10,
          h: 10,
          targetIds: ['pout_demo'],
        );
        e.addMachine(
          id: 'pout_demo',
          type: MachineType.portalOut,
          gx: 86,
          gy: 10,
          w: 10,
          h: 8,
        );
        e.addMachine(
          id: 'wheel_demo',
          type: MachineType.waterWheel,
          gx: 86,
          gy: 32,
          w: 11,
          h: 11,
          targetIds: ['fan_demo'],
        );
        e.addMachine(
          id: 'fan_demo',
          type: MachineType.fan,
          gx: 66,
          gy: 58,
          w: 8,
          h: 8,
          dir: MachineDirection.left,
          alwaysOn: false,
        );
        e.fillRect(80, 62, 34, 14, SandElement.water);
      },
    ),
    SandboxPreset(
      id: 'cat_and_mouse',
      title: 'Kat & Mus-bane',
      emoji: '🐱',
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.fillRect(6, 66, 108, 4, SandElement.bedrock);
        e.drawLine(10, 26, 46, 38, 2, SandElement.bedrock);
        e.addMachine(
          id: 'cm_belt',
          type: MachineType.conveyor,
          gx: 46,
          gy: 40,
          w: 30,
          h: 4,
          dir: MachineDirection.right,
          alwaysOn: true,
        );
        e.addMachine(
          id: 'cm_spring',
          type: MachineType.launcher,
          gx: 86,
          gy: 62,
          w: 14,
          h: 4,
          dir: MachineDirection.left,
          alwaysOn: true,
        );
        e.addMachine(
          id: 'cm_wheel',
          type: MachineType.waterWheel,
          gx: 50,
          gy: 54,
          w: 11,
          h: 11,
          targetIds: ['cm_fan'],
        );
        e.addMachine(
          id: 'cm_fan',
          type: MachineType.fan,
          gx: 8,
          gy: 52,
          w: 8,
          h: 10,
          dir: MachineDirection.right,
          alwaysOn: false,
        );
        e.addActor(type: ActorType.mouse, x: 34, y: 61, facing: 1);
        e.addActor(type: ActorType.cheese, x: 74, y: 61);
        e.addActor(type: ActorType.cat, x: 18, y: 20, facing: 1);
        e.addActor(type: ActorType.ball, x: 28, y: 18, vx: 0.5);
        e.addActor(type: ActorType.ball, x: 60, y: 34, vx: 0.4);
      },
    ),
  ];
}
