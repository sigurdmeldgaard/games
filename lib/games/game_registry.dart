import 'package:material_ui/material_ui.dart';

import '../core/game_models.dart';
import 'brick_breaker/brick_breaker_game.dart';
import 'doodle_studio/doodle_studio_game.dart';
import 'element_lab/element_lab_game.dart';
import 'escape_room/escape_room_os_game.dart';
import 'math_rockets/math_rockets_game.dart';
import 'maze/maze_game.dart';
import 'memory_match/memory_match_game.dart';
import 'music_pad/music_pad_game.dart';
import 'princess_coloring/princess_coloring_game.dart';
import 'snake/snake_game.dart';
import 'woodoku/woodoku_game.dart';
import 'word_scramble/word_scramble_game.dart';

class GameRegistry {
  static final List<GameDefinition> games = [
    GameDefinition(
      id: 'brick_breaker',
      title: 'Klods-knuser',
      subtitle: 'Knus regnbueklodser og grib bonusser',
      emoji: '🧱',
      category: GameCategory.arcade,
      gradient: const [Color(0xFFEF476F), Color(0xFFFF758F)],
      ageLabel: '6–10+ år',
      builder: (_) => const BrickBreakerGame(),
    ),
    GameDefinition(
      id: 'snack_snake',
      title: 'Slange-spil',
      subtitle: 'Spis æbler og guldstjerner og bliv lang',
      emoji: '🐍',
      category: GameCategory.arcade,
      gradient: const [Color(0xFF06D6A0), Color(0xFF059669)],
      ageLabel: '6–10+ år',
      builder: (_) => const SnakeGame(),
    ),
    GameDefinition(
      id: 'escape_room_os',
      title: 'Hemmelig PC',
      subtitle: 'Pirat-computer med adgangskode til escape room',
      emoji: '🏴‍☠️',
      category: GameCategory.puzzle,
      gradient: const [Color(0xFF0F2C59), Color(0xFF1D4ED8)],
      ageLabel: 'Escape Room',
      builder: (_) => const EscapeRoomOsGame(),
    ),
    GameDefinition(
      id: 'traedoku',
      title: 'Trædoku',
      subtitle: 'Sæt træklodser i 9×9 felter og ryd rækker og bokse',
      emoji: '🪵',
      category: GameCategory.puzzle,
      gradient: const [Color(0xFFC87A3B), Color(0xFF945322)],
      ageLabel: '6–10+ år',
      builder: (_) => const WoodokuGame(),
    ),
    GameDefinition(
      id: 'memory_match',
      title: 'Vendespil',
      subtitle: 'Find par med dyr, rummet, dinoer og mad',
      emoji: '🃏',
      category: GameCategory.puzzle,
      gradient: const [Color(0xFF118AB2), Color(0xFF0284C7)],
      ageLabel: '6–10+ år',
      builder: (_) => const MemoryMatchGame(),
    ),
    GameDefinition(
      id: 'maze_explorer',
      title: 'Labyrint',
      subtitle: 'Find skatten — prøv også lommelygte!',
      emoji: '🧭',
      category: GameCategory.puzzle,
      gradient: const [Color(0xFF0096C7), Color(0xFF3A86FF)],
      ageLabel: '6–10+ år',
      builder: (_) => const MazeGame(),
    ),
    GameDefinition(
      id: 'math_rockets',
      title: 'Matematik-raket',
      subtitle: 'Tank raketten op med hurtig hovedregning',
      emoji: '🚀',
      category: GameCategory.learning,
      gradient: const [Color(0xFF8338EC), Color(0xFF5E60CE)],
      ageLabel: 'Begynder til Mester',
      builder: (_) => const MathRocketsGame(),
    ),
    GameDefinition(
      id: 'word_scramble',
      title: 'Ord-rod',
      subtitle: 'Sæt bogstaverne rigtigt og gæt ordet',
      emoji: '🔤',
      category: GameCategory.learning,
      gradient: const [Color(0xFFFF9F1C), Color(0xFFFF7B00)],
      ageLabel: '3 til 9 bogstaver',
      builder: (_) => const WordScrambleGame(),
    ),
    GameDefinition(
      id: 'element_lab',
      title: 'Element-Lab',
      subtitle: 'Få golfbolden i hul med sand, vand, ild, katte, mus og maskiner!',
      emoji: '🧪',
      category: GameCategory.creative,
      gradient: const [Color(0xFF06B6D4), Color(0xFF6366F1)],
      ageLabel: '6–10+ år',
      builder: (_) => const ElementLabGame(),
    ),
    GameDefinition(
      id: 'prinsesse_malebog',
      title: 'Prinsesse-malebog',
      subtitle: '12 eventyrtegninger med fyld, glimmer og stempler',
      emoji: '👸',
      category: GameCategory.creative,
      gradient: const [Color(0xFFFF4D94), Color(0xFF9B5DE5)],
      ageLabel: 'Alle aldre',
      builder: (_) => const PrincessColoringGame(),
    ),
    GameDefinition(
      id: 'doodle_studio',
      title: 'Tegnestue',
      subtitle: 'Regnbuepensel, neon, stempler og malebog',
      emoji: '🎨',
      category: GameCategory.creative,
      gradient: const [Color(0xFFFF6B6B), Color(0xFFFF924C)],
      ageLabel: 'Alle aldre',
      builder: (_) => const DoodleStudioGame(),
    ),
    GameDefinition(
      id: 'rainbow_music',
      title: 'Regnbue-musik',
      subtitle: 'Spil sange eller test din hukommelse',
      emoji: '🎵',
      category: GameCategory.creative,
      gradient: const [Color(0xFF00BBF9), Color(0xFF00F5D4)],
      ageLabel: 'Alle aldre',
      builder: (_) => const MusicPadGame(),
    ),
  ];
}
