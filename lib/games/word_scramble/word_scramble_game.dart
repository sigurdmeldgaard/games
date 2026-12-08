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
      _WordEntry('CAT', '🐱', 'Says meow'),
      _WordEntry('DOG', '🐶', 'Loves to wag its tail'),
      _WordEntry('SUN', '☀️', 'Shines bright in the sky'),
      _WordEntry('BEE', '🐝', 'Makes yummy honey'),
      _WordEntry('FOX', '🦊', 'Clever orange forest animal'),
      _WordEntry('OWL', '🦉', 'Hoots at night'),
      _WordEntry('FISH', '🐟', 'Swims underwater'),
      _WordEntry('FROG', '🐸', 'Hops and says ribbit'),
      _WordEntry('STAR', '⭐', 'Twinkles at night'),
      _WordEntry('CAKE', '🎂', 'Birthday treat'),
      _WordEntry('DUCK', '🦆', 'Quacks in the pond'),
      _WordEntry('MOON', '🌙', 'Glows in the night sky'),
      _WordEntry('LION', '🦁', 'King of the jungle'),
      _WordEntry('BEAR', '🐻', 'Big furry forest friend'),
      _WordEntry('TREE', '🌳', 'Has branches and leaves'),
      _WordEntry('BOAT', '⛵', 'Floats on water'),
      _WordEntry('BIRD', '🐦', 'Flies with wings'),
      _WordEntry('KING', '👑', 'Wears a golden crown'),
      _WordEntry('SNOW', '❄️', 'Cold white winter flakes'),
      _WordEntry('DRUM', '🥁', 'Beat it to make music'),
    ],
    Difficulty.normal: [
      _WordEntry('ROCKET', '🚀', 'Blasts off into space'),
      _WordEntry('PLANET', '🪐', 'Orbits around a star'),
      _WordEntry('DRAGON', '🐉', 'Fire-breathing legend'),
      _WordEntry('TIGER', '🐯', 'Striped big cat'),
      _WordEntry('WHALE', '🐋', 'Giant ocean swimmer'),
      _WordEntry('APPLE', '🍎', 'Crunchy red fruit'),
      _WordEntry('PIZZA', '🍕', 'Cheesy triangle slice'),
      _WordEntry('GUITAR', '🎸', 'Instrument with strings'),
      _WordEntry('CASTLE', '🏰', 'Home for knights and royalty'),
      _WordEntry('TURTLE', '🐢', 'Carries its house on its back'),
      _WordEntry('MONKEY', '🐵', 'Loves swinging and bananas'),
      _WordEntry('BANANA', '🍌', 'Yellow curved fruit'),
      _WordEntry('ISLAND', '🏝️', 'Land surrounded by ocean'),
      _WordEntry('PARROT', '🦜', 'Colorful talking bird'),
      _WordEntry('PANDA', '🐼', 'Black and white bamboo eater'),
      _WordEntry('MUFFIN', '🧁', 'Small baked treat'),
      _WordEntry('ROBOT', '🤖', 'Beep-boop metal helper'),
      _WordEntry('FLOWER', '🌻', 'Blooms in the garden'),
      _WordEntry('FOREST', '🌲', 'Full of tall trees'),
      _WordEntry('MAGNET', '🧲', 'Pulls metal toward it'),
    ],
    Difficulty.hard: [
      _WordEntry('DINOSAUR', '🦖', 'Prehistoric giant reptile'),
      _WordEntry('BUTTERFLY', '🦋', 'Starts life as a caterpillar'),
      _WordEntry('VOLCANO', '🌋', 'Mountain that erupts lava'),
      _WordEntry('TELESCOPE', '🔭', 'Looks closely at distant stars'),
      _WordEntry('RAINBOW', '🌈', 'Colorful arc after rain'),
      _WordEntry('PENGUIN', '🐧', 'Tuxedo bird that loves ice'),
      _WordEntry('OCTOPUS', '🐙', 'Sea creature with eight arms'),
      _WordEntry('PINEAPPLE', '🍍', 'Spiky sweet tropical fruit'),
      _WordEntry('COMPASS', '🧭', 'Always points north'),
      _WordEntry('ASTRONAUT', '👩‍🚀', 'Space explorer'),
      _WordEntry('TREASURE', '💎', 'Hidden pirate chest loot'),
      _WordEntry('LIGHTNING', '⚡', 'Electric flash in a storm'),
      _WordEntry('MOUNTAIN', '🏔️', 'Tall snowy peak'),
      _WordEntry('ELEPHANT', '🐘', 'Gentle giant with a trunk'),
      _WordEntry('KANGAROO', '🦘', 'Bouncy marsupial with a pouch'),
      _WordEntry('MUSHROOM', '🍄', 'Umbrella-shaped forest fungus'),
      _WordEntry('CHOCOLATE', '🍫', 'Sweet cocoa treat'),
      _WordEntry('WATERFALL', '🌊', 'River tumbling over a cliff'),
      _WordEntry('FLAMINGO', '🦩', 'Tall pink bird on one leg'),
      _WordEntry('SKELETON', '🦴', 'All the bones inside you'),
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

    // Ensure shuffled order differs from solution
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
    // Fix first incorrect or missing slot
    var targetSlot = 0;
    while (targetSlot < _placed.length &&
        _placed[targetSlot].char == _current.word[targetSlot]) {
      targetSlot++;
    }
    if (targetSlot >= _current.word.length) return;

    // Return any mismatched tiles from targetSlot onward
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
        title: 'Word Scramble',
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
                          Difficulty.easy: '3–4 Letters (6+)',
                          Difficulty.normal: '5–6 Letters (8+)',
                          Difficulty.hard: '7–9 Letters (10+)',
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
                              // Answer slots
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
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
                                      width: len > 7 ? 42 : 50,
                                      height: len > 7 ? 48 : 56,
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
                                            fontSize: len > 7 ? 22 : 26,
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
                                        'Awesome Spelling! ✨',
                                        style: TextStyle(
                                          color: Color(0xFF059669),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 16,
                                        ),
                                      )
                                    : _wrongFlash
                                        ? const Text(
                                            'Almost! Tap a letter to swap it.',
                                            style: TextStyle(
                                              color: Color(0xFFEF476F),
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                              ),
                              const SizedBox(height: 18),
                              // Scrambled letter tiles
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 10,
                                runSpacing: 10,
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
                                        width: len > 7 ? 46 : 54,
                                        height: len > 7 ? 50 : 58,
                                        child: Center(
                                          child: Text(
                                            tile.char,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 26,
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
                              // Helpers row
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _useHint,
                                    icon: const Icon(Icons.lightbulb_rounded),
                                    label: const Text('Hint'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _shufflePool,
                                    icon: const Icon(Icons.shuffle_rounded),
                                    label: const Text('Mix'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _loadCurrentWord,
                                    icon: const Icon(Icons.skip_next_rounded),
                                    label: const Text('Skip'),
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
