import 'dart:math' as math;
import 'dart:typed_data';

import 'element_types.dart';

enum SimSoundEvent {
  explosion,
  machineActivate,
  portalWarp,
  springLaunch,
  holeInOne,
  cheeseEat,
  ballBounce,
}

class EngineSnapshot {
  EngineSnapshot({
    required this.grid,
    required this.colorVar,
    required this.life,
    required this.machines,
    required this.actors,
    required this.elementUsed,
  });

  final Uint8List grid;
  final Uint8List colorVar;
  final Uint8List life;
  final List<MachineNode> machines;
  final List<PhysicsActor> actors;
  final int elementUsed;
}

class ElementLabEngine {
  ElementLabEngine({int? seed})
      : _rng = math.Random(seed),
        grid = Uint8List(width * height),
        colorVar = Uint8List(width * height),
        life = Uint8List(width * height),
        _stamp = Uint8List(width * height),
        _machineSolid = Uint8List(width * height),
        rgbaBuffer = Uint8List(width * height * 4);

  static const int width = 120;
  static const int height = 80;
  static const int cellCount = width * height;

  final math.Random _rng;

  final Uint8List grid;
  final Uint8List colorVar;
  final Uint8List life;
  final Uint8List _stamp;
  final Uint8List _machineSolid;
  final Uint8List rgbaBuffer;

  final List<MachineNode> machines = [];
  final List<PhysicsActor> actors = [];
  final List<NoBuildZone> noBuildZones = [];
  GolfGoal? goal;

  /// Optional paint-cell budget in puzzle levels (`null` = unlimited).
  int? elementBudget;
  int elementUsed = 0;

  int tick = 0;
  int _currentStamp = 0;
  int _nextMachineId = 1;
  int _nextActorId = 1;

  /// Sound/feedback cues generated during the most recent `step()`.
  final Set<SimSoundEvent> frameEvents = {};

  static bool inBounds(int x, int y) =>
      x >= 0 && x < width && y >= 0 && y < height;

  static int idx(int x, int y) => y * width + x;

  SandElement getCell(int x, int y) {
    if (!inBounds(x, y)) return SandElement.bedrock;
    return SandElement.values[grid[y * width + x]];
  }

  void setCell(
    int x,
    int y,
    SandElement element, {
    int? initialLife,
    bool overwriteBedrock = false,
  }) {
    if (!inBounds(x, y)) return;
    final i = y * width + x;
    final cur = SandElement.values[grid[i]];
    if (!overwriteBedrock &&
        (cur == SandElement.bedrock ||
            cur == SandElement.gateClosed ||
            cur == SandElement.drain) &&
        element != SandElement.gateClosed) {
      return;
    }
    grid[i] = element.index;
    colorVar[i] = _rng.nextInt(256);
    if (initialLife != null) {
      life[i] = initialLife.clamp(0, 255);
    } else {
      life[i] = switch (element) {
        SandElement.fire => 38 + _rng.nextInt(34),
        SandElement.steam => 110 + _rng.nextInt(90),
        SandElement.spark => 10 + _rng.nextInt(8),
        SandElement.acid => 4,
        _ => 0,
      };
    }
  }

  void clearAll({bool keepMachines = false}) {
    grid.fillRange(0, cellCount, SandElement.empty.index);
    colorVar.fillRange(0, cellCount, 0);
    life.fillRange(0, cellCount, 0);
    _stamp.fillRange(0, cellCount, 0);
    _machineSolid.fillRange(0, cellCount, 0);
    tick = 0;
    frameEvents.clear();
    if (!keepMachines) {
      machines.clear();
      actors.clear();
      noBuildZones.clear();
      goal = null;
      elementBudget = null;
      elementUsed = 0;
      _nextMachineId = 1;
      _nextActorId = 1;
    } else {
      for (final m in machines) {
        m.energy = 0;
        m.isActive = false;
        m.poweredBySignal = false;
        m.springBounce = 0;
      }
      if (goal != null) {
        goal!.sunk = false;
      }
    }
    _rebuildMachineSolidMask();
  }

  void addNoBuildZone(int gx, int gy, int w, int h, {String? label}) {
    noBuildZones.add(NoBuildZone(gx: gx, gy: gy, w: w, h: h, label: label));
  }

  bool isInNoBuildZone(int x, int y) {
    for (final z in noBuildZones) {
      if (z.containsCell(x, y)) return true;
    }
    return false;
  }

  bool canPlaceMachineAt(int gx, int gy, int w, int h, {String? ignoreId}) {
    if (gx < 2 || gy < 2 || gx + w > width - 2 || gy + h > height - 2) {
      return false;
    }
    for (final z in noBuildZones) {
      if (z.overlapsRect(gx, gy, w, h)) return false;
    }
    for (final m in machines) {
      if (m.id == ignoreId) continue;
      if (gx < m.gx + m.w &&
          gx + w > m.gx &&
          gy < m.gy + m.h &&
          gy + h > m.gy) {
        return false;
      }
    }
    // Don't place directly on top of bedrock level walls or drain grates
    for (var yy = gy; yy < gy + h; yy++) {
      for (var xx = gx; xx < gx + w; xx++) {
        final c = getCell(xx, yy);
        if (c == SandElement.bedrock || c == SandElement.drain) return false;
      }
    }
    return true;
  }

  bool canPlaceActorAt(double x, double y, double radius) {
    if (x - radius < 2 ||
        y - radius < 2 ||
        x + radius > width - 2 ||
        y + radius > height - 2) {
      return false;
    }
    for (final z in noBuildZones) {
      if (z.overlapsCircle(x, y, radius)) return false;
    }
    return !_actorCollidesAt(x, y, radius);
  }

  EngineSnapshot takeSnapshot() {
    return EngineSnapshot(
      grid: Uint8List.fromList(grid),
      colorVar: Uint8List.fromList(colorVar),
      life: Uint8List.fromList(life),
      machines: [
        for (final m in machines)
          MachineNode(
            id: m.id,
            type: m.type,
            gx: m.gx,
            gy: m.gy,
            w: m.w,
            h: m.h,
            dir: m.dir,
            locked: m.locked,
            targetIds: List<String>.from(m.targetIds),
            emitterElement: m.emitterElement,
            channelColor: m.channelColor,
            alwaysOn: m.alwaysOn,
          ),
      ],
      actors: [
        for (final a in actors)
          PhysicsActor(
            id: a.id,
            type: a.type,
            x: a.x,
            y: a.y,
            vx: a.vx,
            vy: a.vy,
            facing: a.facing,
            locked: a.locked,
          ),
      ],
      elementUsed: elementUsed,
    );
  }

  void restoreSnapshot(EngineSnapshot snap) {
    grid.setAll(0, snap.grid);
    colorVar.setAll(0, snap.colorVar);
    life.setAll(0, snap.life);
    _stamp.fillRange(0, cellCount, 0);
    tick = 0;
    frameEvents.clear();
    elementUsed = snap.elementUsed;

    machines
      ..clear()
      ..addAll([
        for (final m in snap.machines)
          MachineNode(
            id: m.id,
            type: m.type,
            gx: m.gx,
            gy: m.gy,
            w: m.w,
            h: m.h,
            dir: m.dir,
            locked: m.locked,
            targetIds: List<String>.from(m.targetIds),
            emitterElement: m.emitterElement,
            channelColor: m.channelColor,
            alwaysOn: m.alwaysOn,
          ),
      ]);

    actors
      ..clear()
      ..addAll([
        for (final a in snap.actors)
          PhysicsActor(
            id: a.id,
            type: a.type,
            x: a.x,
            y: a.y,
            vx: a.vx,
            vy: a.vy,
            facing: a.facing,
            locked: a.locked,
          ),
      ]);

    if (goal != null) {
      goal!.sunk = false;
    }
    _rebuildMachineSolidMask();
  }

  // --- Geometry helpers for level authoring ---

  void fillRect(
    int x,
    int y,
    int w,
    int h,
    SandElement element, {
    bool overwriteBedrock = true,
  }) {
    for (var yy = y; yy < y + h; yy++) {
      for (var xx = x; xx < x + w; xx++) {
        setCell(xx, yy, element, overwriteBedrock: overwriteBedrock);
      }
    }
  }

  void drawLine(
    int x0,
    int y0,
    int x1,
    int y1,
    int radius,
    SandElement element, {
    bool overwriteBedrock = true,
    bool enforceZones = false,
  }) {
    final dx = (x1 - x0).abs();
    final dy = (y1 - y0).abs();
    final steps = math.max(dx, dy);
    if (steps == 0) {
      paintBrush(
        x0,
        y0,
        radius,
        element,
        overwriteBedrock: overwriteBedrock,
        enforceZones: enforceZones,
      );
      return;
    }
    for (var s = 0; s <= steps; s++) {
      final t = s / steps;
      final cx = (x0 + (x1 - x0) * t).round();
      final cy = (y0 + (y1 - y0) * t).round();
      paintBrush(
        cx,
        cy,
        radius,
        element,
        overwriteBedrock: overwriteBedrock,
        enforceZones: enforceZones,
      );
    }
  }

  bool paintBrush(
    int cx,
    int cy,
    int radius,
    SandElement element, {
    bool overwriteBedrock = false,
    bool spray = false,
    bool enforceZones = false,
  }) {
    var blockedByZone = false;
    final r2 = radius * radius;
    for (var dy = -radius; dy <= radius; dy++) {
      for (var dx = -radius; dx <= radius; dx++) {
        if (dx * dx + dy * dy > r2) continue;
        final x = cx + dx;
        final y = cy + dy;
        if (!inBounds(x, y)) continue;
        if (enforceZones && isInNoBuildZone(x, y)) {
          blockedByZone = true;
          continue;
        }
        if (_machineSolid[y * width + x] != 0 &&
            element != SandElement.empty &&
            !overwriteBedrock) {
          continue;
        }
        if (spray &&
            element != SandElement.empty &&
            radius >= 2 &&
            _rng.nextDouble() < 0.45) {
          continue;
        }
        final cur = SandElement.values[grid[y * width + x]];
        if (!overwriteBedrock &&
            (cur == SandElement.bedrock ||
                cur == SandElement.gateClosed ||
                cur == SandElement.drain)) {
          continue;
        }
        // Don't overwrite solid walls with falling powders/liquids unless empty
        if (!overwriteBedrock &&
            element != SandElement.empty &&
            element != SandElement.fire &&
            element != SandElement.spark &&
            _isStaticSolid(cur) &&
            !_isStaticSolid(element)) {
          continue;
        }
        if (enforceZones && elementBudget != null) {
          if (element == SandElement.empty) {
            if (cur != SandElement.empty && elementUsed > 0) {
              elementUsed--;
            }
          } else if (cur == SandElement.empty) {
            if (elementUsed >= elementBudget!) continue;
            elementUsed++;
          }
        }
        setCell(x, y, element, overwriteBedrock: overwriteBedrock);
      }
    }
    return !blockedByZone;
  }

