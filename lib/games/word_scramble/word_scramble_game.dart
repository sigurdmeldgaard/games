import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';
import '../../core/game_models.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/confetti_overlay.dart';
import '../../core/widgets/difficulty_bar.dart';
import '../../core/widgets/game_scaffold.dart';

class WordScrambleGame extends StatefulWidget {
  const WordScrambleGame({super.key});

  @override
  State<WordScrambleGame> createState() => _WordScrambleGameState();
}

class _WordEntry {
  const _WordEntry(this.word, this.emoji, this.clue);
  final String word;
  final String emoji;
  final String clue;
}

class _LetterTile {
  const _LetterTile(this.id, this.char);
  final int id;
  final String char;
}

class _WordScrambleGameState extends State<WordScrambleGame> {
  static const _gameId = 'word_scramble';

  static const Map<Difficulty, List<_WordEntry>> _banks = {
    Difficulty.easy: [
      _WordEntry('KAT', '🐱', 'Siger miav'),
      _WordEntry('HUND', '🐶', 'Logrer med halen'),
      _WordEntry('SOL', '☀️', 'Lyser varmt på himlen'),
      _WordEntry('UGLE', '🦉', 'Tuder om natten'),
      _WordEntry('RÆV', '🦊', 'Klogt orange skovdyr'),
      _WordEntry('FISK', '🐟', 'Svømmer under vandet'),
      _WordEntry('FRØ', '🐸', 'Hopper og siger kvæk'),
      _WordEntry('KAGE', '🎂', 'Lækker fødselsdagssnack'),
      _WordEntry('AND', '🦆', 'Rapper nede ved søen'),
      _WordEntry('MÅNE', '🌙', 'Lyser på nattehimlen'),
      _WordEntry('LØVE', '🦁', 'Dyrenes konge'),
      _WordEntry('TRÆ', '🌳', 'Har grene og blade'),
      _WordEntry('BÅD', '⛵', 'Sejler på vandet'),
      _WordEntry('FUGL', '🐦', 'Flyver med vinger'),
      _WordEntry('SNE', '❄️', 'Kold og hvid om vinteren'),
      _WordEntry('BIL', '🚗', 'Kører på fire hjul'),
      _WordEntry('HEST', '🐴', 'Elsker at galoppere'),
      _WordEntry('GRIS', '🐷', 'Har krølle på halen'),
      _WordEntry('ULV', '🐺', 'Hyler mod månen'),
      _WordEntry('MUS', '🐭', 'Lille dyr der elsker ost'),
    ],
    Difficulty.normal: [
      _WordEntry('RAKET', '🚀', 'Flyver ud i rummet'),
      _WordEntry('PLANET', '🪐', 'Kredser rundt om en stjerne'),
      _WordEntry('DRAGE', '🐉', 'Spytter ild i eventyr'),
      _WordEntry('TIGER', '🐯', 'Stribet stort kattedyr'),
      _WordEntry('BANAN', '🍌', 'Gul og buet frugt'),
      _WordEntry('PIZZA', '🍕', 'Sprød bund med ost og tomat'),
      _WordEntry('GUITAR', '🎸', 'Instrument med strenge'),
      _WordEntry('RIDDER', '🛡️', 'Kæmper i rustning på et slot'),
      _WordEntry('PANDA', '🐼', 'Sort og hvid bambus-bjørn'),
      _WordEntry('ROBOT', '🤖', 'Bip-bop metalhjælper'),
      _WordEntry('BLOMST', '🌻', 'Vokser og dufter i haven'),
      _WordEntry('MAGNET', '🧲', 'Tiltrækker jern og stål'),
      _WordEntry('TROMME', '🥁', 'Slå på den for at lave rytme'),
      _WordEntry('KONGE', '👑', 'Bærer en guldkrone'),
      _WordEntry('VULKAN', '🌋', 'Bjerg hvor der kommer lava ud'),
      _WordEntry('BJØRN', '🐻', 'Stort lodden skovdyr'),
      _WordEntry('MUFFIN', '🧁', 'Lille bagt kage i form'),
      _WordEntry('SKOLE', '🏫', 'Her lærer man nye ting'),
      _WordEntry('CYKEL', '🚲', 'Har to hjul og pedaler'),
      _WordEntry('KAMEL', '🐪', 'Ørkendyr med pukler'),
    ],
    Difficulty.hard: [
      _WordEntry('DINOSAUR', '🦖', 'Forhistorisk kæmpeøgle'),
      _WordEntry('SOMMERFUGL', '🦋', 'Begynder livet som larve'),
      _WordEntry('KIKKERT', '🔭', 'Gør ting langt væk tættere på'),
      _WordEntry('REGNBUE', '🌈', 'Farverig bue efter regnvejr'),
      _WordEntry('PINGVIN', '🐧', 'Sort-hvid fugl der elsker is'),
      _WordEntry('SKILDPADDE', '🐢', 'Bærer sit hus på ryggen'),
      _WordEntry('JORDBÆR', '🍓', 'Sødt rødt sommerbær'),
      _WordEntry('ASTRONAUT', '👩‍🚀', 'Rejser ud i verdensrummet'),
      _WordEntry('ELEFANT', '🐘', 'Stort landdyr med lang snabel'),
      _WordEntry('KÆNGURU', '🦘', 'Hopper rundt med en pung på maven'),
      _WordEntry('CHOKOLADE', '🍫', 'Sød brun lækkerbisken'),
      _WordEntry('VANDFALD', '🌊', 'Flod der falder ned ad en klippe'),
      _WordEntry('FLAMINGO', '🦩', 'Høj lyserød fugl på ét ben'),
      _WordEntry('STJERNE', '⭐', 'Lyser og blinker i rummet'),
      _WordEntry('PAPEGØJE', '🦜', 'Farverig fugl der kan tale'),
      _WordEntry('TORDENVEJR', '⚡', 'Når det lyner og buldrer'),
      _WordEntry('EVENTYR', '📖', 'Magisk historie med helte'),
      _WordEntry('SKATTEJAGT', '💎', 'Når man leder efter skjult guld'),
      _WordEntry('KROKODILLE', '🐊', 'Grønt rovdyr med store tænder'),
      _WordEntry('ISBJØRN', '🐻‍❄️', 'Hvid kæmpebjørn på Nordpolen'),
    ],
  };

