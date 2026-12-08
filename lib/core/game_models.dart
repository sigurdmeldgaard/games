import 'package:material_ui/material_ui.dart';

enum GameCategory {
  all('Alle spil', Icons.apps_rounded, Color(0xFFFF6B6B)),
  arcade('Arkade', Icons.sports_esports_rounded, Color(0xFFEF476F)),
  puzzle('Hjernegymnastik', Icons.extension_rounded, Color(0xFF118AB2)),
  learning('Læring', Icons.rocket_launch_rounded, Color(0xFF8338EC)),
  creative('Kreativ', Icons.palette_rounded, Color(0xFF06D6A0));

  const GameCategory(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;
}

enum Difficulty {
  easy('Let', '6+'),
  normal('Mellem', '8+'),
  hard('Svær', '10+');

  const Difficulty(this.label, this.ageTag);

  final String label;
  final String ageTag;
}

class GameDefinition {
  const GameDefinition({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.category,
    required this.gradient,
    required this.ageLabel,
    required this.builder,
  });

  final String id;
  final String title;
  final String subtitle;
  final String emoji;
  final GameCategory category;
  final List<Color> gradient;
  final String ageLabel;
  final WidgetBuilder builder;
}