  void addBorderWalls({int thickness = 2}) {
    fillRect(0, 0, width, thickness, SandElement.bedrock);
    fillRect(0, height - thickness, width, thickness, SandElement.bedrock);
    fillRect(0, 0, thickness, height, SandElement.bedrock);
    fillRect(width - thickness, 0, thickness, height, SandElement.bedrock);
  }

  // --- Machine management ---

  MachineNode addMachine({
    String? id,
    required MachineType type,
    required int gx,
    required int gy,
    int? w,
    int? h,
    MachineDirection? dir,
    bool locked = false,
    List<String>? targetIds,
    SandElement emitterElement = SandElement.water,
    bool? alwaysOn,
  }) {
    final nodeId = id ?? 'm_${_nextMachineId++}';
    final widthVal = w ?? type.defaultW;
    final heightVal = h ?? type.defaultH;
    final clampedX = gx.clamp(2, width - widthVal - 2);
    final clampedY = gy.clamp(2, height - heightVal - 2);

    final defaultDir = dir ??
        switch (type) {
          MachineType.emitter => MachineDirection.down,
          MachineType.launcher => MachineDirection.up,
          _ => MachineDirection.right,
        };

    final node = MachineNode(
      id: nodeId,
      type: type,
      gx: clampedX,
      gy: clampedY,
      w: widthVal,
      h: heightVal,
      dir: defaultDir,
      locked: locked,
      targetIds: targetIds,
      emitterElement: emitterElement,
      alwaysOn: alwaysOn ??
          (type == MachineType.fan ||
              type == MachineType.conveyor ||
              type == MachineType.emitter ||
              type == MachineType.launcher),
    );
    machines.add(node);
    // Clear existing loose elements inside the machine housing
    for (var yy = node.gy; yy < node.gy + node.h; yy++) {
      for (var xx = node.gx; xx < node.gx + node.w; xx++) {
        if (inBounds(xx, yy)) {
          final cur = getCell(xx, yy);
          if (cur != SandElement.bedrock) {
            setCell(xx, yy, SandElement.empty, overwriteBedrock: true);
          }
        }
      }
    }
    _rebuildMachineSolidMask();
    return node;
  }

  bool removeMachineAt(int gx, int gy) {
    for (var i = machines.length - 1; i >= 0; i--) {
      final m = machines[i];
      if (!m.locked && m.containsCell(gx, gy, padding: 1)) {
        // Clear closed gate cells if removing a gate
        if (m.type == MachineType.gate) {
          for (var yy = m.gy; yy < m.gy + m.h; yy++) {
            for (var xx = m.gx; xx < m.gx + m.w; xx++) {
              if (inBounds(xx, yy) && getCell(xx, yy) == SandElement.gateClosed) {
                setCell(xx, yy, SandElement.empty, overwriteBedrock: true);
              }
            }
          }
        }
        final removedId = m.id;
        machines.removeAt(i);
        for (final other in machines) {
          other.targetIds.remove(removedId);
        }
        _rebuildMachineSolidMask();
        return true;
      }
    }
    return false;
  }

  MachineNode? findMachineAt(int gx, int gy, {int padding = 2}) {
    for (var i = machines.length - 1; i >= 0; i--) {
      if (machines[i].containsCell(gx, gy, padding: padding)) {
        return machines[i];
      }
    }
    return null;
  }

  MachineNode? findMachineById(String id) {
    for (final m in machines) {
      if (m.id == id) return m;
    }
    return null;
  }

  bool toggleWire(String fromId, String toId) {
    if (fromId == toId) return false;
    final src = findMachineById(fromId);
    final dst = findMachineById(toId);
    if (src == null || dst == null) return false;

    // Allow triggers to connect to actuators, or portalIn to connect to portalOut
    final validTriggerLink = src.type.isTrigger && dst.type.isActuator;
    final validPortalLink =
        src.type == MachineType.portalIn && dst.type == MachineType.portalOut;
    if (!validTriggerLink && !validPortalLink) return false;

    if (src.targetIds.contains(toId)) {
      src.targetIds.remove(toId);
      return false;
    } else {
      if (validPortalLink) {
        src.targetIds.clear();
      }
      src.targetIds.add(toId);
      if (validTriggerLink) {
        dst.alwaysOn = false;
      }
      return true;
    }
  }

  bool moveMachine(MachineNode node, int newGx, int newGy) {
    if (node.locked) return false;
    final clampedX = newGx.clamp(2, width - node.w - 2);
    final clampedY = newGy.clamp(2, height - node.h - 2);
    if (!canPlaceMachineAt(clampedX, clampedY, node.w, node.h, ignoreId: node.id)) {
      return false;
    }
    if (node.type == MachineType.gate) {
      for (var yy = node.gy; yy < node.gy + node.h; yy++) {
        for (var xx = node.gx; xx < node.gx + node.w; xx++) {
          if (inBounds(xx, yy) && getCell(xx, yy) == SandElement.gateClosed) {
            setCell(xx, yy, SandElement.empty, overwriteBedrock: true);
          }
        }
      }
    }
    node.gx = clampedX;
    node.gy = clampedY;
    _rebuildMachineSolidMask();
    return true;
  }

  void rotateMachine(MachineNode node) {
    if (node.locked || !node.type.canRotate) return;
    if (node.type == MachineType.gate) {
      for (var yy = node.gy; yy < node.gy + node.h; yy++) {
        for (var xx = node.gx; xx < node.gx + node.w; xx++) {
          if (inBounds(xx, yy) && getCell(xx, yy) == SandElement.gateClosed) {
            setCell(xx, yy, SandElement.empty, overwriteBedrock: true);
          }
        }
      }
    }
    node.rotate();
    node.gx = node.gx.clamp(2, width - node.w - 2);
    node.gy = node.gy.clamp(2, height - node.h - 2);
    _rebuildMachineSolidMask();
  }

  void _rebuildMachineSolidMask() {
    _machineSolid.fillRange(0, cellCount, 0);
    for (final m in machines) {
      final solid = m.type == MachineType.conveyor ||
          m.type == MachineType.fan ||
          m.type == MachineType.emitter ||
          m.type == MachineType.launcher;
      if (solid) {
        for (var yy = m.gy; yy < m.gy + m.h; yy++) {
          for (var xx = m.gx; xx < m.gx + m.w; xx++) {
            if (inBounds(xx, yy)) {
              _machineSolid[yy * width + xx] = 1;
            }
          }
        }
      } else if (m.type == MachineType.pressurePlate) {
        // Bottom half of pressure plate is solid so sand/water rests on top of it
        final int solidTop = m.gy + math.max<int>(1, m.h - 2);
        for (var yy = solidTop; yy < m.gy + m.h; yy++) {
          for (var xx = m.gx; xx < m.gx + m.w; xx++) {
            if (inBounds(xx, yy)) {
              _machineSolid[yy * width + xx] = 1;
            }
          }
        }
      }
    }
  }

  // --- Dynamic actor management (Balls, Cheese, Mice, Cats) ---

  PhysicsActor addActor({
    String? id,
    required ActorType type,
    required double x,
    required double y,
    double vx = 0.0,
    double vy = 0.0,
    int facing = 1,
    bool locked = false,
  }) {
    final actor = PhysicsActor(
      id: id ?? 'a_${_nextActorId++}',
      type: type,
      x: x.clamp(type.radius + 2.0, width - type.radius - 2.0),
      y: y.clamp(type.radius + 2.0, height - type.radius - 2.0),
      vx: vx,
      vy: vy,
      facing: facing,
      locked: locked,
    );
    actors.add(actor);
    return actor;
  }

  bool removeActorAt(double gx, double gy) {
    for (var i = actors.length - 1; i >= 0; i--) {
      final a = actors[i];
      if (!a.locked && a.containsPoint(gx, gy, padding: 2.5)) {
        actors.removeAt(i);
        return true;
      }
    }
    return false;
  }

  PhysicsActor? findActorAt(double gx, double gy, {double padding = 2.0}) {
    for (var i = actors.length - 1; i >= 0; i--) {
      if (actors[i].containsPoint(gx, gy, padding: padding)) {
        return actors[i];
      }
    }
    return null;
  }

  // --- Simulation step ---

  void step() {
    tick++;
    frameEvents.clear();
    _currentStamp = (_currentStamp + 1) & 0xFF;
    if (_currentStamp == 0) {
      _stamp.fillRange(0, cellCount, 0);
      _currentStamp = 1;
    }

    _stepMachines();
    _stepGrid();
    _stepActors();
    _stepGoal();
  }

  bool _isStaticSolid(SandElement e) =>
      e == SandElement.bedrock ||
      e == SandElement.gateClosed ||
      e == SandElement.drain ||
      e == SandElement.stone ||
      e == SandElement.wood ||
      e == SandElement.ice ||
      e == SandElement.plant ||
      e == SandElement.glass ||
      e == SandElement.wire;

  bool _isMovable(SandElement e) =>
      e == SandElement.sand ||
      e == SandElement.water ||
      e == SandElement.fire ||
      e == SandElement.oil ||
      e == SandElement.acid ||
      e == SandElement.lava ||
      e == SandElement.gunpowder ||
      e == SandElement.steam;

  bool _isEmptyOrPassable(int x, int y) {
    if (!inBounds(x, y)) return false;
    final i = y * width + x;
    if (_machineSolid[i] != 0) return false;
    return grid[i] == SandElement.empty.index;
  }

  bool _canSwap(int x, int y, bool Function(SandElement) predicate) {
    if (!inBounds(x, y)) return false;
    final i = y * width + x;
    if (_machineSolid[i] != 0) return false;
    return predicate(SandElement.values[grid[i]]);
  }

  void _swapCells(int i1, int i2) {
    final tg = grid[i1];
    grid[i1] = grid[i2];
    grid[i2] = tg;

    final tc = colorVar[i1];
    colorVar[i1] = colorVar[i2];
    colorVar[i2] = tc;

    final tl = life[i1];
    life[i1] = life[i2];
    life[i2] = tl;

    _stamp[i1] = _currentStamp;
    _stamp[i2] = _currentStamp;
  }

