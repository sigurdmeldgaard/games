import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../game_models.dart';
import '../sound_engine.dart';

class DifficultyBar extends StatelessWidget {
  const DifficultyBar({
    super.key,
    required this.selected,
    required this.onChanged,
    this.accentColor = AppTheme.coral,
    this.dark = false,
    this.labels,
  });

  final Difficulty selected;
  final ValueChanged<Difficulty> onChanged;
  final Color accentColor;
  final bool dark;
  final Map<Difficulty, String>? labels;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: dark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: Difficulty.values.map((diff) {
            final active = diff == selected;
            final text = labels?[diff] ?? '${diff.label} (${diff.ageTag})';
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: GestureDetector(
                onTap: () {
                  if (!active) {
                    SoundEngine.instance.playClick();
                    onChanged(diff);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: active ? accentColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: active
                          ? Colors.white
                          : (dark
                              ? Colors.white.withValues(alpha: 0.75)
                              : AppTheme.mutedInk),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
