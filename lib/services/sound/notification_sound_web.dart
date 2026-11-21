import 'package:web/web.dart' as web;

web.AudioContext? _audioCtx;

void unlockAudioContext() {
  try {
    _audioCtx ??= web.AudioContext();
    if (_audioCtx?.state == 'suspended') {
      _audioCtx?.resume();
    }
  } catch (_) {}
}

void playNotificationChime() {
  try {
    _audioCtx ??= web.AudioContext();
    if (_audioCtx?.state == 'suspended') {
      _audioCtx?.resume();
    }
    final ctx = _audioCtx;
    if (ctx == null) return;

    final now = ctx.currentTime;
    _playTone(ctx, 587.33, now, 0.12, 0.10);
    _playTone(ctx, 880.00, now + 0.08, 0.22, 0.14);
  } catch (_) {}
}

void _playTone(web.AudioContext ctx, double freq, num startTime, double duration, double peakVolume) {
  try {
    final osc = ctx.createOscillator();
    final gain = ctx.createGain();

    osc.type = 'sine';
    osc.frequency.setValueAtTime(freq, startTime);

    gain.gain.setValueAtTime(0.001, startTime);
    gain.gain.exponentialRampToValueAtTime(peakVolume, startTime + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.0001, startTime + duration);

    osc.connect(gain);
    gain.connect(ctx.destination);

    osc.start(startTime);
    osc.stop(startTime + duration);
  } catch (_) {}
}

void showSystemNotification({required int id, required String title, required String body}) {
  playNotificationChime();
}

void requestNotificationPermission() {}

