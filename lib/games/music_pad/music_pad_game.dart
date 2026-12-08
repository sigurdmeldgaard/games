import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/confetti_overlay.dart';
import '../../core/widgets/game_scaffold.dart';

class MusicPadGame extends StatefulWidget {
  const MusicPadGame({super.key});

  @override
  State<MusicPadGame> createState() => _MusicPadGameState();
}

enum _Instrument {
  xylophone('Xylofon', 'triangle', 0.24),
  synth('Rum-synth', 'sawtooth', 0.28),
  chime('Trylleklokke', 'sine', 0.45);

  const _Instrument(this.label, this.wave, this.duration);
  final String label;
  final String wave;
  final double duration;
}

class _NoteBar {
  const _NoteBar(this.name, this.keyLabel, this.freq, this.color, this.key);
  final String name;
  final String keyLabel;
  final double freq;
  final Color color;
  final LogicalKeyboardKey key;
}

class _SongGuide {
  const _SongGuide(this.title, this.notes);
  final String title;
  final List<int> notes;
}

class _MusicPadGameState extends State<MusicPadGame> {
  static const _gameId = 'rainbow_music';

  static const _notes = [
    _NoteBar('C', 'A', 261.63, Color(0xFFEF476F), LogicalKeyboardKey.keyA),
    _NoteBar('D', 'S', 293.66, Color(0xFFFF7B00), LogicalKeyboardKey.keyS),
    _NoteBar('E', 'D', 329.63, Color(0xFFFFCA3A), LogicalKeyboardKey.keyD),
    _NoteBar('F', 'F', 349.23, Color(0xFF8AC926), LogicalKeyboardKey.keyF),
    _NoteBar('G', 'G', 392.00, Color(0xFF06D6A0), LogicalKeyboardKey.keyG),
    _NoteBar('A', 'H', 440.00, Color(0xFF118AB2), LogicalKeyboardKey.keyH),
    _NoteBar('B', 'J', 493.88, Color(0xFF3A86FF), LogicalKeyboardKey.keyJ),
    _NoteBar('C+', 'K', 523.25, Color(0xFF8338EC), LogicalKeyboardKey.keyK),
  ];

  static const _songs = [
    _SongGuide('Spil frit', []),
    _SongGuide('Lille Stjerne', [0, 0, 4, 4, 5, 5, 4, 3, 3, 2, 2, 1, 1, 0]),
    _SongGuide('Mester Jakob', [0, 1, 2, 0, 0, 1, 2, 0, 2, 3, 4, 2, 3, 4]),
    _SongGuide('Glædens Ode', [2, 2, 3, 4, 4, 3, 2, 1, 0, 0, 1, 2, 2, 1, 1]),
  ];

  final FocusNode _focusNode = FocusNode();
  final math.Random _rng = math.Random();
  final Set<int> _litBars = {};

  _Instrument _instrument = _Instrument.xylophone;
  int _songIndex = 0;
  int _songStep = 0;

  // Melody Echo (Simon Says) mode
  bool _echoMode = false;
  bool _echoPlaying = false;
  List<int> _echoSequence = [];
  int _echoInputPos = 0;
  int _echoBest = 0;
  String _echoStatus = 'Tryk Start for at spille Melodi-ekko!';
  int _confettiKey = 0;
  int? _lastGlideBar;

