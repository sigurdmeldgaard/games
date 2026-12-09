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
  xylophone('🪵', 'Xylofon'),
  piano('🎹', 'Klaver'),
  chime('🔔', 'Klokke'),
  synth('🛸', 'Rum-synth'),
  guitar('🎸', 'Guitar'),
  flute('🪈', 'Fløjte'),
  arcade('👾', '8-bit'),
  boing('🐸', 'Boing');

  const _Instrument(this.emoji, this.label);
  final String emoji;
  final String label;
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

class _EchoStep {
  _EchoStep(this.noteIndex, {this.hasExtraLife = false});

  final int noteIndex;
  final bool hasExtraLife;
  bool lifeClaimed = false;
}

class _MusicPadGameState extends State<MusicPadGame> {
  static const _gameId = 'rainbow_music';
  static const _startingLives = 3;
  static const _maxLives = 5;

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

  // Melody Echo (Simon Says) with lives & extra-life heart notes
  bool _echoMode = false;
  bool _echoPlaying = false;
  int _echoSessionToken = 0;
  List<_EchoStep> _echoSequence = [];
  int _echoInputPos = 0;
  int _echoLives = _startingLives;
  int _echoBest = 0;
  int? _demoHeartBar;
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
    _echoSessionToken += 1;
    _focusNode.dispose();
    super.dispose();
  }

  void _playInstrumentVoice(double freq) {
    final s = SoundEngine.instance;
    switch (_instrument) {
      case _Instrument.xylophone:
        s.playTone(freq, duration: 0.24, wave: 'triangle', volume: 0.21);
        s.playTone(freq * 4, duration: 0.04, wave: 'sine', volume: 0.06);
      case _Instrument.piano:
        s.playTone(freq, duration: 0.36, wave: 'triangle', volume: 0.20);
        s.playTone(freq * 2, duration: 0.24, wave: 'sine', volume: 0.09);
        s.playTone(freq * 3, duration: 0.14, wave: 'sine', volume: 0.04);
      case _Instrument.chime:
        s.playTone(freq, duration: 0.50, wave: 'sine', volume: 0.19);
        s.playTone(freq * 2, duration: 0.38, wave: 'sine', volume: 0.09);
        s.playTone(freq * 3.01, duration: 0.24, wave: 'sine', volume: 0.045);
      case _Instrument.synth:
        s.playTone(
          freq,
          duration: 0.30,
          wave: 'sawtooth',
          volume: 0.10,
          endFrequency: freq * 1.02,
        );
        s.playTone(freq * 0.5, duration: 0.28, wave: 'triangle', volume: 0.12);
      case _Instrument.guitar:
        s.playTone(freq, duration: 0.28, wave: 'sawtooth', volume: 0.11);
        s.playTone(freq * 2, duration: 0.10, wave: 'triangle', volume: 0.08);
      case _Instrument.flute:
        s.playTone(freq, duration: 0.38, wave: 'sine', volume: 0.20);
        s.playTone(freq * 2, duration: 0.32, wave: 'sine', volume: 0.05, delay: 0.03);
      case _Instrument.arcade:
        s.playTone(freq, duration: 0.14, wave: 'square', volume: 0.10);
        s.playTone(freq * 2, duration: 0.09, wave: 'square', volume: 0.07, delay: 0.05);
      case _Instrument.boing:
        s.playTone(
          freq * 0.72,
          duration: 0.22,
          wave: 'sine',
          volume: 0.22,
          endFrequency: freq * 1.32,
        );
        s.playTone(
          freq * 1.32,
          duration: 0.14,
          wave: 'triangle',
          volume: 0.12,
          delay: 0.11,
          endFrequency: freq * 0.95,
        );
    }
  }

  void _triggerBar(int idx, {bool fromDemo = false, bool showDemoHeart = false}) {
    if (idx < 0 || idx >= _notes.length) return;
    _playInstrumentVoice(_notes[idx].freq);

    setState(() {
      _litBars.add(idx);
      if (showDemoHeart) {
        _demoHeartBar = idx;
      }
    });
    Future.delayed(const Duration(milliseconds: 260), () {
      if (mounted) {
        setState(() {
          _litBars.remove(idx);
          if (_demoHeartBar == idx) _demoHeartBar = null;
        });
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

  _EchoStep _createNextEchoStep({required int roundNumber}) {
    final noteIdx = _rng.nextInt(_notes.length);
    // Give extra-life heart notes periodically from round 2 onward
    // (higher chance when below 3 lives so kids get exciting comebacks!)
    final chance = _echoLives < _startingLives ? 0.48 : 0.28;
    final giveHeart =
        roundNumber >= 2 && _echoLives < _maxLives && _rng.nextDouble() < chance;
    return _EchoStep(noteIdx, hasExtraLife: giveHeart);
  }

  Future<void> _startEchoGame() async {
    _echoSessionToken += 1;
    final token = _echoSessionToken;
    setState(() {
      _echoLives = _startingLives;
      _echoSequence = [_createNextEchoStep(roundNumber: 1)];
      _echoInputPos = 0;
      _demoHeartBar = null;
      _echoStatus = 'Se og lyt...';
    });
    await _playEchoSequence(token);
  }

  Future<void> _playEchoSequence(int token) async {
    setState(() {
      _echoPlaying = true;
      _echoStatus = 'Lyt godt efter... (Runde ${_echoSequence.length})';
    });
    await Future.delayed(const Duration(milliseconds: 460));
    for (final step in _echoSequence) {
      if (!mounted || !_echoMode || token != _echoSessionToken) return;
      _triggerBar(
        step.noteIndex,
        fromDemo: true,
        showDemoHeart: step.hasExtraLife && !step.lifeClaimed,
      );
      await Future.delayed(const Duration(milliseconds: 490));
    }
    if (!mounted || !_echoMode || token != _echoSessionToken) return;
    setState(() {
      _echoPlaying = false;
      _echoInputPos = 0;
      _echoStatus =
          'Din tur! Tryk ${_echoSequence.length} ${_echoSequence.length == 1 ? 'tone' : 'toner'}';
    });
  }

  void _handleEchoTap(int idx) {
    if (_echoPlaying || _echoSequence.isEmpty) return;
    final expected = _echoSequence[_echoInputPos];

    if (idx == expected.noteIndex) {
      var gainedLife = false;
      if (expected.hasExtraLife && !expected.lifeClaimed) {
        expected.lifeClaimed = true;
        if (_echoLives < _maxLives) {
          _echoLives += 1;
          gainedLife = true;
          _confettiKey += 1;
          SoundEngine.instance.playBonus();
        }
      }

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
        final token = _echoSessionToken;
        setState(() {
          _echoStatus = gainedLife
              ? '❤️ +1 ekstra liv! Næste tone...'
              : 'Flot! Næste tone...';
          _echoSequence.add(
            _createNextEchoStep(roundNumber: _echoSequence.length + 1),
          );
        });
        Future.delayed(const Duration(milliseconds: 560), () {
          if (mounted && _echoMode && token == _echoSessionToken) {
            _playEchoSequence(token);
          }
        });
      } else if (gainedLife) {
        setState(() {
          _echoStatus = '❤️ +1 ekstra liv! Fortsæt melodien!';
        });
      } else {
        setState(() {});
      }
    } else {
      SoundEngine.instance.playWrong();
      _echoLives = math.max(0, _echoLives - 1);

      if (_echoLives > 0) {
        final token = _echoSessionToken;
        setState(() {
          _echoPlaying = true;
          _echoInputPos = 0;
          _echoStatus =
              'Ups! Prøv runden igen! ❤️ $_echoLives ${_echoLives == 1 ? 'liv' : 'liv'} tilbage';
        });
        Future.delayed(const Duration(milliseconds: 850), () {
          if (mounted && _echoMode && token == _echoSessionToken) {
            _playEchoSequence(token);
          }
        });
      } else {
        setState(() {
          _echoStatus =
              'Spillet er slut! Du nåede til runde ${_echoSequence.length}. Tryk Start!';
          _echoSequence = [];
          _echoInputPos = 0;
        });
      }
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

    // Show heart badge on the active note bar when an extra-life heart note
    // is playing during demo OR is the next note to hit during the player's turn!
    int? activeHeartBar = _demoHeartBar;
    if (activeHeartBar == null &&
        _echoMode &&
        !_echoPlaying &&
        _echoSequence.isNotEmpty &&
        _echoInputPos < _echoSequence.length) {
      final cur = _echoSequence[_echoInputPos];
      if (cur.hasExtraLife && !cur.lifeClaimed) {
        activeHeartBar = cur.noteIndex;
      }
    }

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: GameScaffold(
        title: 'Regnbue-musik',
        accentColor: const Color(0xFF06D6A0),
        trailing: [
          if (_echoMode) ...[
            StatPill(
              icon: Icons.favorite_rounded,
              label: '$_echoLives',
              color: const Color(0xFFEF476F),
            ),
            const SizedBox(width: 6),
            StatPill(
              icon: Icons.emoji_events_rounded,
              label: 'Rekord $_echoBest',
              color: AppTheme.sunny,
            ),
          ],
        ],
        body: Stack(
          children: [
            Column(
              children: [
                // Mode switch
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: SegmentedButton<bool>(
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
                      _echoSessionToken += 1;
                      setState(() {
                        _echoMode = v.first;
                        _echoSequence = [];
                        _echoPlaying = false;
                        _echoLives = _startingLives;
                        _demoHeartBar = null;
                        _echoStatus = 'Tryk Start for at spille Melodi-ekko!';
                      });
                    },
                  ),
                ),
                // 8 fun scrollable instrument voices
                SizedBox(
                  height: 42,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: _Instrument.values.map((inst) {
                        final active = inst == _instrument;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            key: ValueKey('inst_${inst.name}'),
                            selected: active,
                            showCheckmark: false,
                            selectedColor: const Color(0xFF8338EC),
                            backgroundColor: Colors.white,
                            label: Text(
                              '${inst.emoji} ${inst.label}',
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
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                // Sub-bar: either Song Picker or Echo status + Hearts + Start
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: _echoMode
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: List.generate(_maxLives, (i) {
                                  final alive = i < _echoLives;
                                  return Icon(
                                    alive
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    size: 18,
                                    color: alive
                                        ? const Color(0xFFEF476F)
                                        : Colors.grey.shade300,
                                  );
                                }),
                              ),
                              Text(
                                _echoStatus,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              ElevatedButton(
                                onPressed: _echoPlaying ? null : _startEchoGame,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF06D6A0),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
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
                const SizedBox(height: 10),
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
                              final hasHeart = activeHeartBar == i;
                              final heightFactor = 0.96 - i * 0.055;

                              return Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: FractionallySizedBox(
                                    heightFactor: heightFactor,
                                    child: GestureDetector(
                                      key: ValueKey('music_bar_$i'),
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
                                            border: isGuided || hasHeart
                                                ? Border.all(
                                                    color: hasHeart
                                                        ? const Color(0xFFFFD166)
                                                        : AppTheme.ink,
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
                                              if (hasHeart)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white,
                                                    borderRadius:
                                                        BorderRadius.circular(14),
                                                  ),
                                                  child: const Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.favorite_rounded,
                                                        color: Color(0xFFEF476F),
                                                        size: 22,
                                                      ),
                                                      Text(
                                                        '+1',
                                                        style: TextStyle(
                                                          color:
                                                              Color(0xFFEF476F),
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w900,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                )
                                              else if (isGuided)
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
