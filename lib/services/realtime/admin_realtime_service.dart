import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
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

    // Do not attempt SSE connection if no auth token is set
    if (_apiClient.authToken == null || _apiClient.authToken!.isEmpty) {
      debugPrint('[AdminRealtimeService] No active auth token available. Skipping SSE connection.');
      _handleDisconnect();
      return;
    }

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

      // Close any existing connection prior to creating a new one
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
            // Heartbeat ping from server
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
    } on ApiException catch (apiErr) {
      debugPrint('[AdminRealtimeService] Ticket request failed with ApiException: ${apiErr.statusCode} (${apiErr.code})');
      if (apiErr.statusCode == 401 || apiErr.statusCode == 403) {
        // Session invalid or unauthorized — stop reconnection loop
        _isManualStop = true;
      }
      _handleDisconnect();
    } catch (e) {
      debugPrint('[AdminRealtimeService] Connection attempt failed: $e');
      _handleDisconnect();
    }
  }

  void _handleDisconnect() {
    _isConnected = false;
    _connectionController.add(false);

    // Immediately close any open connection so browser does not retry with dead ticket
    try {
      _connection?.close();
    } catch (_) {}
    _connection = null;

    if (_isManualStop) return;

    if (_reconnectTimer != null && _reconnectTimer!.isActive) {
      return;
    }

    _reconnectAttempts++;
    final backoffSeconds = (_reconnectAttempts * 3).clamp(3, 30);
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
    try {
      _connection?.close();
    } catch (_) {}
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
