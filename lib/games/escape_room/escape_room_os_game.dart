import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sound_engine.dart';
import '../../core/wake_lock.dart';
import 'pirate_fish_screensaver.dart';

class EscapeRoomOsGame extends StatefulWidget {
  const EscapeRoomOsGame({
    super.key,
    this.screensaverTimeout = const Duration(seconds: 20),
  });

  /// Time of inactivity on the login screen before the pirate-fish screensaver
  /// launches.
  final Duration screensaverTimeout;

  @override
  State<EscapeRoomOsGame> createState() => _EscapeRoomOsGameState();
}

enum _OsStage { login, screensaver, desktop }

class _DesktopItem {
  const _DesktopItem({
    required this.id,
    required this.title,
    required this.emoji,
    required this.placeholderTitle,
    required this.placeholderBody,
    required this.accent,
  });

  final String id;
  final String title;
  final String emoji;
  final String placeholderTitle;
  final String placeholderBody;
  final Color accent;
}

class _EscapeRoomOsGameState extends State<EscapeRoomOsGame> {
  static const _secretPassword = 'FISKEBASSE';

  static const List<_DesktopItem> _desktopItems = [
    _DesktopItem(
      id: 'map',
      title: 'Skattekort',
      emoji: '🗺️',
      placeholderTitle: 'Skattekort (pladsholder)',
      placeholderBody:
          'Her kommer der senere et hemmeligt skattekort til jeres escape room.',
      accent: Color(0xFFFFB703),
    ),
    _DesktopItem(
      id: 'secret_doc',
      title: 'Hemmelig fil',
      emoji: '📄',
      placeholderTitle: 'Hemmelig fil (pladsholder)',
      placeholderBody:
          'Her kan der senere ligge en hemmelig besked, gåde eller kode.',
      accent: Color(0xFF38BDF8),
    ),
    _DesktopItem(
      id: 'messages',
      title: 'Beskeder',
      emoji: '📧',
      placeholderTitle: 'Beskeder (pladsholder)',
      placeholderBody:
          'Indbakken er tom lige nu — klar til hemmelige beskeder senere!',
      accent: Color(0xFF06D6A0),
    ),
    _DesktopItem(
      id: 'photos',
      title: 'Billeder',
      emoji: '📷',
      placeholderTitle: 'Billeder (pladsholder)',
      placeholderBody:
          'Her kan I senere gemme billedspor eller ledetråde.',
      accent: Color(0xFFC084FC),
    ),
    _DesktopItem(
      id: 'vault',
      title: 'Pengeskab',
      emoji: '🔒',
      placeholderTitle: 'Pengeskab (pladsholder)',
      placeholderBody:
          'Et ekstra låst skab — klar til en ekstra opgave senere!',
      accent: Color(0xFFFF6B6B),
    ),
    _DesktopItem(
      id: 'trash',
      title: 'Papirkurv',
      emoji: '🗑️',
      placeholderTitle: 'Papirkurv (pladsholder)',
      placeholderBody:
          'Papirkurven er helt tom... eller gemmer der sig noget senere?',
      accent: Color(0xFF94A3B8),
    ),
  ];

  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _screensaverKeyFocus = FocusNode();

  _OsStage _stage = _OsStage.login;
  bool _obscurePassword = true;
  String? _loginError;
  DateTime _now = DateTime.now();

  Timer? _inactivityTimer;
  Timer? _clockTimer;

  _DesktopItem? _openWindow;
  bool _startMenuOpen = false;

  @override
  void initState() {
    super.initState();
    ScreenKeepAwake.instance.enable();
    _resetInactivityTimer();
    _clockTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    _clockTimer?.cancel();
    _passwordController.dispose();
    _passwordFocus.dispose();
    _screensaverKeyFocus.dispose();
    ScreenKeepAwake.instance.disable();
    ScreenKeepAwake.instance.exitFullscreenIfNeeded();
    super.dispose();
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    if (_stage != _OsStage.login) return;
    _inactivityTimer = Timer(widget.screensaverTimeout, () {
      if (!mounted || _stage != _OsStage.login) return;
      _passwordFocus.unfocus();
      setState(() => _stage = _OsStage.screensaver);
      _screensaverKeyFocus.requestFocus();
    });
  }

