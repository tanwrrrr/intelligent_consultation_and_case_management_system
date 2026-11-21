import 'notification_sound_stub.dart'
    if (dart.library.js_interop) 'notification_sound_web.dart'
    if (dart.library.io) 'notification_sound_io.dart' as sound_impl;

class NotificationSoundService {
  /// Unlocks Web AudioContext on first user interaction (e.g. toggling sound switch or clicking modal)
  static void unlockAudio() {
    sound_impl.unlockAudioContext();
  }

  /// Plays a subtle, pleasant notification chime
  static void playChime() {
    sound_impl.playNotificationChime();
  }

  /// Displays a real native Android system heads-up notification with sound & vibration
  /// (falls back to chime on Web/Desktop)
  static void showSystemNotification({
    required int id,
    required String title,
    required String body,
  }) {
    sound_impl.showSystemNotification(id: id, title: title, body: body);
  }

  /// Requests OS notification runtime permission (Android 13+)
  static void requestPermission() {
    sound_impl.requestNotificationPermission();
  }
}
