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
  DateTime? _lastEventTime;
  String? _lastEventDescription;

  StreamSubscription<RealtimeEvent>? _eventSub;
  StreamSubscription<bool>? _connSub;

  Timer? _coalesceTimer;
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
  DateTime? get lastEventTime => _lastEventTime;
  String? get lastEventDescription => _lastEventDescription;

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
      debugPrint('[AdminRealtimeProvider] Reconnected! Pulling fresh synchronized dashboard snapshot...');
      _analyticsProvider?.fetchAll();
      _adminProvider?.fetchConsultations();
      _adminProvider?.fetchCases();
      _adminProvider?.fetchFeedback();
      _profileProvider?.fetchAdminUsers();
      _notificationProvider?.fetchUnreadCount();
    }
  }

  void _onEventReceived(RealtimeEvent event) {
    _lastEventTime = event.timestamp;
    _lastEventDescription = '${event.event} (${event.section})';
    _pendingSections.add(event.section.toLowerCase());
    notifyListeners();

    debugPrint('[AdminRealtimeProvider] Coalescing real-time event: ${event.event} for section: ${event.section}');

    // Coalesce incoming events within 300ms window to prevent excessive network spam
    _coalesceTimer?.cancel();
    _coalesceTimer = Timer(const Duration(milliseconds: 300), _dispatchCoalescedUpdates);
  }

  void _dispatchCoalescedUpdates() {
    if (_pendingSections.isEmpty) return;

    final sections = Set<String>.from(_pendingSections);
    _pendingSections.clear();

    debugPrint('[AdminRealtimeProvider] Dispatching synchronized updates for sections: $sections');

    bool needAdminSummary = false;
    bool needWorkload = false;

    if (sections.contains('consultations')) {
      _adminProvider?.fetchConsultations();
      needAdminSummary = true;
      needWorkload = true;
    }

    if (sections.contains('cases')) {
      _adminProvider?.fetchCases();
      needAdminSummary = true;
      needWorkload = true;
    }

    if (sections.contains('feedback')) {
      _adminProvider?.fetchFeedback();
      _analyticsProvider?.fetchFeedbackOverview();
      needAdminSummary = true;
      needWorkload = true;
    }

    if (sections.contains('users')) {
      _profileProvider?.fetchAdminUsers();
      needAdminSummary = true;
      needWorkload = true;
    }

    if (sections.contains('attendance') || sections.contains('waiting_list')) {
      needAdminSummary = true;
    }

    if (sections.contains('notifications')) {
      _notificationProvider?.fetchUnreadCount();
    }

    if (sections.contains('dashboard') || sections.contains('system')) {
      _analyticsProvider?.fetchAll();
      return;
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
    _eventSub?.cancel();
    _connSub?.cancel();
    _realtimeService.dispose();
    super.dispose();
  }
}
