import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/game_scaffold.dart';
import 'element_lab_engine.dart';
import 'element_lab_levels.dart';
import 'element_lab_painter.dart';
import 'element_types.dart';

enum _ToolTab { elements, actors, machines, wire }

class ElementLabGame extends StatefulWidget {
  const ElementLabGame({super.key});

  @override
  State<ElementLabGame> createState() => _ElementLabGameState();
}

class _ElementLabGameState extends State<ElementLabGame>
    with SingleTickerProviderStateMixin {
  static const _gameId = 'element_lab';
  static const _completedKeyPrefix = 'element_lab_done_';

  late final ElementLabEngine _engine;
  late final Ticker _ticker;

  int _levelIndex = 0;
  _ToolTab _toolTab = _ToolTab.elements;
  SandElement _selectedElement = SandElement.sand;
  ActorType _selectedActor = ActorType.ball;
  MachineType _selectedMachine = MachineType.fan;
  SandElement _emitterElement = SandElement.water;
  bool _eraserMode = false;
  int _brushRadius = 3; // 2 = S, 3 = M, 5 = L
  bool _paused = false;

  // Puzzle Build -> Start -> Tweak (Incredible Machine) state
  bool _isRunning = false;
  EngineSnapshot? _blueprintSnapshot;
  MachineNode? _draggingMachine;
  bool _didDragMachine = false;

  // Wire mode state
  String? _wireSourceId;

  // Pointer painting state
  math.Point<int>? _hoverCell;
  math.Point<int>? _activePointerCell;
  math.Point<int>? _lastPaintCell;
  bool _isPointerDown = false;

  // Rendering state
  ui.Image? _gridImage;
  bool _decodingImage = false;
  Duration _lastTickTime = Duration.zero;
  double _accumulator = 0.0;

  // Victory / feedback state
  bool _showVictoryCard = false;
  int _celebrationKey = 0;
  int _lastSoundMs = 0;
  String? _statusToast;
  int _statusToastTicks = 0;

  ElementLabLevel get _level => ElementLabLevels.levels[_levelIndex];

  bool _isLevelCompleted(String levelId) =>
      PlayBoxStorage.instance.getBool('$_completedKeyPrefix$levelId');

  int get _completedPuzzleCount => ElementLabLevels.levels
      .where((l) => !l.isSandbox && _isLevelCompleted(l.id))
      .length;

  int get _totalPuzzleCount =>
      ElementLabLevels.levels.where((l) => !l.isSandbox).length;

  @override
  void initState() {
    super.initState();
    _engine = ElementLabEngine();
    _loadLevel(0, playSound: false);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _gridImage?.dispose();
    _gridImage = null;
    super.dispose();
  }

  void _loadLevel(int index, {bool playSound = true}) {
    if (playSound) SoundEngine.instance.playClick();
    _levelIndex = index.clamp(0, ElementLabLevels.levels.length - 1);
    final lvl = _level;
    lvl.setup(_engine);
    _engine.renderToRgba();
    _requestImageDecode();

    _selectedElement = lvl.allowedElements.isNotEmpty
        ? lvl.allowedElements.first
        : SandElement.wood;
    _eraserMode = false;
    _wireSourceId = null;
    if (lvl.placeableActors.isNotEmpty) {
      _selectedActor = lvl.placeableActors.keys.first;
    }
    if (lvl.placeableMachines.isNotEmpty) {
      _selectedMachine = lvl.placeableMachines.keys.first;
    }

    // Pick the most helpful default tab for this level
    if (lvl.isSandbox) {
      _toolTab = _ToolTab.elements;
    } else if (lvl.allowedElements.isEmpty && lvl.placeableMachines.isNotEmpty) {
      _toolTab = _ToolTab.machines;
    } else if (lvl.allowedElements.isEmpty && lvl.placeableActors.isNotEmpty) {
      _toolTab = _ToolTab.actors;
    } else if (lvl.allowedElements.isEmpty && lvl.canWire) {
      _toolTab = _ToolTab.wire;
    } else {
      _toolTab = _ToolTab.elements;
    }

    // Puzzle levels start paused in Build Mode; Free Sandbox runs live!
    _isRunning = lvl.isSandbox;
    _paused = !lvl.isSandbox;
    _blueprintSnapshot = null;
    _draggingMachine = null;
    _didDragMachine = false;
    _showVictoryCard = false;
    _activePointerCell = null;
    _lastPaintCell = null;
    _isPointerDown = false;
    _statusToast = null;
    _statusToastTicks = 0;
    if (mounted) {
      setState(() {});
    }
  }

  void _startPuzzleRun() {
    if (_level.isSandbox || _isRunning) return;
    SoundEngine.instance.playBonus();
    _blueprintSnapshot = _engine.takeSnapshot();
    _isRunning = true;
    _paused = false;
    _wireSourceId = null;
    _eraserMode = false;
    _draggingMachine = null;
    _showToast('Maskinen kører! 🚀');
    setState(() {});
  }

  void _stopAndEditBlueprint() {
    if (_level.isSandbox || !_isRunning) return;
    SoundEngine.instance.playClick();
    if (_blueprintSnapshot != null) {
      _engine.restoreSnapshot(_blueprintSnapshot!);
      _engine.renderToRgba();
      _requestImageDecode();
    }
    _isRunning = false;
    _paused = true;
    _showVictoryCard = false;
    _showToast('Tilbage til din tegning — justér og prøv igen! 🔧');
    setState(() {});
  }

  void _loadSandboxPreset(SandboxPreset preset) {
    SoundEngine.instance.playClick();
    preset.setup(_engine);
    _engine.renderToRgba();
    _requestImageDecode();
    _wireSourceId = null;
    _showToast('Indlæste: ${preset.title}');
    setState(() {});
  }

  void _showToast(String message) {
    _statusToast = message;
    _statusToastTicks = 130;
  }

  int _remainingMachineCount(MachineType type) {
    if (_level.isSandbox) return 99;
    final allowed = _level.placeableMachines[type] ?? 0;
    final placed = _engine.machines
        .where((m) => !m.locked && m.type == type)
        .length;
    return math.max(0, allowed - placed);
  }

  int _remainingActorCount(ActorType type) {
    if (_level.isSandbox) return 99;
    final allowed = _level.placeableActors[type] ?? 0;
    final placed = _engine.actors
        .where((a) => !a.locked && a.type == type)
        .length;
    return math.max(0, allowed - placed);
  }

  bool _isContinuousPourElement(SandElement e) =>
      e == SandElement.sand ||
      e == SandElement.water ||
      e == SandElement.fire ||
      e == SandElement.oil ||
      e == SandElement.acid ||
      e == SandElement.lava ||
      e == SandElement.gunpowder ||
      e == SandElement.steam ||
      e == SandElement.spark;

  void _onTick(Duration elapsed) {
    if (!mounted) return;
    final dt = _lastTickTime == Duration.zero
        ? 0.016
        : ((elapsed - _lastTickTime).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTickTime = elapsed;

    if (_statusToastTicks > 0) {
      _statusToastTicks--;
      if (_statusToastTicks == 0) {
        _statusToast = null;
      }
    }

    // Continuous pouring while holding pointer down on canvas (only in Sandbox or Build Mode)
    if (_isPointerDown &&
        _activePointerCell != null &&
        (_level.isSandbox || !_isRunning) &&
        _toolTab == _ToolTab.elements &&
        _level.allowedElements.isNotEmpty &&
        !_eraserMode &&
        _isContinuousPourElement(_selectedElement)) {
      _engine.paintBrush(
        _activePointerCell!.x,
        _activePointerCell!.y,
        _brushRadius,
        _selectedElement,
        overwriteBedrock: _level.isSandbox,
        enforceZones: !_level.isSandbox,
        spray: _selectedElement != SandElement.water &&
            _selectedElement != SandElement.oil &&
            _selectedElement != SandElement.acid,
      );
    }

    if (!_paused) {
      _accumulator += dt;
      const stepDt = 1.0 / 60.0;
      var steps = 0;
      while (_accumulator >= stepDt && steps < 2) {
        _engine.step();
        _handleSimEvents();
        _accumulator -= stepDt;
        steps++;
      }
    }

    _engine.renderToRgba();
    _requestImageDecode();
    setState(() {});
  }

  void _handleSimEvents() {
    if (_engine.frameEvents.isEmpty) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    if (_engine.frameEvents.contains(SimSoundEvent.diamondUnlock)) {
      if (!_showVictoryCard) {
        _showVictoryCard = true;
        _celebrationKey++;
        SoundEngine.instance.playWin();
        final alreadyDone = _isLevelCompleted(_level.id);
        if (!alreadyDone && !_level.isSandbox) {
          PlayBoxStorage.instance.setBool('$_completedKeyPrefix${_level.id}', true);
          PlayBoxStorage.instance.addStars(_gameId, 2);
        }
      }
      return;
    }

    if (nowMs - _lastSoundMs < 130) return;

    if (_engine.frameEvents.contains(SimSoundEvent.explosion)) {
      _lastSoundMs = nowMs;
      SoundEngine.instance.playTone(
        130,
        duration: 0.16,
        wave: 'sawtooth',
        volume: 0.14,
        endFrequency: 55,
      );
    } else if (_engine.frameEvents.contains(SimSoundEvent.machineActivate)) {
      _lastSoundMs = nowMs;
      SoundEngine.instance.playBonus();
    } else if (_engine.frameEvents.contains(SimSoundEvent.springLaunch)) {
      _lastSoundMs = nowMs;
      SoundEngine.instance.playBounce(pitch: 1.25);
    } else if (_engine.frameEvents.contains(SimSoundEvent.portalWarp)) {
      _lastSoundMs = nowMs;
      SoundEngine.instance.playPop();
    } else if (_engine.frameEvents.contains(SimSoundEvent.cheeseEat)) {
      _lastSoundMs = nowMs;
      SoundEngine.instance.playEat();
    } else if (_engine.frameEvents.contains(SimSoundEvent.ballBounce)) {
      _lastSoundMs = nowMs;
      SoundEngine.instance.playBounce(pitch: 0.95);
    }
  }

  void _requestImageDecode() {
    if (_decodingImage || !mounted) return;
    _decodingImage = true;
    final snapshot = Uint8List.fromList(_engine.rgbaBuffer);
    ui.decodeImageFromPixels(
      snapshot,
      ElementLabEngine.width,
      ElementLabEngine.height,
      ui.PixelFormat.rgba8888,
      (image) {
        _decodingImage = false;
        if (!mounted) {
          image.dispose();
          return;
        }
        final old = _gridImage;
        _gridImage = image;
        old?.dispose();
      },
    );
  }

  math.Point<int> _offsetToCell(Offset local, Size size) {
    final gx = ((local.dx / size.width) * ElementLabEngine.width)
        .floor()
        .clamp(0, ElementLabEngine.width - 1);
    final gy = ((local.dy / size.height) * ElementLabEngine.height)
        .floor()
        .clamp(0, ElementLabEngine.height - 1);
    return math.Point<int>(gx, gy);
  }

  void _handleCanvasDown(Offset local, Size size) {
    final cell = _offsetToCell(local, size);
    _hoverCell = cell;
    _activePointerCell = cell;
    _lastPaintCell = cell;
    _isPointerDown = true;

    if (!_level.isSandbox && _isRunning) {
      _showToast('Tryk 🔧 Tilpas for at ændre din maskine!');
      setState(() {});
      return;
    }

    if (_toolTab == _ToolTab.wire) {
      _handleWireTap(cell);
      return;
    }

    if (_eraserMode) {
      if (_engine.removeActorAt(cell.x.toDouble(), cell.y.toDouble())) {
        SoundEngine.instance.playClick();
        _showToast('Fjernede figur');
      } else if (_engine.removeMachineAt(cell.x, cell.y)) {
        SoundEngine.instance.playClick();
        _showToast('Fjernede maskine');
      } else {
        _engine.paintBrush(
          cell.x,
          cell.y,
          _brushRadius + 1,
          SandElement.empty,
          overwriteBedrock: _level.isSandbox,
          enforceZones: !_level.isSandbox,
        );
      }
      setState(() {});
      return;
    }

    if (_toolTab == _ToolTab.actors) {
      _handleActorTap(cell);
      return;
    }

    if (_toolTab == _ToolTab.machines) {
      _handleMachineDown(cell);
      return;
    }

    if (_level.allowedElements.isEmpty) return;

    // Element painting (respects No-Build zones & ink budget in puzzle levels!)
    final ok = _engine.paintBrush(
      cell.x,
      cell.y,
      _brushRadius,
      _selectedElement,
      overwriteBedrock: _level.isSandbox,
      enforceZones: !_level.isSandbox,
      spray: _isContinuousPourElement(_selectedElement) &&
          _selectedElement != SandElement.water &&
          _selectedElement != SandElement.oil &&
          _selectedElement != SandElement.acid,
    );
    if (!ok) {
      _showToast('🚫 Låst zone — byg udenfor!');
    }
    setState(() {});
  }

  void _handleCanvasMove(Offset local, Size size) {
    final cell = _offsetToCell(local, size);
    _hoverCell = cell;
    _activePointerCell = cell;

    if (!_isPointerDown) return;
    if (!_level.isSandbox && _isRunning) return;

    // Drag-to-move unlocked machines in Build Mode!
    if (_draggingMachine != null) {
      final m = _draggingMachine!;
      final targetX = cell.x - m.w ~/ 2;
      final targetY = cell.y - m.h ~/ 2;
      if ((targetX - m.gx).abs() >= 1 || (targetY - m.gy).abs() >= 1) {
        if (_engine.moveMachine(m, targetX, targetY)) {
          _didDragMachine = true;
        }
      }
      setState(() {});
      return;
    }

    if (_toolTab == _ToolTab.wire ||
        _toolTab == _ToolTab.machines ||
        _toolTab == _ToolTab.actors) {
      return;
    }
    if (!_eraserMode && _level.allowedElements.isEmpty) return;

    final prev = _lastPaintCell ?? cell;
    final targetElement = _eraserMode ? SandElement.empty : _selectedElement;
    final radius = _eraserMode ? _brushRadius + 1 : _brushRadius;
    _engine.drawLine(
      prev.x,
      prev.y,
      cell.x,
      cell.y,
      radius,
      targetElement,
      overwriteBedrock: _level.isSandbox,
      enforceZones: !_level.isSandbox,
    );
    _lastPaintCell = cell;
  }

  void _handleCanvasUp() {
    // If the player tapped (without dragging) an unlocked machine, rotate it!
    if (_draggingMachine != null && !_didDragMachine) {
      final m = _draggingMachine!;
      if (!m.locked && m.type.canRotate) {
        _engine.rotateMachine(m);
        SoundEngine.instance.playClick();
        _showToast('Drejede ${m.type.label} (${m.dir.arrow})');
      }
    }
    _draggingMachine = null;
    _didDragMachine = false;
    _isPointerDown = false;
    _activePointerCell = null;
    _lastPaintCell = null;
  }

  void _handleActorTap(math.Point<int> cell) {
    final remaining = _remainingActorCount(_selectedActor);
    if (remaining <= 0) {
      SoundEngine.instance.playWrong();
      _showToast('Ingen ${_selectedActor.label} tilbage — brug Visk for at flytte!');
      setState(() {});
      return;
    }
    if (!_level.isSandbox &&
        !_engine.canPlaceActorAt(
          cell.x.toDouble(),
          cell.y.toDouble(),
          _selectedActor.radius,
        )) {
      SoundEngine.instance.playWrong();
      _showToast('🚫 Låst zone eller væg — placer et frit sted!');
      setState(() {});
      return;
    }
    if (_level.isSandbox && _engine.actors.length >= 24) {
      _engine.actors.removeAt(0);
    }

    _engine.addActor(
      type: _selectedActor,
      x: cell.x.toDouble(),
      y: cell.y.toDouble(),
      vx: _selectedActor == ActorType.ball ? 0.35 : 0.0,
    );
    SoundEngine.instance.playPop();
    _showToast('Placerede ${_selectedActor.emoji} ${_selectedActor.label}!');
    setState(() {});
  }

  void _handleMachineDown(math.Point<int> cell) {
    // Grab existing unlocked machine to drag (or tap to rotate on pointer-up!)
    final existing = _engine.findMachineAt(cell.x, cell.y, padding: 1);
    if (existing != null) {
      if (!existing.locked) {
        _draggingMachine = existing;
        _didDragMachine = false;
      } else {
        _showToast('${existing.type.label} sidder fast i banen');
      }
      setState(() {});
      return;
    }

    final remaining = _remainingMachineCount(_selectedMachine);
    if (remaining <= 0) {
      SoundEngine.instance.playWrong();
      _showToast('Ingen ${_selectedMachine.label} tilbage — træk eller visk for at flytte!');
      setState(() {});
      return;
    }

    final gx = (cell.x - _selectedMachine.defaultW ~/ 2)
        .clamp(2, ElementLabEngine.width - _selectedMachine.defaultW - 2);
    final gy = (cell.y - _selectedMachine.defaultH ~/ 2)
        .clamp(2, ElementLabEngine.height - _selectedMachine.defaultH - 2);

    if (!_level.isSandbox &&
        !_engine.canPlaceMachineAt(
          gx,
          gy,
          _selectedMachine.defaultW,
          _selectedMachine.defaultH,
        )) {
      SoundEngine.instance.playWrong();
      _showToast('🚫 Låst zone eller væg — byg udenfor!');
      setState(() {});
      return;
    }

    final placed = _engine.addMachine(
      type: _selectedMachine,
      gx: gx,
      gy: gy,
      emitterElement: _emitterElement,
      alwaysOn: _selectedMachine == MachineType.fan ||
          _selectedMachine == MachineType.conveyor ||
          _selectedMachine == MachineType.emitter ||
          _selectedMachine == MachineType.launcher,
    );
    _draggingMachine = placed;
    _didDragMachine = true;
    SoundEngine.instance.playPop();
    _showToast('Placerede ${_selectedMachine.label}! (Tryk for at dreje)');
    setState(() {});
  }

  void _handleWireTap(math.Point<int> cell) {
    final tapped = _engine.findMachineAt(cell.x, cell.y, padding: 3);
    if (tapped == null) {
      if (_wireSourceId != null) {
        _wireSourceId = null;
        setState(() {});
      }
      return;
    }

    if (_wireSourceId == null) {
      if (tapped.type.isTrigger || tapped.type == MachineType.portalIn) {
        _wireSourceId = tapped.id;
        SoundEngine.instance.playClick();
        _showToast('Tryk nu på en maskine for at forbinde ${tapped.type.label}!');
      } else {
        SoundEngine.instance.playWrong();
        _showToast('Start på en Vægtknap, Vandhjul, Varmesensor eller Portal Ind!');
      }
      setState(() {});
      return;
    }

    if (_wireSourceId == tapped.id) {
      _wireSourceId = null;
      setState(() {});
      return;
    }

    final connected = _engine.toggleWire(_wireSourceId!, tapped.id);
    SoundEngine.instance.playPop();
    _showToast(connected
        ? 'Forbandt til ${tapped.type.label}! ⚡'
        : 'Fjernede ledning til ${tapped.type.label}');
    _wireSourceId = null;
    setState(() {});
  }

  void _openLevelPicker() {
    SoundEngine.instance.playClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161F33),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final sandboxIdx =
            ElementLabLevels.levels.indexWhere((l) => l.isSandbox);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        '💎 Vælg bane eller sandkasse',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '$_completedPuzzleCount / $_totalPuzzleCount',
                        style: const TextStyle(
                          color: Color(0xFF7DD3FC),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (sandboxIdx >= 0) ...[
                    SizedBox(
                      width: double.infinity,
                      child: _buildLevelPickerCard(ctx, sandboxIdx),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Flexible(
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < ElementLabLevels.levels.length; i++)
                            if (!ElementLabLevels.levels[i].isSandbox)
                              _buildLevelPickerCard(ctx, i),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLevelPickerCard(BuildContext sheetCtx, int index) {
    final lvl = ElementLabLevels.levels[index];
    final selected = index == _levelIndex;
    final done = !lvl.isSandbox && _isLevelCompleted(lvl.id);

    return Material(
      color: lvl.isSandbox
          ? const Color(0xFF4C1D95)
          : selected
              ? const Color(0xFF1D4ED8)
              : const Color(0xFF1E293B),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          Navigator.of(sheetCtx).pop();
          _loadLevel(index);
        },
        child: Container(
          width: lvl.isSandbox ? 220 : 158,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? const Color(0xFF38BDF8)
                  : done
                      ? const Color(0xFF4ADE80).withValues(alpha: 0.6)
                      : Colors.white.withValues(alpha: 0.1),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Text(
                lvl.isSandbox ? '🧪' : (done ? '💎' : '🔒'),
                style: const TextStyle(fontSize: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lvl.isSandbox ? 'Fri Sandkasse' : 'Bane ${lvl.number}',
                      style: TextStyle(
                        color: lvl.isSandbox
                            ? const Color(0xFFE9D5FF)
                            : const Color(0xFF94A3B8),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      lvl.isSandbox ? 'Alle elementer & maskiner' : lvl.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasMachines = _level.placeableMachines.isNotEmpty;
    final diamond = _engine.diamond;
    final compact = MediaQuery.sizeOf(context).width < 460;

    return GameScaffold(
      title: 'Element-Lab',
      accentColor: const Color(0xFF06B6D4),
      darkBackground: true,
      celebrationKey: _celebrationKey,
      onRestart: () => _loadLevel(_levelIndex),
      trailing: [
        _HeaderChip(
          icon: _level.isSandbox ? Icons.science_rounded : Icons.diamond_rounded,
          label: _level.isSandbox
              ? (compact ? 'Fri' : 'Sandkasse')
              : (compact
                  ? '${_level.number}/$_totalPuzzleCount'
                  : 'Bane ${_level.number}/$_totalPuzzleCount'),
          color: _level.isSandbox
              ? const Color(0xFFC084FC)
              : const Color(0xFF38BDF8),
          onTap: _openLevelPicker,
        ),
        const SizedBox(width: 6),
        if (_level.isSandbox)
          _HeaderIconChip(
            icon: _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            tooltip: _paused ? 'Start fysik' : 'Pause fysik',
            color: _paused ? const Color(0xFF4ADE80) : const Color(0xFFFBBF24),
            onTap: () {
              SoundEngine.instance.playClick();
              setState(() => _paused = !_paused);
            },
          )
        else
          _HeaderIconChip(
            icon: _isRunning ? Icons.build_rounded : Icons.play_arrow_rounded,
            tooltip: _isRunning ? 'Tilpas din maskine' : 'Start kædereaktion',
            color: _isRunning ? const Color(0xFFFBBF24) : const Color(0xFF4ADE80),
            onTap: _isRunning ? _stopAndEditBlueprint : _startPuzzleRun,
          ),
      ],
      body: Stack(
        children: [
          Column(
            children: [
              // Compact mission / sandbox preset bar
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: _buildMissionBar(diamond),
              ),

              // Main interactive physics stage
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Center(
                    child: AspectRatio(
                      aspectRatio:
                          ElementLabEngine.width / ElementLabEngine.height,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final canvasSize = Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          );
                          return Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: _toolTab == _ToolTab.wire
                                    ? const Color(0xFFFDE047)
                                    : Colors.white.withValues(alpha: 0.16),
                                width: _toolTab == _ToolTab.wire ? 2.5 : 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: MouseRegion(
                                onHover: (ev) {
                                  setState(() {
                                    _hoverCell = _offsetToCell(
                                      ev.localPosition,
                                      canvasSize,
                                    );
                                  });
                                },
                                onExit: (_) => setState(() => _hoverCell = null),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onPanStart: (d) =>
                                      _handleCanvasDown(d.localPosition, canvasSize),
                                  onPanUpdate: (d) =>
                                      _handleCanvasMove(d.localPosition, canvasSize),
                                  onPanEnd: (_) => _handleCanvasUp(),
                                  onPanCancel: _handleCanvasUp,
                                  onTapDown: (d) =>
                                      _handleCanvasDown(d.localPosition, canvasSize),
                                  onTapUp: (_) => _handleCanvasUp(),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      CustomPaint(
                                        painter: ElementLabPainter(
                                          engine: _engine,
                                          gridImage: _gridImage,
                                          wireMode: _toolTab == _ToolTab.wire,
                                          wireSourceId: _wireSourceId,
                                          hoverCell: _hoverCell,
                                          brushRadius: _brushRadius,
                                          selectedMachineType:
                                              (_level.isSandbox || !_isRunning) &&
                                                      _toolTab == _ToolTab.machines &&
                                                      !_eraserMode
                                                  ? _selectedMachine
                                                  : null,
                                          selectedActorType:
                                              (_level.isSandbox || !_isRunning) &&
                                                      _toolTab == _ToolTab.actors &&
                                                      !_eraserMode
                                                  ? _selectedActor
                                                  : null,
                                          eraserMode: _eraserMode,
                                          buildMode: !_level.isSandbox && !_isRunning,
                                        ),
                                      ),
                                      if (_statusToast != null)
                                        Positioned(
                                          top: 8,
                                          left: 8,
                                          right: 8,
                                          child: IgnorePointer(
                                            child: Center(
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF0F172A)
                                                      .withValues(alpha: 0.88),
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  border: Border.all(
                                                    color: const Color(0xFF38BDF8)
                                                        .withValues(alpha: 0.5),
                                                  ),
                                                ),
                                                child: Text(
                                                  _statusToast!,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (_paused)
                                        Positioned(
                                          top: 8,
                                          right: 8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: (_level.isSandbox
                                                      ? const Color(0xFFFBBF24)
                                                      : const Color(0xFF38BDF8))
                                                  .withValues(alpha: 0.92),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              _level.isSandbox
                                                  ? 'PAUSE'
                                                  : '🔧 BYG-TILSTAND',
                                              style: const TextStyle(
                                                color: Color(0xFF0F172A),
                                                fontSize: 11,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom tool deck
              _buildBottomDeck(
                hasMachines: hasMachines,
                hasActors: _level.placeableActors.isNotEmpty,
              ),
            ],
          ),

          // Victory dialog card when diamond unlocks
          if (_showVictoryCard) _buildVictoryOverlay(),
        ],
      ),
    );
  }

  Widget _buildMissionBar(DiamondGoal? diamond) {
    if (_level.isSandbox) {
      return SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final preset in ElementLabLevels.sandboxPresets) ...[
              _SmallPillButton(
                label: '${preset.emoji} ${preset.title}',
                selected: false,
                accent: const Color(0xFFA78BFA),
                onTap: () => _loadSandboxPreset(preset),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
      );
    }

    final pct = ((diamond?.progress ?? 0) * 100).round();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (diamond?.unlocked ?? false)
              ? const Color(0xFFFDE047)
              : Colors.white.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          Text(
            diamond?.type.emoji ?? '💎',
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${_level.number}. ${_level.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  _level.hint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: (diamond?.unlocked ?? false)
                ? const Color(0xFFFDE047)
                : _isRunning
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF22C55E),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: (diamond?.unlocked ?? false)
                  ? null
                  : (_isRunning ? _stopAndEditBlueprint : _startPuzzleRun),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                child: Text(
                  (diamond?.unlocked ?? false)
                      ? '💎 ÅBEN!'
                      : _isRunning
                          ? '🔧 Tilpas ($pct%)'
                          : '▶ START!',
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomDeck({
    required bool hasMachines,
    required bool hasActors,
  }) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF182238),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Mode tabs + Eraser + Brush size / Emitter element selector
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (_level.allowedElements.isNotEmpty) ...[
                  _SmallPillButton(
                    label: _engine.elementBudget != null
                        ? '🧪 Byg (${((1 - _engine.elementUsed / _engine.elementBudget!) * 100).clamp(0, 100).round()}%)'
                        : '🧪 Elementer',
                    selected: _toolTab == _ToolTab.elements && !_eraserMode,
                    accent: const Color(0xFF38BDF8),
                    onTap: () {
                      SoundEngine.instance.playClick();
                      setState(() {
                        _toolTab = _ToolTab.elements;
                        _eraserMode = false;
                        _wireSourceId = null;
                      });
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                if (hasMachines) ...[
                  _SmallPillButton(
                    label: '⚙️ Maskiner',
                    selected: _toolTab == _ToolTab.machines && !_eraserMode,
                    accent: const Color(0xFFA78BFA),
                    onTap: () {
                      SoundEngine.instance.playClick();
                      setState(() {
                        _toolTab = _ToolTab.machines;
                        _eraserMode = false;
                        _wireSourceId = null;
                      });
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                if (hasActors) ...[
                  _SmallPillButton(
                    label: '🐾 Figurer',
                    selected: _toolTab == _ToolTab.actors && !_eraserMode,
                    accent: const Color(0xFFFB923C),
                    onTap: () {
                      SoundEngine.instance.playClick();
                      setState(() {
                        _toolTab = _ToolTab.actors;
                        _eraserMode = false;
                        _wireSourceId = null;
                      });
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                if (_level.canWire) ...[
                  _SmallPillButton(
                    label: '🔗 Forbind',
                    selected: _toolTab == _ToolTab.wire,
                    accent: const Color(0xFFFDE047),
                    onTap: () {
                      SoundEngine.instance.playClick();
                      setState(() {
                        _toolTab = _ToolTab.wire;
                        _eraserMode = false;
                        _wireSourceId = null;
                      });
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                _SmallPillButton(
                  label: '🧽 Visk',
                  selected: _eraserMode,
                  accent: const Color(0xFFFB7185),
                  onTap: () {
                    SoundEngine.instance.playClick();
                    setState(() {
                      _eraserMode = !_eraserMode;
                      if (_eraserMode) {
                        _wireSourceId = null;
                      }
                    });
                  },
                ),
                if (_toolTab == _ToolTab.elements &&
                    _level.allowedElements.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  for (final (label, radius) in const [
                    ('•', 2),
                    ('●', 3),
                    ('⬤', 5),
                  ]) ...[
                    _SmallPillButton(
                      label: label,
                      selected: _brushRadius == radius,
                      accent: const Color(0xFF94A3B8),
                      onTap: () {
                        SoundEngine.instance.playClick();
                        setState(() => _brushRadius = radius);
                      },
                    ),
                    const SizedBox(width: 4),
                  ],
                ],
                if (_toolTab == _ToolTab.machines &&
                    _selectedMachine == MachineType.emitter) ...[
                  const SizedBox(width: 10),
                  for (final elem in const [
                    SandElement.water,
                    SandElement.sand,
                    SandElement.fire,
                    SandElement.oil,
                    SandElement.lava,
                    SandElement.acid,
                    SandElement.steam,
                  ]) ...[
                    _SmallPillButton(
                      label: elem.emoji,
                      selected: _emitterElement == elem,
                      accent: elem.color,
                      onTap: () {
                        SoundEngine.instance.playClick();
                        setState(() => _emitterElement = elem);
                      },
                    ),
                    const SizedBox(width: 4),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Row 2: Active palette chips
          if (_eraserMode)
            _buildEraserHelperBar()
          else if (_toolTab == _ToolTab.wire)
            _buildWireHelperBar()
          else if (_toolTab == _ToolTab.actors)
            _buildActorPalette()
          else if (_toolTab == _ToolTab.machines)
            _buildMachinePalette()
          else if (_level.allowedElements.isNotEmpty)
            _buildElementPalette()
          else if (_level.placeableMachines.isNotEmpty)
            _buildMachinePalette()
          else
            _buildActorPalette(),
        ],
      ),
    );
  }

  Widget _buildEraserHelperBar() {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFB7185).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFB7185).withValues(alpha: 0.45),
        ),
      ),
      child: const Row(
        children: [
          Text('🧽', style: TextStyle(fontSize: 20)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Tryk på en placeret maskine, figur eller tegnet bro for at fjerne den!',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Color(0xFFFECDD3),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActorPalette() {
    final entries = _level.placeableActors.entries.toList();
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, idx) {
          final type = entries[idx].key;
          final remaining = _remainingActorCount(type);
          final selected = _selectedActor == type;
          return Tooltip(
            message: type.description,
            child: Material(
              color: selected
                  ? type.accent.withValues(alpha: 0.28)
                  : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  SoundEngine.instance.playClick();
                  setState(() {
                    _selectedActor = type;
                    _eraserMode = false;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? type.accent
                          : Colors.white.withValues(alpha: 0.12),
                      width: selected ? 2.2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(type.emoji, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Text(
                        type.label,
                        style: TextStyle(
                          color: remaining > 0
                              ? Colors.white
                              : const Color(0xFF64748B),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (!_level.isSandbox) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: remaining > 0
                                ? type.accent.withValues(alpha: 0.35)
                                : Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '×$remaining',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildElementPalette() {
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _level.allowedElements.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, idx) {
          final elem = _level.allowedElements[idx];
          final selected = !_eraserMode && _selectedElement == elem;
          return Tooltip(
            message: elem.description,
            child: Material(
              color: selected
                  ? elem.color.withValues(alpha: 0.28)
                  : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  SoundEngine.instance.playClick();
                  setState(() {
                    _selectedElement = elem;
                    _eraserMode = false;
                    _toolTab = _ToolTab.elements;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? elem.color
                          : Colors.white.withValues(alpha: 0.12),
                      width: selected ? 2.2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(elem.emoji, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Text(
                        elem.label,
                        style: TextStyle(
                          color: selected ? Colors.white : const Color(0xFFCBD5E1),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMachinePalette() {
    final entries = _level.placeableMachines.entries.toList();
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, idx) {
          final type = entries[idx].key;
          final remaining = _remainingMachineCount(type);
          final selected = _selectedMachine == type;
          return Tooltip(
            message: '${type.description} (tryk på placeret maskine for at dreje)',
            child: Material(
              color: selected
                  ? type.accent.withValues(alpha: 0.28)
                  : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  SoundEngine.instance.playClick();
                  setState(() {
                    _selectedMachine = type;
                    _eraserMode = false;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? type.accent
                          : Colors.white.withValues(alpha: 0.12),
                      width: selected ? 2.2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(type.emoji, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Text(
                        type.label,
                        style: TextStyle(
                          color: remaining > 0
                              ? Colors.white
                              : const Color(0xFF64748B),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (!_level.isSandbox) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: remaining > 0
                                ? type.accent.withValues(alpha: 0.35)
                                : Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '×$remaining',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWireHelperBar() {
    final source =
        _wireSourceId != null ? _engine.findMachineById(_wireSourceId!) : null;
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDE047).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFDE047).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          const Text('🔗', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              source == null
                  ? 'Tryk på en knap, vandhjul, varmesensor eller Portal Ind — og derefter på maskinen den skal styre!'
                  : 'Valgt: ${source.type.emoji} ${source.type.label} — tryk på en Port, Blæser, Bånd, Rør eller Portal Ud!',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFFEF08A),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (source != null)
            TextButton(
              onPressed: () => setState(() => _wireSourceId = null),
              child: const Text(
                'Annuller',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVictoryOverlay() {
    final hasNextLevel = _levelIndex + 1 < ElementLabLevels.levels.length;
    final nextLevel =
        hasNextLevel ? ElementLabLevels.levels[_levelIndex + 1] : null;

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.55),
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(22),
            constraints: const BoxConstraints(maxWidth: 360),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFFDE047), width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                  blurRadius: 28,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('💎✨', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 8),
                const Text(
                  'Diamant låst op!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Flot klaret på ${_level.title}!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.3),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () => _loadLevel(_levelIndex),
                        child: const Text(
                          'Spil igen',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    if (nextLevel != null) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.mint,
                            foregroundColor: const Color(0xFF0F172A),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () => _loadLevel(_levelIndex + 1),
                          child: Text(
                            nextLevel.isSandbox ? 'Sandkasse 🧪' : 'Næste bane →',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 15,
                color: Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIconChip extends StatelessWidget {
  const _HeaderIconChip({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 22, color: color),
          ),
        ),
      ),
    );
  }
}

class _SmallPillButton extends StatelessWidget {
  const _SmallPillButton({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.28)
          : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accent : Colors.white.withValues(alpha: 0.1),
              width: selected ? 1.8 : 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFFCBD5E1),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