  void _stepGrid() {
    // Bottom-to-top for falling elements, alternating horizontal scan each row
    for (var y = height - 1; y >= 0; y--) {
      final leftToRight = ((y + tick) & 1) == 0;
      for (var stepX = 0; stepX < width; stepX++) {
        final x = leftToRight ? stepX : (width - 1 - stepX);
        final i = y * width + x;
        if (_stamp[i] == _currentStamp) continue;

        final e = SandElement.values[grid[i]];
        if (e == SandElement.empty ||
            e == SandElement.bedrock ||
            e == SandElement.gateClosed ||
            e == SandElement.stone ||
            e == SandElement.glass) {
          continue;
        }

        switch (e) {
          case SandElement.drain:
            _stepDrain(x, y);
          case SandElement.sand:
            _stepSand(x, y, i);
          case SandElement.gunpowder:
            _stepGunpowder(x, y, i);
          case SandElement.water:
            _stepWater(x, y, i);
          case SandElement.oil:
            _stepOil(x, y, i);
          case SandElement.acid:
            _stepAcid(x, y, i);
          case SandElement.lava:
            _stepLava(x, y, i);
          case SandElement.fire:
            _stepFire(x, y, i);
          case SandElement.steam:
            _stepSteam(x, y, i);
          case SandElement.wood:
            _stepWood(x, y, i);
          case SandElement.ice:
            _stepIce(x, y, i);
          case SandElement.plant:
            _stepPlant(x, y, i);
          case SandElement.wire:
            _stepWire(x, y, i);
          case SandElement.spark:
            _stepSpark(x, y, i);
          default:
            break;
        }
      }
    }
  }

  void _stepDrain(int x, int y) {
    // Absorb any movable fluid/powder/gas touching the floor grate so pits never flood!
    const neighbors = [(0, -1), (-1, 0), (1, 0), (0, 1)];
    for (final (dx, dy) in neighbors) {
      final nx = x + dx;
      final ny = y + dy;
      if (!inBounds(nx, ny)) continue;
      final ni = ny * width + nx;
      final ne = SandElement.values[grid[ni]];
      if (_isMovable(ne) || ne == SandElement.spark) {
        grid[ni] = SandElement.empty.index;
        life[ni] = 0;
      }
    }
  }

  void _stepSand(int x, int y, int i) {
    // Check lava contact -> melts into glass!
    if (_hasNeighbor(x, y, SandElement.lava)) {
      setCell(x, y, SandElement.glass);
      return;
    }
    if (_tryFallPowder(x, y, i, sinkThroughLiquids: true)) return;
  }

  void _stepGunpowder(int x, int y, int i) {
    if (_hasNeighbor(x, y, SandElement.fire) ||
        _hasNeighbor(x, y, SandElement.lava) ||
        _hasNeighbor(x, y, SandElement.spark)) {
      _explode(x, y, radius: 7);
      return;
    }
    _tryFallPowder(x, y, i, sinkThroughLiquids: true);
  }

  bool _tryFallPowder(int x, int y, int i, {required bool sinkThroughLiquids}) {
    final ny = y + 1;
    if (ny >= height) return false;

    bool canDisplace(SandElement target) {
      if (target == SandElement.empty ||
          target == SandElement.fire ||
          target == SandElement.steam) {
        return true;
      }
      if (sinkThroughLiquids &&
          (target == SandElement.water ||
              target == SandElement.oil ||
              target == SandElement.acid)) {
        return true;
      }
      return false;
    }

    if (_canSwap(x, ny, canDisplace)) {
      _swapCells(i, ny * width + x);
      return true;
    }

    final firstLeft = _rng.nextBool();
    final dx1 = firstLeft ? -1 : 1;
    final dx2 = -dx1;
    if (_canSwap(x + dx1, ny, canDisplace)) {
      _swapCells(i, ny * width + (x + dx1));
      return true;
    }
    if (_canSwap(x + dx2, ny, canDisplace)) {
      _swapCells(i, ny * width + (x + dx2));
      return true;
    }
    return false;
  }

