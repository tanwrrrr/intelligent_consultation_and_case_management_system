import 'dart:async';
import 'package:flutter/material.dart';
import '../models/realtime_event_model.dart';
import '../services/realtime/admin_realtime_service.dart';
import 'admin_provider.dart';
import 'analytics_provider.dart';
import 'notification_provider.dart';
import 'profile_provider.dart';

class AdminRealtimeProvider extends ChangeNotifier {
  final AdminRealtimeService _realtimeService;

  bool _isConnected = false;
  DateTime? _lastUpdatedAt;

  StreamSubscription<RealtimeEvent>? _eventSub;
  StreamSubscription<bool>? _connSub;

  Timer? _coalesceTimer;
  Timer? _reconnectRefreshTimer;
  final Set<String> _pendingSections = {};

  AdminProvider? _adminProvider;
  AnalyticsProvider? _analyticsProvider;
  ProfileProvider? _profileProvider;
  NotificationProvider? _notificationProvider;

  AdminRealtimeProvider(this._realtimeService) {
    _connSub = _realtimeService.connectionState.listen(_onConnectionStateChanged);
    _eventSub = _realtimeService.events.listen(_onEventReceived);
    _isConnected = _realtimeService.isConnected;
  }

  bool get isConnected => _isConnected;
  DateTime? get lastUpdatedAt => _lastUpdatedAt;

  /// Kept for backward compat — returns a human-readable "Updated X min ago" string.
  String? get lastEventDescription {
    final t = _lastUpdatedAt;
    if (t == null) return null;
    final diff = DateTime.now().difference(t);
    if (diff.inSeconds < 60) return 'Updated just now';
    if (diff.inMinutes < 60) return 'Updated ${diff.inMinutes}m ago';
    return 'Updated ${diff.inHours}h ago';
  }

  void bindProviders({
    required AdminProvider adminProvider,
    required AnalyticsProvider analyticsProvider,
    required ProfileProvider profileProvider,
    required NotificationProvider notificationProvider,
  }) {
    _adminProvider = adminProvider;
    _analyticsProvider = analyticsProvider;
    _profileProvider = profileProvider;
    _notificationProvider = notificationProvider;
  }

  void startListening() {
    _realtimeService.startListening();
  }

  void stopListening() {
    _realtimeService.stopListening();
  }

  void _onConnectionStateChanged(bool connected) {
    final wasDisconnected = !_isConnected && connected;
    _isConnected = connected;
    notifyListeners();

    if (wasDisconnected) {
      debugPrint('[AdminRealtimeProvider] Reconnected — scheduling staggered refresh.');
      // Cancel any pending reconnect refresh first
      _reconnectRefreshTimer?.cancel();
      // Stagger: wait 600ms so SSE auth handshake completes, then do ONE summary fetch
      // Individual screens already have their data; only refresh summary stats
      _reconnectRefreshTimer = Timer(const Duration(milliseconds: 600), () {
        _analyticsProvider?.fetchAdminSummary();
        _notificationProvider?.fetchUnreadCount();
      });
    }
  }

  void _onEventReceived(RealtimeEvent event) {
    // Ignore system/heartbeat events — they carry no business data
    final section = event.section.toLowerCase();
    if (section == 'system' || event.event == 'ping' || event.event == 'connection.established') {
      debugPrint('[AdminRealtimeProvider] Ignoring system event: ${event.event}');
      return;
    }

    _lastUpdatedAt = event.timestamp;

    // Handle user status update in-place without triggering a disruptive full-page reload
    if (section == 'users' && (event.event == 'user.updated' || event.event == 'approval.decided')) {
      final rawId = event.entityId ?? event.data['user_id'];
      final userId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      final status = event.data['status']?.toString();
      if (userId != null && status != null) {
        _profileProvider?.applyRealtimeUserStatus(userId, status);
      }
      _analyticsProvider?.fetchAdminSummary();
      notifyListeners();
      return;
    }

    _pendingSections.add(section);
    notifyListeners();

    debugPrint('[AdminRealtimeProvider] Coalescing real-time event: ${event.event} for section: $section');

    // Trigger optional notification chime if a genuinely new notification event was received
    if (event.event == 'notification.created' || section == 'notifications') {
      _notificationProvider?.playSoundForNewNotification(event.entityId);
    }

    // Coalesce incoming events within 300ms window to prevent excessive network spam
    _coalesceTimer?.cancel();
    _coalesceTimer = Timer(const Duration(milliseconds: 300), _dispatchCoalescedUpdates);
  }

  void _dispatchCoalescedUpdates() {
    if (_pendingSections.isEmpty) return;

    final sections = Set<String>.from(_pendingSections);
    _pendingSections.clear();

    debugPrint('[AdminRealtimeProvider] Dispatching updates for sections: $sections');

    bool needAdminSummary = false;
    bool needWorkload = false;

    if (sections.contains('consultations') || sections.contains('attendance')) {
      _adminProvider?.fetchConsultations(silent: true);
      needAdminSummary = true;
      needWorkload = true;
    }

    if (sections.contains('cases')) {
      _adminProvider?.fetchCases(silent: true);
      needAdminSummary = true;
      needWorkload = true;
    }

    if (sections.contains('feedback')) {
      _adminProvider?.fetchFeedback(silent: true);
      _analyticsProvider?.fetchFeedbackOverview();
      needAdminSummary = true;
      needWorkload = true;
    }

    if (sections.contains('users')) {
      _profileProvider?.fetchAdminUsers(silent: true);
      _profileProvider?.fetchInstitutionalDirectory(silent: true);
      needAdminSummary = true;
    }

    if (sections.contains('waiting_list')) {
      needAdminSummary = true;
    }

    if (sections.contains('notifications')) {
      _notificationProvider?.fetchUnreadCount();
      _notificationProvider?.fetchNotifications(silent: true);
    }

    if (needAdminSummary) {
      _analyticsProvider?.fetchAdminSummary();
    }
    if (needWorkload) {
      _analyticsProvider?.fetchLecturerWorkload();
    }
  }

  @override
  void dispose() {
    _coalesceTimer?.cancel();
    _reconnectRefreshTimer?.cancel();
    _eventSub?.cancel();
    _connSub?.cancel();
    _realtimeService.dispose();
    super.dispose();
  }
}