  final FocusNode _focusNode = FocusNode();
  final math.Random _rng = math.Random();

  Difficulty _difficulty = Difficulty.easy;
  List<_WordEntry> _deck = [];
  int _deckIndex = 0;

  late _WordEntry _current;
  List<_LetterTile> _pool = [];
  List<_LetterTile> _placed = [];

  int _solved = 0;
  int _score = 0;
  int _confettiKey = 0;
  bool _wrongFlash = false;
  bool _solvedWord = false;
  Timer? _advanceTimer;

  @override
  void initState() {
    super.initState();
    _startDifficulty(_difficulty);
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  void _startDifficulty(Difficulty diff) {
    _advanceTimer?.cancel();
    _difficulty = diff;
    _deck = List.of(_banks[diff]!)..shuffle(_rng);
    _deckIndex = 0;
    _loadCurrentWord();
  }

  void _loadCurrentWord() {
    if (_deckIndex >= _deck.length) {
      _deck.shuffle(_rng);
      _deckIndex = 0;
    }
    _current = _deck[_deckIndex++];
    final chars = _current.word.split('');
    final tiles = <_LetterTile>[
      for (var i = 0; i < chars.length; i++) _LetterTile(i, chars[i]),
    ];

    for (var attempt = 0; attempt < 8; attempt++) {
      tiles.shuffle(_rng);
      if (tiles.map((t) => t.char).join() != _current.word) break;
    }

    setState(() {
      _pool = tiles;
      _placed = [];
      _wrongFlash = false;
      _solvedWord = false;
    });
  }

  void _pickTile(_LetterTile tile) {
    if (_solvedWord) return;
    SoundEngine.instance.playPop();
    setState(() {
      _pool.remove(tile);
      _placed.add(tile);
      _wrongFlash = false;
    });
    _checkCompletion();
  }

  void _returnTile(int placedIndex) {
    if (_solvedWord) return;
    SoundEngine.instance.playClick();
    setState(() {
      final tile = _placed.removeAt(placedIndex);
      _pool.add(tile);
      _wrongFlash = false;
    });
  }

  void _useHint() {
    if (_solvedWord) return;
    var targetSlot = 0;
    while (targetSlot < _placed.length &&
        _placed[targetSlot].char == _current.word[targetSlot]) {
      targetSlot++;
    }
    if (targetSlot >= _current.word.length) return;

    while (_placed.length > targetSlot) {
      _pool.add(_placed.removeLast());
    }

    final neededChar = _current.word[targetSlot];
    final idx = _pool.indexWhere((t) => t.char == neededChar);
    if (idx != -1) {
      final tile = _pool.removeAt(idx);
      _placed.add(tile);
      SoundEngine.instance.playBonus();
      setState(() => _wrongFlash = false);
      _checkCompletion();
    }
  }

  void _shufflePool() {
    if (_pool.length < 2) return;
    SoundEngine.instance.playClick();
    setState(() => _pool.shuffle(_rng));
  }

  void _checkCompletion() {
    if (_placed.length != _current.word.length) return;
    final attempt = _placed.map((t) => t.char).join();
    if (attempt == _current.word) {
      _solvedWord = true;
      _solved += 1;
      _score += _current.word.length * 10;
      _confettiKey += 1;
      PlayBoxStorage.instance.recordHighScore(_gameId, _score);
      PlayBoxStorage.instance.addStars(_gameId, 1);
      SoundEngine.instance.playWin();
      setState(() {});
      _advanceTimer?.cancel();
      _advanceTimer = Timer(const Duration(milliseconds: 1150), () {
        if (mounted) _loadCurrentWord();
      });
    } else {
      SoundEngine.instance.playWrong();
      setState(() => _wrongFlash = true);
    }
  }

  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent || _solvedWord) return;
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      if (_placed.isNotEmpty) _returnTile(_placed.length - 1);
      return;
    }
    final char = event.character?.toUpperCase();
    if (char == null || char.length != 1) return;
    final idx = _pool.indexWhere((t) => t.char == char);
    if (idx != -1) {
      _pickTile(_pool[idx]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final len = _current.word.length;

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: GameScaffold(
        title: 'Ord-rod',
        accentColor: const Color(0xFFFF9F1C),
        onRestart: () => _startDifficulty(_difficulty),
        trailing: [
          StatPill(
            icon: Icons.check_circle_rounded,
            label: '$_solved',
            color: AppTheme.mint,
          ),
          const SizedBox(width: 6),
          StatPill(
            icon: Icons.star_rounded,
            label: '$_score',
            color: AppTheme.sunny,
          ),
        ],
        body: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                  child: Column(
                    children: [
                      DifficultyBar(
                        selected: _difficulty,
                        accentColor: const Color(0xFFFF9F1C),
                        labels: const {
                          Difficulty.easy: '3–4 bogstaver (6+)',
                          Difficulty.normal: '5–6 bogstaver (8+)',
                          Difficulty.hard: '7–10 bogstaver (10+)',
                        },
                        onChanged: _startDifficulty,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _current.emoji,
                                style: const TextStyle(fontSize: 66),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _current.clue,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.mutedInk,
                                ),
                              ),
                              const SizedBox(height: 22),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 7,
                                runSpacing: 8,
                                children: List.generate(len, (i) {
                                  final hasTile = i < _placed.length;
                                  final tile = hasTile ? _placed[i] : null;
                                  Color borderColor = Colors.grey.shade300;
                                  Color fillColor = const Color(0xFFFFF7EC);
                                  if (_solvedWord) {
                                    borderColor = AppTheme.mint;
                                    fillColor = const Color(0xFFD8F3DC);
                                  } else if (_wrongFlash) {
                                    borderColor = const Color(0xFFEF476F);
                                    fillColor = const Color(0xFFFFE5EC);
                                  } else if (hasTile) {
                                    borderColor = const Color(0xFFFF9F1C);
                                    fillColor = const Color(0xFFFFF3CD);
                                  }

                                  return GestureDetector(
                                    onTap: hasTile ? () => _returnTile(i) : null,
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 160),
                                      width: len > 7 ? 38 : 50,
                                      height: len > 7 ? 46 : 56,
                                      decoration: BoxDecoration(
                                        color: fillColor,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: borderColor,
                                          width: 2.5,
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          tile?.char ?? '',
                                          style: TextStyle(
                                            fontSize: len > 7 ? 20 : 26,
                                            fontWeight: FontWeight.w900,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 24,
                                child: _solvedWord
                                    ? const Text(
                                        'Flot stavet! ✨',
                                        style: TextStyle(
                                          color: Color(0xFF059669),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 16,
                                        ),
                                      )
                                    : _wrongFlash
                                        ? const Text(
                                            'Næsten! Tryk på et bogstav for at flytte det.',
                                            style: TextStyle(
                                              color: Color(0xFFEF476F),
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                              ),
                              const SizedBox(height: 18),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: _pool.map((tile) {
                                  return Material(
                                    color: const Color(0xFFFF9F1C),
                                    borderRadius: BorderRadius.circular(16),
                                    elevation: 3,
                                    shadowColor: const Color(0xFFFF9F1C)
                                        .withValues(alpha: 0.4),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () => _pickTile(tile),
                                      child: SizedBox(
                                        width: len > 7 ? 42 : 54,
                                        height: len > 7 ? 48 : 58,
                                        child: Center(
                                          child: Text(
                                            tile.char,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: len > 7 ? 22 : 26,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 24),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _useHint,
                                    icon: const Icon(Icons.lightbulb_rounded),
                                    label: const Text('Hjælp'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _shufflePool,
                                    icon: const Icon(Icons.shuffle_rounded),
                                    label: const Text('Bland'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _loadCurrentWord,
                                    icon: const Icon(Icons.skip_next_rounded),
                                    label: const Text('Spring over'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ConfettiOverlay(burstKey: _confettiKey),
          ],
        ),
      ),
    );
  }
}
