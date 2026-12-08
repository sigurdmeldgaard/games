import 'package:material_ui/material_ui.dart';

import '../core/game_models.dart';
import 'brick_breaker/brick_breaker_game.dart';
import 'doodle_studio/doodle_studio_game.dart';
import 'math_rockets/math_rockets_game.dart';
import 'maze/maze_game.dart';
import 'memory_match/memory_match_game.dart';
import 'music_pad/music_pad_game.dart';
import 'snake/snake_game.dart';
import 'word_scramble/word_scramble_game.dart';

class GameRegistry {
  static final List<GameDefinition> games = [
    GameDefinition(
      id: 'brick_breaker',
      title: 'Brick Breaker',
      subtitle: 'Smash rainbow bricks & catch power-ups',
      emoji: '🧱',
      category: GameCategory.arcade,
      gradient: const [Color(0xFFEF476F), Color(0xFFFF758F)],
      ageLabel: 'Ages 6–10+',
      builder: (_) => const BrickBreakerGame(),
    ),
    GameDefinition(
      id: 'snack_snake',
      title: 'Snack Snake',
      subtitle: 'Eat apples & golden stars to grow long',
      emoji: '🐍',
      category: GameCategory.arcade,
      gradient: const [Color(0xFF06D6A0), Color(0xFF059669)],
      ageLabel: 'Ages 6–10+',
      builder: (_) => const SnakeGame(),
    ),
    GameDefinition(
      id: 'memory_match',
      title: 'Memory Match',
      subtitle: 'Flip cards & match animals, space, or dinos',
      emoji: '🃏',
      category: GameCategory.puzzle,
      gradient: const [Color(0xFF118AB2), Color(0xFF0284C7)],
      ageLabel: 'Ages 6–10+',
      builder: (_) => const MemoryMatchGame(),
    ),
    GameDefinition(
      id: 'maze_explorer',
      title: 'Maze Explorer',
      subtitle: 'Find the treasure — try Torch Mode!',
      emoji: '🧭',
      category: GameCategory.puzzle,
      gradient: const [Color(0xFF0096C7), Color(0xFF3A86FF)],
      ageLabel: 'Ages 6–10+',
      builder: (_) => const MazeGame(),
    ),
    GameDefinition(
      id: 'math_rockets',
      title: 'Math Rockets',
      subtitle: 'Fuel your rocket with fast math streaks',
      emoji: '🚀',
      category: GameCategory.learning,
      gradient: const [Color(0xFF8338EC), Color(0xFF5E60CE)],
      ageLabel: 'Starter to Master',
      builder: (_) => const MathRocketsGame(),
    ),
    GameDefinition(
      id: 'word_scramble',
      title: 'Word Scramble',
      subtitle: 'Unscramble fun picture clues & spell words',
      emoji: '🔤',
      category: GameCategory.learning,
      gradient: const [Color(0xFFFF9F1C), Color(0xFFFF7B00)],
      ageLabel: '3 to 9 Letters',
      builder: (_) => const WordScrambleGame(),
    ),
    GameDefinition(
      id: 'doodle_studio',
      title: 'Doodle Studio',
      subtitle: 'Rainbow brush, neon glow, stamps & coloring',
      emoji: '🎨',
      category: GameCategory.creative,
      gradient: const [Color(0xFFFF6B6B), Color(0xFFFF924C)],
      ageLabel: 'All Ages',
      builder: (_) => const DoodleStudioGame(),
    ),
    GameDefinition(
      id: 'rainbow_music',
      title: 'Rainbow Music',
      subtitle: 'Play songs or test your ear in Melody Echo',
      emoji: '🎵',
      category: GameCategory.creative,
      gradient: const [Color(0xFF00BBF9), Color(0xFF00F5D4)],
      ageLabel: 'All Ages',
      builder: (_) => const MusicPadGame(),
    ),
  ];
}
