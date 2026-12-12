import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../sound_engine.dart';
import 'celebration_stage.dart';

class GameScaffold extends StatelessWidget {
  const GameScaffold({
    super.key,
    required this.title,
    required this.accentColor,
    required this.body,
    this.trailing = const [],
    this.onRestart,
    this.darkBackground = false,
    this.celebrationKey = 0,
  });

  final String title;
  final Color accentColor;
  final Widget body;
  final List<Widget> trailing;
  final VoidCallback? onRestart;
  final bool darkBackground;
  final int celebrationKey;

  @override
  Widget build(BuildContext context) {
    final bg = darkBackground ? const Color(0xFF13182B) : AppTheme.background;
    final fg = darkBackground ? Colors.white : AppTheme.ink;
    final btnBg = darkBackground
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white;

    return CelebrationStage(
      burstKey: celebrationKey,
      child: Scaffold(
        backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Row(
                children: [
                  _CircleActionButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Tilbage til SpilleKassen',
                    background: btnBg,
                    foreground: fg,
                    onTap: () {
                      SoundEngine.instance.playClick();
                      Navigator.of(context).pop();
                    },
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: fg,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  ...trailing,
                  if (onRestart != null) ...[
                    const SizedBox(width: 8),
                    _CircleActionButton(
                      icon: Icons.refresh_rounded,
                      tooltip: 'Start forfra',
                      background: accentColor,
                      foreground: Colors.white,
                      onTap: () {
                        SoundEngine.instance.playClick();
                        onRestart!();
                      },
                    ),
                  ],
                  const SizedBox(width: 8),
                  ValueListenableBuilder<bool>(
                    valueListenable: SoundEngine.instance.muted,
                    builder: (context, muted, _) {
                      return _CircleActionButton(
                        icon: muted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        tooltip: muted ? 'Slå lyd til' : 'Slå lyd fra',
                        background: btnBg,
                        foreground: fg,
                        onTap: SoundEngine.instance.toggleMute,
                      );
                    },
                  ),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
      ),
    );
  }
}

class StatPill extends StatelessWidget {
  const StatPill({
    super.key,
    required this.icon,
    required this.label,
    this.color = AppTheme.sunny,
    this.dark = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.12) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: dark ? Colors.white : AppTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  const _CircleActionButton({
    required this.icon,
    required this.tooltip,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(14),
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, color: foreground, size: 22),
          ),
        ),
      ),
    );
  }
}
