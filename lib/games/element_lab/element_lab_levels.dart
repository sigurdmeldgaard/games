import 'element_lab_engine.dart';
import 'element_types.dart';

class ElementLabLevel {
  const ElementLabLevel({
    required this.id,
    required this.number,
    required this.title,
    required this.hint,
    required this.allowedElements,
    required this.setup,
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
    // Level 1: Waterfall bridge
    ElementLabLevel(
      id: 'level_1_waterfall',
      number: 1,
      title: 'Vandfaldet',
      hint: 'Tegn en bro af Træ så vandet løber over til diamanten!',
      allowedElements: const [
        SandElement.wood,
        SandElement.stone,
        SandElement.water,
      ],
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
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
        // Receiving chute into diamond chalice
        e.drawLine(72, 44, 96, 56, 2, SandElement.bedrock);
        // Diamond cup walls
        e.fillRect(92, 56, 3, 14, SandElement.bedrock);
        e.fillRect(108, 52, 3, 18, SandElement.bedrock);
        e.fillRect(92, 68, 19, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 101,
          gy: 62,
          radius: 7,
          type: DiamondGoalType.water,
          targetAmount: 30,
        );
      },
    ),

    // Level 2: Ice Prison
    ElementLabLevel(
      id: 'level_2_ice_prison',
      number: 2,
      title: 'Is-fængslet',
      hint: 'Smelt isen med Ild eller Lava så vandet frigøres til diamanten!',
      allowedElements: const [
        SandElement.fire,
        SandElement.oil,
        SandElement.lava,
      ],
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Upper tank walls
        e.fillRect(32, 10, 3, 24, SandElement.bedrock);
        e.fillRect(85, 10, 3, 24, SandElement.bedrock);
        // Thick ice floor holding water back
        e.fillRect(35, 29, 50, 5, SandElement.ice);
        // Water trapped above the ice
        e.fillRect(36, 14, 48, 14, SandElement.water);
        // Lower funnel guiding water into diamond chalice
        e.drawLine(32, 36, 48, 56, 2, SandElement.bedrock);
        e.drawLine(87, 36, 72, 56, 2, SandElement.bedrock);
        // Secondary ice cap over the diamond
        e.fillRect(50, 52, 20, 4, SandElement.ice);
        // Diamond bowl
        e.fillRect(48, 56, 3, 16, SandElement.bedrock);
        e.fillRect(69, 56, 3, 16, SandElement.bedrock);
        e.fillRect(48, 70, 24, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 60,
          gy: 63,
          radius: 7,
          type: DiamondGoalType.water,
          targetAmount: 35,
        );
      },
    ),

