import 'package:web/web.dart' as web;

web.AudioContext? _ctx;

web.AudioContext? _ensureContext() {
  try {
    _ctx ??= web.AudioContext();
    if (_ctx!.state == 'suspended') {
      _ctx!.resume();
    }
    return _ctx;
  } catch (_) {
    return null;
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
  final ctx = _ensureContext();
  if (ctx == null) return;
  try {
    final now = ctx.currentTime + delay;
    final osc = ctx.createOscillator();
    final gain = ctx.createGain();

    osc.type = wave;
    osc.frequency.setValueAtTime(frequency, now);
    if (endFrequency != null) {
      osc.frequency.exponentialRampToValueAtTime(
        endFrequency.clamp(20.0, 20000.0),
        now + duration,
      );
    }

    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.exponentialRampToValueAtTime(volume.clamp(0.001, 0.5), now + 0.012);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);

    osc.connect(gain);
    gain.connect(ctx.destination);

    osc.start(now);
    osc.stop(now + duration + 0.02);
  } catch (_) {
    // Ignore browser autoplay restrictions before first interaction.
  }
}
