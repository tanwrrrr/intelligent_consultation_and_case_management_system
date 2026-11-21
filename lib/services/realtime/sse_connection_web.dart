import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'sse_connection_stub.dart';

export 'sse_connection_stub.dart' show SSEConnection;

class WebSSEConnection implements SSEConnection {
  web.EventSource? _eventSource;

  final List<String> _knownEvents = [
    'connection.established',
    'ping',
    'dashboard.updated',
    'consultation.created',
    'consultation.updated',
    'case.created',
    'case.updated',
    'case.followup_added',
    'attendance.updated',
    'user.created',
    'user.updated',
    'approval.decided',
    'feedback.created',
    'waiting_list.updated',
    'notification.created',
    'notification.updated',
  ];

  @override
  void connect({
    required String url,
    Map<String, String>? headers,
    required void Function(String event, String data) onEvent,
    void Function()? onOpen,
    void Function(dynamic error)? onError,
    void Function()? onClose,
  }) {
    close();
    try {
      final es = web.EventSource(url);
      _eventSource = es;

      es.onopen = ((web.Event _) {
        onOpen?.call();
      }).toJS;

      es.onerror = ((web.Event e) {
        onError?.call(e);
      }).toJS;

      es.onmessage = ((web.MessageEvent e) {
        final data = e.data?.dartify()?.toString() ?? '';
        onEvent('message', data);
      }).toJS;

      for (final eventName in _knownEvents) {
        es.addEventListener(
          eventName,
          ((web.MessageEvent e) {
            final data = e.data?.dartify()?.toString() ?? '';
            onEvent(eventName, data);
          }).toJS,
        );
      }
    } catch (e) {
      onError?.call(e);
    }
  }

  @override
  void close() {
    try {
      _eventSource?.close();
    } catch (_) {}
    _eventSource = null;
  }
}

SSEConnection createSSEConnection() => WebSSEConnection();