  void _wakeFromScreensaver() {
    if (_stage != _OsStage.screensaver) return;
    ScreenKeepAwake.instance.enable();
    setState(() => _stage = _OsStage.login);
    _resetInactivityTimer();
  }

  void _attemptLogin() {
    // Re-request Wake Lock directly inside user gesture so browser grants it!
    ScreenKeepAwake.instance.enable();
    final attempt = _passwordController.text.trim().toUpperCase();
    if (attempt == _secretPassword) {
      _inactivityTimer?.cancel();
      SoundEngine.instance.playWin();
      setState(() {
        _stage = _OsStage.desktop;
        _loginError = null;
        _openWindow = null;
        _startMenuOpen = false;
        _passwordController.clear();
      });
    } else {
      SoundEngine.instance.playWrong();
      setState(() {
        _loginError = 'Forkert adgangskode! Prøv igen...';
      });
      _resetInactivityTimer();
    }
  }

  void _lockComputer() {
    SoundEngine.instance.playClick();
    setState(() {
      _stage = _OsStage.login;
      _openWindow = null;
      _startMenuOpen = false;
      _loginError = null;
      _passwordController.clear();
    });
    _resetInactivityTimer();
  }

  String _formatClock(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatDateDa(DateTime dt) {
    const weekdays = [
      'Mandag',
      'Tirsdag',
      'Onsdag',
      'Torsdag',
      'Fredag',
      'Lørdag',
      'Søndag',
    ];
    const months = [
      'januar',
      'februar',
      'marts',
      'april',
      'maj',
      'juni',
      'juli',
      'august',
      'september',
      'oktober',
      'november',
      'december',
    ];
    return '${weekdays[dt.weekday - 1]} ${dt.day}. ${months[dt.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060E1F),
      body: switch (_stage) {
        _OsStage.screensaver => KeyboardListener(
            focusNode: _screensaverKeyFocus,
            autofocus: true,
            onKeyEvent: (e) {
              if (e is KeyDownEvent) _wakeFromScreensaver();
            },
            child: PirateFishScreensaver(onWake: _wakeFromScreensaver),
          ),
        _OsStage.login => _buildLoginScreen(),
        _OsStage.desktop => _buildDesktopScreen(),
      },
    );
  }

