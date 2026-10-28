import 'package:flutter/foundation.dart';
import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/notification_model.dart';

class NotificationService {
  final ApiClient _apiClient;

  NotificationService(this._apiClient);

  Future<Map<String, dynamic>> getNotifications({bool? isRead, int limit = 50, int offset = 0}) async {
    final queryParams = <String, dynamic>{
      'limit': limit,
      'offset': offset,
    };
    if (isRead != null) {
      queryParams['is_read'] = isRead.toString();
    }

    final response = await _apiClient.get(
      ApiConstants.notifications,
      queryParams: queryParams,
    );

    final data = response as Map<String, dynamic>? ?? {};
    final rawList = data['notifications'] as List<dynamic>? ?? [];
    final notifications = rawList
        .map((item) => NotificationModel.fromJson(item as Map<String, dynamic>))
        .toList();

    final unreadCount = data['unread_count'] is num
        ? (data['unread_count'] as num).toInt()
        : 0;

    debugPrint('[NotificationService] notifications parsed = ${notifications.length}');
    debugPrint('[NotificationService] unread count = $unreadCount');

    return {
      'notifications': notifications,
      'unread_count': unreadCount,
    };
  }

  Future<int> getUnreadCount() async {
    final response = await _apiClient.get('${ApiConstants.notifications}/unread-count');
    final data = response as Map<String, dynamic>? ?? {};
    if (data['unread_count'] is num) {
      return (data['unread_count'] as num).toInt();
    }
    return 0;
  }

  Future<bool> markAsRead(int notificationId) async {
    final response = await _apiClient.put('${ApiConstants.notifications}/$notificationId/read');
    return response != null;
  }

  Future<bool> markAllAsRead() async {
    final response = await _apiClient.put('${ApiConstants.notifications}/mark-all-read');
    return response != null;
  }

  Future<bool> registerFcmToken(String fcmToken) async {
    final response = await _apiClient.post(
      ApiConstants.fcmToken,
      body: {'fcm_token': fcmToken},
    );
    return response != null;
  }

  Future<bool> sendTestNotification({
    required String title,
    required String body,
    String type = 'SYSTEM',
    int? referenceId,
    String? referenceType,
  }) async {
    final response = await _apiClient.post(
      '${ApiConstants.notifications}/test',
      body: {
        'title': title,
        'body': body,
        'type': type,
        'reference_id': referenceId,
        'reference_type': referenceType,
      },
    );
    return response != null;
  }
}
