import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'sse_connection_stub.dart';

export 'sse_connection_stub.dart' show SSEConnection;

class IOSSEConnection implements SSEConnection {
  http.Client? _client;
  StreamSubscription<String>? _sub;

  @override
  void connect({
    required String url,
    Map<String, String>? headers,
    required void Function(String event, String data) onEvent,
    void Function()? onOpen,
    void Function(dynamic error)? onError,
    void Function()? onClose,
  }) async {
    close();

    final client = http.Client();
    _client = client;

    try {
      final req = http.Request('GET', Uri.parse(url));
      req.headers['Accept'] = 'text/event-stream';
      req.headers['Cache-Control'] = 'no-cache';
      if (headers != null) {
        req.headers.addAll(headers);
      }

      final res = await client.send(req);
      if (res.statusCode != 200) {
        onError?.call('SSE Connection failed with HTTP ${res.statusCode}');
        close();
        return;
      }

      onOpen?.call();

      String currentEvent = 'message';
      final buffer = StringBuffer();

      _sub = res.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          final trimmed = line.trim();
          if (trimmed.isEmpty) {
            // End of event block
            if (buffer.isNotEmpty) {
              onEvent(currentEvent, buffer.toString());
              buffer.clear();
              currentEvent = 'message';
            }
            return;
          }

          if (trimmed.startsWith(':')) {
            // SSE comment (e.g. : keepalive), ignore
            return;
          }

          if (trimmed.startsWith('event:')) {
            currentEvent = trimmed.substring(6).trim();
          } else if (trimmed.startsWith('data:')) {
            final dataPart = trimmed.substring(5).trim();
            if (buffer.isNotEmpty) buffer.write('\n');
            buffer.write(dataPart);
          }
        },
        onError: (err) {
          onError?.call(err);
        },
        onDone: () {
          onClose?.call();
        },
        cancelOnError: false,
      );
    } catch (e) {
      onError?.call(e);
      close();
    }
  }

  @override
  void close() {
    _sub?.cancel();
    _sub = null;
    _client?.close();
    _client = null;
  }
}

SSEConnection createSSEConnection() => IOSSEConnection();
