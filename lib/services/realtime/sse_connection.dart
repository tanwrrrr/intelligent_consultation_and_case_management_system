export 'sse_connection_stub.dart'
    if (dart.library.js_interop) 'sse_connection_web.dart'
    if (dart.library.io) 'sse_connection_io.dart';
