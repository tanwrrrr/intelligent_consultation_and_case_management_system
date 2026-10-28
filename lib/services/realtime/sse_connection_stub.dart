abstract class SSEConnection {
  void connect({
    required String url,
    Map<String, String>? headers,
    required void Function(String event, String data) onEvent,
    void Function()? onOpen,
    void Function(dynamic error)? onError,
    void Function()? onClose,
  });

  void close();
}

SSEConnection createSSEConnection() => throw UnsupportedError('Cannot create SSEConnection on unknown platform');
