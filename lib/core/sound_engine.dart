import 'package:flutter/foundation.dart';

import 'sound_engine_stub.dart'
    if (dart.library.js_interop) 'sound_engine_web.dart' as impl;
import 'storage.dart';

class SoundEngine {
  SoundEngine._() {
    muted.value = PlayBoxStorage.instance.getBool('sound_muted');
  }

  static final SoundEngine instance = SoundEngine._();

  final ValueNotifier<bool> muted = ValueNotifier<bool>(false);

  void toggleMute() {
    muted.value = !muted.value;
    PlayBoxStorage.instance.setBool('sound_muted', muted.value);
    if (!muted.value) {
      playClick();
    }
  }

  void playTone(
    double frequency, {
    double duration = 0.14,
    String wave = 'sine',
    double volume = 0.18,
    double delay = 0.0,
    double? endFrequency,
  }) {
    if (muted.value) return;
    impl.playTone(
      frequency,
      duration: duration,
      wave: wave,
      volume: volume,
      delay: delay,
      endFrequency: endFrequency,
    );
  }

  void playClick() {
    playTone(540, duration: 0.055, wave: 'triangle', volume: 0.12, endFrequency: 680);
  }

  void playPop() {
    playTone(360, duration: 0.08, wave: 'sine', volume: 0.16, endFrequency: 780);
  }

  void playBounce({double pitch = 1.0}) {
    playTone(320 * pitch, duration: 0.075, wave: 'triangle', volume: 0.16, endFrequency: 460 * pitch);
  }

  void playBrickHit(int row) {
    final freq = 420 + (row % 6) * 65.0;
    playTone(freq, duration: 0.08, wave: 'square', volume: 0.10, endFrequency: freq * 1.15);
  }

  void playEat() {
    playTone(523.25, duration: 0.07, wave: 'triangle', volume: 0.16);
    playTone(659.25, duration: 0.09, wave: 'triangle', volume: 0.16, delay: 0.06);
  }

  void playBonus() {
    playTone(587.33, duration: 0.08, wave: 'triangle', volume: 0.16);
    playTone(783.99, duration: 0.08, wave: 'triangle', volume: 0.16, delay: 0.07);
    playTone(1046.5, duration: 0.14, wave: 'sine', volume: 0.18, delay: 0.14);
  }

  void playMatch() {
    playTone(523.25, duration: 0.1, wave: 'sine', volume: 0.16);
    playTone(659.25, duration: 0.1, wave: 'sine', volume: 0.16, delay: 0.08);
    playTone(783.99, duration: 0.16, wave: 'sine', volume: 0.18, delay: 0.16);
  }

  void playWrong() {
    playTone(220, duration: 0.14, wave: 'sawtooth', volume: 0.10, endFrequency: 165);
  }

  void playGameOver() {
    playTone(392.0, duration: 0.14, wave: 'triangle', volume: 0.16);
    playTone(349.23, duration: 0.14, wave: 'triangle', volume: 0.15, delay: 0.13);
    playTone(293.66, duration: 0.24, wave: 'triangle', volume: 0.15, delay: 0.26);
  }

  void playWin() {
    const notes = [523.25, 659.25, 783.99, 1046.5];
    for (var i = 0; i < notes.length; i++) {
      playTone(
        notes[i],
        duration: i == notes.length - 1 ? 0.34 : 0.11,
        wave: 'triangle',
        volume: 0.18,
        delay: i * 0.09,
      );
    }
  }
}
