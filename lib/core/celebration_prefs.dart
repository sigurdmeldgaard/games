import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'storage.dart';

enum CelebrationStyle {
  fireworks(
    label: 'Fyrværkeri',
    emoji: '🎆',
    subtitle: 'Raketter, brag og glødende gnister',
    duration: Duration(milliseconds: 2100),
    usesWarpCapture: false,
    shaderMode: 0.0,
  ),
  lensFlare(
    label: 'Stjerneglimt',
    emoji: '✨',
    subtitle: 'Lens flares, stråler og diamant-glimmer',
    duration: Duration(milliseconds: 1850),
    usesWarpCapture: false,
    shaderMode: 1.0,
  ),
  shockShake(
    label: 'Jordskælv',
    emoji: '💥',
    subtitle: 'Hele skærmen ryster med chokbølge',
    duration: Duration(milliseconds: 1350),
    usesWarpCapture: true,
    shaderMode: 0.0,
  ),
  vortexSpin(
    label: 'Hvirvelspin',
    emoji: '🌀',
    subtitle: 'Hele billedet snurrer i en regnbue-hvirvel',
    duration: Duration(milliseconds: 1550),
    usesWarpCapture: true,
    shaderMode: 1.0,
  ),
  liquidMelt(
    label: 'Regnbuesmelt',
    emoji: '🫠',
    subtitle: 'Skærmen smelter ned som flydende regnbue',
    duration: Duration(milliseconds: 1950),
    usesWarpCapture: true,
    shaderMode: 2.0,
  ),
  prismRipple(
    label: 'Prisme-bølge',
    emoji: '💎',
    subtitle: 'Krystalbølger og gyldne prisme-stråler',
    duration: Duration(milliseconds: 1700),
    usesWarpCapture: true,
    shaderMode: 3.0,
  );

  const CelebrationStyle({
    required this.label,
    required this.emoji,
    required this.subtitle,
    required this.duration,
    required this.usesWarpCapture,
    required this.shaderMode,
  });

  final String label;
  final String emoji;
  final String subtitle;
  final Duration duration;
  final bool usesWarpCapture;
  final double shaderMode;
}

class CelebrationPrefs {
  CelebrationPrefs._() {
    final saved = PlayBoxStorage.instance.getString(_storageKey);
    pinnedStyle.value = _parseStyle(saved);
  }

  static const _storageKey = 'celebration_style';
  static final CelebrationPrefs instance = CelebrationPrefs._();

  /// When `null`, celebrations cycle through all styles in a shuffled order.
  final ValueNotifier<CelebrationStyle?> pinnedStyle =
      ValueNotifier<CelebrationStyle?>(null);

  final math.Random _rng = math.Random();
  final List<CelebrationStyle> _bag = [];
  CelebrationStyle? _lastPicked;

  CelebrationStyle? _parseStyle(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'auto') return null;
    for (final style in CelebrationStyle.values) {
      if (style.name == raw) return style;
    }
    return null;
  }

  void setPinnedStyle(CelebrationStyle? style) {
    pinnedStyle.value = style;
    PlayBoxStorage.instance.setString(_storageKey, style?.name ?? 'auto');
  }

  CelebrationStyle nextStyle() {
    final pinned = pinnedStyle.value;
    if (pinned != null) {
      _lastPicked = pinned;
      return pinned;
    }
    if (_bag.isEmpty) {
      _bag.addAll(CelebrationStyle.values);
      _bag.shuffle(_rng);
      if (_lastPicked != null && _bag.length > 1 && _bag.last == _lastPicked) {
        final swapIdx = _rng.nextInt(_bag.length - 1);
        final tmp = _bag.last;
        _bag[_bag.length - 1] = _bag[swapIdx];
        _bag[swapIdx] = tmp;
      }
    }
    final picked = _bag.removeLast();
    _lastPicked = picked;
    return picked;
  }
}
