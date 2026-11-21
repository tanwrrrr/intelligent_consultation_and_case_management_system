import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
import '../services/sound/notification_sound_service.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationService _service;
  static NotificationProvider? instance;

  static const String _soundPrefKey = 'admin_notification_sound_enabled';
  bool _isSoundEnabled = false;
  final Set<int> _playedNotificationIds = {};
  final Set<int> _shownSystemNotifIds = {};

  bool _isLoading = false;
  String? _errorMessage;

  List<NotificationModel> _notifications = [];
  int _unreadCount = 0;
  bool _hasInitializedUnreadCount = false;
  bool _isPollingEnabled = false;

  Timer? _pollingTimer;

  NotificationProvider(this._service) {
    instance = this;
    _loadSoundPreference();
  }

  /// Called when a user signs in or restores an authenticated session.
  void onUserAuthenticated() {
    _isPollingEnabled = true;
    _hasInitializedUnreadCount = false;
    _shownSystemNotifIds.clear();
    if (!kIsWeb) {
      NotificationSoundService.requestPermission();
    }
    startPolling();
  }

  /// Called on logout or when entering Guest Mode so unauthenticated calls do not poll.
  void resetOnLogout() {
    _isPollingEnabled = false;
    stopPolling();
    _notifications = [];
    _unreadCount = 0;
    _hasInitializedUnreadCount = false;
    _shownSystemNotifIds.clear();
    _playedNotificationIds.clear();
    notifyListeners();
  }

  void startPolling() {
    _pollingTimer?.cancel();
    _seedInitialNotifications();
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      pollForUpdates();
    });
  }

  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> _seedInitialNotifications() async {
    if (!_isPollingEnabled) return;
    try {
      final res = await _service.getNotifications();
      final list = res['notifications'] as List<NotificationModel>;
      for (final n in list) {
        _shownSystemNotifIds.add(n.id);
      }
      _notifications = list;
      _unreadCount = res['unread_count'] as int;
      _hasInitializedUnreadCount = true;
      notifyListeners();
    } catch (_) {
      // Fall back to count-only initialization
      await fetchUnreadCount();
    }
  }

  Future<void> onPushReceived({String? title, String? body}) async {
    if (!_isPollingEnabled && _unreadCount == 0) {
      _isPollingEnabled = true;
    }

    int notifId = DateTime.now().millisecondsSinceEpoch % 100000;
    String displayTitle = (title != null && title.trim().isNotEmpty) ? title.trim() : 'UniConsult';
    String displayBody = (body != null && body.trim().isNotEmpty) ? body.trim() : 'You have a new notification.';

    try {
      final res = await _service.getNotifications();
      final list = res['notifications'] as List<NotificationModel>;
      _notifications = list;
      _unreadCount = res['unread_count'] as int;
      _hasInitializedUnreadCount = true;
      if (list.isNotEmpty) {
        final latest = list.first;
        notifId = latest.id;
        _shownSystemNotifIds.add(latest.id);
        if (title == null || title.trim().isEmpty) displayTitle = latest.title;
        if (body == null || body.trim().isEmpty) displayBody = latest.body;
      }
      notifyListeners();
    } catch (_) {
      await fetchUnreadCount();
    }

    NotificationSoundService.showSystemNotification(
      id: notifId,
      title: displayTitle,
      body: displayBody,
    );
  }

  Future<void> pollForUpdates() async {
    if (!_isPollingEnabled) return;
    try {
      final newCount = await _service.getUnreadCount();
      if (!_hasInitializedUnreadCount) {
        await _seedInitialNotifications();
        return;
      }

      if (newCount > _unreadCount) {
        _unreadCount = newCount;
        notifyListeners();

        try {
          final res = await _service.getNotifications();
          final list = res['notifications'] as List<NotificationModel>;
          _notifications = list;
          _unreadCount = res['unread_count'] as int;
          notifyListeners();

          final newlyArrived = list
              .where((n) => !n.isRead && !_shownSystemNotifIds.contains(n.id))
              .take(3)
              .toList();

          if (newlyArrived.isNotEmpty) {
            for (final n in newlyArrived) {
              _shownSystemNotifIds.add(n.id);
              NotificationSoundService.showSystemNotification(
                id: n.id,
                title: n.title,
                body: n.body,
              );
            }
          } else {
            NotificationSoundService.playChime();
          }
        } catch (_) {
          NotificationSoundService.showSystemNotification(
            id: DateTime.now().millisecondsSinceEpoch % 100000,
            title: 'New Notification',
            body: 'You have $newCount unread notifications.',
          );
        }
      } else if (newCount != _unreadCount) {
        _unreadCount = newCount;
        notifyListeners();
      }
    } catch (_) {
      // Ignore background poll errors
    }
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<NotificationModel> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  bool get isSoundEnabled => _isSoundEnabled;

  List<NotificationModel> get unreadNotifications =>
      _notifications.where((n) => !n.isRead).toList();

  Future<void> _loadSoundPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isSoundEnabled = prefs.getBool(_soundPrefKey) ?? false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setSoundEnabled(bool enabled) async {
    _isSoundEnabled = enabled;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_soundPrefKey, enabled);
    } catch (_) {}

    if (enabled) {
      NotificationSoundService.unlockAudio();
      NotificationSoundService.playChime();
    }
  }

  void playSoundForNewNotification(int? notifId) {
    if (!_isSoundEnabled) return;
    if (notifId != null && notifId > 0) {
      if (_playedNotificationIds.contains(notifId)) return;
      _playedNotificationIds.add(notifId);
    }
    NotificationSoundService.playChime();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> fetchNotifications({bool? isRead, bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final res = await _service.getNotifications(isRead: isRead);
      final list = res['notifications'] as List<NotificationModel>;
      for (final n in list) {
        _shownSystemNotifIds.add(n.id);
      }
      _notifications = list;
      _unreadCount = res['unread_count'] as int;
      _hasInitializedUnreadCount = true;
      if (!_isPollingEnabled) {
        _isPollingEnabled = true;
        if (_pollingTimer == null) {
          _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) {
            pollForUpdates();
          });
        }
      }
    } catch (e) {
      if (!silent) {
        _errorMessage = e.toString();
      }
    } finally {
      if (!silent) {
        _isLoading = false;
      }
      notifyListeners();
    }
  }

  Future<void> fetchUnreadCount() async {
    try {
      _unreadCount = await _service.getUnreadCount();
      if (!_hasInitializedUnreadCount) {
        _hasInitializedUnreadCount = true;
      }
      if (!_isPollingEnabled) {
        _isPollingEnabled = true;
        if (_pollingTimer == null) {
          _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) {
            pollForUpdates();
          });
        }
      }
      notifyListeners();
    } catch (_) {
      // Gracefully ignore badge polling errors
    }
  }

  Future<bool> markAsRead(int notificationId) async {
    try {
      final success = await _service.markAsRead(notificationId);
      if (success) {
        final index = _notifications.indexWhere((n) => n.id == notificationId);
        if (index != -1 && !_notifications[index].isRead) {
          _notifications[index] = _notifications[index].copyWith(isRead: true);
          if (_unreadCount > 0) _unreadCount--;
          notifyListeners();
        }
      }
      return success;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> markAllAsRead() async {
    try {
      final success = await _service.markAllAsRead();
      if (success) {
        _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
        _unreadCount = 0;
        notifyListeners();
      }
      return success;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> registerFcmToken(String token) async {
    try {
      await _service.registerFcmToken(token);
    } catch (_) {
      // Ignored if push token sync fails
    }
  }
}
