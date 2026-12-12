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
    // Level 1: Bridge the Waterfall (NO water paint! Build a bridge/conveyor & press START!)
    ElementLabLevel(
      id: 'level_1_waterfall',
      number: 1,
      title: 'Vandfaldet',
      hint: 'Byg en bro af Træ (eller sæt båndet) over kløften og tryk START!',
      allowedElements: const [SandElement.wood],
      elementBudget: 260,
      placeableMachines: const {MachineType.conveyor: 1},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.elementBudget = 260;
        // Protect diamond vault on the right
        e.addNoBuildZone(78, 38, 38, 38, label: 'Låst');
        // Water emitter at upper left
        e.addMachine(
          id: 'pipe1',
          type: MachineType.emitter,
          gx: 14,
          gy: 6,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          locked: true,
          alwaysOn: true,
        );
        // Sloped upper chute
        e.drawLine(8, 22, 44, 34, 2, SandElement.bedrock);
        // Receiving chute into goal weight-button cup wired to the Diamond!
        e.drawLine(72, 44, 92, 54, 2, SandElement.bedrock);
        e.fillRect(88, 54, 3, 18, SandElement.bedrock);
        e.fillRect(108, 52, 3, 20, SandElement.bedrock);
        e.fillRect(88, 70, 23, 3, SandElement.bedrock);
        e.addMachine(
          id: 'goal_plate1',
          type: MachineType.pressurePlate,
          gx: 92,
          gy: 66,
          w: 15,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 100,
          gy: 40,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate1'],
        );
      },
    ),

    // Level 2: Ice Melter Fan (Place Fan to blow Fire Pipe flames onto locked Ice wall!)
    ElementLabLevel(
      id: 'level_2_ice_prison',
      number: 2,
      title: 'Is-blæseren',
      hint: 'Sæt en Blæser bag ild-røret så flammerne smelter isvæggen og frigiver vandet!',
      placeableMachines: const {MachineType.fan: 1},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Right half (ice wall, water tank & diamond) is locked!
        e.addNoBuildZone(56, 4, 60, 72, label: 'Låst');

        // Locked fire pipe emitting rising flames right in the wind corridor!
        e.addMachine(
          id: 'fire_pipe2',
          type: MachineType.emitter,
          gx: 42,
          gy: 28,
          dir: MachineDirection.up,
          emitterElement: SandElement.fire,
          locked: true,
          alwaysOn: true,
        );
        // Guide floor under the fire stream (stops at x=52 so melted water drops straight down!)
        e.fillRect(14, 34, 38, 3, SandElement.bedrock);

        // Water tank held back by a vertical Ice wall facing left!
        e.fillRect(58, 10, 48, 3, SandElement.bedrock);
        e.fillRect(103, 10, 3, 27, SandElement.bedrock);
        e.fillRect(58, 34, 48, 3, SandElement.bedrock);
        e.fillRect(58, 13, 3, 21, SandElement.ice);
        e.fillRect(61, 15, 42, 19, SandElement.water);

        // Funnel below ice wall guiding released water onto Goal Button -> Diamond!
        e.drawLine(54, 42, 72, 58, 2, SandElement.bedrock);
        e.fillRect(70, 56, 3, 16, SandElement.bedrock);
        e.fillRect(92, 56, 3, 16, SandElement.bedrock);
        e.fillRect(70, 70, 25, 3, SandElement.bedrock);
        e.addMachine(
          id: 'goal_plate2',
          type: MachineType.pressurePlate,
          gx: 74,
          gy: 66,
          w: 16,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 104,
          gy: 56,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate2'],
        );
      },
    ),

    // Level 3: Sand Conveyor + Wire Button -> Gate!
    ElementLabLevel(
      id: 'level_3_sand_button',
      number: 3,
      title: 'Lednings-låsen',
      hint: 'Sæt et Transportbånd under sand-røret hen til vægtknappen — og FORBIND knappen til porten!',
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Right side (water tank, gate & diamond) is locked!
        e.addNoBuildZone(64, 4, 52, 72, label: 'Låst');

        // Sand pipe drops sand on far left, missing the pressure plate!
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

        // Pressure plate sits to the right — UNWIRED!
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

        // Upper-right water reservoir sealed by gate3
        e.fillRect(68, 8, 3, 28, SandElement.bedrock);
        e.fillRect(106, 8, 3, 28, SandElement.bedrock);
        e.fillRect(68, 33, 12, 3, SandElement.bedrock);
        e.fillRect(95, 33, 14, 3, SandElement.bedrock);
        e.fillRect(71, 12, 34, 20, SandElement.water);
        e.addMachine(
          id: 'gate3',
          type: MachineType.gate,
          gx: 80,
          gy: 33,
          w: 15,
          h: 4,
          locked: true,
          alwaysOn: false,
        );

        // Goal Button basin directly underneath gate -> unlocks Diamond!
        e.fillRect(74, 54, 3, 18, SandElement.bedrock);
        e.fillRect(96, 54, 3, 18, SandElement.bedrock);
        e.fillRect(74, 70, 25, 3, SandElement.bedrock);
        e.addMachine(
          id: 'goal_plate3',
          type: MachineType.pressurePlate,
          gx: 78,
          gy: 66,
          w: 16,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 107,
          gy: 56,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate3'],
        );
      },
    ),

    // Level 4: Waterwheel Chain (Route Water to Wheel + Wire Wheel -> Fan -> Sand!)
    ElementLabLevel(
      id: 'level_4_waterwheel',
      number: 4,
      title: 'Vandmølle-kæden',
      hint: 'Led vandet hen på vandhjulet (med Træ eller Bånd) og FORBIND vandhjulet til blæseren!',
      allowedElements: const [SandElement.wood],
      elementBudget: 180,
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.elementBudget = 180;
        // Right half (sand pipe, fan, diamond) is locked!
        e.addNoBuildZone(44, 4, 72, 72, label: 'Låst');

        // Offset water pipe on far upper-left (misses wheel unless routed!)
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

        // Waterwheel UNWIRED!
        e.addMachine(
          id: 'wheel4',
          type: MachineType.waterWheel,
          gx: 26,
          gy: 38,
          w: 12,
          h: 12,
          locked: true,
        );

        // Unpowered Fan aimed right
        e.addMachine(
          id: 'fan4',
          type: MachineType.fan,
          gx: 46,
          gy: 32,
          w: 8,
          h: 10,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: false,
        );
        // Sand pipe dropping right in front of fan4
        e.addMachine(
          id: 'sand_pipe4',
          type: MachineType.emitter,
          gx: 58,
          gy: 8,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          locked: true,
          alwaysOn: true,
        );

        // Divider wall & Goal Button catch basket -> unlocks Diamond!
        e.fillRect(72, 46, 3, 28, SandElement.bedrock);
        e.fillRect(72, 70, 34, 3, SandElement.bedrock);
        e.fillRect(103, 46, 3, 27, SandElement.bedrock);
        e.addMachine(
          id: 'goal_plate4',
          type: MachineType.pressurePlate,
          gx: 78,
          gy: 66,
          w: 22,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 98,
          gy: 32,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate4'],
        );
      },
    ),

    // Level 5: Oil & Fire Relay over Water Moat (Route Oil + Blow Fire onto floating oil!)
    ElementLabLevel(
      id: 'level_5_oil_bridge',
      number: 5,
      title: 'Ild over vandet',
      hint: 'Led olien ud på vandet med et Bånd, og blæs flammerne hen på olien med en Blæser!',
      placeableMachines: const {
        MachineType.conveyor: 1,
        MachineType.fan: 1,
      },
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Right side (moat + wood wall + fire diamond vault) is locked!
        e.addNoBuildZone(44, 18, 72, 58, label: 'Låst');

        // Oil emitter on far upper-left (needs conveyor to reach moat!)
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
        // Fire emitter at mid-left (needs fan to push flames right onto the oil!)
        e.addMachine(
          id: 'fire_pipe5',
          type: MachineType.emitter,
          gx: 30,
          gy: 32,
          dir: MachineDirection.down,
          emitterElement: SandElement.fire,
          locked: true,
          alwaysOn: true,
        );

        // Wide water moat basin
        e.fillRect(44, 48, 3, 24, SandElement.bedrock);
        e.fillRect(44, 69, 64, 3, SandElement.bedrock);
        e.fillRect(105, 34, 3, 38, SandElement.bedrock);
        e.fillRect(76, 22, 32, 3, SandElement.bedrock);
        e.fillRect(47, 54, 37, 15, SandElement.water);

        // Wooden wall separating moat from heat sensor vault!
        e.fillRect(84, 42, 4, 27, SandElement.wood);
        e.fillRect(88, 52, 16, 4, SandElement.wood);
        e.addMachine(
          id: 'goal_heat5',
          type: MachineType.heatSensor,
          gx: 93,
          gy: 40,
          w: 9,
          h: 8,
          locked: true,
        );

        e.diamond = DiamondGoal(
          gx: 98,
          gy: 14,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_heat5'],
        );
      },
    ),

    // Level 6: Portal Greenhouse (Route Water into Portal Ind & Wire to Portal Ud above Plant!)
    ElementLabLevel(
      id: 'level_6_beanstalk',
      number: 6,
      title: 'Portal-drivhuset',
      hint: 'Placer Portal Ind under vandet, byg et Bånd til den og FORBIND den til Portal Ud i drivhuset!',
      placeableMachines: const {
        MachineType.portalIn: 1,
        MachineType.conveyor: 1,
      },
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Sealed greenhouse on right is completely locked!
        e.addNoBuildZone(52, 4, 64, 72, label: 'Låst');

        // Water pipe on far upper-left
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
        // Divider wall separating left lab from greenhouse
        e.fillRect(50, 4, 3, 72, SandElement.bedrock);

        // Greenhouse interior: Portal Out hangs directly above the flower pot!
        e.addMachine(
          id: 'pout6',
          type: MachineType.portalOut,
          gx: 78,
          gy: 42,
          w: 10,
          h: 8,
          locked: true,
        );
        // Flower pot & starter sprout
        e.fillRect(66, 58, 3, 16, SandElement.bedrock);
        e.fillRect(98, 58, 3, 16, SandElement.bedrock);
        e.fillRect(66, 72, 35, 3, SandElement.bedrock);
        e.fillRect(69, 68, 29, 4, SandElement.sand);
        e.fillRect(80, 56, 6, 12, SandElement.plant);

        // Sky diamond above the plant (sized for realistic steady vine growth!)
        e.diamond = DiamondGoal(
          gx: 83,
          gy: 32,
          radius: 7,
          type: DiamondGoalType.plant,
          targetAmount: 6,
        );
      },
    ),

    // Level 7: Steam Chimney (Route Water to Lava + Wire Heat Sensor -> Gate!)
    ElementLabLevel(
      id: 'level_7_steam_chimney',
      number: 7,
      title: 'Damp-skorstenen',
      hint: 'Led vandet ned på lavaen (med Bånd eller Træ) og FORBIND varmesensoren til porten!',
      allowedElements: const [SandElement.wood],
      elementBudget: 160,
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.elementBudget = 160;
        // Lock the chimney top sensor + right water vault!
        e.addNoBuildZone(26, 6, 20, 14, label: 'Låst');
        e.addNoBuildZone(62, 4, 54, 72, label: 'Låst');

        // Offset water pipe on far upper-left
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

        // Chimney on left-center with Lava pit at bottom
        e.fillRect(24, 28, 3, 46, SandElement.bedrock);
        e.fillRect(46, 20, 3, 54, SandElement.bedrock);
        e.fillRect(24, 72, 25, 3, SandElement.bedrock);
        e.fillRect(27, 62, 19, 10, SandElement.lava);

        // Heat sensor at top of chimney — UNWIRED!
        e.addMachine(
          id: 'heat7',
          type: MachineType.heatSensor,
          gx: 33,
          gy: 10,
          w: 9,
          h: 8,
          locked: true,
        );

        // Right-side water reservoir held by gate7
        e.fillRect(68, 10, 3, 28, SandElement.bedrock);
        e.fillRect(104, 10, 3, 28, SandElement.bedrock);
        e.fillRect(68, 35, 12, 3, SandElement.bedrock);
        e.fillRect(94, 35, 13, 3, SandElement.bedrock);
        e.fillRect(71, 14, 32, 20, SandElement.water);

        e.addMachine(
          id: 'gate7',
          type: MachineType.gate,
          gx: 80,
          gy: 35,
          w: 14,
          h: 4,
          locked: true,
          alwaysOn: false,
        );

        // Goal Button basin below gate -> unlocks Diamond!
        e.fillRect(74, 54, 3, 18, SandElement.bedrock);
        e.fillRect(96, 54, 3, 18, SandElement.bedrock);
        e.fillRect(74, 70, 25, 3, SandElement.bedrock);
        e.addMachine(
          id: 'goal_plate7',
          type: MachineType.pressurePlate,
          gx: 78,
          gy: 66,
          w: 16,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 107,
          gy: 56,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate7'],
        );
      },
    ),

    // Level 8: Gunpowder Conveyor + Delayed Fire Trigger!
    ElementLabLevel(
      id: 'level_8_powder_conveyor',
      number: 8,
      title: 'Krudt-ekspressen',
      hint: 'Sæt et Bånd til krudtet mod stenmuren — og FORBIND vægtknappen til ild-røret så den sprænger!',
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Lock the stone wall, water tank, and diamond
        e.addNoBuildZone(50, 10, 66, 66, label: 'Låst');

        // Gunpowder emitter on left
        e.addMachine(
          id: 'powder_pipe8',
          type: MachineType.emitter,
          gx: 24,
          gy: 20,
          dir: MachineDirection.down,
          emitterElement: SandElement.gunpowder,
          locked: true,
          alwaysOn: true,
        );

        // Slow sand timer on far left filling plate8 -> UNWIRED to fire_pipe8!
        e.addMachine(
          id: 'sand_timer8',
          type: MachineType.emitter,
          gx: 10,
          gy: 8,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          locked: true,
          alwaysOn: true,
        );
        e.fillRect(6, 54, 3, 14, SandElement.bedrock);
        e.fillRect(22, 54, 3, 14, SandElement.bedrock);
        e.fillRect(6, 66, 19, 3, SandElement.bedrock);
        e.addMachine(
          id: 'plate8',
          type: MachineType.pressurePlate,
          gx: 9,
          gy: 62,
          w: 13,
          h: 4,
          locked: true,
        );

        // Lava igniter pipe hovering right over where gunpowder piles against the stone wall!
        e.addMachine(
          id: 'fire_pipe8',
          type: MachineType.emitter,
          gx: 45,
          gy: 22,
          dir: MachineDirection.down,
          emitterElement: SandElement.lava,
          locked: true,
          alwaysOn: false,
        );

        // Water tank behind a blastable stone wall
        e.fillRect(50, 16, 56, 3, SandElement.bedrock);
        e.fillRect(103, 16, 3, 30, SandElement.bedrock);
        e.fillRect(50, 43, 56, 3, SandElement.bedrock);
        e.fillRect(50, 19, 4, 24, SandElement.stone);
        e.fillRect(54, 22, 48, 21, SandElement.water);

        // Sloped ramp catching released water directly below the breached wall -> Goal Button!
        e.drawLine(46, 48, 78, 60, 2, SandElement.bedrock);
        e.fillRect(76, 56, 3, 16, SandElement.bedrock);
        e.fillRect(98, 56, 3, 16, SandElement.bedrock);
        e.fillRect(76, 70, 25, 3, SandElement.bedrock);
        e.addMachine(
          id: 'goal_plate8',
          type: MachineType.pressurePlate,
          gx: 80,
          gy: 66,
          w: 16,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 108,
          gy: 58,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate8'],
        );
      },
    ),

    // Level 9: Acid & Water Timed Portal Chemistry!
    ElementLabLevel(
      id: 'level_9_portal_acid',
      number: 9,
      title: 'Portal-kemi',
      hint: 'Send Syre ind i portalen med et Bånd — og FORBIND sand-knappen til vand-røret så vand kommer bagefter!',
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Sealed right vault is locked!
        e.addNoBuildZone(60, 4, 56, 72, label: 'Låst');

        // Acid emitter on upper-left (needs conveyor to reach Portal In!)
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

        // Water emitter positioned right over Portal In — starts OFF until wired!
        e.addMachine(
          id: 'water_pipe9',
          type: MachineType.emitter,
          gx: 34,
          gy: 14,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          locked: true,
          alwaysOn: false,
        );

        // Sand timer with slow funnel filling plate9 so Acid dissolves stone BEFORE Water turns on!
        e.addMachine(
          id: 'sand_timer9',
          type: MachineType.emitter,
          gx: 10,
          gy: 42,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          locked: true,
          alwaysOn: true,
        );
        // Tall sand cup below sand_timer9 so it takes ~4 seconds to reach plate9!
        e.fillRect(6, 52, 3, 22, SandElement.bedrock);
        e.fillRect(26, 52, 3, 22, SandElement.bedrock);
        e.fillRect(6, 72, 23, 3, SandElement.bedrock);
        e.fillRect(14, 56, 3, 16, SandElement.bedrock);
        e.addMachine(
          id: 'plate9',
          type: MachineType.pressurePlate,
          gx: 17,
          gy: 68,
          w: 9,
          h: 4,
          locked: true,
        );

        // Portal In on center-bottom
        e.addMachine(
          id: 'pin9',
          type: MachineType.portalIn,
          gx: 33,
          gy: 56,
          w: 10,
          h: 8,
          locked: true,
          targetIds: ['pout9'],
        );

        // Sealed upper-right vault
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
        // Stone seal inside vault (2 cells thick so 1:1 acid eats cleanly through!)
        e.fillRect(65, 34, 40, 2, SandElement.stone);

        // Goal Button at bottom of vault -> unlocks Diamond!
        e.addMachine(
          id: 'goal_plate9',
          type: MachineType.pressurePlate,
          gx: 76,
          gy: 64,
          w: 18,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 98,
          gy: 50,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate9'],
        );
      },
    ),

    // Level 10: Double Power Plant (Conveyor + 2-stage Wiring Chain!)
    ElementLabLevel(
      id: 'level_10_incredible_machine',
      number: 10,
      title: 'Dobbelt-kraftværket',
      hint: '1) Bånd fra sand til knap → 2) FORBIND knap→port → 3) FORBIND vandhjul→blæser og ild-rør!',
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Right vault & upper water tank locked
        e.addNoBuildZone(56, 4, 60, 72, label: 'Låst');

        // Sand pipe drops at far left -> needs conveyor to reach plate_a!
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

        // Pressure plate UNWIRED to gate_a!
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

        // Water tank + refill pipe held by gate_a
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

        // Waterwheel UNWIRED to fire_pipe & fan_b!
        e.addMachine(
          id: 'wheel_b',
          type: MachineType.waterWheel,
          gx: 49,
          gy: 38,
          w: 11,
          h: 11,
          locked: true,
        );

        // Fire tunnel -> Ice wall -> Heat sensor!
        e.addMachine(
          id: 'fan_b',
          type: MachineType.fan,
          gx: 66,
          gy: 28,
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
          gy: 22,
          dir: MachineDirection.down,
          emitterElement: SandElement.fire,
          locked: true,
          alwaysOn: false,
        );
        e.fillRect(66, 38, 38, 3, SandElement.bedrock);
        e.fillRect(85, 24, 3, 14, SandElement.ice);
        e.addMachine(
          id: 'heat_c',
          type: MachineType.heatSensor,
          gx: 94,
          gy: 28,
          w: 9,
          h: 8,
          locked: true,
        );

        e.fillRect(84, 52, 3, 20, SandElement.bedrock);
        e.fillRect(108, 52, 3, 20, SandElement.bedrock);
        e.fillRect(84, 70, 27, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 97,
          gy: 61,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['plate_a', 'wheel_b', 'heat_c'],
        );
      },
    ),

    // Level 11: Lure Mouse + Wire Button -> Gate!
    ElementLabLevel(
      id: 'level_11_mouse_cheese',
      number: 11,
      title: 'Muse-lokkemad',
      hint: 'Læg Ost så musen løber hen på vægtknappen — og FORBIND knappen til vandporten!',
      placeableActors: const {ActorType.cheese: 2},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Right water tank, gate & diamond are locked!
        e.addNoBuildZone(66, 4, 50, 72, label: 'Låst');

        e.fillRect(6, 58, 56, 4, SandElement.bedrock);
        e.fillRect(59, 44, 3, 18, SandElement.bedrock);
        e.addActor(
          id: 'mouse11',
          type: ActorType.mouse,
          x: 16,
          y: 54,
          facing: 1,
          locked: true,
        );
        // Unwired pressure plate!
        e.addMachine(
          id: 'plate11',
          type: MachineType.pressurePlate,
          gx: 38,
          gy: 54,
          w: 14,
          h: 4,
          locked: true,
        );

        // Right water tank sealed by gate11
        e.fillRect(72, 8, 3, 28, SandElement.bedrock);
        e.fillRect(108, 8, 3, 28, SandElement.bedrock);
        e.fillRect(72, 33, 11, 3, SandElement.bedrock);
        e.fillRect(97, 33, 14, 3, SandElement.bedrock);
        e.fillRect(75, 12, 32, 20, SandElement.water);
        e.addMachine(
          id: 'gate11',
          type: MachineType.gate,
          gx: 83,
          gy: 33,
          w: 14,
          h: 4,
          locked: true,
          alwaysOn: false,
        );

        e.fillRect(76, 54, 3, 18, SandElement.bedrock);
        e.fillRect(98, 54, 3, 18, SandElement.bedrock);
        e.fillRect(76, 70, 25, 3, SandElement.bedrock);
        e.addMachine(
          id: 'goal_plate11',
          type: MachineType.pressurePlate,
          gx: 80,
          gy: 66,
          w: 16,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 108,
          gy: 56,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate11'],
        );
      },
    ),

    // Level 12: Ball Bridge + Spring Jump into Locked Basket!
    ElementLabLevel(
      id: 'level_12_rolling_ball',
      number: 12,
      title: 'Rulle-fjederen',
      hint: 'Byg en bro af Træ over første kløft og sæt en Fjeder (→) som skyder bolden op i diamant-kurven!',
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
        // High diamond basket is locked!
        e.addNoBuildZone(82, 20, 34, 56, label: 'Låst');

        // Upper-left launch chute
        e.drawLine(8, 20, 34, 32, 2, SandElement.bedrock);
        // Middle landing deck before final spring jump
        e.fillRect(54, 52, 24, 4, SandElement.bedrock);

        // High right diamond basket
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
        e.diamond = DiamondGoal(
          gx: 98,
          gy: 36,
          radius: 8,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
      },
    ),

    // Level 13: Mouse Hamster Wheel + Wire -> Fan -> Sand!
    ElementLabLevel(
      id: 'level_13_mouse_wheel',
      number: 13,
      title: 'Hamster-kraftværket',
      hint: 'FORBIND vandhjulet til blæseren og lok musen gennem hjulet med Ost så sandet blæser til diamanten!',
      placeableActors: const {ActorType.cheese: 3, ActorType.mouse: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Right half (fan, sand pipe, diamond) is locked!
        e.addNoBuildZone(48, 4, 68, 72, label: 'Låst');

        e.fillRect(6, 62, 56, 4, SandElement.bedrock);
        e.fillRect(60, 46, 3, 20, SandElement.bedrock);
        e.addActor(
          id: 'mouse13',
          type: ActorType.mouse,
          x: 14,
          y: 58,
          facing: 1,
          locked: true,
        );
        // Unwired waterwheel!
        e.addMachine(
          id: 'wheel13',
          type: MachineType.waterWheel,
          gx: 28,
          gy: 50,
          w: 12,
          h: 12,
          locked: true,
        );

        e.addMachine(
          id: 'fan13',
          type: MachineType.fan,
          gx: 50,
          gy: 24,
          w: 8,
          h: 10,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: false,
        );
        e.addMachine(
          id: 'sand_pipe13',
          type: MachineType.emitter,
          gx: 62,
          gy: 6,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          locked: true,
          alwaysOn: true,
        );

        e.fillRect(76, 42, 3, 30, SandElement.bedrock);
        e.fillRect(76, 70, 30, 3, SandElement.bedrock);
        e.fillRect(103, 42, 3, 31, SandElement.bedrock);
        e.addMachine(
          id: 'goal_plate13',
          type: MachineType.pressurePlate,
          gx: 80,
          gy: 66,
          w: 22,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 98,
          gy: 30,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate13'],
        );
      },
    ),

    // Level 14: Cat Bats Ball -> Spring -> Portal -> Locked Diamond Vault!
    ElementLabLevel(
      id: 'level_14_cat_kicks_ball',
      number: 14,
      title: 'Kat, Fjeder & Portal',
      hint: '1) Sæt en Kat bag bolden → 2) Sæt Fjeder (→) → 3) Sæt Portal Ind i luften og FORBIND til Portal Ud!',
      placeableMachines: const {
        MachineType.launcher: 1,
        MachineType.portalIn: 1,
      },
      placeableActors: const {ActorType.cat: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Sealed right vault & ball starting area are locked!
        e.addNoBuildZone(82, 4, 34, 72, label: 'Låst');

        e.fillRect(8, 62, 70, 4, SandElement.bedrock);
        // Stationary ball waiting to be batted
        e.addActor(
          id: 'ball14',
          type: ActorType.ball,
          x: 40,
          y: 58,
          vx: 0,
          locked: true,
        );

        // Sealed diamond vault on right with Portal Out inside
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
        e.diamond = DiamondGoal(
          gx: 97,
          gy: 56,
          radius: 7,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
      },
    ),

    // Level 15: Route Water Pipe to Splash Cat -> Cat leaps onto Plate -> Wire Plate -> Ball Gate!
    ElementLabLevel(
      id: 'level_15_wet_cat',
      number: 15,
      title: 'Vandskræk-katten',
      hint: 'Led vandet fra røret ned på katten (med Bånd/Træ) og FORBIND knappen til bold-porten!',
      allowedElements: const [SandElement.wood],
      elementBudget: 160,
      placeableMachines: const {MachineType.conveyor: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        e.elementBudget = 160;
        // Lock the right ball chute & diamond!
        e.addNoBuildZone(62, 4, 54, 72, label: 'Låst');

        // Offset water pipe on top-left (misses cat unless routed!)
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

        // Lower-left cat perch with left wall, drain, and easy 4-cell hop onto plate15!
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

        // Upper-right ball chute blocked by vertical gate15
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

        e.diamond = DiamondGoal(
          gx: 102,
          gy: 31,
          radius: 7,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
      },
    ),

    // Level 16: Portal Burn + Mouse Gate Ball Release!
    ElementLabLevel(
      id: 'level_16_portal_ball',
      number: 16,
      title: 'Ild-portalen & bolden',
      hint: 'Blæs ilden ind i portalen for at brænde træet — og lok musen til knappen (FORBIND til porten) for at slippe bolden!',
      placeableMachines: const {
        MachineType.fan: 1,
        MachineType.conveyor: 1,
      },
      placeableActors: const {ActorType.cheese: 2},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Sealed right vault is completely locked!
        e.addNoBuildZone(64, 4, 52, 72, label: 'Låst');

        // Locked Fire Pipe emitting rising flames right in front of Portal In!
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
        // Backstop wall behind Portal In so rolling balls drop straight inside!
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

        // Upper-left ball held by gate16 -> rolls onto conveyor into Portal In!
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

        // Bottom-left mouse + unwired pressure plate -> delays ball while fire burns wood!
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

        // Sealed bedrock vault on right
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

        e.diamond = DiamondGoal(
          gx: 88,
          gy: 58,
          radius: 7,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
      },
    ),

    // Level 17: Cat chases Mouse onto YOUR Spring -> Upper Plate -> Wire Gate!
    ElementLabLevel(
      id: 'level_17_cat_chases_mouse',
      number: 17,
      title: 'Kat efter mus!',
      hint: '1) Sæt en Fjeder (→) på gulvet → 2) Sæt en Kat bag musen → 3) FORBIND knappen til vandporten!',
      placeableMachines: const {MachineType.launcher: 1},
      placeableActors: const {ActorType.cat: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Right half (upper plate, water tank, gate & diamond) is locked!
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

        // Upper ledge with unwired Pressure Plate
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

        // Right water tank & Diamond
        e.fillRect(84, 8, 3, 26, SandElement.bedrock);
        e.fillRect(110, 8, 3, 26, SandElement.bedrock);
        e.fillRect(87, 12, 22, 18, SandElement.water);
        e.addMachine(
          id: 'gate17',
          type: MachineType.gate,
          gx: 87,
          gy: 31,
          w: 22,
          h: 4,
          locked: true,
          alwaysOn: false,
        );
        e.fillRect(84, 56, 3, 16, SandElement.bedrock);
        e.fillRect(108, 56, 3, 16, SandElement.bedrock);
        e.fillRect(84, 70, 27, 3, SandElement.bedrock);
        e.addMachine(
          id: 'goal_plate17',
          type: MachineType.pressurePlate,
          gx: 88,
          gy: 66,
          w: 18,
          h: 4,
          locked: true,
        );
        e.diamond = DiamondGoal(
          gx: 98,
          gy: 46,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 14,
          requiredTriggerIds: const ['goal_plate17'],
        );
      },
    ),

    // Level 18: Gunpowder Conveyor + Mouse Triggered Fire & Bowling Ball!
    ElementLabLevel(
      id: 'level_18_bowling_blast',
      number: 18,
      title: 'Bowling-braget',
      hint: '1) Bånd til krudt mod muren → 2) Ost til musen → 3) FORBIND knappen til både ild-røret og bold-porten!',
      placeableMachines: const {MachineType.conveyor: 1},
      placeableActors: const {ActorType.cheese: 2},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Stone wall & diamond lane are locked!
        e.addNoBuildZone(48, 12, 68, 64, label: 'Låst');

        // Lower-middle bowling ramp from left to Diamond (clear of the upper powder conveyor!)
        e.fillRect(6, 30, 3, 15, SandElement.bedrock);
        e.drawLine(8, 42, 98, 60, 2, SandElement.bedrock);
        e.fillRect(96, 60, 16, 3, SandElement.bedrock);
        e.fillRect(109, 46, 3, 17, SandElement.bedrock);

        // Waiting ball held back by gate18!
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

        // Gunpowder pipe + unwired lava-igniter pipe above the stone wall!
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

        // Blastable stone wall blocking the bowling ramp
        e.fillRect(50, 34, 4, 19, SandElement.stone);

        // Bottom-left Mouse + unwired plate18 (controls both fire_pipe18 and gate18!)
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

        e.diamond = DiamondGoal(
          gx: 102,
          gy: 54,
          radius: 7,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
      },
    ),

    // Level 19: Cheese Express (Fan blows Cheese across chasm to locked Mouse -> Wire Plate -> Ball Gate!)
    ElementLabLevel(
      id: 'level_19_cheese_delivery',
      number: 19,
      title: 'Oste-ekspressen',
      hint: 'Blæs Ost over kløften til musen med en Blæser — og FORBIND vægtknappen til bold-porten!',
      placeableMachines: const {
        MachineType.fan: 1,
        MachineType.conveyor: 1,
      },
      placeableActors: const {ActorType.cheese: 2},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Entire right side (mouse balcony, lower ball chute & diamond) is locked!
        e.addNoBuildZone(56, 4, 60, 72, label: 'Låst');

        // Elevated left delivery shelf
        e.fillRect(8, 30, 38, 4, SandElement.bedrock);

        // Right mouse balcony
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
        // Unwired pressure plate!
        e.addMachine(
          id: 'plate19',
          type: MachineType.pressurePlate,
          gx: 75,
          gy: 36,
          w: 16,
          h: 4,
          locked: true,
        );

        // Lower ball ramp held back by gate19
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

        e.diamond = DiamondGoal(
          gx: 98,
          gy: 60,
          radius: 7,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
      },
    ),

    // Level 20: The Ultimate 5-Stage Incredible Machine Finale!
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
        // Right diamond vault & upper tank locked!
        e.addNoBuildZone(86, 4, 30, 72, label: 'Låst');

        // Stage 1: Mouse + unwired Pressure Plate on bottom left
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

        // Stage 2: Upper-left chamber holding Ball + Water above Gate A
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

        // Stage 3: Unwired Waterwheel (player places Conveyor below gate20_a to reach it!)
        e.addMachine(
          id: 'wheel20',
          type: MachineType.waterWheel,
          gx: 46,
          gy: 36,
          w: 11,
          h: 11,
          locked: true,
        );

        // Stage 4: Landing floor below wheel20 (player places Spring Launcher here to bounce into pin20!)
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

        // Stage 5: Right diamond vault with Gate B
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

        e.diamond = DiamondGoal(
          gx: 99,
          gy: 58,
          radius: 7,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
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