  @override
  void initState() {
    super.initState();
    _echoBest = PlayBoxStorage.instance.getBestScore(_gameId);
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _triggerBar(int idx, {bool fromDemo = false}) {
    if (idx < 0 || idx >= _notes.length) return;
    final bar = _notes[idx];
    SoundEngine.instance.playTone(
      bar.freq,
      duration: _instrument.duration,
      wave: _instrument.wave,
      volume: _instrument == _Instrument.synth ? 0.11 : 0.20,
    );
    if (_instrument == _Instrument.chime) {
      SoundEngine.instance.playTone(
        bar.freq * 2,
        duration: 0.25,
        wave: 'sine',
        volume: 0.07,
      );
    }

    setState(() => _litBars.add(idx));
    Future.delayed(const Duration(milliseconds: 220), () {
      if (mounted) {
        setState(() => _litBars.remove(idx));
      }
    });

    if (fromDemo) return;

    if (_echoMode) {
      _handleEchoTap(idx);
      return;
    }

    // Guided song progression
    final guide = _songs[_songIndex];
    if (guide.notes.isNotEmpty && idx == guide.notes[_songStep]) {
      setState(() {
        _songStep += 1;
        if (_songStep >= guide.notes.length) {
          _songStep = 0;
          _confettiKey += 1;
          PlayBoxStorage.instance.addStars(_gameId, 1);
        }
      });
    }
  }

  Future<void> _startEchoGame() async {
    setState(() {
      _echoSequence = [_rng.nextInt(_notes.length)];
      _echoInputPos = 0;
      _echoStatus = 'Se og lyt...';
    });
    await _playEchoSequence();
  }

  Future<void> _playEchoSequence() async {
    setState(() {
      _echoPlaying = true;
      _echoStatus = 'Lyt godt efter... (Runde ${_echoSequence.length})';
    });
    await Future.delayed(const Duration(milliseconds: 450));
    for (final noteIdx in _echoSequence) {
      if (!mounted || !_echoMode) return;
      _triggerBar(noteIdx, fromDemo: true);
      await Future.delayed(const Duration(milliseconds: 480));
    }
    if (!mounted || !_echoMode) return;
    setState(() {
      _echoPlaying = false;
      _echoInputPos = 0;
      _echoStatus =
          'Din tur! Tryk ${_echoSequence.length} ${_echoSequence.length == 1 ? 'tone' : 'toner'}';
    });
  }

  void _handleEchoTap(int idx) {
    if (_echoPlaying || _echoSequence.isEmpty) return;
    if (idx == _echoSequence[_echoInputPos]) {
      _echoInputPos += 1;
      if (_echoInputPos >= _echoSequence.length) {
        final cleared = _echoSequence.length;
        if (cleared > _echoBest) {
          _echoBest = cleared;
          PlayBoxStorage.instance.recordHighScore(_gameId, cleared);
        }
        if (cleared % 3 == 0) {
          _confettiKey += 1;
          PlayBoxStorage.instance.addStars(_gameId, 1);
        }
        setState(() {
          _echoStatus = 'Flot! Næste tone...';
          _echoSequence.add(_rng.nextInt(_notes.length));
        });
        Future.delayed(const Duration(milliseconds: 520), () {
          if (mounted && _echoMode) _playEchoSequence();
        });
      }
    } else {
      SoundEngine.instance.playWrong();
      setState(() {
        _echoStatus = 'Ups! Du nåede til runde ${_echoSequence.length}. Tryk Start!';
        _echoSequence = [];
      });
    }
  }

  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    for (var i = 0; i < _notes.length; i++) {
      if (event.logicalKey == _notes[i].key) {
        _triggerBar(i);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeSong = _songs[_songIndex];
    final guidedNote = (!_echoMode && activeSong.notes.isNotEmpty)
        ? activeSong.notes[_songStep]
        : null;

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: GameScaffold(
        title: 'Regnbue-musik',
        accentColor: const Color(0xFF06D6A0),
        trailing: [
          if (_echoMode)
            StatPill(
              icon: Icons.emoji_events_rounded,
              label: 'Rekord $_echoBest',
              color: AppTheme.sunny,
            ),
        ],
        body: Stack(
          children: [
            Column(
              children: [
                // Mode switch + instrument selector
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.music_note_rounded),
                            label: Text('Spil sange'),
                          ),
                          ButtonSegment(
                            value: true,
                            icon: Icon(Icons.hearing_rounded),
                            label: Text('Melodi-ekko'),
                          ),
                        ],
                        selected: {_echoMode},
                        onSelectionChanged: (v) {
                          SoundEngine.instance.playClick();
                          setState(() {
                            _echoMode = v.first;
                            _echoSequence = [];
                            _echoPlaying = false;
                            _echoStatus = 'Tryk Start for at spille Melodi-ekko!';
                          });
                        },
                      ),
                      Wrap(
                        spacing: 6,
                        children: _Instrument.values.map((inst) {
                          final active = inst == _instrument;
                          return ChoiceChip(
                            selected: active,
                            showCheckmark: false,
                            selectedColor: const Color(0xFF8338EC),
                            backgroundColor: Colors.white,
                            label: Text(
                              inst.label,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: active ? Colors.white : AppTheme.ink,
                              ),
                            ),
                            onSelected: (_) {
                              setState(() => _instrument = inst);
                              _triggerBar(4, fromDemo: true);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Sub-bar: either Song Picker or Echo status + Start
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: _echoMode
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _echoStatus,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton(
                                onPressed: _echoPlaying ? null : _startEchoGame,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF06D6A0),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                ),
                                child: Text(
                                  _echoSequence.isEmpty ? 'Start' : 'Forfra',
                                ),
                              ),
                            ],
                          ),
                        )
                      : Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: List.generate(_songs.length, (i) {
                            final selected = i == _songIndex;
                            return ChoiceChip(
                              selected: selected,
                              showCheckmark: false,
                              selectedColor: const Color(0xFF06D6A0),
                              backgroundColor: Colors.white,
                              label: Text(
                                _songs[i].title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: selected ? Colors.white : AppTheme.ink,
                                ),
                              ),
                              onSelected: (_) {
                                SoundEngine.instance.playClick();
                                setState(() {
                                  _songIndex = i;
                                  _songStep = 0;
                                });
                              },
                            );
                          }),
                        ),
                ),
                const SizedBox(height: 12),
                // Rainbow xylophone bars (supports tap AND slide glissando!)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final barW = constraints.maxWidth / _notes.length;
                        return GestureDetector(
                          onHorizontalDragUpdate: (details) {
                            if (_echoMode) return;
                            final idx = (details.localPosition.dx / barW)
                                .floor()
                                .clamp(0, _notes.length - 1);
                            if (idx != _lastGlideBar) {
                              _lastGlideBar = idx;
                              _triggerBar(idx);
                            }
                          },
                          onHorizontalDragEnd: (_) => _lastGlideBar = null,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: List.generate(_notes.length, (i) {
                              final bar = _notes[i];
                              final isLit = _litBars.contains(i);
                              final isGuided = guidedNote == i;
                              final heightFactor = 0.96 - i * 0.055;

                              return Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: FractionallySizedBox(
                                    heightFactor: heightFactor,
                                    child: GestureDetector(
                                      onTapDown: (_) => _triggerBar(i),
                                      child: AnimatedScale(
                                        scale: isLit ? 0.95 : 1.0,
                                        duration:
                                            const Duration(milliseconds: 90),
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 140),
                                          decoration: BoxDecoration(
                                            color: isLit
                                                ? bar.color.withValues(alpha: 0.78)
                                                : bar.color,
                                            borderRadius:
                                                BorderRadius.circular(22),
                                            border: isGuided
                                                ? Border.all(
                                                    color: AppTheme.ink,
                                                    width: 4,
                                                  )
                                                : Border.all(
                                                    color: Colors.white
                                                        .withValues(alpha: 0.4),
                                                    width: 2,
                                                  ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: bar.color.withValues(
                                                  alpha: isLit ? 0.55 : 0.30,
                                                ),
                                                blurRadius: isLit ? 20 : 10,
                                                offset: const Offset(0, 6),
                                              ),
                                            ],
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              // Top xylophone peg
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 14,
                                                ),
                                                child: Container(
                                                  width: 14,
                                                  height: 14,
                                                  decoration: BoxDecoration(
                                                    color: Colors.white
                                                        .withValues(alpha: 0.75),
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              ),
                                              if (isGuided)
                                                const Icon(
                                                  Icons.star_rounded,
                                                  color: Colors.white,
                                                  size: 30,
                                                ),
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 14,
                                                ),
                                                child: Column(
                                                  children: [
                                                    Text(
                                                      bar.name,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        fontSize: 22,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      bar.keyLabel,
                                                      style: TextStyle(
                                                        color: Colors.white
                                                            .withValues(
                                                          alpha: 0.78,
                                                        ),
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
            ConfettiOverlay(burstKey: _confettiKey),
          ],
        ),
      ),
    );
  }
}
