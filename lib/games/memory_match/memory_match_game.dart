import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/game_models.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/confetti_overlay.dart';
import '../../core/widgets/difficulty_bar.dart';
import '../../core/widgets/game_scaffold.dart';

class MemoryMatchGame extends StatefulWidget {
  const MemoryMatchGame({super.key});

  @override
  State<MemoryMatchGame> createState() => _MemoryMatchGameState();
}

enum _CardTheme {
  animals('Animals', '🦊', [
    '🦊', '🐼', '🦁', '🐸', '🐙', '🦋', '🐳', '🐧', '🦉', '🐢', '🐝', '🦒',
  ]),
  space('Space', '🚀', [
    '🚀', '🪐', '👽', '🌟', '☄️', '🛸', '🌙', '🔭', '🛰️', '🌞', '🌌', '🤖',
  ]),
  dinos('Dinos', '🦖', [
    '🦕', '🦖', '🐊', '🐞', '🦎', '🐉', '🐢', '🐌', '🦋', '🦂', '🪲', '🦩',
  ]),
  treats('Yummy', '🍕', [
    '🍕', '🍩', '🍓', '🍉', '🧁', '🌮', '🍦', '🍪', '🍿', '🥑', '🥨', '🍒',
  ]);

  const _CardTheme(this.label, this.icon, this.emojis);
  final String label;
  final String icon;
  final List<String> emojis;
}

class _MemoryCard {
  _MemoryCard({
    required this.id,
    required this.symbol,
    required this.tint,
  });

  final int id;
  final String symbol;
  final Color tint;
  bool flipped = false;
  bool matched = false;
}

class _MemoryMatchGameState extends State<MemoryMatchGame> {
  static const _gameId = 'memory_match';

  Difficulty _difficulty = Difficulty.easy;
  _CardTheme _theme = _CardTheme.animals;
  List<_MemoryCard> _cards = [];
  int? _firstIndex;
  int? _secondIndex;
  bool _lockBoard = false;

  int _moves = 0;
  int _matchedPairs = 0;
  int _confettiKey = 0;
  bool _won = false;
  Timer? _mismatchTimer;

  (int cols, int rows) get _gridDims => switch (_difficulty) {
        Difficulty.easy => (4, 3),
        Difficulty.normal => (4, 4),
        Difficulty.hard => (6, 4),
      };

  int get _pairCount {
    final (c, r) = _gridDims;
    return (c * r) ~/ 2;
  }

  @override
  void initState() {
    super.initState();
    _setupBoard();
  }

  @override
  void dispose() {
    _mismatchTimer?.cancel();
    super.dispose();
  }

  void _setupBoard() {
    _mismatchTimer?.cancel();
    final rng = math.Random();
    final pool = List<String>.of(_theme.emojis)..shuffle(rng);
    final chosen = pool.take(_pairCount).toList();
    const tints = [
      Color(0xFFFFE5EC),
      Color(0xFFE0F7FA),
      Color(0xFFFFF3CD),
      Color(0xFFE8F5E9),
      Color(0xFFEDE7F6),
      Color(0xFFFFECE1),
    ];

    final deck = <_MemoryCard>[];
    for (var i = 0; i < chosen.length; i++) {
      final tint = tints[i % tints.length];
      deck.add(_MemoryCard(id: i * 2, symbol: chosen[i], tint: tint));
      deck.add(_MemoryCard(id: i * 2 + 1, symbol: chosen[i], tint: tint));
    }
    deck.shuffle(rng);

    setState(() {
      _cards = deck;
      _firstIndex = null;
      _secondIndex = null;
      _lockBoard = false;
      _moves = 0;
      _matchedPairs = 0;
      _won = false;
    });
  }

  void _onTapCard(int index) {
    if (_lockBoard || _won) return;
    final card = _cards[index];
    if (card.flipped || card.matched) return;

    SoundEngine.instance.playPop();
    setState(() {
      card.flipped = true;
    });

    if (_firstIndex == null) {
      _firstIndex = index;
      return;
    }

    _secondIndex = index;
    _moves += 1;
    final first = _cards[_firstIndex!];
    final second = _cards[_secondIndex!];

    if (first.symbol == second.symbol) {
      setState(() {
        first.matched = true;
        second.matched = true;
        _matchedPairs += 1;
        _firstIndex = null;
        _secondIndex = null;
      });
      if (_matchedPairs == _pairCount) {
        _handleWin();
      } else {
        SoundEngine.instance.playMatch();
      }
    } else {
      _lockBoard = true;
      _mismatchTimer = Timer(const Duration(milliseconds: 780), () {
        if (!mounted) return;
        setState(() {
          first.flipped = false;
          second.flipped = false;
          _firstIndex = null;
          _secondIndex = null;
          _lockBoard = false;
        });
      });
    }
  }

