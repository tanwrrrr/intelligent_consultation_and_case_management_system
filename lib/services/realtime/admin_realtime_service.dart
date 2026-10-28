import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import '../../core/network/api_client.dart';
import '../../models/realtime_event_model.dart';
import 'sse_connection.dart';

class AdminRealtimeService {
  final ApiClient _apiClient;

  SSEConnection? _connection;
  bool _isConnected = false;
  bool _isManualStop = false;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;

  final _eventController = StreamController<RealtimeEvent>.broadcast();
  final _connectionController = StreamController<bool>.broadcast();

  AdminRealtimeService(this._apiClient);

  bool get isConnected => _isConnected;
  Stream<RealtimeEvent> get events => _eventController.stream;
  Stream<bool> get connectionState => _connectionController.stream;

  Future<void> startListening() async {
    _isManualStop = false;
    _reconnectAttempts = 0;
    await _connect();
  }

  Future<void> _connect() async {
    if (_isManualStop) return;

    _reconnectTimer?.cancel();

    try {
      debugPrint('[AdminRealtimeService] Requesting single-use SSE ticket...');
      final ticketResponse = await _apiClient.post(ApiConstants.adminEventsTicket);
      final ticketData = ticketResponse as Map<String, dynamic>? ?? {};
      final ticket = ticketData['ticket'] as String?;

      if (ticket == null || ticket.isEmpty) {
        throw Exception('Failed to obtain SSE ticket from backend.');
      }

      final sseUrl = '${ApiConstants.baseUrl}${ApiConstants.adminEvents}?ticket=$ticket';
      debugPrint('[AdminRealtimeService] Connecting to SSE: $sseUrl');

      _connection?.close();
      _connection = createSSEConnection();

      _connection!.connect(
        url: sseUrl,
        onOpen: () {
          debugPrint('[AdminRealtimeService] SSE Connection successfully established! (Live Connected)');
          _isConnected = true;
          _reconnectAttempts = 0;
          _connectionController.add(true);
        },
        onEvent: (String eventName, String dataStr) {
          if (eventName == 'ping') {
            // Heartbeat
            return;
          }

          debugPrint('[AdminRealtimeService] Received SSE event: $eventName => $dataStr');
          try {
            final event = RealtimeEvent.fromRawData(dataStr);
            _eventController.add(event);
          } catch (e) {
            debugPrint('[AdminRealtimeService] Error parsing event payload: $e');
          }
        },
        onError: (dynamic error) {
          debugPrint('[AdminRealtimeService] SSE Error: $error');
          _handleDisconnect();
        },
        onClose: () {
          debugPrint('[AdminRealtimeService] SSE Connection closed.');
          _handleDisconnect();
        },
      );
    } catch (e) {
      debugPrint('[AdminRealtimeService] Connection attempt failed: $e');
      _handleDisconnect();
    }
  }

  void _handleDisconnect() {
    if (!_isConnected && _reconnectTimer != null && _reconnectTimer!.isActive) {
      return;
    }

    _isConnected = false;
    _connectionController.add(false);

    if (_isManualStop) return;

    _reconnectAttempts++;
    final backoffSeconds = (_reconnectAttempts * 2).clamp(2, 16);
    debugPrint('[AdminRealtimeService] Will attempt reconnection in ${backoffSeconds}s (attempt #$_reconnectAttempts)...');

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: backoffSeconds), () {
      if (!_isManualStop) {
        _connect();
      }
    });
  }

  void stopListening() {
    debugPrint('[AdminRealtimeService] Stopping SSE listening.');
    _isManualStop = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _connection?.close();
    _connection = null;
    if (_isConnected) {
      _isConnected = false;
      _connectionController.add(false);
    }
  }

  void dispose() {
    stopListening();
    _eventController.close();
    _connectionController.close();
  }
}