  Widget _buildLoginScreen() {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        ScreenKeepAwake.instance.enable();
        _resetInactivityTimer();
      },
      onPointerHover: (_) => _resetInactivityTimer(),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0A192F),
              Color(0xFF102A43),
              Color(0xFF071324),
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Subtle top controls (Back to SpilleKassen + Preview Screensaver + Fullscreen)
              Positioned(
                left: 14,
                right: 14,
                top: 10,
                child: Row(
                  children: [
                    _GlassIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Tilbage til SpilleKassen',
                      onTap: () {
                        SoundEngine.instance.playClick();
                        Navigator.of(context).pop();
                      },
                    ),
                    const Spacer(),
                    _GlassPillButton(
                      key: const ValueKey('preview_screensaver_btn'),
                      icon: Icons.sailing_rounded,
                      label: 'Pauseskærm',
                      onTap: () {
                        SoundEngine.instance.playClick();
                        _inactivityTimer?.cancel();
                        _passwordFocus.unfocus();
                        setState(() => _stage = _OsStage.screensaver);
                        _screensaverKeyFocus.requestFocus();
                      },
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder<bool>(
                      valueListenable: ScreenKeepAwake.instance.isFullscreen,
                      builder: (context, isFs, _) {
                        return _GlassIconButton(
                          icon: isFs
                              ? Icons.fullscreen_exit_rounded
                              : Icons.fullscreen_rounded,
                          tooltip: isFs ? 'Afslut fuld skærm' : 'Fuld skærm',
                          onTap: ScreenKeepAwake.instance.toggleFullscreen,
                        );
                      },
                    ),
                  ],
                ),
              ),
              // Center OS Login Card
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatClock(_now),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 56,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formatDateDa(_now),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 28),
                        Container(
                          padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 28,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Pirate Fish Avatar
                              Container(
                                width: 92,
                                height: 92,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF1D4ED8),
                                      Color(0xFF0EA5E9),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: const Color(0xFFFFD166),
                                    width: 3,
                                  ),
                                ),
                                child: CustomPaint(
                                  painter: _AvatarFishPainter(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Kaptajn Fisk',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'PiratOS • Låst computer',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.65),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 20),
                              TextField(
                                key: const ValueKey('os_password_field'),
                                controller: _passwordController,
                                focusNode: _passwordFocus,
                                obscureText: _obscurePassword,
                                textCapitalization:
                                    TextCapitalization.characters,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                                onChanged: (_) {
                                  _resetInactivityTimer();
                                  if (_loginError != null) {
                                    setState(() => _loginError = null);
                                  }
                                },
                                onSubmitted: (_) => _attemptLogin(),
                                decoration: InputDecoration(
                                  hintText: 'Skriv adgangskode...',
                                  hintStyle: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.48),
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0,
                                  ),
                                  filled: true,
                                  fillColor:
                                      Colors.black.withValues(alpha: 0.30),
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                    color: Color(0xFFFFD166),
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? 'Vis adgangskode'
                                        : 'Skjul adgangskode',
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_rounded
                                          : Icons.visibility_off_rounded,
                                      color: Colors.white70,
                                    ),
                                    onPressed: () {
                                      setState(() =>
                                          _obscurePassword = !_obscurePassword);
                                      _resetInactivityTimer();
                                    },
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.22),
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.22),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFFFD166),
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                              if (_loginError != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  _loginError!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFFFF6B6B),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  key: const ValueKey('os_login_button'),
                                  onPressed: _attemptLogin,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFB703),
                                    foregroundColor: const Color(0xFF0F172A),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  icon: const Icon(Icons.login_rounded),
                                  label: const Text(
                                    'Log ind',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                    ),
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopScreen() {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        // Ensure Wake Lock stays active on desktop interaction
        if (!ScreenKeepAwake.instance.isActive.value) {
          ScreenKeepAwake.instance.enable();
        }
      },
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0B2545),
              Color(0xFF134074),
              Color(0xFF0E2F56),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Desktop workspace
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    if (_startMenuOpen) {
                      setState(() => _startMenuOpen = false);
                    }
                  },
                  child: Stack(
                    children: [
                      // Subtle Pirate Fish watermark in center wallpaper
                      Center(
                        child: Opacity(
                          opacity: 0.08,
                          child: SizedBox(
                            width: 220,
                            height: 220,
                            child: CustomPaint(
                              painter: _AvatarFishPainter(),
                            ),
                          ),
                        ),
                      ),
                      // Desktop Icons grid
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: _desktopItems.map((item) {
                            final isOpen = _openWindow?.id == item.id;
                            return _DesktopIconTile(
                              key: ValueKey('desktop_icon_${item.id}'),
                              item: item,
                              selected: isOpen,
                              onTap: () {
                                SoundEngine.instance.playPop();
                                setState(() {
                                  _openWindow = item;
                                  _startMenuOpen = false;
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                      // Open Placeholder App Window
                      if (_openWindow != null)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: _PlaceholderWindow(
                                item: _openWindow!,
                                onClose: () {
                                  SoundEngine.instance.playClick();
                                  setState(() => _openWindow = null);
                                },
                              ),
                            ),
                          ),
                        ),
                      // Start Menu popup
                      if (_startMenuOpen)
                        Positioned(
                          left: 12,
                          bottom: 10,
                          child: Container(
                            width: 276,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A)
                                  .withValues(alpha: 0.96),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    '🏴‍☠️ PiratOS • Kaptajn Fisk',
                                    style: TextStyle(
                                      color: Color(0xFFFFD166),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                const Divider(color: Colors.white12, height: 10),
                                _StartMenuEntry(
                                  icon: Icons.fullscreen_rounded,
                                  label: 'Fuld skærm til/fra',
                                  onTap: () {
                                    setState(() => _startMenuOpen = false);
                                    ScreenKeepAwake.instance.toggleFullscreen();
                                  },
                                ),
                                _StartMenuEntry(
                                  icon: Icons.lock_rounded,
                                  label: 'Lås computer (Log ud)',
                                  onTap: _lockComputer,
                                ),
                                _StartMenuEntry(
                                  icon: Icons.exit_to_app_rounded,
                                  label: 'Tilbage til SpilleKassen',
                                  color: const Color(0xFFFF6B6B),
                                  onTap: () {
                                    SoundEngine.instance.playClick();
                                    Navigator.of(context).pop();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Bottom OS Taskbar
              Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF091224).withValues(alpha: 0.94),
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    // Start button
                    Material(
                      color: _startMenuOpen
                          ? const Color(0xFFFFB703)
                          : Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        key: const ValueKey('os_start_btn'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          SoundEngine.instance.playClick();
                          setState(() => _startMenuOpen = !_startMenuOpen);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('🐟', style: TextStyle(fontSize: 16)),
                              const SizedBox(width: 6),
                              Text(
                                'PiratOS',
                                style: TextStyle(
                                  color: _startMenuOpen
                                      ? const Color(0xFF0F172A)
                                      : Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_openWindow != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _openWindow!.accent.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            '${_openWindow!.emoji} ${_openWindow!.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    // Screen Wake Lock status pill
                    ValueListenableBuilder<bool>(
                      valueListenable: ScreenKeepAwake.instance.isActive,
                      builder: (context, awake, _) {
                        return Tooltip(
                          message: awake
                              ? 'Skærmen holdes vågen'
                              : 'Tryk for at holde skærmen vågen',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: ScreenKeepAwake.instance.enable,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: awake
                                    ? const Color(0xFF06D6A0)
                                        .withValues(alpha: 0.18)
                                    : Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.wb_sunny_rounded,
                                    size: 15,
                                    color: awake
                                        ? const Color(0xFF06D6A0)
                                        : Colors.white54,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Vågen',
                                    style: TextStyle(
                                      color: awake
                                          ? const Color(0xFF06D6A0)
                                          : Colors.white60,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Lås computer',
                      onPressed: _lockComputer,
                      icon: const Icon(
                        Icons.lock_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatClock(_now),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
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

class _DesktopIconTile extends StatelessWidget {
  const _DesktopIconTile({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _DesktopItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 96,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? item.accent
                : Colors.white.withValues(alpha: 0.12),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: item.accent.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: Text(item.emoji, style: const TextStyle(fontSize: 30)),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                shadows: [
                  Shadow(color: Colors.black54, blurRadius: 4),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderWindow extends StatelessWidget {
  const _PlaceholderWindow({
    required this.item,
    required this.onClose,
  });

  final _DesktopItem item;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF102038),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: item.accent.withValues(alpha: 0.7), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.48),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                Text(item.emoji, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.placeholderTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('close_window_btn'),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Luk vindue',
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(item.emoji, style: const TextStyle(fontSize: 54)),
                const SizedBox(height: 12),
                Text(
                  item.placeholderBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: onClose,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: item.accent,
                    foregroundColor: const Color(0xFF0F172A),
                  ),
                  child: const Text('Luk'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StartMenuEntry extends StatelessWidget {
  const _StartMenuEntry({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}

class _GlassPillButton extends StatelessWidget {
  const _GlassPillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: const Color(0xFFFFD166), size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarFishPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width * 0.52, size.height * 0.56);
    drawPirateFish(canvas, size.shortestSide * 0.72, const Color(0xFFFFCA3A));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