  void _handleWin() {
    _won = true;
    _confettiKey += 1;
    final stars = _earnedStars();
    PlayBoxStorage.instance.addStars(_gameId, stars);
    final score = math.max(10, _pairCount * 25 - _moves * 3);
    PlayBoxStorage.instance.recordHighScore(
      _gameId,
      score,
      suffix: _difficulty.name,
    );
    SoundEngine.instance.playWin();
    setState(() {});
  }

  int _earnedStars() {
    if (_moves <= _pairCount + 3) return 3;
    if (_moves <= (_pairCount * 1.9).round()) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final (cols, rows) = _gridDims;

    return GameScaffold(
      title: 'Memory Match',
      accentColor: const Color(0xFF118AB2),
      onRestart: _setupBoard,
      trailing: [
        StatPill(
          icon: Icons.touch_app_rounded,
          label: '$_moves',
          color: const Color(0xFF118AB2),
        ),
        const SizedBox(width: 6),
        StatPill(
          icon: Icons.check_circle_rounded,
          label: '$_matchedPairs/$_pairCount',
          color: AppTheme.mint,
        ),
      ],
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DifficultyBar(
                      selected: _difficulty,
                      accentColor: const Color(0xFF118AB2),
                      labels: const {
                        Difficulty.easy: '3×4 (6+)',
                        Difficulty.normal: '4×4 (8+)',
                        Difficulty.hard: '4×6 (10+)',
                      },
                      onChanged: (d) {
                        _difficulty = d;
                        _setupBoard();
                      },
                    ),
                    Wrap(
                      spacing: 6,
                      children: _CardTheme.values.map((t) {
                        final selected = t == _theme;
                        return ChoiceChip(
                          selected: selected,
                          showCheckmark: false,
                          selectedColor: const Color(0xFF118AB2),
                          backgroundColor: Colors.white,
                          label: Text(
                            '${t.icon} ${t.label}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: selected ? Colors.white : AppTheme.ink,
                            ),
                          ),
                          onSelected: (_) {
                            SoundEngine.instance.playClick();
                            _theme = t;
                            _setupBoard();
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final maxW = constraints.maxWidth - 24;
                      final maxH = constraints.maxHeight - 20;
                      // Adapt columns on narrow portrait phones for 6x4
                      final effectiveCols =
                          (maxW < 430 && cols == 6) ? 4 : cols;
                      final effectiveRows =
                          (maxW < 430 && cols == 6) ? 6 : rows;

                      const spacing = 10.0;
                      final cardW = (maxW - spacing * (effectiveCols - 1)) /
                          effectiveCols;
                      final cardH = (maxH - spacing * (effectiveRows - 1)) /
                          effectiveRows;
                      final cardSize = math.min(cardW, cardH).clamp(48.0, 125.0);

                      final gridW =
                          cardSize * effectiveCols + spacing * (effectiveCols - 1);
                      final gridH =
                          cardSize * effectiveRows + spacing * (effectiveRows - 1);

                      return SizedBox(
                        width: gridW,
                        height: gridH,
                        child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _cards.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: effectiveCols,
                            crossAxisSpacing: spacing,
                            mainAxisSpacing: spacing,
                          ),
                          itemBuilder: (context, index) {
                            final card = _cards[index];
                            return _FlipCardTile(
                              card: card,
                              cardSize: cardSize,
                              onTap: () => _onTapCard(index),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
          if (_won)
            Container(
              color: Colors.black.withValues(alpha: 0.45),
              child: Center(
                child: Container(
                  margin: const EdgeInsets.all(24),
                  padding: const EdgeInsets.all(28),
                  constraints: const BoxConstraints(maxWidth: 360),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(3, (i) {
                          final lit = i < _earnedStars();
                          return Icon(
                            Icons.star_rounded,
                            size: 46,
                            color: lit
                                ? AppTheme.sunny
                                : Colors.grey.shade300,
                          );
                        }),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'You Matched Them All!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Finished in $_moves moves',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: _setupBoard,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF118AB2),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('Play Again'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ConfettiOverlay(burstKey: _confettiKey),
        ],
      ),
    );
  }
}

class _FlipCardTile extends StatelessWidget {
  const _FlipCardTile({
    required this.card,
    required this.cardSize,
    required this.onTap,
  });

  final _MemoryCard card;
  final double cardSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final showFront = card.flipped || card.matched;
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: showFront ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutBack,
        builder: (context, value, _) {
          final angle = value * math.pi;
          final isFront = angle >= math.pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(angle),
            child: isFront
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      decoration: BoxDecoration(
                        color: card.matched ? const Color(0xFFD8F3DC) : card.tint,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: card.matched
                              ? AppTheme.mint
                              : Colors.white,
                          width: card.matched ? 3 : 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          card.symbol,
                          style: TextStyle(fontSize: cardSize * 0.48),
                        ),
                      ),
                    ),
                  )
                : Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF118AB2), Color(0xFF073B4C)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF118AB2).withValues(alpha: 0.28),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white.withValues(alpha: 0.85),
                        size: cardSize * 0.36,
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}