  void _stepWater(int x, int y, int i) {
    // Interactions with neighbors
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        final nx = x + dx;
        final ny = y + dy;
        if (!inBounds(nx, ny)) continue;
        final ni = ny * width + nx;
        final ne = SandElement.values[grid[ni]];
        if (ne == SandElement.fire) {
          setCell(nx, ny, SandElement.steam);
          if (_rng.nextDouble() < 0.35) {
            setCell(x, y, SandElement.steam);
            return;
          }
        } else if (ne == SandElement.lava) {
          setCell(nx, ny, SandElement.stone);
          setCell(x, y, SandElement.steam);
          return;
        } else if (ne == SandElement.plant) {
          // Hydrate the plant so it grows upward!
          if (_growPlantFrom(nx, ny)) {
            setCell(x, y, SandElement.empty);
            return;
          }
        } else if (ne == SandElement.acid) {
          setCell(nx, ny, SandElement.steam);
          setCell(x, y, SandElement.empty);
          return;
        }
      }
    }

    // Water sinks under oil
    if (_tryFlowLiquid(
      x,
      y,
      i,
      dispersion: 5,
      sinkUnder: (e) => e == SandElement.oil,
    )) {
      return;
    }
  }

  void _stepOil(int x, int y, int i) {
    // Check if oil is already burning slowly & steadily
    if (life[i] > 0) {
      if ((tick & 1) == 0) {
        life[i] = life[i] - 1;
      }
      // Emit dancing flames above burning oil
      if (y > 0 && _isEmptyOrPassable(x, y - 1) && _rng.nextDouble() < 0.16) {
        setCell(x, y - 1, SandElement.fire, initialLife: 32 + _rng.nextInt(26));
      }
      // Spread burn slowly to immediate neighboring oil (creeping wave, not explosive!)
      if (_rng.nextDouble() < 0.04) {
        final nx = x + _rng.nextInt(3) - 1;
        final ny = y + _rng.nextInt(3) - 1;
        if (inBounds(nx, ny)) {
          final ni = ny * width + nx;
          if (grid[ni] == SandElement.oil.index && life[ni] == 0) {
            life[ni] = 110 + _rng.nextInt(70);
          }
        }
      }
      if (life[i] <= 1) {
        setCell(x, y, _rng.nextDouble() < 0.35 ? SandElement.fire : SandElement.empty);
        return;
      }
    } else if (_hasNeighbor(x, y, SandElement.fire) ||
        _hasNeighbor(x, y, SandElement.lava) ||
        _hasNeighbor(x, y, SandElement.spark)) {
      // Catch fire slowly instead of exploding!
      if (_rng.nextDouble() < 0.09) {
        life[i] = 110 + _rng.nextInt(70);
      }
    }

    // Oil floats above water (does NOT sink through water)
    _tryFlowLiquid(x, y, i, dispersion: 4, sinkUnder: (_) => false);
  }

  void _stepAcid(int x, int y, int i) {
    // Dissolve 1 neighboring solid cell and consume the acid 1:1!
    const dirs = [
      (0, 1),
      (-1, 0),
      (1, 0),
      (0, -1),
    ];
    final start = _rng.nextInt(4);
    for (var k = 0; k < 4; k++) {
      final (dx, dy) = dirs[(start + k) % 4];
      final nx = x + dx;
      final ny = y + dy;
      if (!inBounds(nx, ny)) continue;
      final ni = ny * width + nx;
      if (_machineSolid[ni] != 0) continue;
      final ne = SandElement.values[grid[ni]];
      if (ne == SandElement.stone ||
          ne == SandElement.wood ||
          ne == SandElement.ice ||
          ne == SandElement.sand ||
          ne == SandElement.plant ||
          ne == SandElement.gunpowder) {
        if (_rng.nextDouble() < 0.22) {
          setCell(nx, ny, SandElement.empty);
          // Acid is consumed by eating the target!
          setCell(x, y, SandElement.empty);
          return;
        }
        break;
      } else if (ne == SandElement.water) {
        setCell(nx, ny, SandElement.steam);
        setCell(x, y, SandElement.empty);
        return;
      }
    }

    _tryFlowLiquid(
      x,
      y,
      i,
      dispersion: 4,
      sinkUnder: (e) => e == SandElement.oil,
    );
  }

  void _stepLava(int x, int y, int i) {
    // Lava radiates heat to neighbors
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        final nx = x + dx;
        final ny = y + dy;
        if (!inBounds(nx, ny)) continue;
        final ne = getCell(nx, ny);
        if (ne == SandElement.water) {
          setCell(nx, ny, SandElement.steam);
          setCell(x, y, SandElement.stone);
          return;
        } else if (ne == SandElement.ice) {
          final ni = ny * width + nx;
          if (_rng.nextDouble() < 0.22) {
            if (life[ni] >= 20) {
              setCell(nx, ny, SandElement.water);
            } else {
              life[ni] = life[ni] + 2;
            }
          }
        } else if (ne == SandElement.sand) {
          setCell(nx, ny, SandElement.glass);
        } else if (ne == SandElement.wood) {
          final ni = ny * width + nx;
          if (life[ni] == 0 && _rng.nextDouble() < 0.25) {
            life[ni] = 150 + _rng.nextInt(70);
          }
        } else if (ne == SandElement.oil) {
          final ni = ny * width + nx;
          if (life[ni] == 0 && _rng.nextDouble() < 0.25) {
            life[ni] = 110 + _rng.nextInt(70);
          }
        } else if (ne == SandElement.plant) {
          if (_rng.nextDouble() < 0.25) {
            setCell(nx, ny, SandElement.fire);
          }
        } else if (ne == SandElement.gunpowder) {
          _explode(nx, ny, radius: 7);
          return;
        }
      }
    }

    // Occasionally emit a flickering flame above lava
    if (y > 0 && _isEmptyOrPassable(x, y - 1) && _rng.nextDouble() < 0.04) {
      setCell(x, y - 1, SandElement.fire, initialLife: 12 + _rng.nextInt(12));
    }

    // Viscous slow flow (moves every 2nd tick)
    if ((tick & 1) == 0) {
      _tryFlowLiquid(
        x,
        y,
        i,
        dispersion: 2,
        sinkUnder: (e) => e == SandElement.oil,
      );
    }
  }

  bool _tryFlowLiquid(
    int x,
    int y,
    int i, {
    required int dispersion,
    required bool Function(SandElement) sinkUnder,
  }) {
    bool canEnter(SandElement e) =>
        e == SandElement.empty ||
        e == SandElement.fire ||
        e == SandElement.steam ||
        sinkUnder(e);

    final ny = y + 1;
    if (ny < height) {
      if (_canSwap(x, ny, canEnter)) {
        _swapCells(i, ny * width + x);
        return true;
      }
      final firstLeft = _rng.nextBool();
      final dx1 = firstLeft ? -1 : 1;
      final dx2 = -dx1;
      if (_canSwap(x + dx1, ny, canEnter)) {
        _swapCells(i, ny * width + (x + dx1));
        return true;
      }
      if (_canSwap(x + dx2, ny, canEnter)) {
        _swapCells(i, ny * width + (x + dx2));
        return true;
      }
    }

    // Horizontal flow
    final dir = _rng.nextBool() ? 1 : -1;
    for (var pass = 0; pass < 2; pass++) {
      final d = pass == 0 ? dir : -dir;
      var furthestX = x;
      for (var step = 1; step <= dispersion; step++) {
        final tx = x + d * step;
        if (_canSwap(tx, y, canEnter)) {
          furthestX = tx;
        } else {
          break;
        }
      }
      if (furthestX != x) {
        _swapCells(i, y * width + furthestX);
        return true;
      }
    }
    return false;
  }

  void _stepFire(int x, int y, int i) {
    if (life[i] <= 1) {
      setCell(x, y, SandElement.empty);
      return;
    }
    life[i] = life[i] - 1;

    // Ignite or gradually warm/melt neighbors
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        final nx = x + dx;
        final ny = y + dy;
        if (!inBounds(nx, ny)) continue;
        final ni = ny * width + nx;
        final ne = SandElement.values[grid[ni]];
        if (ne == SandElement.wood && life[ni] == 0 && _rng.nextDouble() < 0.09) {
          life[ni] = 155 + _rng.nextInt(75);
        } else if (ne == SandElement.plant && _rng.nextDouble() < 0.11) {
          setCell(nx, ny, SandElement.fire, initialLife: 36 + _rng.nextInt(26));
        } else if (ne == SandElement.oil) {
          if (life[ni] == 0 && _rng.nextDouble() < 0.09) {
            life[ni] = 110 + _rng.nextInt(70);
          }
        } else if (ne == SandElement.ice && _rng.nextDouble() < 0.16) {
          // Warm ice gradually to build anticipation before it melts into water!
          if (life[ni] >= 22) {
            setCell(nx, ny, SandElement.water);
          } else {
            life[ni] = life[ni] + 1;
          }
        } else if (ne == SandElement.water && _rng.nextDouble() < 0.3) {
          setCell(nx, ny, SandElement.steam);
          setCell(x, y, SandElement.steam);
          return;
        } else if (ne == SandElement.gunpowder) {
          _explode(nx, ny, radius: 7);
          return;
        }
      }
    }

    // Lazier, lingering rise & flicker
    if ((tick & 1) == 0 || _rng.nextDouble() < 0.45) {
      final ny = y - 1;
      final drift = _rng.nextInt(3) - 1;
      if (ny >= 0 && _isEmptyOrPassable(x + drift, ny)) {
        _swapCells(i, ny * width + (x + drift));
      } else if (ny >= 0 && _isEmptyOrPassable(x, ny)) {
        _swapCells(i, ny * width + x);
      } else if (_isEmptyOrPassable(x + drift, y)) {
        _swapCells(i, y * width + (x + drift));
      }
    }
  }

  void _stepSteam(int x, int y, int i) {
    if (life[i] <= 1) {
      // Condense occasionally when cooling out
      if (_rng.nextDouble() < 0.12) {
        setCell(x, y, SandElement.water);
      } else {
        setCell(x, y, SandElement.empty);
      }
      return;
    }
    life[i] = life[i] - 1;

    // Warm ice gently & condense on ice
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final nx = x + dx;
        final ny = y + dy;
        if (!inBounds(nx, ny)) continue;
        if (getCell(nx, ny) == SandElement.ice && _rng.nextDouble() < 0.08) {
          final ni = ny * width + nx;
          if (life[ni] >= 22) {
            setCell(nx, ny, SandElement.water);
          } else {
            life[ni] = life[ni] + 1;
          }
          setCell(x, y, SandElement.water);
          return;
        }
      }
    }

    // Rise through air or swap upward through water/oil
    bool canRiseInto(SandElement e) =>
        e == SandElement.empty ||
        e == SandElement.water ||
        e == SandElement.oil;

    final ny = y - 1;
    final drift = _rng.nextInt(3) - 1;
    if (ny >= 0 && _canSwap(x + drift, ny, canRiseInto)) {
      _swapCells(i, ny * width + (x + drift));
    } else if (ny >= 0 && _canSwap(x, ny, canRiseInto)) {
      _swapCells(i, ny * width + x);
    } else {
      final side = _rng.nextBool() ? 1 : -1;
      if (_isEmptyOrPassable(x + side, y)) {
        _swapCells(i, y * width + (x + side));
      } else if (_isEmptyOrPassable(x - side, y)) {
        _swapCells(i, y * width + (x - side));
      }
    }
  }

  void _stepWood(int x, int y, int i) {
    if (life[i] == 0) return; // Not burning
    // Burn slowly with glowing embers!
    if ((tick & 1) == 0) {
      life[i] = life[i] - 1;
    }

    // Emit flame above burning wood
    if (y > 0 && _isEmptyOrPassable(x, y - 1) && _rng.nextDouble() < 0.14) {
      setCell(x, y - 1, SandElement.fire, initialLife: 28 + _rng.nextInt(26));
    }
    // Spread burn slowly to neighboring wood
    if (_rng.nextDouble() < 0.055) {
      final nx = x + _rng.nextInt(3) - 1;
      final ny = y + _rng.nextInt(3) - 1;
      if (inBounds(nx, ny)) {
        final ni = ny * width + nx;
        if (grid[ni] == SandElement.wood.index && life[ni] == 0) {
          life[ni] = 155 + _rng.nextInt(75);
        }
      }
    }

    // Extinguish if touching water
    if (_hasNeighbor(x, y, SandElement.water)) {
      life[i] = 0;
      return;
    }

    if (life[i] <= 1) {
      setCell(x, y, _rng.nextDouble() < 0.3 ? SandElement.fire : SandElement.empty);
    }
  }

  void _stepIce(int x, int y, int i) {
    // Gradually warm up when touching fire or lava; melt once thaw reaches threshold!
    if (_hasNeighbor(x, y, SandElement.fire) ||
        _hasNeighbor(x, y, SandElement.lava)) {
      if (_rng.nextDouble() < 0.14) {
        if (life[i] >= 22) {
          setCell(x, y, SandElement.water);
        } else {
          life[i] = life[i] + 1;
        }
      }
    } else if (life[i] > 0 && tick % 24 == 0) {
      // Slowly refreeze if heat is removed before fully melting
      life[i] = life[i] - 1;
    }
  }

  void _stepPlant(int x, int y, int i) {
    // Grow gently (~10 Hz) instead of explosively every tick!
    if (life[i] <= 0 || tick % 6 != 0) return;

    final topY = y - 1;
    var passed = false;
    for (final dx in const [0, -1, 1]) {
      if (inBounds(x + dx, topY) &&
          grid[topY * width + (x + dx)] == SandElement.plant.index &&
          life[topY * width + (x + dx)] < 8) {
        life[topY * width + (x + dx)] += 1;
        life[i] -= 1;
        passed = true;
        break;
      }
    }
    if (!passed) {
      final upward = <(int, int)>[
        (x, y - 1),
        (x - 1, y - 1),
        (x + 1, y - 1),
      ]..shuffle(_rng);
      var grew = false;
      for (final (nx, ny) in upward) {
        if (_isEmptyOrPassable(nx, ny)) {
          setCell(nx, ny, SandElement.plant, initialLife: math.max(0, life[i] - 1));
          life[i] = 0;
          grew = true;
          // Gently elevate any golf ball resting on top of the growing beanstalk!
          for (final a in actors) {
            if (a.type == ActorType.ball &&
                (a.x - nx).abs() <= a.radius + 1.5 &&
                (a.y - ny).abs() <= a.radius + 2.0) {
              a.y -= 1.25;
              a.vy = math.min(a.vy, -0.2);
            }
          }
          break;
        }
      }
      if (!grew) {
        final sideways = <(int, int)>[(x - 1, y), (x + 1, y)]..shuffle(_rng);
        for (final (nx, ny) in sideways) {
          if (_isEmptyOrPassable(nx, ny)) {
            setCell(nx, ny, SandElement.plant, initialLife: math.max(0, life[i] - 1));
            life[i] = 0;
            break;
          }
        }
      }
    }
  }

  bool _growPlantFrom(int px, int py) {
    if (!inBounds(px, py)) return false;
    final pi = py * width + px;
    if (life[pi] < 8) {
      life[pi] = (life[pi] + 1).clamp(0, 8);
      return true;
    }
    return false;
  }

  void _stepWire(int x, int y, int i) {
    if (life[i] > 0) {
      life[i] = life[i] - 1;
      // Conduct pulse to neighbor wire cells or trigger nearby gunpowder/machines
      if (life[i] == 7) {
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            final nx = x + dx;
            final ny = y + dy;
            if (!inBounds(nx, ny)) continue;
            final ni = ny * width + nx;
            final ne = SandElement.values[grid[ni]];
            if (ne == SandElement.wire && life[ni] == 0) {
              life[ni] = 8;
              _stamp[ni] = _currentStamp;
            } else if (ne == SandElement.gunpowder) {
              _explode(nx, ny, radius: 7);
            }
          }
        }
      }
    }
  }

  void _stepSpark(int x, int y, int i) {
    if (life[i] <= 1) {
      setCell(x, y, SandElement.empty);
      return;
    }
    life[i] = life[i] - 1;

    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        final nx = x + dx;
        final ny = y + dy;
        if (!inBounds(nx, ny)) continue;
        final ni = ny * width + nx;
        final ne = SandElement.values[grid[ni]];
        if (ne == SandElement.wire && life[ni] == 0) {
          life[ni] = 8;
        } else if (ne == SandElement.gunpowder) {
          _explode(nx, ny, radius: 7);
          return;
        } else if (ne == SandElement.oil) {
          setCell(nx, ny, SandElement.fire);
        }
      }
    }

    // Sparks zip erratically downward/sideways
    final dx = _rng.nextInt(3) - 1;
    final dy = _rng.nextInt(3) - 1;
    if (_isEmptyOrPassable(x + dx, y + dy)) {
      _swapCells(i, (y + dy) * width + (x + dx));
    }
  }

  bool _hasNeighbor(int x, int y, SandElement target) {
    final targetIdx = target.index;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        final nx = x + dx;
        final ny = y + dy;
        if (inBounds(nx, ny) && grid[ny * width + nx] == targetIdx) {
          return true;
        }
      }
    }
    return false;
  }

  void _explode(int cx, int cy, {required int radius}) {
    frameEvents.add(SimSoundEvent.explosion);
    final r2 = radius * radius;
    for (var dy = -radius; dy <= radius; dy++) {
      for (var dx = -radius; dx <= radius; dx++) {
        final dist2 = dx * dx + dy * dy;
        if (dist2 > r2) continue;
        final x = cx + dx;
        final y = cy + dy;
        if (!inBounds(x, y)) continue;
        final i = y * width + x;
        if (_machineSolid[i] != 0) continue;
        final cur = SandElement.values[grid[i]];
        if (cur == SandElement.bedrock ||
            cur == SandElement.gateClosed ||
            cur == SandElement.drain ||
            cur == SandElement.glass) {
          continue;
        }
        if (cur == SandElement.gunpowder && (dx != 0 || dy != 0)) {
          setCell(x, y, SandElement.fire, initialLife: 24 + _rng.nextInt(18));
        } else if (dist2 <= (radius - 1) * (radius - 1) ||
            _rng.nextDouble() < 0.72) {
          setCell(
            x,
            y,
            _rng.nextDouble() < 0.65 ? SandElement.fire : SandElement.empty,
            initialLife: 16 + _rng.nextInt(18),
          );
        }
      }
    }

    // Blast nearby balls, cheese, mice, and cats outward!
    for (final a in actors) {
      final dx = a.x - cx;
      final dy = a.y - cy;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist < radius * 2.6) {
        final nx = dist > 0.1 ? dx / dist : (_rng.nextBool() ? 1.0 : -1.0);
        final ny = dist > 0.1 ? dy / dist : -1.0;
        final strength = (1.0 - dist / (radius * 2.6)) * 2.8;
        a.vx += nx * strength;
        a.vy += ny * strength - 1.1;
        a.alertTicks = 35;
      }
    }
  }

  // --- Incredible Machine simulation ---

  void _stepMachines() {
    // 1. Evaluate sensors / triggers
    for (final m in machines) {
      final wasActive = m.isActive;
      m.poweredBySignal = false;
      if (m.springBounce > 0) {
        m.springBounce = (m.springBounce - 0.12).clamp(0.0, 1.0);
      }

      switch (m.type) {
        case MachineType.pressurePlate:
          var weightCells = 0;
          final scanTop = math.max(0, m.gy - 4);
          final scanBottom = math.min(height - 1, m.gy + m.h - 2);
          for (var yy = scanTop; yy <= scanBottom; yy++) {
            for (var xx = m.gx; xx < m.gx + m.w; xx++) {
              final e = getCell(xx, yy);
              if (e == SandElement.sand ||
                  e == SandElement.water ||
                  e == SandElement.oil ||
                  e == SandElement.gunpowder ||
                  e == SandElement.lava ||
                  e == SandElement.acid) {
                weightCells++;
              }
            }
          }
          // Dynamic actors (balls, cats, mice, cheese) press down heavily!
          for (final a in actors) {
            final overX = a.x + a.radius >= m.gx && a.x - a.radius <= m.gx + m.w;
            final overY = a.y + a.radius >= m.gy - 3 && a.y - a.radius <= m.gy + m.h;
            if (overX && overY) {
              weightCells += switch (a.type) {
                ActorType.cat => 26,
                ActorType.ball => 20,
                ActorType.mouse => 16,
                ActorType.cheese => 14,
              };
            }
          }
          final needed = math.max(8.0, m.w * 1.35);
          final targetEnergy = (weightCells / needed).clamp(0.0, 1.0);
          // Fast press-down, gentle hold release so mice/balls trigger gates smoothly!
          final rate = targetEnergy >= m.energy ? 0.35 : 0.04;
          m.energy += (targetEnergy - m.energy) * rate;
          m.isActive = m.energy >= 0.42;

        case MachineType.waterWheel:
          var hits = 0;
          for (var yy = m.gy - 1; yy < m.gy + m.h + 1; yy++) {
            for (var xx = m.gx - 1; xx < m.gx + m.w + 1; xx++) {
              if (!inBounds(xx, yy)) continue;
              final e = getCell(xx, yy);
              if (e == SandElement.water ||
                  e == SandElement.sand ||
                  e == SandElement.oil ||
                  e == SandElement.lava ||
                  e == SandElement.steam ||
                  e == SandElement.acid) {
                hits++;
              } else if (e == SandElement.spark) {
                hits += 4;
              }
            }
          }
          // Mice running through a waterwheel spin it like a hamster wheel, and balls kick it too!
          for (final a in actors) {
            final dx = a.x - m.centerX;
            final dy = a.y - m.centerY;
            final reach = math.max(m.w, m.h) * 0.65 + a.radius;
            if (dx * dx + dy * dy <= reach * reach) {
              final speed = a.vx.abs() + a.vy.abs();
              if (a.type == ActorType.mouse) {
                hits += 14;
              } else if (speed > 0.15) {
                hits += 10;
              }
            }
          }
          if (hits > 0) {
            m.energy = (m.energy + math.min(0.18, hits * 0.018)).clamp(0.0, 1.0);
          } else {
            m.energy = (m.energy - 0.015).clamp(0.0, 1.0);
          }
          m.phase += 0.02 + m.energy * 0.34;
          m.isActive = m.energy >= 0.32;

        case MachineType.heatSensor:
          var heat = 0;
          for (var yy = m.gy - 3; yy < m.gy + m.h + 3; yy++) {
            for (var xx = m.gx - 3; xx < m.gx + m.w + 3; xx++) {
              if (!inBounds(xx, yy)) continue;
              final e = getCell(xx, yy);
              if (e == SandElement.fire || e == SandElement.lava) {
                heat += 3;
              } else if (e == SandElement.steam) {
                heat += 2;
              } else if (e == SandElement.spark) {
                heat += 4;
              }
            }
          }
          if (heat > 0) {
            m.energy = (m.energy + math.min(0.16, heat * 0.02)).clamp(0.0, 1.0);
          } else {
            m.energy = (m.energy - 0.008).clamp(0.0, 1.0);
          }
          m.isActive = m.energy >= 0.42;

        default:
          break;
      }

      // Check energized copper wire touching a trigger/actuator!
      if (_hasEnergizedWireNear(m)) {
        m.energy = (m.energy + 0.35).clamp(0.0, 1.0);
        if (m.type.isTrigger) {
          m.isActive = true;
        } else {
          m.poweredBySignal = true;
        }
      }

      if (!wasActive && m.isActive && m.type.isTrigger) {
        frameEvents.add(SimSoundEvent.machineActivate);
      }
    }

    // 2. Propagate signals from active triggers to wired targets
    for (final src in machines) {
      if (!src.type.isTrigger || !src.isActive) continue;
      for (final targetId in src.targetIds) {
        final dst = findMachineById(targetId);
        if (dst != null) {
          dst.poweredBySignal = true;
        }
      }
    }

    // 3. Determine which actuators have any incoming wire
    final wiredTargets = <String>{};
    for (final src in machines) {
      if (src.type.isTrigger) {
        wiredTargets.addAll(src.targetIds);
      }
    }

    // 4. Execute actuator behaviors
    for (final m in machines) {
      switch (m.type) {
        case MachineType.gate:
          final shouldOpen = m.poweredBySignal;
          m.isActive = shouldOpen;
          m.energy += ((shouldOpen ? 1.0 : 0.0) - m.energy) * 0.25;
          for (var yy = m.gy; yy < m.gy + m.h; yy++) {
            for (var xx = m.gx; xx < m.gx + m.w; xx++) {
              if (!inBounds(xx, yy)) continue;
              final cur = getCell(xx, yy);
              if (shouldOpen) {
                if (cur == SandElement.gateClosed) {
                  setCell(xx, yy, SandElement.empty, overwriteBedrock: true);
                }
              } else {
                if (cur != SandElement.bedrock) {
                  setCell(xx, yy, SandElement.gateClosed,
                      overwriteBedrock: true);
                }
              }
            }
          }

        case MachineType.fan:
          final hasWire = wiredTargets.contains(m.id);
          m.isActive = m.poweredBySignal || (!hasWire && m.alwaysOn);
          m.energy += ((m.isActive ? 1.0 : 0.0) - m.energy) * 0.2;
          if (m.isActive) {
            m.phase += 0.45;
            _runFan(m);
          }

        case MachineType.conveyor:
          final hasWire = wiredTargets.contains(m.id);
          m.isActive = m.poweredBySignal || (!hasWire && m.alwaysOn);
          m.energy += ((m.isActive ? 1.0 : 0.0) - m.energy) * 0.2;
          if (m.isActive) {
            m.phase += (m.dir == MachineDirection.right ? 0.35 : -0.35);
            _runConveyor(m);
          }

        case MachineType.emitter:
          final hasWire = wiredTargets.contains(m.id);
          m.isActive = m.poweredBySignal || (!hasWire && m.alwaysOn);
          m.energy += ((m.isActive ? 1.0 : 0.0) - m.energy) * 0.2;
          if (m.isActive) {
            m.phase += 0.2;
            _runEmitter(m);
          }

        case MachineType.launcher:
          final hasWire = wiredTargets.contains(m.id);
          m.isActive = m.poweredBySignal || (!hasWire && m.alwaysOn);
          m.energy += ((m.isActive ? 1.0 : 0.0) - m.energy) * 0.2;
          if (m.isActive) {
            _runLauncher(m);
          }

        case MachineType.portalIn:
          m.phase += 0.16;
          m.isActive = true;
          _runPortalIn(m);

        case MachineType.portalOut:
          m.phase -= 0.16;
          m.isActive = true;

        default:
          break;
      }
    }
  }

  bool _hasEnergizedWireNear(MachineNode m) {
    for (var yy = m.gy - 1; yy <= m.gy + m.h; yy++) {
      for (var xx = m.gx - 1; xx <= m.gx + m.w; xx++) {
        if (!inBounds(xx, yy)) continue;
        final i = yy * width + xx;
        final e = SandElement.values[grid[i]];
        if ((e == SandElement.wire && life[i] > 0) || e == SandElement.spark) {
          return true;
        }
      }
    }
    return false;
  }

  void _runFan(MachineNode m) {
    const range = 36;
    final dx = m.dir.dx;
    final dy = m.dir.dy;

    if (dx != 0) {
      // Horizontal wind stream
      final startX = dx > 0 ? m.gx + m.w : m.gx - 1;
      for (var row = m.gy - 1; row <= m.gy + m.h; row++) {
        if (row < 0 || row >= height) continue;
        // Traverse from far to near along wind direction so particles don't collide
        var blockedDist = range;
        for (var dist = 0; dist < range; dist++) {
          final tx = startX + dx * dist;
          if (!inBounds(tx, row)) {
            blockedDist = dist;
            break;
          }
          final cell = getCell(tx, row);
          if (_isStaticSolid(cell) || _machineSolid[row * width + tx] != 0) {
            blockedDist = dist;
            break;
          }
        }
        for (var dist = blockedDist - 1; dist >= 0; dist--) {
          final x = startX + dx * dist;
          final i = row * width + x;
          final e = SandElement.values[grid[i]];
          if (!_isMovable(e)) continue;
          // Fans sustain blown flames so flamethrower puzzles feel crisp & dramatic!
          if (e == SandElement.fire && life[i] < 24) {
            life[i] = 24;
          }
          // Push 1–2 cells along wind with gentle upward lift so streams arc over gaps
          final liftY = (dist < 18 && _rng.nextDouble() < 0.45) ? row - 1 : row;
          final pushSteps = _rng.nextDouble() < 0.65 ? 2 : 1;
          for (var s = pushSteps; s >= 1; s--) {
            final nx = x + dx * s;
            if (_isEmptyOrPassable(nx, liftY)) {
              _swapCells(i, liftY * width + nx);
              break;
            } else if (_isEmptyOrPassable(nx, row)) {
              _swapCells(i, row * width + nx);
              break;
            }
          }
        }
      }
    } else {
      // Vertical wind stream (up or down)
      final startY = dy > 0 ? m.gy + m.h : m.gy - 1;
      for (var col = m.gx - 1; col <= m.gx + m.w; col++) {
        if (col < 0 || col >= width) continue;
        var blockedDist = range;
        for (var dist = 0; dist < range; dist++) {
          final ty = startY + dy * dist;
          if (!inBounds(col, ty)) {
            blockedDist = dist;
            break;
          }
          final cell = getCell(col, ty);
          if (_isStaticSolid(cell) || _machineSolid[ty * width + col] != 0) {
            blockedDist = dist;
            break;
          }
        }
        for (var dist = blockedDist - 1; dist >= 0; dist--) {
          final y = startY + dy * dist;
          final i = y * width + col;
          final e = SandElement.values[grid[i]];
          if (!_isMovable(e)) continue;
          final ny = y + dy * (_rng.nextDouble() < 0.6 ? 2 : 1);
          final drift = _rng.nextInt(3) - 1;
          if (_isEmptyOrPassable(col + drift, ny)) {
            _swapCells(i, ny * width + (col + drift));
          } else if (_isEmptyOrPassable(col, y + dy)) {
            _swapCells(i, (y + dy) * width + col);
          }
        }
      }
    }
  }

  void _runConveyor(MachineNode m) {
    final dx = m.dir == MachineDirection.left ? -1 : 1;
    // Scan opposite to movement direction so particles chain smoothly
    for (var row = m.gy - 2; row <= m.gy - 1; row++) {
      if (row < 0 || row >= height) continue;
      if (dx > 0) {
        for (var x = m.gx + m.w; x >= m.gx - 1; x--) {
          _shiftConveyorCell(x, row, dx);
        }
      } else {
        for (var x = m.gx - 1; x <= m.gx + m.w; x++) {
          _shiftConveyorCell(x, row, dx);
        }
      }
    }
  }

  void _shiftConveyorCell(int x, int y, int dx) {
    if (!inBounds(x, y)) return;
    final i = y * width + x;
    final e = SandElement.values[grid[i]];
    if (!_isMovable(e)) return;
    final nx = x + dx;
    if (_isEmptyOrPassable(nx, y)) {
      _swapCells(i, y * width + nx);
    } else if (_isEmptyOrPassable(nx, y - 1)) {
      _swapCells(i, (y - 1) * width + nx);
    }
  }

  void _runEmitter(MachineNode m) {
    // Rate limit slightly so streams look natural and don't overfill
    final interval = m.emitterElement == SandElement.fire ||
            m.emitterElement == SandElement.steam
        ? 2
        : 2;
    if (tick % interval != 0) return;

    final elem = m.emitterElement;
    final dx = m.dir.dx;
    final dy = m.dir.dy;

    final int spawnX;
    final int spawnY;
    if (dx > 0) {
      spawnX = m.gx + m.w;
      spawnY = m.gy + m.h ~/ 2;
    } else if (dx < 0) {
      spawnX = m.gx - 1;
      spawnY = m.gy + m.h ~/ 2;
    } else if (dy > 0) {
      spawnX = m.gx + m.w ~/ 2;
      spawnY = m.gy + m.h;
    } else {
      spawnX = m.gx + m.w ~/ 2;
      spawnY = m.gy - 1;
    }

    for (var spread = -1; spread <= 1; spread++) {
      final sx = dy != 0 ? spawnX + spread : spawnX;
      final sy = dx != 0 ? spawnY + spread : spawnY;
      if (_isEmptyOrPassable(sx, sy) && _rng.nextDouble() < 0.78) {
        setCell(sx, sy, elem);
      }
    }
  }

  void _runLauncher(MachineNode m) {
    final topY = m.gy - 1;
    if (topY < 1) return;
    var launchedAny = false;
    final leanX = switch (m.dir) {
      MachineDirection.right => 8,
      MachineDirection.left => -8,
      _ => 0,
    };

    for (var x = m.gx; x < m.gx + m.w; x++) {
      if (!inBounds(x, topY)) continue;
      final i = topY * width + x;
      final e = SandElement.values[grid[i]];
      if (!_isMovable(e)) continue;

      // Launch high into an open spot along the ballistic arc
      final targetHeight = 14 + _rng.nextInt(8);
      for (var h = targetHeight; h >= 6; h--) {
        final tx = x + ((leanX * h) ~/ targetHeight) + (_rng.nextInt(3) - 1);
        final ty = topY - h;
        if (_isEmptyOrPassable(tx, ty)) {
          _swapCells(i, ty * width + tx);
          launchedAny = true;
          break;
        }
      }
    }

    if (launchedAny) {
      m.springBounce = 1.0;
      if (tick % 8 == 0) {
        frameEvents.add(SimSoundEvent.springLaunch);
      }
    }
  }

  void _runPortalIn(MachineNode m) {
    MachineNode? out;
    for (final tid in m.targetIds) {
      final cand = findMachineById(tid);
      if (cand != null && cand.type == MachineType.portalOut) {
        out = cand;
        break;
      }
    }
    out ??= machines
        .where((other) => other.type == MachineType.portalOut)
        .firstOrNull;
    if (out == null) return;

    var warped = 0;
    for (var yy = m.gy; yy < m.gy + m.h; yy++) {
      for (var xx = m.gx; xx < m.gx + m.w; xx++) {
        if (!inBounds(xx, yy)) continue;
        final i = yy * width + xx;
        final e = SandElement.values[grid[i]];
        if (!_isMovable(e)) continue;

        // Place near bottom/center of portalOut
        final ox = out.gx + 1 + _rng.nextInt(math.max(1, out.w - 2));
        final oy = out.gy + out.h + _rng.nextInt(2);
        if (_isEmptyOrPassable(ox, oy)) {
          setCell(ox, oy, e, initialLife: life[i]);
          _stamp[oy * width + ox] = _currentStamp;
          setCell(xx, yy, SandElement.empty);
          warped++;
          if (warped >= 10) break;
        }
      }
      if (warped >= 10) break;
    }

    if (warped > 0 && tick % 12 == 0) {
      frameEvents.add(SimSoundEvent.portalWarp);
    }
  }

  // --- Dynamic Rigid-Body & AI Actor Simulation (Balls, Cheese, Mice, Cats) ---

  bool _isSolidForActor(int x, int y) {
    if (!inBounds(x, y)) return true;
    final i = y * width + x;
    if (_machineSolid[i] != 0) return true;
    final e = SandElement.values[grid[i]];
    return _isStaticSolid(e);
  }

  bool _actorCollidesAt(double cx, double cy, double r) {
    const samples = [
      (0.0, 1.0),
      (0.0, -1.0),
      (1.0, 0.0),
      (-1.0, 0.0),
      (0.707, 0.707),
      (-0.707, 0.707),
      (0.707, -0.707),
      (-0.707, -0.707),
    ];
    for (final (ox, oy) in samples) {
      final sx = (cx + ox * r).round();
      final sy = (cy + oy * r).round();
      if (_isSolidForActor(sx, sy)) return true;
    }
    return false;
  }

  void _stepActors() {
    if (actors.isEmpty) return;
    final removedIds = <String>{};

    // 1. AI decisions, element interactions & machine forces
    for (final a in actors) {
      if (removedIds.contains(a.id)) continue;
      if (a.alertTicks > 0) a.alertTicks--;
      if (a.happyTicks > 0) a.happyTicks--;
      if (a.portalCooldown > 0) a.portalCooldown--;

      // Sample overlapping cellular elements
      var waterHits = 0;
      var fireHits = 0;
      var acidHits = 0;
      final rInt = a.radius.ceil();
      final cxInt = a.x.round();
      final cyInt = a.y.round();
      for (var dy = -rInt; dy <= rInt; dy++) {
        for (var dx = -rInt; dx <= rInt; dx++) {
          final gx = cxInt + dx;
          final gy = cyInt + dy;
          if (!inBounds(gx, gy)) continue;
          final e = getCell(gx, gy);
          if (e == SandElement.water || e == SandElement.oil) {
            waterHits++;
          } else if (e == SandElement.fire || e == SandElement.lava) {
            fireHits++;
          } else if (e == SandElement.acid) {
            acidHits++;
          }
        }
      }

      // Gravity & liquid buoyancy (only float upward when submerged in a real pool, not in falling spray!)
      if (waterHits >= 16) {
        a.vy = a.vy * 0.86 - 0.05;
        a.vx *= 0.92;
      } else {
        a.vy += 0.14;
      }

      if (waterHits >= 4 &&
          a.type == ActorType.cat &&
          a.alertTicks == 0 &&
          (a.grounded || waterHits >= 16)) {
        // Cats hate water! One dramatic startled leap away from the splash!
        a.vy = -1.85;
        a.facing = -a.facing;
        a.vx = a.facing * 1.45;
        a.alertTicks = 55;
        frameEvents.add(SimSoundEvent.springLaunch);
      }

      // Fire/lava hazard reaction
      if (fireHits >= 2) {
        if (a.type == ActorType.cheese) {
          a.health -= 0.04;
          if (a.health <= 0) {
            removedIds.add(a.id);
            continue;
          }
        } else if (a.type == ActorType.mouse || a.type == ActorType.cat) {
          if (a.alertTicks < 10) {
            a.vy = -1.45;
            a.facing = -a.facing;
            a.vx = a.facing * 0.9;
            a.alertTicks = 30;
          }
        }
      }

      if (acidHits >= 2 && a.type == ActorType.cheese) {
        a.health -= 0.05;
        if (a.health <= 0) {
          removedIds.add(a.id);
          continue;
        }
      }

      // Machine forces on actors
      _applyMachineForcesToActor(a);

      // Creature AI (Mouse & Cat)
      if (a.type == ActorType.mouse) {
        _stepMouseAi(a, removedIds);
      } else if (a.type == ActorType.cat) {
        _stepCatAi(a);
      } else if (a.type == ActorType.cheese) {
        if (a.grounded) a.vx *= 0.84;
      } else if (a.type == ActorType.ball) {
        a.vx *= a.grounded ? 0.985 : 0.996;
        // Nudge balls down slopes automatically (handles both steep and gentle ramps!)
        if (a.grounded && a.vx.abs() < 0.45) {
          final leftFree = !_actorCollidesAt(a.x - 1.8, a.y + 1.0, a.radius) ||
              !_actorCollidesAt(a.x - 3.0, a.y + 1.2, a.radius);
          final rightFree = !_actorCollidesAt(a.x + 1.8, a.y + 1.0, a.radius) ||
              !_actorCollidesAt(a.x + 3.0, a.y + 1.2, a.radius);
          if (rightFree && !leftFree) a.vx += 0.16;
          if (leftFree && !rightFree) a.vx -= 0.16;
        }
      }

      a.vx = a.vx.clamp(-3.4, 3.4);
      a.vy = a.vy.clamp(-3.6, 3.6);

      _moveActorWithCollisions(a);

      if (a.type == ActorType.ball) {
        a.rotation += a.vx / a.radius;
      } else if (a.type == ActorType.mouse || a.type == ActorType.cat) {
        a.animPhase += 0.15 + a.vx.abs() * 0.65;
      }
    }

    // 2. Actor-to-actor collisions (balls knocking balls/cheese, cats batting balls)
    for (var i = 0; i < actors.length; i++) {
      final a = actors[i];
      if (removedIds.contains(a.id)) continue;
      for (var j = i + 1; j < actors.length; j++) {
        final b = actors[j];
        if (removedIds.contains(b.id)) continue;

        final dx = b.x - a.x;
        final dy = b.y - a.y;
        final minDist = a.radius + b.radius;
        final dist2 = dx * dx + dy * dy;
        if (dist2 <= 0.0001 || dist2 >= minDist * minDist) continue;

        final dist = math.sqrt(dist2);
        final nx = dx / dist;
        final ny = dy / dist;
        final overlap = (minDist - dist) * 0.5;

        if (a.type == ActorType.cat && b.type == ActorType.ball) {
          b.vx += a.facing * 1.15;
          b.vy -= 0.55;
          frameEvents.add(SimSoundEvent.ballBounce);
          continue;
        }
        if (b.type == ActorType.cat && a.type == ActorType.ball) {
          a.vx += b.facing * 1.15;
          a.vy -= 0.55;
          frameEvents.add(SimSoundEvent.ballBounce);
          continue;
        }

        if (a.type == ActorType.ball || b.type == ActorType.ball) {
          if (!_actorCollidesAt(a.x - nx * overlap, a.y - ny * overlap, a.radius)) {
            a.x -= nx * overlap;
            a.y -= ny * overlap;
          }
          if (!_actorCollidesAt(b.x + nx * overlap, b.y + ny * overlap, b.radius)) {
            b.x += nx * overlap;
            b.y += ny * overlap;
          }
          final rvx = b.vx - a.vx;
          final rvy = b.vy - a.vy;
          final velAlongNormal = rvx * nx + rvy * ny;
          if (velAlongNormal < 0) {
            const restitution = 0.78;
            final imp = -(1 + restitution) * velAlongNormal * 0.5;
            a.vx -= imp * nx;
            a.vy -= imp * ny;
            b.vx += imp * nx;
            b.vy += imp * ny;
            if (velAlongNormal.abs() > 0.6) {
              frameEvents.add(SimSoundEvent.ballBounce);
            }
          }
        }
      }
    }

    if (removedIds.isNotEmpty) {
      actors.removeWhere((a) => removedIds.contains(a.id));
    }
  }

  void _applyMachineForcesToActor(PhysicsActor a) {
    for (final m in machines) {
      switch (m.type) {
        case MachineType.conveyor:
          if (!m.isActive) continue;
          final onTop = a.x + a.radius >= m.gx &&
              a.x - a.radius <= m.gx + m.w &&
              a.y + a.radius >= m.gy - 2.2 &&
              a.y + a.radius <= m.gy + 2.5;
          if (onTop) {
            final dirSign = m.dir == MachineDirection.left ? -1.0 : 1.0;
            a.vx += (dirSign * 0.85 - a.vx) * 0.25;
          }

        case MachineType.fan:
          if (!m.isActive) continue;
          const range = 36.0;
          final dx = m.dir.dx;
          final dy = m.dir.dy;
          var inStream = false;
          if (dx > 0) {
            inStream = a.x >= m.gx + m.w &&
                a.x <= m.gx + m.w + range &&
                a.y + a.radius >= m.gy - 2 &&
                a.y - a.radius <= m.gy + m.h + 2;
          } else if (dx < 0) {
            inStream = a.x <= m.gx &&
                a.x >= m.gx - range &&
                a.y + a.radius >= m.gy - 2 &&
                a.y - a.radius <= m.gy + m.h + 2;
          } else if (dy > 0) {
            inStream = a.y >= m.gy + m.h &&
                a.y <= m.gy + m.h + range &&
                a.x + a.radius >= m.gx - 2 &&
                a.x - a.radius <= m.gx + m.w + 2;
          } else if (dy < 0) {
            inStream = a.y <= m.gy &&
                a.y >= m.gy - range &&
                a.x + a.radius >= m.gx - 2 &&
                a.x - a.radius <= m.gx + m.w + 2;
          }
          if (inStream) {
            a.vx += dx * 0.28;
            a.vy += dy * 0.26 - (dx != 0 ? 0.09 : 0.0);
          }

        case MachineType.launcher:
          if (!m.isActive) continue;
          final onPad = a.x + a.radius >= m.gx &&
              a.x - a.radius <= m.gx + m.w &&
              a.y + a.radius >= m.gy - 2.5 &&
              a.y + a.radius <= m.gy + 2.0 &&
              a.vy >= -0.2;
          if (onPad) {
            final lean = switch (m.dir) {
              MachineDirection.right => 1.05,
              MachineDirection.left => -1.05,
              _ => 0.0,
            };
            a.vy = -2.65;
            a.vx = a.vx * 0.5 + lean;
            m.springBounce = 1.0;
            frameEvents.add(SimSoundEvent.springLaunch);
          }

        case MachineType.portalIn:
          if (a.portalCooldown > 0) continue;
          final inside = a.x >= m.gx - 1 &&
              a.x <= m.gx + m.w + 1 &&
              a.y >= m.gy - 1 &&
              a.y <= m.gy + m.h + 1;
          if (inside) {
            MachineNode? out;
            for (final tid in m.targetIds) {
              final cand = findMachineById(tid);
              if (cand != null && cand.type == MachineType.portalOut) {
                out = cand;
                break;
              }
            }
            out ??= machines
                .where((other) => other.type == MachineType.portalOut)
                .firstOrNull;
            if (out != null) {
              a.x = out.centerX;
              a.y = (out.gy + out.h + a.radius + 1.0)
                  .clamp(a.radius + 2.0, height - a.radius - 2.0);
              a.portalCooldown = 28;
              frameEvents.add(SimSoundEvent.portalWarp);
            }
          }

        default:
          break;
      }
    }
  }

  void _stepMouseAi(PhysicsActor mouse, Set<String> removedIds) {
    // 1. Check for nearby Cats -> flee at high speed!
    PhysicsActor? threatCat;
    var bestCatDist2 = 30.0 * 30.0;
    for (final other in actors) {
      if (other.type != ActorType.cat || removedIds.contains(other.id)) continue;
      final dx = other.x - mouse.x;
      final dy = other.y - mouse.y;
      final d2 = dx * dx + dy * dy;
      if (d2 < bestCatDist2) {
        bestCatDist2 = d2;
        threatCat = other;
      }
    }

    if (threatCat != null) {
      mouse.alertTicks = 18;
      mouse.facing = threatCat.x > mouse.x ? -1 : 1;
      if (mouse.grounded) {
        mouse.vx += (mouse.facing * 0.92 - mouse.vx) * 0.35;
      }
      return;
    }

    // 2. Look for Cheese -> scurry eagerly toward it and eat on arrival!
    PhysicsActor? targetCheese;
    var bestCheeseDist2 = 95.0 * 95.0;
    for (final other in actors) {
      if (other.type != ActorType.cheese || removedIds.contains(other.id)) continue;
      final dx = other.x - mouse.x;
      final dy = other.y - mouse.y;
      final d2 = dx * dx + dy * dy;
      if (d2 < bestCheeseDist2) {
        bestCheeseDist2 = d2;
        targetCheese = other;
      }
    }

    if (targetCheese != null) {
      final eatDist = mouse.radius + targetCheese.radius + 1.6;
      if (bestCheeseDist2 <= eatDist * eatDist) {
        removedIds.add(targetCheese.id);
        mouse.happyTicks = 50;
        mouse.vy = -0.9;
        frameEvents.add(SimSoundEvent.cheeseEat);
        return;
      }
      if ((targetCheese.x - mouse.x).abs() > 1.2) {
        mouse.facing = targetCheese.x > mouse.x ? 1 : -1;
      }
      if (mouse.grounded) {
        mouse.vx += (mouse.facing * 0.62 - mouse.vx) * 0.28;
      }
      return;
    }

    // 3. Calm patrol walk
    if (mouse.grounded) {
      mouse.vx += (mouse.facing * 0.32 - mouse.vx) * 0.2;
    }
  }

  void _stepCatAi(PhysicsActor cat) {
    if (cat.alertTicks > 0) {
      if (cat.grounded) {
        cat.vx += (cat.facing * 0.95 - cat.vx) * 0.3;
      }
      return;
    }

    // Look for a Mouse first, then a rolling Ball!
    PhysicsActor? prey;
    var bestDist2 = 75.0 * 75.0;
    for (final other in actors) {
      if (other.type == ActorType.mouse) {
        final dx = other.x - cat.x;
        final dy = other.y - cat.y;
        final d2 = dx * dx + dy * dy;
        if (d2 < bestDist2) {
          bestDist2 = d2;
          prey = other;
        }
      }
    }

    if (prey == null) {
      var ballDist2 = 55.0 * 55.0;
      for (final other in actors) {
        if (other.type == ActorType.ball) {
          final dx = other.x - cat.x;
          final dy = other.y - cat.y;
          final d2 = dx * dx + dy * dy;
          if (d2 < ballDist2) {
            ballDist2 = d2;
            prey = other;
          }
        }
      }
    }

    if (prey != null) {
      if ((prey.x - cat.x).abs() > 1.5) {
        cat.facing = prey.x > cat.x ? 1 : -1;
      }
      if (cat.grounded) {
        cat.vx += (cat.facing * 0.66 - cat.vx) * 0.25;
        if (prey.y < cat.y - 3 && (prey.x - cat.x).abs() < 16 && tick % 25 == 0) {
          cat.vy = -1.35;
        }
      }
    } else if (cat.grounded) {
      cat.vx += (cat.facing * 0.2 - cat.vx) * 0.15;
    }
  }

  void _moveActorWithCollisions(PhysicsActor a) {
    final steps = math.max(
      1,
      math.max((a.vx.abs() * 2).ceil(), (a.vy.abs() * 2).ceil()),
    );
    final stepX = a.vx / steps;
    final stepY = a.vy / steps;
    a.grounded = false;

    for (var s = 0; s < steps; s++) {
      // Horizontal movement with 1-2 cell slope/step climbing
      if (stepX != 0) {
        final nextX = a.x + stepX;
        if (!_actorCollidesAt(nextX, a.y, a.radius)) {
          a.x = nextX;
        } else if (!_actorCollidesAt(nextX, a.y - 1.2, a.radius)) {
          a.x = nextX;
          a.y -= 1.2;
        } else if ((a.type == ActorType.mouse || a.type == ActorType.cat) &&
            !_actorCollidesAt(nextX, a.y - 2.2, a.radius)) {
          a.x = nextX;
          a.y -= 2.2;
        } else {
          if (a.type == ActorType.ball) {
            if (a.vx.abs() > 0.7) frameEvents.add(SimSoundEvent.ballBounce);
            a.vx = -a.vx * 0.72;
          } else if (a.type == ActorType.mouse || a.type == ActorType.cat) {
            a.facing = -a.facing;
            a.vx = a.facing * 0.25;
          } else {
            a.vx = -a.vx * 0.2;
          }
          break;
        }
      }

      // Vertical movement
      if (stepY != 0) {
        final nextY = a.y + stepY;
        if (!_actorCollidesAt(a.x, nextY, a.radius)) {
          a.y = nextY;
        } else {
          if (stepY > 0) {
            a.grounded = true;
            if (a.type == ActorType.ball && a.vy > 0.55) {
              frameEvents.add(SimSoundEvent.ballBounce);
              a.vy = -a.vy * 0.62;
            } else {
              a.vy = 0;
            }
          } else {
            a.vy = a.type == ActorType.ball ? -a.vy * 0.55 : 0;
          }
          break;
        }
      }
    }

    if (!a.grounded && _actorCollidesAt(a.x, a.y + 0.6, a.radius)) {
      a.grounded = true;
    }

    a.x = a.x.clamp(a.radius + 2.0, width - a.radius - 2.0);
    a.y = a.y.clamp(a.radius + 2.0, height - a.radius - 2.0);
  }

  // --- Golf Hole Goal evaluation ---

  void _stepGoal() {
    final g = goal;
    if (g == null) return;
    g.flagPhase += 0.1;
    if (g.sunk) return;

    for (final a in actors) {
      if (a.type != ActorType.ball) continue;
      final dx = a.x - g.gx;
      final dy = a.y - g.gy;
      final reach = g.radius + a.radius + 0.8;
      if (dx * dx + dy * dy <= reach * reach) {
        // Ball drops smoothly into the golf cup!
        a.x = g.gx.toDouble();
        a.y = g.gy.toDouble();
        a.vx = 0;
        a.vy = 0;
        g.sunk = true;
        frameEvents.add(SimSoundEvent.holeInOne);
        return;
      }
    }
  }

  // --- Fast RGBA pixel buffer generation ---

  void renderToRgba() {
    for (var i = 0; i < cellCount; i++) {
      final elem = SandElement.values[grid[i]];
      final v = colorVar[i];
      final l = life[i];
      final outIdx = i * 4;

      if (elem == SandElement.empty) {
        // Transparent so the crisp lab background grid shows through!
        rgbaBuffer[outIdx] = 0;
        rgbaBuffer[outIdx + 1] = 0;
        rgbaBuffer[outIdx + 2] = 0;
        rgbaBuffer[outIdx + 3] = 0;
        continue;
      }

      int r;
      int g;
      int b;
      int a = 255;

      switch (elem) {
        case SandElement.bedrock:
          final shade = (v & 15) - 8;
          r = 52 + shade;
          g = 65 + shade;
          b = 85 + shade;
        case SandElement.gateClosed:
          final stripe = ((i ~/ width + (i % width)) & 3) < 2;
          r = stripe ? 245 : 70;
          g = stripe ? 158 : 75;
          b = stripe ? 11 : 85;
        case SandElement.drain:
          final bar = ((i % width) & 1) == 0;
          r = bar ? 30 : 12;
          g = bar ? 41 : 18;
          b = bar ? 59 : 30;
        case SandElement.sand:
          final jitter = (v & 31) - 16;
          r = (244 + jitter).clamp(0, 255);
          g = (201 + jitter).clamp(0, 255);
          b = (93 + (jitter ~/ 2)).clamp(0, 255);
        case SandElement.water:
          final shimmer = (((v + tick * 5) & 31) - 16) ~/ 2;
          r = (48 + shimmer).clamp(0, 255);
          g = (185 + shimmer).clamp(0, 255);
          b = (248 + shimmer).clamp(0, 255);
          a = 225;
        case SandElement.fire:
          final hot = (l * 6).clamp(0, 255);
          r = 255;
          g = (70 + (hot * 0.72).toInt()).clamp(0, 255);
          b = (hot > 180 ? (hot - 160) * 2 : 12).clamp(0, 255);
        case SandElement.wood:
          if (l > 0) {
            // Burning glowing embers!
            final flicker = ((tick * 13 + v) & 63);
            r = (210 + flicker).clamp(0, 255);
            g = (65 + (flicker ~/ 2)).clamp(0, 255);
            b = 20;
          } else {
            final grain = ((i ~/ width) & 1) * 14 + ((v & 15) - 7);
            r = (158 + grain).clamp(0, 255);
            g = (96 + grain ~/ 2).clamp(0, 255);
            b = (48 + grain ~/ 3).clamp(0, 255);
          }
        case SandElement.stone:
          final speck = (v & 31) - 16;
          r = (138 + speck).clamp(0, 255);
          g = (150 + speck).clamp(0, 255);
          b = (168 + speck).clamp(0, 255);
        case SandElement.ice:
          // Thawing ice visibly brightens & shimmers toward watery cyan-white as it warms!
          final thaw = (l * 4).clamp(0, 88);
          final glint = (v & 31);
          r = (145 + glint + (thaw ~/ 2)).clamp(0, 255);
          g = (224 + glint ~/ 2 + (thaw ~/ 3)).clamp(0, 255);
          b = 255;
          a = (238 - (thaw ~/ 2)).clamp(150, 245);
        case SandElement.oil:
          if (l > 0) {
            // Burning oil glows warm fiery amber-orange!
            final flicker = ((tick * 11 + v) & 63);
            r = (230 + flicker ~/ 2).clamp(0, 255);
            g = (95 + flicker).clamp(0, 255);
            b = 24;
          } else {
            final sheen = (v & 15);
            r = 108 + sheen;
            g = 56 + sheen;
            b = 28 + (sheen * 2);
            a = 235;
          }
        case SandElement.plant:
          final leaf = (v & 31) - 16;
          r = (34 + leaf ~/ 2).clamp(0, 255);
          g = (188 + leaf).clamp(0, 255);
          b = (84 + leaf ~/ 2).clamp(0, 255);
        case SandElement.acid:
          final bubble = (((v + tick * 7) & 31) - 16);
          r = (155 + bubble).clamp(0, 255);
          g = (240 + bubble ~/ 2).clamp(0, 255);
          b = (45 + bubble.abs()).clamp(0, 255);
          a = 235;
        case SandElement.lava:
          final pulse = (((v + tick * 3) & 63) - 32);
          r = 255;
          g = (88 + pulse).clamp(0, 255);
          b = (20 + (pulse > 16 ? pulse : 0)).clamp(0, 255);
        case SandElement.gunpowder:
          final grit = (v & 31) - 16;
          r = (68 + grit).clamp(0, 255);
          g = (76 + grit).clamp(0, 255);
          b = (92 + grit).clamp(0, 255);
        case SandElement.steam:
          final fade = (l * 2).clamp(50, 190);
          r = 228;
          g = 238;
          b = 248;
          a = fade;
        case SandElement.glass:
          final shine = (v & 31);
          r = (120 + shine).clamp(0, 255);
          g = (230 + shine ~/ 2).clamp(0, 255);
          b = 250;
          a = 175;
        case SandElement.wire:
          if (l > 0) {
            r = 254;
            g = 240;
            b = 110;
          } else {
            final tint = (v & 15) - 8;
            r = (210 + tint).clamp(0, 255);
            g = (120 + tint).clamp(0, 255);
            b = (24 + tint).clamp(0, 255);
          }
        case SandElement.spark:
          r = 255;
          g = 245;
          b = 120;
        case SandElement.empty:
          r = 0;
          g = 0;
          b = 0;
          a = 0;
      }

      rgbaBuffer[outIdx] = r;
      rgbaBuffer[outIdx + 1] = g;
      rgbaBuffer[outIdx + 2] = b;
      rgbaBuffer[outIdx + 3] = a;
    }
  }
}
