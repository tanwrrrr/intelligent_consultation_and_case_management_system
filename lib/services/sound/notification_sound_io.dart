import 'package:flutter/services.dart';

const MethodChannel _soundChannel = MethodChannel('com.uniconsult/sound');
DateTime? _lastChimeTime;
final Map<int, DateTime> _recentNotifTimestamps = {};

void playNotificationChime() {
  final now = DateTime.now();
  if (_lastChimeTime != null && now.difference(_lastChimeTime!).inMilliseconds < 1500) {
    return;
  }
  _lastChimeTime = now;

  try {
    _soundChannel.invokeMethod('playNotificationSound').catchError((_) {
      try {
        SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
    });
  } catch (_) {
    try {
      SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
  }
}

void showSystemNotification({required int id, required String title, required String body}) {
  final now = DateTime.now();
  final prev = _recentNotifTimestamps[id];
  if (prev != null && now.difference(prev).inSeconds < 10) {
    return;
  }
  _recentNotifTimestamps[id] = now;
  _lastChimeTime = now;

  try {
    _soundChannel.invokeMethod('showSystemNotification', {
      'id': id,
      'title': title,
      'body': body,
    }).catchError((_) {
      playNotificationChime();
    });
  } catch (_) {
    playNotificationChime();
  }
}

void requestNotificationPermission() {
  try {
    _soundChannel.invokeMethod('requestNotificationPermission').catchError((_) {});
  } catch (_) {}
}

void unlockAudioContext() {
  // No-op for native IO
}