    // Level 3: Sand Pressure Plate + Wired Gate
    ElementLabLevel(
      id: 'level_3_sand_button',
      number: 3,
      title: 'Sand-knappen',
      hint: 'Hæld Sand på vægtknappen så porten åbner og vandet når diamanten!',
      allowedElements: const [
        SandElement.sand,
        SandElement.wood,
        SandElement.stone,
      ],
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Left cup holding the pressure plate
        e.fillRect(14, 44, 3, 20, SandElement.bedrock);
        e.fillRect(38, 44, 3, 20, SandElement.bedrock);
        e.fillRect(14, 62, 27, 3, SandElement.bedrock);
        e.addMachine(
          id: 'plate1',
          type: MachineType.pressurePlate,
          gx: 19,
          gy: 56,
          w: 16,
          h: 4,
          locked: true,
          targetIds: ['gate1'],
        );

        // Upper-right water reservoir
        e.fillRect(66, 8, 3, 28, SandElement.bedrock);
        e.fillRect(104, 8, 3, 28, SandElement.bedrock);
        e.fillRect(66, 33, 13, 3, SandElement.bedrock);
        e.fillRect(94, 33, 13, 3, SandElement.bedrock);
        e.fillRect(70, 12, 33, 20, SandElement.water);

        // Wired gate sealing the bottom of the water tank
        e.addMachine(
          id: 'gate1',
          type: MachineType.gate,
          gx: 79,
          gy: 33,
          w: 15,
          h: 4,
          locked: true,
          alwaysOn: false,
        );

        // Diamond catch basin directly underneath
        e.fillRect(72, 54, 3, 18, SandElement.bedrock);
        e.fillRect(98, 54, 3, 18, SandElement.bedrock);
        e.fillRect(72, 70, 29, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 86,
          gy: 63,
          radius: 7,
          type: DiamondGoalType.water,
          targetAmount: 35,
        );
      },
    ),

    // Level 4: Waterwheel powers Fan -> blows Sand across chasm
    ElementLabLevel(
      id: 'level_4_waterwheel',
      number: 4,
      title: 'Vandmøllen',
      hint: 'Hæld Vand på vandhjulet så blæseren starter og blæser sandet over kløften!',
      allowedElements: const [
        SandElement.water,
        SandElement.wood,
        SandElement.sand,
      ],
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Waterwheel channel on left
        e.fillRect(10, 22, 3, 40, SandElement.bedrock);
        e.fillRect(32, 22, 3, 40, SandElement.bedrock);
        e.addMachine(
          id: 'wheel1',
          type: MachineType.waterWheel,
          gx: 17,
          gy: 34,
          w: 11,
          h: 11,
          locked: true,
          targetIds: ['fan1'],
        );

        // Fan wired to waterwheel, aimed right
        e.addMachine(
          id: 'fan1',
          type: MachineType.fan,
          gx: 40,
          gy: 34,
          w: 8,
          h: 10,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: false,
        );

        // Continuous sand dispenser dropping right in front of the fan
        e.addMachine(
          id: 'sand_pipe',
          type: MachineType.emitter,
          gx: 52,
          gy: 10,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          locked: true,
          alwaysOn: true,
        );

        // Divider wall creating a chasm so unblown sand falls to bottom
        e.fillRect(68, 48, 3, 28, SandElement.bedrock);

        // Catch basket on the right around the diamond
        e.fillRect(70, 50, 3, 20, SandElement.bedrock);
        e.fillRect(104, 42, 3, 28, SandElement.bedrock);
        e.fillRect(70, 68, 37, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 86,
          gy: 60,
          radius: 7,
          type: DiamondGoalType.sand,
          targetAmount: 30,
        );
      },
    ),

    // Level 5: Oil floats on water + Fire bridge
    ElementLabLevel(
      id: 'level_5_oil_bridge',
      number: 5,
      title: 'Ild over vandet',
      hint: 'Hæld Olie på vandet og tænd med Ild så flammerne brænder træmuren!',
      allowedElements: const [
        SandElement.oil,
        SandElement.fire,
        SandElement.wood,
      ],
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Wide moat basin
        e.fillRect(14, 44, 3, 26, SandElement.bedrock);
        e.fillRect(14, 68, 94, 3, SandElement.bedrock);
        e.fillRect(105, 36, 3, 35, SandElement.bedrock);
        // Overhang roof above the right vault
        e.fillRect(72, 22, 36, 3, SandElement.bedrock);
        e.fillRect(72, 22, 3, 18, SandElement.bedrock);

        // Water filling the moat
        e.fillRect(17, 52, 66, 16, SandElement.water);

        // Wooden wall separating moat from diamond beacon
        e.fillRect(83, 40, 5, 28, SandElement.wood);
        // Kindling inside diamond vault to help flames reach beacon
        e.fillRect(88, 52, 16, 4, SandElement.wood);

        e.diamond = DiamondGoal(
          gx: 96,
          gy: 44,
          radius: 7,
          type: DiamondGoalType.fire,
          targetAmount: 22,
        );
      },
    ),

    // Level 6: Magic Beanstalk (Plant + Water)
    ElementLabLevel(
      id: 'level_6_beanstalk',
      number: 6,
      title: 'Magisk bønnestage',
      hint: 'Vand planten i bunden så den gror hele vejen op til diamanten!',
      allowedElements: const [
        SandElement.water,
        SandElement.plant,
        SandElement.wood,
      ],
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Flower pot at bottom center
        e.fillRect(42, 58, 3, 16, SandElement.bedrock);
        e.fillRect(75, 58, 3, 16, SandElement.bedrock);
        e.fillRect(42, 72, 36, 3, SandElement.bedrock);
        // Soil (sand) & starter sprout
        e.fillRect(45, 68, 30, 4, SandElement.sand);
        e.fillRect(57, 60, 6, 8, SandElement.plant);

        // Decorative side ledges
        e.fillRect(16, 42, 22, 3, SandElement.bedrock);
        e.fillRect(82, 42, 22, 3, SandElement.bedrock);

        // Sky gazebo framing the diamond
        e.fillRect(48, 12, 24, 3, SandElement.bedrock);
        e.fillRect(48, 12, 3, 14, SandElement.bedrock);
        e.fillRect(69, 12, 3, 14, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 60,
          gy: 22,
          radius: 7,
          type: DiamondGoalType.plant,
          targetAmount: 8,
        );
      },
    ),

    // Level 7: Steam Chimney -> Heat Sensor -> Gate
    ElementLabLevel(
      id: 'level_7_steam_chimney',
      number: 7,
      title: 'Damp-skorstenen',
      hint: 'Hæld Vand på lavaen i skorstenen så dampen stiger op og åbner porten!',
      allowedElements: const [
        SandElement.water,
        SandElement.fire,
        SandElement.steam,
      ],
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Chimney walls on left
        e.fillRect(18, 18, 3, 56, SandElement.bedrock);
        e.fillRect(38, 18, 3, 56, SandElement.bedrock);
        e.fillRect(18, 72, 23, 3, SandElement.bedrock);
        // Lava pit at bottom of chimney
        e.fillRect(21, 62, 17, 10, SandElement.lava);

        // Heat sensor suspended at top of chimney
        e.addMachine(
          id: 'heat1',
          type: MachineType.heatSensor,
          gx: 25,
          gy: 10,
          w: 9,
          h: 8,
          locked: true,
          targetIds: ['gate_steam'],
        );

        // Right-side water reservoir held by gate
        e.fillRect(68, 10, 3, 28, SandElement.bedrock);
        e.fillRect(104, 10, 3, 28, SandElement.bedrock);
        e.fillRect(68, 35, 12, 3, SandElement.bedrock);
        e.fillRect(94, 35, 13, 3, SandElement.bedrock);
        e.fillRect(71, 14, 32, 20, SandElement.water);

        e.addMachine(
          id: 'gate_steam',
          type: MachineType.gate,
          gx: 80,
          gy: 35,
          w: 14,
          h: 4,
          locked: true,
          alwaysOn: false,
        );

        // Diamond basin below gate
        e.fillRect(74, 54, 3, 18, SandElement.bedrock);
        e.fillRect(98, 54, 3, 18, SandElement.bedrock);
        e.fillRect(74, 70, 27, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 87,
          gy: 62,
          radius: 7,
          type: DiamondGoalType.water,
          targetAmount: 35,
        );
      },
    ),

    // Level 8: Gunpowder Conveyor Blast
    ElementLabLevel(
      id: 'level_8_powder_conveyor',
      number: 8,
      title: 'Krudt-ekspressen',
      hint: 'Send Krudt hen ad transportbåndet og spræng stenmuren med Ild eller Strøm!',
      allowedElements: const [
        SandElement.gunpowder,
        SandElement.fire,
        SandElement.wire,
        SandElement.spark,
      ],
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Motorized conveyor carrying powder into the stone wall
        e.addMachine(
          id: 'belt1',
          type: MachineType.conveyor,
          gx: 14,
          gy: 42,
          w: 36,
          h: 4,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: true,
        );

        // Water tank behind a thick blastable stone wall
        e.fillRect(52, 14, 54, 3, SandElement.bedrock);
        e.fillRect(103, 14, 3, 32, SandElement.bedrock);
        e.fillRect(52, 43, 54, 3, SandElement.bedrock);
        // Stone wall facing the conveyor
        e.fillRect(52, 17, 6, 26, SandElement.stone);
        // Water inside tank
        e.fillRect(58, 20, 44, 23, SandElement.water);

        // Sloped ramp guiding released water to bottom-left diamond
        e.drawLine(58, 52, 34, 62, 2, SandElement.bedrock);
        e.fillRect(16, 56, 3, 16, SandElement.bedrock);
        e.fillRect(36, 62, 3, 10, SandElement.bedrock);
        e.fillRect(16, 70, 23, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 26,
          gy: 64,
          radius: 7,
          type: DiamondGoalType.water,
          targetAmount: 35,
        );
      },
    ),

    // Level 9: Acid + Portal Chemistry
    ElementLabLevel(
      id: 'level_9_portal_acid',
      number: 9,
      title: 'Portal-kemi',
      hint: 'Send først Syre gennem portalen for at ætse stenlåget — og bagefter Vand!',
      allowedElements: const [
        SandElement.acid,
        SandElement.water,
        SandElement.sand,
      ],
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Left funnel into Portal In
        e.drawLine(12, 44, 22, 56, 2, SandElement.bedrock);
        e.drawLine(46, 44, 34, 56, 2, SandElement.bedrock);
        e.addMachine(
          id: 'p_in',
          type: MachineType.portalIn,
          gx: 23,
          gy: 56,
          w: 10,
          h: 8,
          locked: true,
          targetIds: ['p_out'],
        );

        // Sealed upper-right vault
        e.fillRect(62, 8, 46, 3, SandElement.bedrock);
        e.fillRect(62, 8, 3, 62, SandElement.bedrock);
        e.fillRect(105, 8, 3, 62, SandElement.bedrock);
        e.fillRect(62, 68, 46, 3, SandElement.bedrock);

        // Portal Out inside the vault
        e.addMachine(
          id: 'p_out',
          type: MachineType.portalOut,
          gx: 80,
          gy: 13,
          w: 10,
          h: 8,
          locked: true,
        );

        // Stone seal blocking the diamond inside the vault
        e.fillRect(65, 34, 40, 5, SandElement.stone);

        e.diamond = DiamondGoal(
          gx: 85,
          gy: 58,
          radius: 7,
          type: DiamondGoalType.water,
          targetAmount: 30,
        );
      },
    ),

    // Level 10: The Incredible Machine Rube Goldberg Finale!
    ElementLabLevel(
      id: 'level_10_incredible_machine',
      number: 10,
      title: 'Den Skøre Maskine',
      hint: 'Start kædereaktionen: Sand på knappen → vand drejer hjulet → blæs ilden til varmesensoren!',
      allowedElements: const [
        SandElement.sand,
        SandElement.water,
        SandElement.fire,
        SandElement.oil,
        SandElement.wood,
      ],
      placeableMachines: const {
        MachineType.fan: 1,
        MachineType.launcher: 1,
      },
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();

        // Step 1: Pressure plate in upper-left cup -> opens Gate A
        e.fillRect(8, 22, 3, 18, SandElement.bedrock);
        e.fillRect(26, 22, 3, 18, SandElement.bedrock);
        e.fillRect(8, 38, 21, 3, SandElement.bedrock);
        e.addMachine(
          id: 'plate_a',
          type: MachineType.pressurePlate,
          gx: 12,
          gy: 33,
          w: 13,
          h: 4,
          locked: true,
          targetIds: ['gate_a'],
        );

        // Step 2: Water reservoir held by Gate A (with steady refill pipe once open!)
        e.fillRect(34, 6, 3, 20, SandElement.bedrock);
        e.fillRect(54, 6, 3, 20, SandElement.bedrock);
        e.fillRect(37, 13, 17, 11, SandElement.water);
        e.addMachine(
          id: 'water_feed_a',
          type: MachineType.emitter,
          gx: 41,
          gy: 5,
          dir: MachineDirection.down,
          emitterElement: SandElement.water,
          locked: true,
          alwaysOn: true,
        );
        e.addMachine(
          id: 'gate_a',
          type: MachineType.gate,
          gx: 37,
          gy: 24,
          w: 17,
          h: 4,
          locked: true,
          alwaysOn: false,
        );

        // Step 3: Waterwheel below Gate A -> powers Fire Emitter & Fan!
        e.addMachine(
          id: 'wheel_b',
          type: MachineType.waterWheel,
          gx: 40,
          gy: 38,
          w: 11,
          h: 11,
          locked: true,
          targetIds: ['fire_pipe', 'fan_b'],
        );

        // Step 4: Fire emitter + fan pushing flames through an ice wall to Heat Sensor!
        e.addMachine(
          id: 'fan_b',
          type: MachineType.fan,
          gx: 58,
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
          gx: 67,
          gy: 22,
          dir: MachineDirection.down,
          emitterElement: SandElement.fire,
          locked: true,
          alwaysOn: false,
        );
        // Floor under fire tunnel
        e.fillRect(60, 38, 42, 3, SandElement.bedrock);
        // Thin ice barrier that melts when the fire + fan kicks in
        e.fillRect(79, 24, 3, 14, SandElement.ice);

        // Step 5: Heat sensor on the right -> final lock for the Diamond!
        e.addMachine(
          id: 'heat_c',
          type: MachineType.heatSensor,
          gx: 90,
          gy: 28,
          w: 9,
          h: 8,
          locked: true,
        );

        // Diamond vault powered by all 3 triggers (or heat + wheel + plate!)
        e.fillRect(82, 52, 3, 20, SandElement.bedrock);
        e.fillRect(106, 52, 3, 20, SandElement.bedrock);
        e.fillRect(82, 70, 27, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 95,
          gy: 61,
          radius: 7,
          type: DiamondGoalType.power,
          targetAmount: 16,
          requiredTriggerIds: const ['plate_a', 'wheel_b', 'heat_c'],
        );
      },
    ),

    // Level 11: Lure Mouse onto Pressure Plate with Cheese
    ElementLabLevel(
      id: 'level_11_mouse_cheese',
      number: 11,
      title: 'Muse-lokkemad',
      hint: 'Læg Ost ved vægtknappen så musen løber hen og åbner vandporten!',
      allowedElements: const [SandElement.wood, SandElement.sand],
      placeableActors: const {ActorType.cheese: 3},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Mouse floor on left/center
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
        e.addMachine(
          id: 'plate11',
          type: MachineType.pressurePlate,
          gx: 38,
          gy: 54,
          w: 14,
          h: 4,
          locked: true,
          targetIds: ['gate11'],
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

        // Diamond catch basin
        e.fillRect(76, 54, 3, 18, SandElement.bedrock);
        e.fillRect(102, 54, 3, 18, SandElement.bedrock);
        e.fillRect(76, 70, 29, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 90,
          gy: 62,
          radius: 7,
          type: DiamondGoalType.water,
          targetAmount: 30,
        );
      },
    ),

    // Level 12: Rolling Ball Bridge
    ElementLabLevel(
      id: 'level_12_rolling_ball',
      number: 12,
      title: 'Rulle-bolden',
      hint: 'Byg en bro af Træ så bolden ruller hen over kløften til diamanten!',
      allowedElements: const [SandElement.wood, SandElement.stone],
      placeableActors: const {ActorType.ball: 3},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Sloped left launch ramp
        e.drawLine(8, 22, 40, 34, 2, SandElement.bedrock);
        // Receiving ramp to diamond basket
        e.drawLine(70, 44, 96, 56, 2, SandElement.bedrock);
        e.fillRect(96, 56, 16, 3, SandElement.bedrock);
        e.fillRect(109, 44, 3, 15, SandElement.bedrock);

        e.addActor(
          id: 'ball12',
          type: ActorType.ball,
          x: 15,
          y: 16,
          vx: 0.55,
          locked: false,
        );
        e.diamond = DiamondGoal(
          gx: 101,
          gy: 50,
          radius: 7,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
      },
    ),

    // Level 13: Mouse Hamster Wheel powers Fan -> Sand to Diamond
    ElementLabLevel(
      id: 'level_13_mouse_wheel',
      number: 13,
      title: 'Muse-hjulet',
      hint: 'Lok musen gennem vandhjulet med Ost så blæseren blæser sandet til diamanten!',
      allowedElements: const [SandElement.wood, SandElement.sand],
      placeableActors: const {ActorType.cheese: 3, ActorType.mouse: 2},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Mouse track passing right through the waterwheel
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
        e.addMachine(
          id: 'wheel13',
          type: MachineType.waterWheel,
          gx: 28,
          gy: 50,
          w: 12,
          h: 12,
          locked: true,
          targetIds: ['fan13'],
        );

        // Fan + sand pipe above
        e.addMachine(
          id: 'fan13',
          type: MachineType.fan,
          gx: 48,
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
          gx: 60,
          gy: 6,
          dir: MachineDirection.down,
          emitterElement: SandElement.sand,
          locked: true,
          alwaysOn: true,
        );

        // Chasm divider & right catch basket
        e.fillRect(76, 42, 3, 34, SandElement.bedrock);
        e.fillRect(76, 68, 34, 3, SandElement.bedrock);
        e.fillRect(107, 36, 3, 35, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 92,
          gy: 58,
          radius: 7,
          type: DiamondGoalType.sand,
          targetAmount: 22,
        );
      },
    ),

    // Level 14: Cat bats Ball onto Spring Launcher into high Diamond
    ElementLabLevel(
      id: 'level_14_cat_kicks_ball',
      number: 14,
      title: 'Katten og bolden',
      hint: 'Sæt en Kat bag bolden så den sparker bolden op på fjederen til diamanten!',
      allowedElements: const [SandElement.wood],
      placeableActors: const {ActorType.cat: 2, ActorType.ball: 2},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Flat play floor
        e.fillRect(8, 62, 74, 4, SandElement.bedrock);
        // Stationary ball waiting to be batted
        e.addActor(
          id: 'ball14',
          type: ActorType.ball,
          x: 42,
          y: 58,
          vx: 0,
          locked: false,
        );
        // Spring launcher angled up-right
        e.addMachine(
          id: 'spring14',
          type: MachineType.launcher,
          gx: 64,
          gy: 58,
          w: 14,
          h: 4,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: true,
        );

        // High right diamond basket
        e.fillRect(84, 52, 26, 3, SandElement.bedrock);
        e.fillRect(107, 28, 3, 27, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 96,
          gy: 44,
          radius: 8,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
      },
    ),

    // Level 15: Splash the Cat with Water so it leaps onto Pressure Plate -> opens Ball Gate
    ElementLabLevel(
      id: 'level_15_wet_cat',
      number: 15,
      title: 'Vandskræk-katten',
      hint: 'Sprøjt Vand på katten (eller lok med en mus) så den hopper op på vægtknappen!',
      allowedElements: const [SandElement.water, SandElement.wood],
      placeableActors: const {ActorType.mouse: 2, ActorType.ball: 1},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Lower-left cat basin with step up to pressure plate
        e.fillRect(8, 62, 32, 4, SandElement.bedrock);
        e.fillRect(36, 54, 24, 4, SandElement.bedrock);
        e.fillRect(58, 40, 3, 18, SandElement.bedrock);
        e.addActor(
          id: 'cat15',
          type: ActorType.cat,
          x: 24,
          y: 57,
          facing: -1,
          locked: true,
        );
        e.addMachine(
          id: 'plate15',
          type: MachineType.pressurePlate,
          gx: 40,
          gy: 50,
          w: 16,
          h: 4,
          locked: true,
          targetIds: ['gate15'],
        );

        // Upper-right ball chute blocked by vertical gate15 (with left backstop!)
        e.fillRect(64, 10, 3, 14, SandElement.bedrock);
        e.drawLine(66, 20, 108, 38, 2, SandElement.bedrock);
        e.fillRect(108, 26, 3, 18, SandElement.bedrock);
        e.addActor(
          id: 'ball15',
          type: ActorType.ball,
          x: 71,
          y: 15,
          vx: 0.3,
          locked: false,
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

    // Level 16: Portal Burn & Ball Drop
    ElementLabLevel(
      id: 'level_16_portal_ball',
      number: 16,
      title: 'Portal-bolden',
      hint: 'Send først Ild gennem portalen for at brænde trægulvet — og rul så en Bold ind!',
      allowedElements: const [SandElement.fire, SandElement.oil],
      placeableActors: const {ActorType.ball: 3},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Conveyor feeding into Portal In
        e.addMachine(
          id: 'belt16',
          type: MachineType.conveyor,
          gx: 12,
          gy: 56,
          w: 32,
          h: 4,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: true,
        );
        e.addMachine(
          id: 'pin16',
          type: MachineType.portalIn,
          gx: 46,
          gy: 50,
          w: 10,
          h: 10,
          locked: true,
          targetIds: ['pout16'],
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
        // Burnable wooden shelf right below Portal Out (2 cells down so fire/oil ignites it cleanly!)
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

    // Level 17: Cat chases Mouse onto Spring Launcher -> upper Pressure Plate
    ElementLabLevel(
      id: 'level_17_cat_chases_mouse',
      number: 17,
      title: 'Kat efter mus!',
      hint: 'Slip en Kat løs bag musen så den hopper på fjederen op til vægtknappen!',
      allowedElements: const [SandElement.wood],
      placeableActors: const {
        ActorType.cat: 2,
        ActorType.cheese: 2,
        ActorType.mouse: 2,
      },
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Lower floor with Mouse & Spring
        e.fillRect(8, 66, 52, 4, SandElement.bedrock);
        e.addActor(
          id: 'mouse17',
          type: ActorType.mouse,
          x: 28,
          y: 62,
          facing: -1,
          locked: true,
        );
        e.addMachine(
          id: 'spring17',
          type: MachineType.launcher,
          gx: 44,
          gy: 62,
          w: 12,
          h: 4,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: true,
        );

        // Upper ledge with Pressure Plate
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
          targetIds: ['gate17'],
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
        e.fillRect(110, 56, 3, 16, SandElement.bedrock);
        e.fillRect(84, 70, 29, 3, SandElement.bedrock);
        e.diamond = DiamondGoal(
          gx: 98,
          gy: 62,
          radius: 7,
          type: DiamondGoalType.water,
          targetAmount: 30,
        );
      },
    ),

    // Level 18: Gunpowder Bowling Blast
    ElementLabLevel(
      id: 'level_18_bowling_blast',
      number: 18,
      title: 'Bowling-braget',
      hint: 'Spræng stenmuren med Krudt og Ild så bolden kan rulle hele vejen til diamanten!',
      allowedElements: const [
        SandElement.gunpowder,
        SandElement.fire,
        SandElement.spark,
        SandElement.wood,
      ],
      placeableActors: const {ActorType.ball: 4},
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Long sloped bowling ramp from upper left to lower right
        e.drawLine(8, 24, 98, 56, 2, SandElement.bedrock);
        e.fillRect(96, 56, 16, 3, SandElement.bedrock);
        e.fillRect(109, 44, 3, 15, SandElement.bedrock);

        // Blastable stone wall blocking the middle of the ramp
        e.fillRect(50, 22, 4, 19, SandElement.stone);

        e.diamond = DiamondGoal(
          gx: 102,
          gy: 50,
          radius: 7,
          type: DiamondGoalType.ball,
          targetAmount: 4,
        );
      },
    ),

    // Level 19: Cheese Express (Fan/Conveyor delivers Cheese to Mouse -> opens Ball Gate)
    ElementLabLevel(
      id: 'level_19_cheese_delivery',
      number: 19,
      title: 'Oste-ekspressen',
      hint: 'Brug Blæser eller Transportbånd til at sende Ost over kløften til musen!',
      allowedElements: const [SandElement.wood, SandElement.sand],
      placeableMachines: const {
        MachineType.fan: 1,
        MachineType.conveyor: 1,
      },
      placeableActors: const {ActorType.cheese: 3, ActorType.ball: 1},
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();
        // Left delivery shelf (elevated so blown/conveyed cheese sails easily across the gap!)
        e.fillRect(8, 30, 38, 4, SandElement.bedrock);

        // Right mouse balcony (low curb on left keeps mouse on balcony while blown cheese sails over!)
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
          targetIds: ['gate19'],
        );

        // Lower ball ramp held back by gate19 (with left backstop so ball waits safely!)
        e.fillRect(58, 42, 3, 14, SandElement.bedrock);
        e.drawLine(60, 52, 104, 68, 2, SandElement.bedrock);
        e.fillRect(104, 54, 3, 17, SandElement.bedrock);
        e.addActor(
          id: 'ball19',
          type: ActorType.ball,
          x: 65,
          y: 47,
          vx: 0.35,
          locked: false,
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

    // Level 20: The Ultimate Incredible Machine Finale (Mouse + Water + Ball + Wheel + Spring + Portal!)
    ElementLabLevel(
      id: 'level_20_grand_finale',
      number: 20,
      title: 'Kæmpe-maskinen',
      hint: 'Lok musen hen på knappen med Ost (eller Kat) — og se hele kædereaktionen låse diamanten op!',
      allowedElements: const [
        SandElement.sand,
        SandElement.water,
        SandElement.wood,
        SandElement.fire,
      ],
      placeableMachines: const {
        MachineType.fan: 1,
        MachineType.launcher: 1,
      },
      placeableActors: const {
        ActorType.cheese: 3,
        ActorType.cat: 2,
        ActorType.mouse: 2,
        ActorType.ball: 2,
      },
      canWire: true,
      setup: (e) {
        e.clearAll();
        e.addBorderWalls();

        // Stage 1: Mouse + Pressure Plate on bottom left -> opens Gate A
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
          targetIds: ['gate20_a'],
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
          locked: false,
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

        // Stage 3: Conveyor carries Ball & Water into Waterwheel -> opens Gate B
        e.addMachine(
          id: 'belt20',
          type: MachineType.conveyor,
          gx: 18,
          gy: 38,
          w: 32,
          h: 4,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: true,
        );
        e.addMachine(
          id: 'wheel20',
          type: MachineType.waterWheel,
          gx: 50,
          gy: 32,
          w: 11,
          h: 11,
          locked: true,
          targetIds: ['gate20_b'],
        );

        // Stage 4: Spring bounces Ball into Portal In -> Portal Out drops through Gate B onto Diamond!
        e.fillRect(50, 62, 24, 3, SandElement.bedrock);
        e.addMachine(
          id: 'spring20',
          type: MachineType.launcher,
          gx: 54,
          gy: 58,
          w: 14,
          h: 4,
          dir: MachineDirection.right,
          locked: true,
          alwaysOn: true,
        );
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

        // Right diamond vault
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

    // Free Sandbox!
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
        // Stone volcano cone
        e.drawLine(34, 75, 55, 36, 4, SandElement.stone);
        e.drawLine(86, 75, 65, 36, 4, SandElement.stone);
        e.fillRect(55, 42, 10, 34, SandElement.lava);
        // Lava emitter inside crater
        e.addMachine(
          type: MachineType.emitter,
          gx: 56,
          gy: 34,
          dir: MachineDirection.up,
          emitterElement: SandElement.lava,
          alwaysOn: true,
        );
        // Rain cloud emitters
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
        // Sand beaches and plants on sides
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
        // Sand faucet -> Conveyor -> Launcher -> Portal -> Waterwheel -> Fan!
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
        // Little pool of water on bottom right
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
        // Multi-level playground with ramps, conveyor, spring, portals, cats, mice, cheese & balls!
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
