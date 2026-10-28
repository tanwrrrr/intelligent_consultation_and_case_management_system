import 'package:flutter/material.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationService _service;

  bool _isLoading = false;
  String? _errorMessage;

  List<NotificationModel> _notifications = [];
  int _unreadCount = 0;

  NotificationProvider(this._service);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<NotificationModel> get notifications => _notifications;
  int get unreadCount => _unreadCount;

  List<NotificationModel> get unreadNotifications =>
      _notifications.where((n) => !n.isRead).toList();

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> fetchNotifications({bool? isRead}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await _service.getNotifications(isRead: isRead);
      _notifications = res['notifications'] as List<NotificationModel>;
      _unreadCount = res['unread_count'] as int;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchUnreadCount() async {
    try {
      _unreadCount = await _service.getUnreadCount();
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

  Future<bool> triggerTestNotification({
    required String title,
    required String body,
    String type = 'SYSTEM',
    int? referenceId,
    String? referenceType,
  }) async {
    try {
      final ok = await _service.sendTestNotification(
        title: title,
        body: body,
        type: type,
        referenceId: referenceId,
        referenceType: referenceType,
      );
      if (ok) {
        await fetchNotifications();
      }
      return ok;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }
}
