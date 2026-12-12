import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/celebration_prefs.dart';
import '../core/game_models.dart';
import '../core/sound_engine.dart';
import '../core/storage.dart';
import '../core/widgets/celebration_stage.dart';
import '../games/game_registry.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<CelebrationStageState> _celebrationStageKey = GlobalKey();
  GameCategory _selectedCategory = GameCategory.all;
  bool _showCelebrationPicker = false;

  List<GameDefinition> get _visibleGames {
    if (_selectedCategory == GameCategory.all) {
      return GameRegistry.games;
    }
    return GameRegistry.games
        .where((g) => g.category == _selectedCategory)
        .toList();
  }

  Future<void> _openGame(GameDefinition game) async {
    SoundEngine.instance.playPop();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: game.builder),
    );
    if (mounted) {
      setState(() {}); // Refresh star counts and high scores on return
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalStars = PlayBoxStorage.instance.getTotalStars(
      GameRegistry.games.map((g) => g.id),
    );

    return CelebrationStage(
      key: _celebrationStageKey,
      child: Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFFF6B6B), Color(0xFFFF9F43)],
                                ),
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFF6B6B)
                                        .withValues(alpha: 0.3),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Center(
                                child: Text('🎮', style: TextStyle(fontSize: 28)),
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Text(
                                'SpilleKassen',
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.6,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ),
                            // Total stars pill
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: AppTheme.sunny,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '$totalStars',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: 'Fejringseffekter',
                              child: Material(
                                color: _showCelebrationPicker
                                    ? const Color(0xFF8338EC)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                elevation: 1,
                                shadowColor:
                                    Colors.black.withValues(alpha: 0.08),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    SoundEngine.instance.playClick();
                                    setState(() {
                                      _showCelebrationPicker =
                                          !_showCelebrationPicker;
                                    });
                                  },
                                  child: SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Icon(
                                      Icons.auto_awesome_rounded,
                                      color: _showCelebrationPicker
                                          ? Colors.white
                                          : const Color(0xFF8338EC),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ValueListenableBuilder<bool>(
                              valueListenable: SoundEngine.instance.muted,
                              builder: (context, muted, _) {
                                return Material(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  elevation: 1,
                                  shadowColor:
                                      Colors.black.withValues(alpha: 0.08),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: SoundEngine.instance.toggleMute,
                                    child: SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Icon(
                                        muted
                                            ? Icons.volume_off_rounded
                                            : Icons.volume_up_rounded,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        if (_showCelebrationPicker) ...[
                          const SizedBox(height: 14),
                          _CelebrationPickerCard(
                            onTrigger: (style) {
                              CelebrationPrefs.instance.setPinnedStyle(style);
                              SoundEngine.instance.playWin();
                              _celebrationStageKey.currentState?.trigger(
                                style: style,
                              );
                            },
                          ),
                        ],
                        const SizedBox(height: 18),
                        // Category filter strip
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: GameCategory.values.map((cat) {
                              final selected = cat == _selectedCategory;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: GestureDetector(
                                  onTap: () {
                                    SoundEngine.instance.playClick();
                                    setState(() => _selectedCategory = cat);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 15,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected ? cat.color : Colors.white,
                                      borderRadius: BorderRadius.circular(18),
                                      boxShadow: [
                                        BoxShadow(
                                          color: selected
                                              ? cat.color.withValues(alpha: 0.30)
                                              : Colors.black
                                                  .withValues(alpha: 0.04),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          cat.icon,
                                          size: 18,
                                          color: selected
                                              ? Colors.white
                                              : cat.color,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          cat.label,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                            color: selected
                                                ? Colors.white
                                                : AppTheme.ink,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                  sliver: SliverLayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.crossAxisExtent;
                      final cols = w >= 920
                          ? 4
                          : (w >= 620 ? 3 : (w >= 390 ? 2 : 1));
                      final games = _visibleGames;
                      return SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: cols == 1 ? 2.1 : 0.96,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final game = games[index];
                            return _GameCard(
                              game: game,
                              stars: PlayBoxStorage.instance.getStars(game.id),
                              onTap: () => _openGame(game),
                            );
                          },
                          childCount: games.length,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _CelebrationPickerCard extends StatelessWidget {
  const _CelebrationPickerCard({
    required this.onTrigger,
  });

  final ValueChanged<CelebrationStyle?> onTrigger;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CelebrationStyle?>(
      valueListenable: CelebrationPrefs.instance.pinnedStyle,
      builder: (context, pinned, _) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF8338EC).withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
            border: Border.all(
              color: const Color(0xFF8338EC).withValues(alpha: 0.16),
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 18,
                    color: Color(0xFF8338EC),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Fejringseffekter',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tryk for at teste & vælge',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _EffectChip(
                    emoji: '🎲',
                    label: 'Tilfældig mix',
                    selected: pinned == null,
                    accent: const Color(0xFF8338EC),
                    onTap: () => onTrigger(null),
                  ),
                  for (final style in CelebrationStyle.values)
                    _EffectChip(
                      emoji: style.emoji,
                      label: style.label,
                      selected: pinned == style,
                      accent: const Color(0xFFFF6B6B),
                      onTap: () => onTrigger(style),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EffectChip extends StatelessWidget {
  const _EffectChip({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : const Color(0xFFF6F2EA),
          borderRadius: BorderRadius.circular(14),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : AppTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatefulWidget {
  const _GameCard({
    required this.game,
    required this.stars,
    required this.onTap,
  });

  final GameDefinition game;
  final int stars;
  final VoidCallback onTap;

  @override
  State<_GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<_GameCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 110),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: g.gradient,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: g.gradient.first.withValues(alpha: 0.30),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Decorative translucent circle
              Positioned(
                right: -18,
                top: -18,
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.26),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Center(
                            child: Text(
                              g.emoji,
                              style: const TextStyle(fontSize: 32),
                            ),
                          ),
                        ),
                        if (widget.stars > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  color: Color(0xFFFFD166),
                                  size: 16,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '${widget.stars}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      g.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      g.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.90),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        g.ageLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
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
}
